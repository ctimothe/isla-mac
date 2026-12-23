import AppIntents
import AppKit

/// What Isla offers the rest of the system.
///
/// The app has no Dock icon, no menu-bar item and no window, which makes it
/// unusually dependent on the routes macOS provides rather than the ones an app
/// draws for itself. Shortcuts is the deepest of those: it puts the panel's own
/// verbs — open the words, tell me what is playing, start a timer —
/// into Spotlight, the Shortcuts app, a Stream Deck, a Focus automation, or a
/// shortcut bound to a key.
///
/// It costs nothing to claim. `AppIntents` needs no entitlement, asks for no
/// permission, and makes no network request; the metadata Shortcuts reads is
/// generated at bundle time from these very declarations — see
/// `Scripts/bundle.sh`. The one thing it does need is to be present in the
/// bundle *before* it is signed, which is why the step sits where it does.
///
/// Every intent here reaches the running app through `NSApp.delegate`, the same
/// route `SettingsPane` already uses. An intent invoked while the app is not
/// running launches it first — macOS has to have the process to run `perform()`
/// in — so the controller may be a moment behind; each intent says so plainly
/// rather than failing silently.

/// The one thing every intent needs: the live panel.
@MainActor
private func liveController() throws -> NotchController {
    guard let controller = (NSApp.delegate as? AppDelegate)?.controller else {
        throw IslaIntentError.notReady
    }
    return controller
}

@MainActor
private func liveModel() throws -> NotchViewModel {
    guard let model = try liveController().intentModel else { throw IslaIntentError.notReady }
    return model
}

@MainActor
private func liveTimers() throws -> IslandTimerCenter {
    try liveController().stores.live.timers
}

enum IslaIntentError: Error, CustomLocalizedStringResourceConvertible {
    case notReady
    case nothingPlaying
    case noTimer
    case noStopwatch

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .notReady: return "Isla is still starting up. Try again in a moment."
        case .nothingPlaying: return "Nothing is playing."
        case .noTimer: return "There is no timer to cancel."
        case .noStopwatch: return "There is no stopwatch to reset."
        }
    }
}

// MARK: - Opening

/// Straight to the words, from Spotlight or a key.
struct ShowLyricsIntent: AppIntent {
    /// The hot key's wording, not the switch's "Show Lyrics": one key has one
    /// Russian value, and the switch's reads "shows the lyrics", a state,
    /// where an action has to say what it will do.
    static var title: LocalizedStringResource = "Show the lyrics"
    static var description = IntentDescription(
        "Opens Isla's panel with the lyrics page for whatever is playing."
    )
    /// False on purpose. The app is an accessory with no window and a policy
    /// that is set once and never changed; "opening" it means the panel
    /// unfolds at the notch, which is exactly what the intent does itself.
    /// Letting the system activate it instead would bring forward an app that
    /// has nothing to bring.
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        // Not `toggleLyrics()`: run on a panel already showing the words, the
        // toggle folded them back to the player (F-024).
        try liveController().showLyrics()
        return .result()
    }
}

/// The panel itself, opened the way ⌃⌥⌘I opens it — but never closed.
struct ShowPanelIntent: AppIntent {
    static var title: LocalizedStringResource = "Show Isla"
    static var description = IntentDescription("Opens Isla's panel at the notch.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        // Not `toggle()`, which closed a panel that was already open — a
        // Shortcut called Show that hid Isla (F-024).
        try liveController().show()
        return .result()
    }
}

// MARK: - Reading

/// The line being sung, as text.
///
/// The intent this whole surface exists for. A lyric on screen is worth one
/// glance; a lyric as a value is worth whatever the person builds with it —
/// a key that copies it, a Focus automation that posts it, a second display
/// that shows it.
struct CurrentLyricIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Current Lyric"
    static var description = IntentDescription(
        "Returns the lyric line playing right now, if Isla has words for the track."
    )
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let model = try liveModel()
        guard case .synced(let lines) = model.lyrics.state, !lines.isEmpty else {
            return .result(value: "")
        }
        return .result(value: Self.line(
            in: lines, media: model.media,
            userOffset: model.lyrics.userOffset, trackOffset: model.lyrics.trackOffset
        ))
    }

    /// The line the voice is on, read off the running clock.
    ///
    /// Not `media.position`: that is only as fresh as the last tick, and the
    /// ticker runs only while the panel is open or the lock card is up. From
    /// a Stream Deck with the panel shut it was frozen at the last snapshot,
    /// which the helper repeats unchanged only every five seconds, so the
    /// answer could be a line several seconds old (G-024). Static, and handed
    /// the controller rather than the live app, so a test can hold it.
    @MainActor
    static func line(
        in lines: [LyricsStore.Line], media: MediaController,
        userOffset: TimeInterval, trackOffset: TimeInterval
    ) -> String {
        let at = LyricSweep.position(
            media.extrapolatedPosition(),
            precisionSync: media.precisionSync,
            userOffset: userOffset,
            trackOffset: trackOffset
        )
        // `swept` false means the voice has not reached the first line yet, and
        // a line nobody has sung is not the line playing right now.
        guard let shown = LyricSweep.displayed(lines: lines, at: at, readAhead: .off), shown.swept else { return "" }
        return shown.line.text
    }
}

