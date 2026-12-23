import AppKit
import SwiftUI

/// Sizes and colours of the new live activities (plan
/// `2026-11-14-islandcn-activities`). Pure, so the arithmetic has tests.
enum LiveActivityLayout {
    /// The system orange the iPhone draws its timer in (`#FF9F0A`).
    static let timerOrange = Color(red: 1, green: 159.0 / 255, blue: 10.0 / 255)
    /// The system blue, for a download.
    static let downloadBlue = Color(red: 10.0 / 255, green: 132.0 / 255, blue: 1)
    /// The privacy indicators' own colours: orange for the microphone, green
    /// for a camera, as macOS's menu-bar dots.
    static let microphoneOrange = timerOrange
    static let cameraGreen = Theme.chargingGreen
    /// Calm lagoon teal for an active background agent (`#2DD4BF`).
    static let agentLagoon = Color(red: 45.0 / 255, green: 212.0 / 255, blue: 191.0 / 255)

    /// An agent waiting for the person: the system yellow (`#FFD60A`). It was
    /// the timer's orange, which is the microphone's too, so one colour meant
    /// three things on the shut island.
    static let agentAttention = Color(red: 1, green: 214.0 / 255, blue: 10.0 / 255)

    static func agentTint(for phase: AgentActivityState.Phase) -> Color {
        switch phase {
        case .running: return agentLagoon
        case .needsInput: return agentAttention
        case .done: return Theme.chargingGreen
        case .failed: return Theme.lowBatteryRed
        }
    }

    /// Width beyond the notch, split between the two wings. A timer's time
    /// sits in the right wing and needs "12:34" (100) or "1:02:03" (140);
    /// a recording's app icon and a download's ring need the Shelf's 75.
    static func extensionWidth(_ live: LiveActivity) -> CGFloat {
        switch live {
        case .timer(let state):
            if case .countdown(let duration) = state.kind, duration >= 3600 { return 140 }
            return 100
        // A stopwatch has no end to size for, and passes an hour unannounced.
        case .stopwatch: return 140
        case .recording, .downloads: return NotchMetrics.compactShelfExtension
        case .agent(let state):
            // The steps are read out while it runs; every other phase is a glyph.
            return state.phase == .running && state.stepBadge != nil ? 96 : NotchMetrics.compactShelfExtension
        }
    }

    /// The timer's, stopwatch's and microphone's controls (the iPhone's
    /// expanded timer), and an agent's card with no button to hold: the Medium
    /// step of the three-step scale, 336 × 120 at 24 / 36, Battery Low's
    /// shape. It was 335.4 × 120.
    static let controlsShape = ExpandedAlertShape.batteryLow
    /// Timer Done, the Full Battery card's size.
    static let doneShape = ExpandedAlertShape.batteryFull
    /// Timer Done's "Done", 11 medium at 0.55 (it was 0.45: small text never
    /// goes under 0.50), the weight the battery alerts' line has.
    static let doneLabelOpacity: Double = 0.55

    /// The card a click opens: the controls' Medium, or the Agent's own step
    /// (`AgentCardLayout.shape`).
    static func cardShape(for live: LiveActivity) -> ExpandedAlertShape {
        if case .agent(let state) = live { return AgentCardLayout.shape(for: state) }
        return controlsShape
    }

    static func bodySize(_ live: LiveActivity, expanded: Bool, notchSize: CGSize, bodyWidth: CGFloat) -> CGSize {
        if expanded, live.hasControls { return cardShape(for: live).bodySize(notchSize: notchSize, bodyWidth: bodyWidth) }
        return CGSize(width: min(notchSize.width + extensionWidth(live), bodyWidth), height: notchSize.height)
    }

    /// The bubble beside the island, for any activity but the Shelf (which
    /// keeps its own, `IslandBubbleLayout`): islandcn's detached capsule,
    /// 62.18 wide whatever it holds.
    static let bubbleWidth: CGFloat = 62

    static let wingInset: CGFloat = 14
    static let glyphSize: CGFloat = 17
    static let timeSize: CGFloat = 15
}

/// A live activity's compact form: what it is in the left wing, its value in
/// the right one, never anything under the camera.
struct LiveCompactHeader: View {
    let live: LiveActivity
    let size: CGSize
    let reduceMotion: Bool

    var body: some View {
        HStack(spacing: 0) {
            mark
                .padding(.leading, LiveActivityLayout.wingInset)
            Spacer(minLength: 0)
            LiveValue(live: live, compact: true, reduceMotion: reduceMotion)
                .padding(.trailing, LiveActivityLayout.wingInset)
        }
        .frame(width: size.width, height: size.height)
    }

