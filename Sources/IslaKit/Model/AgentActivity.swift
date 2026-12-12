import Combine
import Foundation

/// A background AI agent, build, deploy or Shortcut workflow displayed as a
/// live activity on the island (driven through `isla://agent?...` or App
/// Intents — never passive, zero network requests).
struct AgentActivityState: Equatable, Codable, Sendable {
    enum Phase: String, Equatable, Codable, Sendable, CaseIterable {
        case running
        case needsInput
        case done
        case failed

        static func parse(_ raw: String?) -> Phase? {
            guard let normalized = raw?
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
                .replacingOccurrences(of: "_", with: "")
                .replacingOccurrences(of: "-", with: ""),
                  !normalized.isEmpty
            else { return nil }
            switch normalized {
            case "running", "active", "working", "progress": return .running
            case "needsinput", "waiting", "approval", "attention", "input", "ask": return .needsInput
            case "done", "complete", "completed", "finished", "success": return .done
            case "failed", "fail", "error": return .failed
            default: return nil
            }
        }
    }

    static let defaultID = "default"
    static let maxTitleLength = 60
    static let maxStatusLength = 120

    var id: String
    var title: String
    var status: String
    var phase: Phase
    /// Explicit 0…1 fraction, when reported.
    var progress: Double?
    /// Current step (1-based) and total steps, when reported.
    var step: Int?
    var total: Int?
    /// Bundle ID of the app to activate when the user presses Open on the card.
    var appBundleID: String?
    var updatedAt: Date
    var expiresAt: Date

    /// Progress in 0…1, preferring explicit `progress` and falling back to
    /// `step / total` when both are positive.
    var effectiveProgress: Double? {
        if let progress { return min(1, max(0, progress)) }
        if let step, let total, total > 0 {
            return min(1, max(0, Double(step) / Double(total)))
        }
        return nil
    }

    /// Short tabular badge for the compact right wing (e.g. `"2/5"`), when step
    /// counts are present and running.
    var stepBadge: String? {
        guard let step, let total, step > 0, total > 0 else { return nil }
        return "\(min(step, total))/\(total)"
    }

    /// True while waiting for the user's input or approval.
    var needsAttention: Bool {
        phase == .needsInput || phase == .failed
    }

    static func sanitize(_ text: String?, limit: Int) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        if trimmed.count <= limit { return trimmed }
        return String(trimmed.prefix(limit))
    }
}

/// Commands parsed from `isla://agent/...` URLs or sent by App Intents.
enum AgentActivityCommand: Equatable {
    case start(
        id: String,
        title: String,
        status: String,
        phase: AgentActivityState.Phase,
        progress: Double?,
        step: Int?,
        total: Int?,
        appBundleID: String?,
        ttl: TimeInterval?
    )
    case update(
        id: String?,
        title: String?,
        status: String?,
        phase: AgentActivityState.Phase?,
        progress: Double?,
        step: Int?,
        total: Int?,
        appBundleID: String?,
        ttl: TimeInterval?
    )
    case finish(id: String?, title: String?, status: String?, appBundleID: String?)
    case fail(id: String?, title: String?, status: String?, appBundleID: String?)
    case end(id: String?)

    /// Parses `isla://agent?action=start&title=...` or `isla://agent/start?...`.
    static func parse(_ url: URL) -> AgentActivityCommand? {
        guard url.scheme?.lowercased() == "isla",
              url.host?.lowercased() == "agent"
        else { return nil }

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        var query: [String: String] = [:]
        for item in components?.queryItems ?? [] {
            if let value = item.value {
                query[item.name.lowercased()] = value
            }
        }

        let pathAction = url.path
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .split(separator: "/")
            .first
            .map { String($0).lowercased() }
        let action = (pathAction?.isEmpty == false ? pathAction : nil)
            ?? query["action"]?.lowercased()
            ?? "start"

        let id = AgentActivityState.sanitize(query["id"], limit: 64)
        let title = AgentActivityState.sanitize(query["title"], limit: AgentActivityState.maxTitleLength)
        let status = AgentActivityState.sanitize(query["status"], limit: AgentActivityState.maxStatusLength)
        let phase = AgentActivityState.Phase.parse(query["phase"] ?? query["state"])
        let progress = query["progress"].flatMap(Double.init).map { min(1, max(0, $0)) }
        let step = query["step"].flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
        let total = query["total"].flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
        let app = AgentActivityState.sanitize(query["app"] ?? query["bundleid"], limit: 120)
        let ttl = query["ttl"].flatMap(TimeInterval.init).flatMap { $0 > 0 ? min($0, 3600) : nil }

        switch action {
        case "start":
            return .start(
                id: id ?? AgentActivityState.defaultID,
                title: title ?? "Agent",
                status: status ?? "",
                phase: phase ?? .running,
                progress: progress,
                step: step,
                total: total,
                appBundleID: app,
                ttl: ttl
            )
        case "update":
            return .update(
                id: id,
                title: title,
                status: status,
                phase: phase,
                progress: progress,
                step: step,
                total: total,
                appBundleID: app,
                ttl: ttl
            )
        case "finish", "done", "complete", "completed":
            return .finish(id: id, title: title, status: status, appBundleID: app)
        case "fail", "failed", "error":
            return .fail(id: id, title: title, status: status, appBundleID: app)
        case "end", "stop", "cancel", "dismiss", "clear":
            return .end(id: id)
        default:
            return nil
        }
    }
}