/// What is playing, in the form a shortcut can use.
struct CurrentTrackIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Current Track"
    static var description = IntentDescription("Returns the track and artist Isla is showing.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        guard let track = try liveModel().media.track else { throw IslaIntentError.nothingPlaying }
        return .result(value: Self.describe(track))
    }

    /// Artist first is the order a person says it in, and the dash is the one
    /// the media pane already joins with. Static and pure so a test can hold it.
    static func describe(_ track: MediaController.Track) -> String {
        track.artist.isEmpty ? track.title : "\(track.artist) — \(track.title)"
    }
}

// MARK: - Timing

/// The correction a pair of AirPods asks for, as an automation.
///
/// Bluetooth audio arrives at the ear later than the Mac says it does, which
/// puts every lyric on screen early by a fixed amount. That is exactly the
/// shape of a thing Shortcuts is good at: when these headphones connect, set
/// the delay; when they disconnect, set it back. The slider in Settings is the
/// same value, so whichever one is used last wins and both agree afterwards.
struct SetLyricDelayIntent: AppIntent {
    static var title: LocalizedStringResource = "Set Lyric Delay"
    static var description = IntentDescription(
        "Shifts every lyric in time. Negative shows lyrics earlier; positive, later."
    )
    static var openAppWhenRun = false

    @Parameter(title: "Seconds", default: 0, inclusiveRange: (-3, 3))
    var seconds: Double

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Double> {
        let model = try liveModel()
        model.lyrics.userOffset = seconds
        // The store clamps; the value returned is what was actually set, not
        // what was asked for, so a shortcut can see the difference.
        return .result(value: model.lyrics.userOffset)
    }
}

// MARK: - Transport

// Each of the three acts on the song Isla is showing and on nothing else, and
// throws `.nothingPlaying` when there is none, as Get Current Track does. They
// used to report success while sending the command to whichever session owned
// Now Playing — under Music Only, a video the island had deliberately hidden,
// which then started playing (J-005).

struct PlayPauseIntent: AppIntent {
    static var title: LocalizedStringResource = "Play or Pause"
    static var description = IntentDescription("Toggles playback of whatever Isla is showing.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        guard try liveModel().media.togglePlayPause() else { throw IslaIntentError.nothingPlaying }
        return .result()
    }
}

struct NextTrackIntent: AppIntent {
    static var title: LocalizedStringResource = "Next Track"
    static var description = IntentDescription("Skips to the next track.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        guard try liveModel().media.next() else { throw IslaIntentError.nothingPlaying }
        return .result()
    }
}

struct PreviousTrackIntent: AppIntent {
    static var title: LocalizedStringResource = "Previous Track"
    static var description = IntentDescription("Goes back to the previous track.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        guard try liveModel().media.previous() else { throw IslaIntentError.nothingPlaying }
        return .result()
    }
}

// MARK: - Timer and stopwatch

// The right-click menu was the only way to start either one, so a person who
// works from the keyboard had no way at all (accessibility review 2026-12-23,
// A3). Each verb acts on the same center the menu does, and the two that take
// something away say so when there is nothing to take, as the transport does.

struct StartTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Timer"
    static var description = IntentDescription(
        "Starts a countdown on Isla's island. It replaces a timer already there."
    )
    static var openAppWhenRun = false

    /// No default: a spoken "start a timer" then asks for the length instead
    /// of silently picking one. The range is the center's own, a minute
    /// through a day (`IslandTimerCenter.maxSeconds`); written as literals
    /// because the metadata is read from the source, not from a running app.
    @Parameter(title: "Minutes", inclusiveRange: (1, 1440), requestValueDialog: "How many minutes?")
    var minutes: Int

    @MainActor
    func perform() async throws -> some IntentResult {
        Self.start(minutes: minutes, on: try liveTimers())
        return .result()
    }

    /// Multiplied as a Double: a variable passed from another action is not
    /// held to the range above, and `Int` traps on overflow. The center clamps.
    @MainActor
    static func start(minutes: Int, on timers: IslandTimerCenter) {
        timers.startCountdown(seconds: TimeInterval(minutes) * 60)
    }
}

