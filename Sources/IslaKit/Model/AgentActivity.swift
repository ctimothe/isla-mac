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
    /// The most steps the badge spells out: its slot in the wing is cut for
    /// "2/5", and a count from a script is not Isla's to trust.
    static let maxSteps = 999

    /// The title of a run that never gave one.
    static var defaultTitle: String { localized("Agent") }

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

    /// A caller's text as one bounded line. Any program or link can send it,
    /// so it gets what Spotify's error text gets (`SpotifyAccount`): control
    /// characters and line breaks become spaces, and format characters (the
    /// bidi overrides, which can make a card read backwards, and the
    /// zero-width ones) go. Trimming the ends alone let all of those through.
    static func sanitize(_ text: String?, limit: Int) -> String? {
        guard let text else { return nil }
        var scalars = String.UnicodeScalarView()
        // Bounded in scalars before characters: one character can carry any
        // number of combining marks and still count as one.
        for scalar in text.unicodeScalars.prefix(limit * 8) {
            switch scalar.properties.generalCategory {
            case .format: continue
            case .control, .lineSeparator, .paragraphSeparator: scalars.append(" ")
            default: scalars.append(scalar)
            }
        }
        let flat = String(scalars).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return flat.isEmpty ? nil : String(flat.prefix(limit))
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
        var progress = query["progress"].flatMap(Double.init)
            .flatMap { $0.isFinite ? min(1, max(0, $0)) : nil }
        var step = query["step"].flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
        var total = query["total"].flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
        // Counts too long for the badge still say how far the run is.
        if max(step ?? 0, total ?? 0) > AgentActivityState.maxSteps {
            if progress == nil, let step, let total { progress = min(1, Double(step) / Double(total)) }
            step = nil
            total = nil
        }
        let app = AgentActivityState.sanitize(query["app"] ?? query["bundleid"], limit: 120)
        let ttl = query["ttl"].flatMap(TimeInterval.init).flatMap { $0 > 0 ? min($0, AgentActivityCenter.maxTTL) : nil }

        switch action {
        case "start":
            return .start(
                id: id ?? AgentActivityState.defaultID,
                title: title ?? AgentActivityState.defaultTitle,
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

/// Keeps every agent session by its id and names the one the island shows.
///
/// There was one slot. A second job's `start` replaced the first, a `finish`
/// without an id closed whatever was showing, so job A ending marked job B
/// "Succeeded", and a running job could erase the one waiting for an answer.
///
/// Every session still ends by itself where a crashed script would strand it,
/// except a failure, which is the result somebody was waiting for: it stays
/// until it is dismissed, opened or started again.
@MainActor
final class AgentActivityCenter: ObservableObject {
    /// How long a running session may go without news when the caller names
    /// no `ttl`.
    nonisolated static let defaultRunningTTL: TimeInterval = 600
    /// The longest `ttl` a caller may ask for. An hour cut off long builds.
    nonisolated static let maxTTL: TimeInterval = 24 * 60 * 60
    /// A question stands until it is answered: it used to go after the same
    /// ten minutes as a run, with the agent still waiting. A day is only for
    /// the script that died asking.
    nonisolated static let needsInputTTL: TimeInterval = maxTTL
    nonisolated static let doneHold: TimeInterval = 8
    /// How long a run that went quiet stays on, saying so, before it goes. It
    /// used to vanish, and a long build looked as if it had never run.
    nonisolated static let silenceHold: TimeInterval = 600
    /// Runs shorter than this go without the notice: a script that asked for
    /// five seconds wanted the activity gone, not explained.
    nonisolated static let silenceNoticeFloor: TimeInterval = 60
    /// Sessions kept at once; past it the least urgent one goes.
    nonisolated static let maxSessions = 8
    /// Sessions remembered after they left the island (`Departed`).
    nonisolated static let maxDeparted = 32
    /// Cues allowed inside `cueWindow`. Each opens a card with a haptic and a
    /// spoken line, and anything on the Mac can send commands in a loop.
    nonisolated static let maxCues = 5
    nonisolated static let cueWindow: TimeInterval = 20

    /// The session that ranks highest, the one the island draws.
    @Published private(set) var current: AgentActivityState?
    /// Every session, in rank order: needs input, failed, running, done, and
    /// inside a phase the one that entered it last. Not the last updated: two
    /// running jobs would then trade places at every line they report.
    @Published private(set) var sessions: [AgentActivityState] = []
    /// Fired when a session enters `.needsInput` or `.failed`, and again when
    /// one that already needs input asks something else, so the island can
    /// expand its card and cue the user.
    var onNeedsAttention: ((AgentActivityState) -> Void)?
    /// Fired when a session enters `.done`.
    var onFinished: ((AgentActivityState) -> Void)?

    private struct Session {
        var state: AgentActivityState
        /// When it entered its phase, as a count: two commands can carry the
        /// same clock reading.
        var order: Int
        /// The `ttl` the run asked for. Kept, because an update that does not
        /// repeat it put a four-hour build back on ten minutes.
        var runningTTL: TimeInterval?
        /// What it said before `silenceNotice` took the line.
        var statusBeforeSilence: String?
        var expiry: DispatchWorkItem?
    }

    /// A run that left the island unfinished. Its next command may still
    /// come, usually the `finish`, and it has to come back under its own name:
    /// a build that expired at ten minutes returned as "Agent, Succeeded".
    private struct Departed {
        var state: AgentActivityState
        var runningTTL: TimeInterval?
        /// Dismissed by the person rather than run out: ordinary progress
        /// does not bring it back.
        var dismissed: Bool
    }

    private var live: [String: Session] = [:]
    private var departed: [String: Departed] = [:]
    private var orderCount = 0

    private var cueTimes: [Date] = []
    private var owedCues: [String] = []
    private var owedCueWork: DispatchWorkItem?

    private var clock: () -> Date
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

    // MARK: Commands

    func apply(_ command: AgentActivityCommand) {
        let now = clock()

        switch command {
        case .start(let id, let title, let status, let phase, let progress, let step, let total, let app, let ttl):
            // A start is a new run: nothing of the last one under this id,
            // dismissed or not, carries over.
            departed[id] = nil
            show(
                AgentActivityState(
                    id: id, title: title, status: status, phase: phase, progress: progress,
                    step: step, total: total, appBundleID: app,
                    updatedAt: now, expiresAt: expiry(of: phase, ttl: ttl, runningTTL: nil, from: now)
                ),
                runningTTL: ttl, restarts: true, now: now
            )

        case .update(let id, let title, let status, let phase, let progress, let step, let total, let app, let ttl):
            let targetID = target(id)
            var base = known(targetID)
            let nextPhase = phase ?? base?.state.phase ?? .running
            if let over = base?.state.phase, over == .done || over == .failed,
               nextPhase == .running || nextPhase == .needsInput {
                // Work resumed after its result: the old count and the old
                // verdict are not about it.
                base?.state.progress = nil
                base?.state.step = nil
                base?.state.total = nil
                base?.state.status = ""
            }
            let runningTTL = nextPhase == .running ? ttl ?? base?.runningTTL : base?.runningTTL
            let state = AgentActivityState(
                id: targetID,
                title: title ?? base?.state.title ?? AgentActivityState.defaultTitle,
                status: status ?? base?.state.status ?? "",
                phase: nextPhase,
                progress: progress ?? base?.state.progress,
                step: step ?? base?.state.step,
                total: total ?? base?.state.total,
                appBundleID: app ?? base?.state.appBundleID,
                updatedAt: now,
                expiresAt: expiry(of: nextPhase, ttl: ttl, runningTTL: runningTTL, from: now)
            )
            if let gone = departed[targetID], gone.dismissed, !isNews(state, after: gone.state) {
                departed[targetID] = Departed(state: state, runningTTL: runningTTL, dismissed: true)
                return
            }
            show(state, runningTTL: runningTTL, now: now)

        case .finish(let id, let title, let status, let app):
            conclude(target(id), as: .done, title: title, status: status, app: app, now: now)

        case .fail(let id, let title, let status, let app):
            conclude(target(id), as: .failed, title: title, status: status, app: app, now: now)

        case .end(let id):
            // The caller says it is over, so there is nothing to remember.
            let targetID = target(id)
            departed[targetID] = nil
            drop(targetID)
            refresh()
        }
    }

    /// Removes the session the island shows; the next one surfaces.
    func dismiss() {
        if let current { dismiss(id: current.id) }
    }

    func dismiss(id: String) {
        guard let session = live[id] else { return }
        remember(session, dismissed: true)
        drop(id)
        refresh()
    }

    /// Forgets everything, the runs that already left included: the switch
    /// went off or Isla is quitting.
    func dismissAll() {
        for id in Array(live.keys) { drop(id) }
        departed.removeAll()
        owedCues.removeAll()
        owedCueWork?.cancel()
        owedCueWork = nil
        refresh()
    }

    // MARK: Sessions

    /// Which session a command means. Without an id it is the default one, or
    /// the only one there is; with several standing it is never a guess, and
    /// the command opens or closes the default session alone.
    private func target(_ id: String?) -> String {
        if let id { return id }
        if live[AgentActivityState.defaultID] == nil, live.count == 1, let only = live.keys.first { return only }
        return AgentActivityState.defaultID
    }

    /// What is known of a session, on the island or gone from it, with its own
    /// words back in place of the silence notice.
    private func known(_ id: String) -> (state: AgentActivityState, runningTTL: TimeInterval?)? {
        if let session = live[id] {
            var state = session.state
            if let words = session.statusBeforeSilence { state.status = words }
            return (state, session.runningTTL)
        }
        return departed[id].map { ($0.state, $0.runningTTL) }
    }

    private func conclude(
        _ id: String, as phase: AgentActivityState.Phase, title: String?, status: String?, app: String?, now: Date
    ) {
        let base = known(id)?.state
        let done = phase == .done
        show(
            AgentActivityState(
                id: id,
                title: title ?? base?.title ?? AgentActivityState.defaultTitle,
                status: status ?? base?.status ?? "",
                phase: phase,
                progress: done ? 1 : base?.progress,
                step: done ? base?.total ?? base?.step : base?.step,
                total: base?.total,
                appBundleID: app ?? base?.appBundleID,
                updatedAt: now,
                expiresAt: expiry(of: phase, ttl: nil, runningTTL: nil, from: now)
            ),
            runningTTL: known(id)?.runningTTL, now: now
        )
    }

    private func show(
        _ state: AgentActivityState, runningTTL: TimeInterval?, restarts: Bool = false, now: Date
    ) {
        let id = state.id
        let previous = live[id]
        let entered = previous?.state.phase != state.phase
        let asksAgain = state.phase == .needsInput && previous?.state.status != state.status
        var order = previous?.order ?? 0
        if entered || asksAgain || restarts {
            orderCount += 1
            order = orderCount
        }
        previous?.expiry?.cancel()
        departed[id] = nil
        live[id] = Session(state: state, order: order, runningTTL: runningTTL)
        scheduleExpiry(of: id, now: now)
        while live.count > Self.maxSessions, let least = ranked().last {
            remember(least, dismissed: false)
            drop(least.state.id)
        }
        refresh()
        if entered || asksAgain, state.phase != .running, live[id] != nil { cue(id, now: now) }
    }

    /// Whether an update to a session the person dismissed is worth showing
    /// again: a question or a result is, more of the same is not.
    private func isNews(_ state: AgentActivityState, after dismissed: AgentActivityState) -> Bool {
        if state.phase == .running { return false }
        return state.phase != dismissed.phase || state.status != dismissed.status
    }

    /// Keeps an unfinished run's name for the command that may still come. A
    /// result is not kept: its run is over, and a later one under the same id
    /// is another run.
    private func remember(_ session: Session, dismissed: Bool) {
        var state = session.state
        guard state.phase == .running || state.phase == .needsInput else { return }
        if let words = session.statusBeforeSilence { state.status = words }
        departed[state.id] = Departed(state: state, runningTTL: session.runningTTL, dismissed: dismissed)
        while departed.count > Self.maxDeparted,
              let oldest = departed.min(by: { $0.value.state.updatedAt < $1.value.state.updatedAt }) {
            departed[oldest.key] = nil
        }
    }

    private func drop(_ id: String) {
        live.removeValue(forKey: id)?.expiry?.cancel()
        owedCues.removeAll { $0 == id }
    }

    private static func urgency(_ phase: AgentActivityState.Phase) -> Int {
        switch phase {
        case .needsInput: return 0
        case .failed: return 1
        case .running: return 2
        case .done: return 3
        }
    }

    private func ranked() -> [Session] {
        live.values.sorted {
            let (a, b) = (Self.urgency($0.state.phase), Self.urgency($1.state.phase))
            return a == b ? $0.order > $1.order : a < b
        }
    }

    /// `sessions` first, so whoever hears `current` change reads the list it
    /// came from.
    private func refresh() {
        let states = ranked().map(\.state)
        if sessions != states { sessions = states }
        if current != states.first { current = states.first }
    }

    // MARK: Expiry

    private func expiry(
        of phase: AgentActivityState.Phase, ttl: TimeInterval?, runningTTL: TimeInterval?, from now: Date
    ) -> Date {
        switch phase {
        case .running: return now.addingTimeInterval(ttl ?? runningTTL ?? Self.defaultRunningTTL)
        case .needsInput: return now.addingTimeInterval(ttl ?? Self.needsInputTTL)
        case .done: return now.addingTimeInterval(ttl ?? Self.doneHold)
        case .failed: return ttl.map { now.addingTimeInterval($0) } ?? .distantFuture
        }
    }

    private func scheduleExpiry(of id: String, now: Date) {
        guard let state = live[id]?.state, state.expiresAt != .distantFuture else { return }
        let delay = max(0.1, state.expiresAt.timeIntervalSince(now))
        live[id]?.expiry = scheduleWork(delay) { [weak self] in
            // Replaced or dismissed since: cancelling is not enough for a
            // block the queue has already picked up.
            guard let self, self.live[id]?.state == state else { return }
            self.expire(id)
        }
    }

    private func expire(_ id: String) {
        guard var session = live[id] else { return }
        let state = session.state
        let silence = state.expiresAt.timeIntervalSince(state.updatedAt)
        if state.phase == .running, session.statusBeforeSilence == nil, silence >= Self.silenceNoticeFloor {
            let now = clock()
            session.statusBeforeSilence = state.status
            session.state.status = Self.silenceNotice(silence)
            session.state.expiresAt = now.addingTimeInterval(Self.silenceHold)
            live[id] = session
            scheduleExpiry(of: id, now: now)
        } else {
            remember(session, dismissed: false)
            drop(id)
        }
        refresh()
    }

    nonisolated static func silenceNotice(_ silence: TimeInterval) -> String {
        let minutes = Int(silence / 60)
        return minutes < 120
            ? localized("No update for %ld min", minutes)
            : localized("No update for %ld h", minutes / 60)
    }

    // MARK: Cues

    /// Raises a session, or owes it when too many have been raised just now.
    /// Owed rather than dropped: the question held back may be the real one.
    private func cue(_ id: String, now: Date) {
        owedCues.removeAll { $0 == id }
        cueTimes.removeAll { now.timeIntervalSince($0) >= Self.cueWindow }
        guard cueTimes.count < Self.maxCues, owedCueWork == nil else {
            owedCues.append(id)
            if owedCueWork == nil {
                owedCueWork = scheduleWork(Self.cueWindow) { [weak self] in self?.payOwedCue() }
            }
            return
        }
        cueTimes.append(now)
        raise(id)
    }

    /// One cue for the lot, for the most urgent: the rest are on the island's
    /// list behind it, and five cards in a row is what the limit is against.
    private func payOwedCue() {
        owedCueWork = nil
        let owed = Set(owedCues)
        owedCues.removeAll()
        guard let first = sessions.first(where: { owed.contains($0.id) && $0.phase != .running }) else { return }
        cueTimes = [clock()]
        raise(first.id)
    }

    private func raise(_ id: String) {
        guard let state = live[id]?.state else { return }
        switch state.phase {
        case .needsInput, .failed: onNeedsAttention?(state)
        case .done: onFinished?(state)
        case .running: break
        }
    }
}