    /// An agent's left wing says whose it is and its right one how it goes;
    /// every other activity is known by its symbol.
    @ViewBuilder
    private var mark: some View {
        if case .agent(let state) = live {
            AgentMark(state: state)
        } else {
            LiveGlyph(live: live)
        }
    }
}

/// The activity's symbol in its colour.
struct LiveGlyph: View {
    let live: LiveActivity
    var size: CGFloat = LiveActivityLayout.glyphSize

    var body: some View {
        GlyphImage(IslandGlyph(rawValue: Self.symbol(for: live)) ?? .timer, pointSize: size)
            .foregroundStyle(Self.tint(for: live))
            .frame(height: size + 2)
    }

    static func symbol(for live: LiveActivity) -> String {
        switch live {
        case .timer: return "timer"
        case .stopwatch: return "stopwatch.fill"
        case .recording(let state):
            if state.microphoneApps.isEmpty { return "video.fill" }
            return state.microphoneMuted ? "mic.slash.fill" : "mic.fill"
        case .downloads: return "arrow.down.circle.fill"
        case .agent(let state):
            switch state.phase {
            // A script's braces: the bolt it had is the charger's.
            case .running: return "curlybraces"
            // Two shapes, not one in two colours.
            case .needsInput: return "exclamationmark.circle"
            case .failed: return "xmark.circle.fill"
            case .done: return "checkmark.circle.fill"
            }
        }
    }

    static func tint(for live: LiveActivity) -> Color {
        switch live {
        case .timer, .stopwatch: return LiveActivityLayout.timerOrange
        case .recording(let state):
            return state.microphoneApps.isEmpty ? LiveActivityLayout.cameraGreen : LiveActivityLayout.microphoneOrange
        case .downloads: return LiveActivityLayout.downloadBlue
        case .agent(let state): return LiveActivityLayout.agentTint(for: state.phase)
        }
    }
}

/// The right wing: the time, the app, the ring.
struct LiveValue: View {
    let live: LiveActivity
    var compact = true
    let reduceMotion: Bool

    var body: some View {
        switch live {
        case .timer(let state), .stopwatch(let state):
            TimerText(state: state, size: compact ? LiveActivityLayout.timeSize : 12)
        case .recording(let state):
            if let app = state.microphoneApps.first,
               let icon = AppIcons.shared.icon(LiveActivityHub.owningApp(of: app)) {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 20, height: 20)
            } else {
                // A camera alone does not say whose it is.
                Circle()
                    .fill(LiveGlyph.tint(for: live))
                    .frame(width: 8, height: 8)
            }
        case .downloads(let items):
            IslandProgressRing(fraction: items.first?.fraction, tint: LiveActivityLayout.downloadBlue,
                               reduceMotion: reduceMotion)
                .frame(width: 18, height: 18)
        case .agent(let state):
            AgentCompactValue(state: state, reduceMotion: reduceMotion)
        }
    }
}

/// A countdown's time left or a stopwatch's time gone, redrawn once a second
/// while it runs and not at all while it is paused. The digits turn over in
/// place (`numericText`), the iPhone's motion for a changing number, and the
/// paused time dims rather than blinking.
struct TimerText: View {
    let state: IslandTimerState
    let size: CGFloat

    var body: some View {
        TimelineView(.periodic(from: .now, by: state.isPaused ? 3600 : 1)) { context in
            let seconds = state.remaining(at: context.date) ?? state.elapsed(at: context.date)
            let isCountdown = state.remaining(at: context.date) != nil
            Text(IslandTimerCenter.format(seconds, roundingUp: isCountdown))
                .font(.system(size: size, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(LiveActivityLayout.timerOrange.opacity(state.isPaused ? 0.6 : 1))
                .contentTransition(.numericText(countsDown: isCountdown))
                .animation(.snappy(duration: 0.25), value: Int(seconds))
                .lineLimit(1)
                .fixedSize()
        }
    }
}

/// A ring that springs to a new value (islandcn's `IslandProgress`, response
/// 0.97, damping 0.74, fitted to the iPhone's progress bars). With no value
/// it turns slowly as an arc, which Reduce Motion stills.
struct IslandProgressRing: View {
    let fraction: Double?
    let tint: Color
    let reduceMotion: Bool
    var lineWidth: CGFloat = 3

    static let spring = Animation.spring(response: 0.97, dampingFraction: 0.74)

    @State private var spin = false

    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.22), lineWidth: lineWidth)
            if let fraction {
                Circle()
                    .trim(from: 0, to: max(0.02, min(1, fraction)))
                    .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? Theme.reducedMotion : Self.spring, value: fraction)
            } else {
                Circle()
                    .trim(from: 0, to: 0.28)
                    .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(spin ? 270 : -90))
                    .onAppear {
                        guard !reduceMotion else { return }
                        withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) { spin = true }
                    }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The second live activity's minimal form, in the bubble beside the island.