struct CancelTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Cancel Timer"
    static var description = IntentDescription("Cancels the timer on Isla's island.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        try Self.cancel(on: liveTimers())
        return .result()
    }

    @MainActor
    static func cancel(on timers: IslandTimerCenter) throws {
        guard timers.countdown != nil else { throw IslaIntentError.noTimer }
        timers.cancelCountdown()
    }
}

struct StartStopwatchIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Stopwatch"
    static var description = IntentDescription(
        "Starts the stopwatch on Isla's island, or resumes a paused one."
    )
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        Self.start(on: try liveTimers())
        return .result()
    }

    /// The center leaves an existing stopwatch alone, so on a paused one Start
    /// would have reported success and changed nothing.
    @MainActor
    static func start(on timers: IslandTimerCenter) {
        if timers.stopwatch?.isPaused == true {
            timers.resumeStopwatch()
        } else {
            timers.startStopwatch()
        }
    }
}

/// The way back from Start Stopwatch: a countdown ends by itself, a stopwatch
/// stays on the island until it is reset.
struct ResetStopwatchIntent: AppIntent {
    static var title: LocalizedStringResource = "Reset Stopwatch"
    static var description = IntentDescription("Removes the stopwatch from Isla's island.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult {
        try Self.reset(on: liveTimers())
        return .result()
    }

    @MainActor
    static func reset(on timers: IslandTimerCenter) throws {
        guard timers.stopwatch != nil else { throw IslaIntentError.noStopwatch }
        timers.resetStopwatch()
    }
}

// MARK: - Agent Live Activity

/// The phases as Shortcuts offers them: a picker with names, where a text
/// field gave no hint of the words it took and ignored any other (ux-copy
/// review 2026-12-23, M11).
///
/// The raw values are the words `docs/agent-hooks.md` gives for `phase`, and
/// the ones the text field took, so a saved action that held one of them has
/// the best chance of still naming a case.
enum AgentPhaseOption: String, CaseIterable, AppEnum {
    case running
    case needsInput = "needs_input"
    case done
    case failed

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Phase"
    static var caseDisplayRepresentations: [AgentPhaseOption: DisplayRepresentation] = [
        .running: "Running",
        .needsInput: "Needs input",
        .done: "Done",
        .failed: "Failed",
    ]

    var phase: AgentActivityState.Phase {
        switch self {
        case .running: return .running
        case .needsInput: return .needsInput
        case .done: return .done
        case .failed: return .failed
        }
    }
}

// All three take an optional ID. Without one, two workflows shared a single
// activity: the second Start replaced the first, and either one's End removed
// whatever was showing. Named `activityID`, as the action shows it. The limit
// is the one `isla://agent` URLs are held to, so an ID set by a script and one
// set here name the same activity.
private func agentID(_ raw: String?) -> String? {
    AgentActivityState.sanitize(raw, limit: 64)
}

struct StartAgentActivityIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Agent Activity"
    static var description = IntentDescription(
        "Shows a running agent, build, or workflow on Isla's island."
    )
    static var openAppWhenRun = false

    /// Empty, not "Agent": a default here is an English literal in the saved
    /// action, whatever language Isla is in.
    @Parameter(title: "Title", default: nil)
    var title: String?

    @Parameter(title: "Status", default: "")
    var status: String

    @Parameter(title: "Progress", default: nil)
    var progress: Double?

    @Parameter(title: "App Bundle ID", default: nil)
    var appBundleID: String?

    @Parameter(
        title: "Activity ID",
        description: "Give each workflow its own ID so they do not replace each other.",
        default: nil
    )
    var activityID: String?

    @MainActor
    func perform() async throws -> some IntentResult {
        try liveController().applyAgentCommand(Self.command(
            id: activityID, title: title, status: status, progress: progress, appBundleID: appBundleID
        ))
        return .result()
    }

    static func command(
        id: String?, title: String?, status: String, progress: Double?, appBundleID: String?
    ) -> AgentActivityCommand {
        .start(
            id: agentID(id) ?? AgentActivityState.defaultID,
            title: AgentActivityState.sanitize(title, limit: AgentActivityState.maxTitleLength)
                ?? AgentActivityState.defaultTitle,
            status: AgentActivityState.sanitize(status, limit: AgentActivityState.maxStatusLength) ?? "",
            phase: .running,
            progress: progress.map { min(1, max(0, $0)) },
            step: nil,
            total: nil,
            appBundleID: AgentActivityState.sanitize(appBundleID, limit: 120),
            ttl: nil
        )
    }
}

