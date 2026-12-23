import Foundation

/// A live activity beyond the song and the Shelf (plan
/// `2026-11-14-islandcn-activities`, spec §19.1 amended 2026-11-14): it
/// stands on the island for as long as what it shows is true, like the
/// iPhone's timer, recording and download activities.
///
/// The values are the services' own (`IslandTimerState`, `CaptureState`,
/// `DownloadProgress`), so what the island draws is what the service knows,
/// with no copy to fall out of step.
enum LiveActivity: Equatable {
    /// Another app has the microphone or a camera (S4).
    case recording(CaptureState)
    /// A countdown, running or paused (S3).
    case timer(IslandTimerState)
    /// A stopwatch, running or paused (S3).
    case stopwatch(IslandTimerState)
    /// Downloads in progress in ~/Downloads, oldest first (S5).
    case downloads([DownloadProgress])
    /// An AI agent, build, or Shortcut workflow driven by `isla://agent` or App Intents.
    case agent(AgentActivityState)

    /// §19.1's live ranks, amended 2026-11-14. Recording outranks everything
    /// live: it is the one that says something is listening. A timer is a
    /// deadline the person set and outranks the song; a stopwatch counts
    /// up and has no deadline, but is still the person's own; a download is
    /// the Mac's, under the song and over the Shelf. Music is 14, the Shelf 18.
    ///
    /// An agent has two places (2026-12-23). Waiting for the person, it is
    /// over even the timer: nothing goes on until they answer. Otherwise it is
    /// an app working on its own and waits under the song and under the
    /// microphone, its result too: a failure opens its card when it comes and
    /// then stands until it is dismissed, which must not cost the song the
    /// island. It stood over both at first, so for the length of a build the
    /// song was a bubble, new tracks announced nothing, and a live or muted
    /// microphone was nowhere on the island at all.
    var rank: Int {
        switch self {
        // What the person started and is watching stands over the song
        // (14); what an app does on its own waits under it. A microphone in
        // use is the second: on 2026-11-14 a song was playing while cmux held
        // the microphone, and the island showed the microphone. Muted, it
        // keeps its place (owner, 2026-11-15): the mute is the person's and
        // lasts while the app records, so it waits beside the song as the
        // bubble, where its Unmute is one click away. It ranked last, under
        // the Shelf, until then, and a muted call went out of sight.
        case .agent(let state): return state.phase == .needsInput ? 11 : 16
        case .timer: return 12
        case .stopwatch: return 13
        case .recording: return 15
        case .downloads: return 17
        }
    }

    /// Whether a click opens a card of controls in place: a timer's Pause
    /// and Cancel, the microphone's Mute and Quit, or an agent's Open and
    /// Dismiss. A camera alone has nothing to mute and names no app, and a
    /// download has nothing to do.
    var hasControls: Bool {
        switch self {
        case .timer, .stopwatch, .agent: return true
        case .recording(let state): return !state.microphoneApps.isEmpty
        case .downloads: return false
        }
    }

    /// The identity the island's motion keys on (`IslandMotion`): one kind
    /// turning into another is a swap of content, a timer ticking is not.
    var kind: String {
        switch self {
        case .recording: return "recording"
        case .timer: return "timer"
        case .stopwatch: return "stopwatch"
        case .downloads: return "downloads"
        case .agent: return "agent"
        }
    }

    /// Whether a value change moves the island's edges, as against redrawing
    /// inside them. Only whether something is there does.
    var isTimer: Bool {
        switch self {
        case .timer, .stopwatch: return true
        case .recording, .downloads, .agent: return false
        }
    }

    /// The highest of each kind that stands, in rank order. Pure, so the
    /// order is a test.
    static func standing(
        capture: CaptureState?, countdown: IslandTimerState?, stopwatch: IslandTimerState?,
        downloads: [DownloadProgress], agent: AgentActivityState? = nil
    ) -> [LiveActivity] {
        var live: [LiveActivity] = []
        if let capture, !capture.isEmpty { live.append(.recording(capture)) }
        if let countdown { live.append(.timer(countdown)) }
        if let stopwatch { live.append(.stopwatch(stopwatch)) }
        if !downloads.isEmpty { live.append(.downloads(downloads)) }
        if let agent { live.append(.agent(agent)) }
        return live.sorted { $0.rank < $1.rank }
    }

    /// What VoiceOver hears for the island while it shows this.
    func accessibilityLabel(at now: Date) -> String {
        switch self {
        case .recording(let state):
            switch (state.microphoneApps.isEmpty, state.cameraInUse) {
            case (false, true): return localized("Microphone and camera in use")
            case (true, true): return localized("Camera in use")
            default:
                return state.microphoneMuted ? localized("Microphone in use, muted") : localized("Microphone in use")
            }
        case .timer(let state):
            let text = IslandTimerCenter.format(state.remaining(at: now) ?? 0, roundingUp: true)
            return state.isPaused ? localized("Timer paused, %@ left", text) : localized("Timer, %@ left", text)
        case .stopwatch(let state):
            let text = IslandTimerCenter.format(state.elapsed(at: now), roundingUp: false)
            return state.isPaused ? localized("Stopwatch paused, %@", text) : localized("Stopwatch, %@", text)
        case .downloads(let items):
            guard let first = items.first else { return localized("Downloads") }
            if let fraction = first.fraction {
                return localized("Downloading %@, %d percent", first.name, Int((fraction * 100).rounded()))
            }
            return localized("Downloading %@", first.name)
        case .agent(let state):
            return Self.agentLabel(state)
        }
    }

    /// The agent's state in words, then how far it is. Only "needs input" was
    /// ever named: a failure was read as "Claude Code, Exit 1", or as plain
    /// "Claude Code", and the steps the badge shows were not read at all.
    private static func agentLabel(_ state: AgentActivityState) -> String {
        let label: String
        switch (state.phase, state.status.isEmpty) {
        case (.needsInput, true): label = localized("%@, needs input", state.title)
        case (.needsInput, false): label = localized("%@, needs input: %@", state.title, state.status)
        case (.failed, true): label = localized("%@, failed", state.title)
        case (.failed, false): label = localized("%@, failed: %@", state.title, state.status)
        case (.done, true): label = localized("%@, done", state.title)
        case (.done, false): label = localized("%@, done: %@", state.title, state.status)
        case (.running, true): label = localized("%@, working", state.title)
        case (.running, false): label = "\(state.title), \(state.status)"
        }
        // Done is all of it; a step or a percentage after it says nothing.
        guard state.phase != .done else { return label }
        if let step = state.step, let total = state.total, step > 0, total > 0 {
            return "\(label), \(localized("step %d of %d", min(step, total), total))"
        }
        if state.phase == .running, let fraction = state.effectiveProgress {
            return "\(label), \(localized("%d percent", Int((fraction * 100).rounded())))"
        }
        return label
    }
}