/// Holds the active Agent live activity and enforces automatic expiry so a
/// crashed script or closed terminal can never strand an activity on the notch.
@MainActor
final class AgentActivityCenter: ObservableObject {
    static let defaultRunningTTL: TimeInterval = 600
    static let doneHold: TimeInterval = 8
    static let failedHold: TimeInterval = 12

    @Published private(set) var current: AgentActivityState?
    /// Fired when an activity enters `.needsInput` or `.failed` so the island
    /// can expand its card and cue the user.
    var onNeedsAttention: ((AgentActivityState) -> Void)?

    private var clock: () -> Date
    private var expiryWork: DispatchWorkItem?
    private var scheduleWork: (TimeInterval, @escaping @MainActor () -> Void) -> DispatchWorkItem

    init(
        clock: @escaping () -> Date = Date.init,
        schedule: ((TimeInterval, @escaping @MainActor () -> Void) -> DispatchWorkItem)? = nil
    ) {
        self.clock = clock
        self.scheduleWork = schedule ?? { delay, action in
            let work = DispatchWorkItem { MainActor.assumeIsolated { action() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
            return work
        }
    }

    func apply(_ command: AgentActivityCommand) {
        let now = clock()
        let previousPhase = current?.phase

        switch command {
        case .start(let id, let title, let status, let phase, let progress, let step, let total, let app, let ttl):
            let duration = ttl ?? defaultTTL(for: phase)
            let state = AgentActivityState(
                id: id,
                title: title,
                status: status,
                phase: phase,
                progress: progress,
                step: step,
                total: total,
                appBundleID: app,
                updatedAt: now,
                expiresAt: now.addingTimeInterval(duration)
            )
            setCurrent(state, now: now, previousPhase: previousPhase)

        case .update(let id, let title, let status, let phase, let progress, let step, let total, let app, let ttl):
            let targetID = id ?? current?.id ?? AgentActivityState.defaultID
            let base: AgentActivityState
            if let existing = current, existing.id == targetID {
                base = existing
            } else {
                base = AgentActivityState(
                    id: targetID,
                    title: title ?? "Agent",
                    status: status ?? "",
                    phase: phase ?? .running,
                    progress: progress,
                    step: step,
                    total: total,
                    appBundleID: app,
                    updatedAt: now,
                    expiresAt: now.addingTimeInterval(ttl ?? Self.defaultRunningTTL)
                )
            }
            let nextPhase = phase ?? base.phase
            let duration = ttl ?? defaultTTL(for: nextPhase)
            let state = AgentActivityState(
                id: targetID,
                title: title ?? base.title,
                status: status ?? base.status,
                phase: nextPhase,
                progress: progress ?? base.progress,
                step: step ?? base.step,
                total: total ?? base.total,
                appBundleID: app ?? base.appBundleID,
                updatedAt: now,
                expiresAt: now.addingTimeInterval(duration)
            )
            setCurrent(state, now: now, previousPhase: previousPhase)

        case .finish(let id, let title, let status, let app):
            if let id, let existing = current, existing.id != id { return }
            let state = AgentActivityState(
                id: id ?? current?.id ?? AgentActivityState.defaultID,
                title: title ?? current?.title ?? "Agent",
                status: status ?? current?.status ?? "",
                phase: .done,
                progress: 1,
                step: current?.total ?? current?.step,
                total: current?.total,
                appBundleID: app ?? current?.appBundleID,
                updatedAt: now,
                expiresAt: now.addingTimeInterval(Self.doneHold)
            )
            setCurrent(state, now: now, previousPhase: previousPhase)

        case .fail(let id, let title, let status, let app):
            if let id, let existing = current, existing.id != id { return }
            let state = AgentActivityState(
                id: id ?? current?.id ?? AgentActivityState.defaultID,
                title: title ?? current?.title ?? "Agent",
                status: status ?? current?.status ?? "",
                phase: .failed,
                progress: current?.progress,
                step: current?.step,
                total: current?.total,
                appBundleID: app ?? current?.appBundleID,
                updatedAt: now,
                expiresAt: now.addingTimeInterval(Self.failedHold)
            )
            setCurrent(state, now: now, previousPhase: previousPhase)

        case .end(let id):
            if let id, let existing = current, existing.id != id { return }
            dismiss()
        }
    }

    func dismiss() {
        expiryWork?.cancel()
        expiryWork = nil
        if current != nil { current = nil }
    }

    private func defaultTTL(for phase: AgentActivityState.Phase) -> TimeInterval {
        switch phase {
        case .running, .needsInput: return Self.defaultRunningTTL
        case .done: return Self.doneHold
        case .failed: return Self.failedHold
        }
    }

    private func setCurrent(_ state: AgentActivityState, now: Date, previousPhase: AgentActivityState.Phase?) {
        expiryWork?.cancel()
        current = state
        let delay = max(0.1, state.expiresAt.timeIntervalSince(now))
        expiryWork = scheduleWork(delay) { [weak self] in
            guard let self, self.current?.updatedAt == state.updatedAt else { return }
            self.dismiss()
        }
        if state.needsAttention, previousPhase != state.phase {
            onNeedsAttention?(state)
        }
    }
}