struct UpdateAgentActivityIntent: AppIntent {
    static var title: LocalizedStringResource = "Update Agent Activity"
    static var description = IntentDescription(
        "Updates the status, progress, or attention state of Isla's Agent activity."
    )
    static var openAppWhenRun = false

    @Parameter(title: "Status", default: nil)
    var status: String?

    @Parameter(title: "Phase", default: .running)
    var phase: AgentPhaseOption

    @Parameter(title: "Progress", default: nil)
    var progress: Double?

    @Parameter(
        title: "Activity ID",
        description: "Give each workflow its own ID so they do not replace each other.",
        default: nil
    )
    var activityID: String?

    @MainActor
    func perform() async throws -> some IntentResult {
        try liveController().applyAgentCommand(Self.command(
            id: activityID, status: status, phase: phase, progress: progress
        ))
        return .result()
    }

    /// No ID stays nil rather than becoming the default one: it means the
    /// activity on the island, whichever that is.
    static func command(
        id: String?, status: String?, phase: AgentPhaseOption, progress: Double?
    ) -> AgentActivityCommand {
        .update(
            id: agentID(id),
            title: nil,
            status: AgentActivityState.sanitize(status, limit: AgentActivityState.maxStatusLength),
            phase: phase.phase,
            progress: progress.map { min(1, max(0, $0)) },
            step: nil,
            total: nil,
            appBundleID: nil,
            ttl: nil
        )
    }
}

struct EndAgentActivityIntent: AppIntent {
    static var title: LocalizedStringResource = "End Agent Activity"
    static var description = IntentDescription(
        "Clears the active Agent activity from Isla's island."
    )
    static var openAppWhenRun = false

    @Parameter(
        title: "Activity ID",
        description: "Give each workflow its own ID so they do not replace each other.",
        default: nil
    )
    var activityID: String?

    @MainActor
    func perform() async throws -> some IntentResult {
        try liveController().applyAgentCommand(.end(id: agentID(activityID)))
        return .result()
    }
}

// MARK: - Phrases

/// What Spotlight and Siri will accept out loud, without the user building a
/// shortcut first.
///
/// Every phrase has to carry `\(.applicationName)` — the system requires the
/// app's name in the sentence so two apps cannot claim the same words. Kept
/// short: a phrase nobody would say is a phrase nobody will use.
///
/// Every phrase here needs a row in both `AppShortcuts.strings` tables, with
/// `${applicationName}` for the token: that file, not `Localizable.strings`,
/// is where the system looks for phrases, and without it Siri in Russian
/// answered only to English ones. `Scripts/test-localizations.sh` holds the
/// tables to this list, and the list to the ten shortcuts an app may offer.
struct IslaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ShowLyricsIntent(),
            phrases: [
                "Show lyrics in \(.applicationName)",
                "Open \(.applicationName) lyrics",
            ],
            shortTitle: "Show the lyrics",
            systemImageName: "quote.bubble"
        )
        AppShortcut(
            intent: CurrentLyricIntent(),
            phrases: [
                "What line is this in \(.applicationName)",
                "Current lyric in \(.applicationName)",
            ],
            shortTitle: "Current Lyric",
            systemImageName: "text.quote"
        )
        AppShortcut(
            intent: CurrentTrackIntent(),
            phrases: [
                "What is playing in \(.applicationName)",
                "Current track in \(.applicationName)",
            ],
            shortTitle: "Current Track",
            systemImageName: "music.note"
        )
        AppShortcut(
            intent: ShowPanelIntent(),
            phrases: ["Open \(.applicationName)"],
            shortTitle: "Show Isla",
            systemImageName: "macbook"
        )
        // The length is not in the phrase: a phrase takes only an enum or an
        // entity, so Siri asks for the minutes.
        AppShortcut(
            intent: StartTimerIntent(),
            phrases: [
                "Start a timer in \(.applicationName)",
                "Set a timer in \(.applicationName)",
            ],
            shortTitle: "Start Timer",
            systemImageName: "timer"
        )
        AppShortcut(
            intent: CancelTimerIntent(),
            phrases: ["Cancel the timer in \(.applicationName)"],
            shortTitle: "Cancel Timer",
            systemImageName: "xmark.circle"
        )
        AppShortcut(
            intent: StartStopwatchIntent(),
            phrases: ["Start the stopwatch in \(.applicationName)"],
            shortTitle: "Start Stopwatch",
            systemImageName: "stopwatch"
        )
        AppShortcut(
            intent: ResetStopwatchIntent(),
            phrases: ["Reset the stopwatch in \(.applicationName)"],
            shortTitle: "Reset Stopwatch",
            systemImageName: "arrow.counterclockwise"
        )
    }
}