struct LiveBubbleContent: View {
    let activity: IslandActivity
    let reduceMotion: Bool

    var body: some View {
        switch activity {
        case .live(let live):
            HStack(spacing: 4) {
                LiveGlyph(live: live, size: 12)
                if live.isTimer { LiveValue(live: live, compact: false, reduceMotion: reduceMotion) }
            }
        case .music:
            GlyphImage(.waveform, pointSize: 14)
                .foregroundStyle(Color.white)
        default:
            EmptyView()
        }
    }
}

/// The timer's or stopwatch's controls, the iPhone's expanded timer: the
/// kind and the time large at left, Pause or Resume and Cancel or Reset as
/// round buttons at right. A click anywhere else folds it.
struct TimerControlsView: View {
    let live: LiveActivity
    let size: CGSize
    let notchHeight: CGFloat
    let increaseContrast: Bool
    let onAction: (TimerControl) -> Void

    private var state: IslandTimerState? {
        switch live {
        case .timer(let state), .stopwatch(let state): return state
        case .recording, .downloads, .agent: return nil
        }
    }

    private var isTimer: Bool {
        if case .timer = live { return true }
        return false
    }

    var body: some View {
        let shape = LiveActivityLayout.controlsShape
        HStack(alignment: .center, spacing: 12) {
            LiveGlyph(live: live, size: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(isTimer ? localized("Timer") : localized("Stopwatch"))
                    .islandFont(13, weight: .medium)
                    .foregroundStyle(Color.white.opacity(0.55))
                if let state { TimerText(state: state, size: 28) }
            }
            Spacer(minLength: 8)
            if let state {
                roundButton(
                    symbol: state.isPaused ? "play.fill" : "pause.fill",
                    label: state.isPaused ? localized("Resume") : localized("Pause"),
                    fill: LiveActivityLayout.timerOrange
                ) { onAction(state.isPaused ? .resume : .pause) }
                roundButton(
                    symbol: isTimer ? "xmark" : "arrow.counterclockwise",
                    label: isTimer ? localized("Cancel Timer") : localized("Reset Stopwatch"),
                    fill: Color.white
                ) { onAction(isTimer ? .cancel : .reset) }
            }
        }
        .padding(.horizontal, shape.x(40))
        .padding(.top, notchHeight + 6)
        .padding(.bottom, 14)
        .frame(width: size.width, height: size.height, alignment: .top)
    }

    private func roundButton(symbol: String, label: String, fill: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            GlyphImage(IslandGlyph(rawValue: symbol) ?? .close, pointSize: 16)
        }
        .buttonStyle(RoundControlStyle(fill: fill, increaseContrast: increaseContrast))
        .accessibilityLabel(label)
    }
}

/// The microphone's card: whose it is, Mute or Unmute, and Quit. Mute is
/// the Mac's input mute (`MicrophoneMute`), since no app can take another's
/// microphone; Quit is the one thing that frees it and puts out the menu
/// bar's orange dot, and asks which app first (`IslandMenu.choices`).
struct MicrophoneControlsView: View {
    let state: CaptureState
    let size: CGSize
    let notchHeight: CGFloat
    let increaseContrast: Bool
    let onAction: (MicrophoneControl) -> Void

    @ObservedObject private var icons = AppIcons.shared

    private var apps: [AppIcons.Installed] {
        var seen = Set<String>()
        return state.microphoneApps
            .map(LiveActivityHub.owningApp(of:))
            .filter { seen.insert($0).inserted }
            .compactMap(icons.app)
    }

    /// Each app holding the microphone by its name: the Finder's, else the
    /// running app's own, else its bundle id.
    private var names: [String] {
        var seen = Set<String>()
        return state.microphoneApps
            .map(LiveActivityHub.owningApp(of:))
            .filter { seen.insert($0).inserted }
            .map(MicrophoneControlsView.name(of:))
    }

