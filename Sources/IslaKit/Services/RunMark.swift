import Foundation

/// Whether the run before this one ended the way Quit ends it, for Copy
/// Diagnostics.
///
/// A report is written after the thing it is about. When that thing was a
/// crash, the copy of Isla making the report is a new process that started
/// cleanly, and its log cannot say otherwise: macOS lets an app read only its
/// own process's entries, and the wider store asks for an administrator and an
/// entitlement Isla does not have. So the report of a crash read exactly like
/// the report of a healthy Mac.
///
/// The mark is set at launch and taken off at quit. One that is still there at
/// the next launch belongs to a run that never reached its quit: a crash, a
/// force quit, a `kill`, or the power going. It cannot tell those apart, and
/// the report does not pretend to. It holds a version, a process id and times,
/// stays in Isla's own defaults, and is sent nowhere.
enum RunMark {
    static let key = "run.mark"

    struct Run: Codable, Equatable {
        var version: String
        var processID: Int32
        var started: Date
    }

    struct Ended: Codable, Equatable {
        var version: String
        var started: Date
        /// When the run quit; nil when it never got that far.
        var quit: Date?
    }

    private struct State: Codable {
        /// The run in progress, until it quits.
        var current: Run?
        /// The run before that one.
        var previous: Ended?
        /// The latest run that did not quit, kept past the clean ones after
        /// it: a person often reports a crash a few launches later.
        var lastUnclean: Ended?
    }

    /// Call once at launch, after `LaunchGuard` has decided this copy stays:
    /// a copy about to hand over would otherwise find the running copy's mark
    /// and take it for a crash.
    static func began(
        in defaults: UserDefaults, version: String = ProductIdentity.version,
        processID: Int32 = ProcessInfo.processInfo.processIdentifier, now: Date = Date()
    ) {
        var state = read(defaults)
        if let left = state.current {
            let ended = Ended(version: left.version, started: left.started, quit: nil)
            state.previous = ended
            state.lastUnclean = ended
        }
        state.current = Run(version: version, processID: processID, started: now)
        write(state, defaults)
    }

    /// Call when the app is about to quit. Only the run that set the mark may
    /// take it off: a copy that hands over to an older one quits through the
    /// same delegate method, and without the check it would mark the copy that
    /// is still running as gone, and that copy's crash would go unnoticed.
    static func endedCleanly(
        in defaults: UserDefaults, processID: Int32 = ProcessInfo.processInfo.processIdentifier, now: Date = Date()
    ) {
        var state = read(defaults)
        guard let run = state.current, run.processID == processID else { return }
        state.previous = Ended(version: run.version, started: run.started, quit: now)
        state.current = nil
        write(state, defaults)
    }

    /// The run before this one, or nil when none was recorded (the first
    /// launch of a build that keeps the mark).
    static func previous(in defaults: UserDefaults) -> Ended? { read(defaults).previous }

    /// The latest run that did not quit, however many clean ones followed.
    static func lastUnclean(in defaults: UserDefaults) -> Ended? { read(defaults).lastUnclean }

    /// Anything unreadable is no mark: a damaged value must not invent a crash.
    private static func read(_ defaults: UserDefaults) -> State {
        guard let data = defaults.data(forKey: key),
              let state = try? JSONDecoder().decode(State.self, from: data)
        else { return State() }
        return state
    }

    private static func write(_ state: State, _ defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: key)
    }
}