    static func name(of bundleID: String) -> String {
        AppIcons.shared.app(bundleID)?.name
            ?? NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.localizedName
            ?? bundleID
    }

    var body: some View {
        let shape = LiveActivityLayout.controlsShape
        let apps = self.apps
        let names = self.names
        HStack(alignment: .center, spacing: 12) {
            if let first = apps.first {
                // The app itself, brought forward on a click: where its own
                // mute and its own stop live.
                Button { onAction(.show(first.bundleID)) } label: {
                    Image(nsImage: first.icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(localized("Show %@", first.name))
            } else {
                LiveGlyph(live: .recording(state), size: 22)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(state.microphoneMuted ? localized("Microphone Muted") : localized("Microphone"))
                    .islandFont(13, weight: .medium)
                    .foregroundStyle(
                        state.microphoneMuted ? LiveActivityLayout.microphoneOrange : Color.white.opacity(0.55)
                    )
                Text(names.isEmpty ? localized("In use") : names.joined(separator: ", "))
                    .islandFont(15, weight: .semibold)
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 8)
            roundButton(
                symbol: state.microphoneMuted ? "mic.fill" : "mic.slash.fill",
                label: state.microphoneMuted ? localized("Unmute Microphone") : localized("Mute Microphone"),
                fill: LiveActivityLayout.microphoneOrange
            ) { onAction(state.microphoneMuted ? .unmute : .mute) }
            // Every app holding the microphone can be quit, found on disk or
            // not: Quit is the one way to free it.
            if !names.isEmpty {
                roundButton(
                    symbol: "power",
                    label: names.count == 1 ? localized("Quit %@…", names[0]) : localized("Quit App…"),
                    fill: Color.white
                ) { onAction(.quit) }
            }
        }
        .padding(.horizontal, shape.x(40))
        .padding(.top, notchHeight + 6)
        .padding(.bottom, 14)
        .frame(width: size.width, height: size.height, alignment: .top)
    }

    private func roundButton(symbol: String, label: String, fill: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            GlyphImage(IslandGlyph(rawValue: symbol) ?? .close, pointSize: 16)
        }
        .buttonStyle(RoundControlStyle(fill: fill, increaseContrast: increaseContrast))
        .accessibilityLabel(label)
        .help(label)
    }
}

/// What the microphone's card asks for.
enum MicrophoneControl: Equatable {
    case mute, unmute, quit
    /// Bring this app forward.
    case show(String)
}

/// What a timer's control asks for.
enum TimerControl: Equatable {
    case pause, resume, cancel, reset
}

/// A 44 pt circle in its colour at 0.25, its symbol in the colour; pressed,
/// the circle deepens, as the update alert's capsules do. The Agent card's
/// Dismiss is the same circle, smaller.
struct RoundControlStyle: ButtonStyle {
    let fill: Color
    let increaseContrast: Bool
    var side: CGFloat = 44

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(fill)
            .frame(width: side, height: side)
            .background(fill.opacity(0.25 * (configuration.isPressed ? 1.6 : 1)), in: Circle())
            .overlay {
                if increaseContrast { Circle().strokeBorder(fill.opacity(0.6), lineWidth: 1) }
            }
            .contentShape(Circle())
            .panelFocusRing(Circle())
            .animation(Theme.contentAnimation, value: configuration.isPressed)
    }
}

/// Timer Done: the timer glyph, "Timer" over "Done", and how long it ran.
struct TimerDoneView: View {
    let duration: TimeInterval
    let size: CGSize
    let notchHeight: CGFloat

    var body: some View {
        let shape = LiveActivityLayout.doneShape
        HStack(spacing: 12) {
            GlyphImage(.timer, pointSize: 26)
                .foregroundStyle(LiveActivityLayout.timerOrange)
            VStack(alignment: .leading, spacing: 2) {
                Text(localized("Timer"))
                    .islandFont(14, weight: .semibold)
                    .foregroundStyle(Color.white.opacity(0.86))
                Text(localized("Done"))
                    .islandFont(11, weight: .medium)
                    .foregroundStyle(Color.white.opacity(LiveActivityLayout.doneLabelOpacity))
            }
            Spacer(minLength: 8)
            Text(IslandTimerCenter.format(duration, roundingUp: true))
                .font(.system(size: 22, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(LiveActivityLayout.timerOrange)
        }
        .padding(.horizontal, shape.x(40))
        .padding(.top, notchHeight + 4)
        .frame(width: size.width, height: size.height, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(localized("Timer done"))
    }
}
