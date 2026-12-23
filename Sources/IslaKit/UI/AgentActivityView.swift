import AppKit
import SwiftUI

/// Actions raised by the expanded Agent live activity card.
enum AgentControl: Equatable {
    case openApp(String)
    case dismiss
}

/// The numbers of the Agent card, body-local. Pure, so that what the card has
/// room for is a test: 0.6.0 put an icon, two 44 pt buttons and the words in
/// one row, which left the words 77 pt, and "Approve migration?" read
/// "Approve …" on the one card that exists to ask it.
enum AgentCardLayout {
    /// The word beside the title: what the colour says, for whoever cannot
    /// tell the amber from the red.
    static func phaseWord(_ phase: AgentActivityState.Phase) -> String {
        switch phase {
        case .running: return localized("Working…")
        case .needsInput: return localized("Needs input")
        case .done: return localized("Done")
        case .failed: return localized("Failed")
        }
    }

    /// The words under the title: what was reported, else the phase itself.
    static func statusText(_ state: AgentActivityState) -> String {
        state.status.isEmpty ? phaseWord(state.phase) : state.status
    }

    /// The phase is always written once: beside the title, unless the line
    /// under it is already that word.
    static func showsPhaseWord(_ state: AgentActivityState) -> Bool {
        statusText(state) != phaseWord(state.phase)
    }

    /// Large with a row for its button, which a card has when it asks for the
    /// person (needs input, failed) or names an app to go to; else Medium, the
    /// other live controls' own. Both steps have the same shoulders and bottom
    /// curve, so `IslandShapeRadii` is right for either.
    static func shape(for state: AgentActivityState) -> ExpandedAlertShape {
        hasButtonRow(state) ? .update : LiveActivityLayout.controlsShape
    }

    static func hasButtonRow(_ state: AgentActivityState) -> Bool {
        switch state.phase {
        case .needsInput, .failed: return true
        case .running, .done: return state.appBundleID != nil
        }
    }

    /// While the agent works. One that waits, or is over, makes no progress,
    /// and its card needs the height for the words.
    static func showsProgress(_ state: AgentActivityState) -> Bool {
        state.phase == .running && state.effectiveProgress != nil
    }

    /// The camera's lower edge to the header, and the button to the island's.
    static let top: CGFloat = 6
    static let bottom: CGFloat = 10
    static let headerHeight: CGFloat = 26
    static let headerSpacing: CGFloat = 8
    static let iconSize: CGFloat = 24
    static let titleSize: CGFloat = 13
    static let phaseSize: CGFloat = 12
    static let dismissSide: CGFloat = 26
    static let progressHeight: CGFloat = 3
    static let progressGap: CGFloat = 3
    static let statusGap: CGFloat = 4
    /// 14 medium in two lines, 17 pt each.
    static let statusSize: CGFloat = 14
    static let statusLines = 2
    static let statusLineHeight: CGFloat = 17
    static let buttonHeight: CGFloat = 32

    static func margin(_ state: AgentActivityState) -> CGFloat { shape(for: state).x(40) }

    /// The status runs from margin to margin, under the title and not beside it.
    static func statusWidth(islandWidth: CGFloat, state: AgentActivityState) -> CGFloat {
        max(0, islandWidth - 2 * margin(state))
    }

    /// Everything the card stacks under the camera, at its tallest.
    static func contentHeight(_ state: AgentActivityState) -> CGFloat {
        var height = top + headerHeight + statusGap + CGFloat(statusLines) * statusLineHeight
        if showsProgress(state) { height += progressGap + progressHeight }
        if hasButtonRow(state) { height += buttonHeight + bottom }
        return height
    }
}

/// Whose activity it is: the app's own icon when the script named one that is
/// installed, else a script's braces in the phase's colour.
struct AgentMark: View {
    let state: AgentActivityState
    var size: CGFloat = 20

    @ObservedObject private var icons = AppIcons.shared

    var body: some View {
        if let bundleID = state.appBundleID, let app = icons.app(LiveActivityHub.owningApp(of: bundleID)) {
            Image(nsImage: app.icon)
                .resizable()
                .interpolation(.high)
                .frame(width: size, height: size)
        } else {
            GlyphImage(.code, pointSize: size * 0.85)
                .foregroundStyle(LiveActivityLayout.agentTint(for: state.phase))
                .frame(width: size, height: size)
        }
    }
}

/// Compact right-wing readout for an Agent activity: step count (`2/5`),
/// progress ring, or a calm pulsing lagoon dot while it runs; a glyph of its
/// own for each other phase, never the running readout in another colour.
struct AgentCompactValue: View {
    let state: AgentActivityState
    let reduceMotion: Bool

    @State private var pulsing = false

    private var tint: Color { LiveActivityLayout.agentTint(for: state.phase) }

    var body: some View {
        switch state.phase {
        case .needsInput, .done, .failed:
            LiveGlyph(live: .agent(state), size: 15)
        case .running:
            if let badge = state.stepBadge {
                Text(badge)
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .fixedSize()
            } else if let fraction = state.effectiveProgress {
                IslandProgressRing(fraction: fraction, tint: tint, reduceMotion: reduceMotion)
                    .frame(width: 18, height: 18)
            } else {
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
                    .opacity(pulsing && !reduceMotion ? 0.35 : 1)
                    .onAppear {
                        guard !reduceMotion else { return }
                        withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                            pulsing = true
                        }
                    }
            }
        }
    }
}

/// Expanded Agent card on the island: who and which phase in one line with a
/// small Dismiss, what they say in two lines across the whole card, and one
/// labelled button. The icon was a second, unlabelled way to the same app
/// until the row it stood in left the words no room; it is only an icon now.
struct AgentControlsView: View {
    let state: AgentActivityState
    let size: CGSize
    let notchHeight: CGFloat
    let increaseContrast: Bool
    let reduceMotion: Bool
    let onAction: (AgentControl) -> Void

    @ObservedObject private var icons = AppIcons.shared

    private typealias Layout = AgentCardLayout

    private var tint: Color { LiveActivityLayout.agentTint(for: state.phase) }

    /// The app's name for the button, or nil when the script named none.
    private var appName: String? {
        guard let bundleID = state.appBundleID else { return nil }
        return icons.app(LiveActivityHub.owningApp(of: bundleID))?.name ?? MicrophoneControlsView.name(of: bundleID)
    }

    /// A card that needs the person but names no app has nowhere to send them:
    /// its one labelled button is Dismiss, and there is no second one above.
    private var dismissIsTheButton: Bool { Layout.hasButtonRow(state) && state.appBundleID == nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .frame(height: Layout.headerHeight)
            if Layout.showsProgress(state), let fraction = state.effectiveProgress {
                progressBar(fraction)
                    .padding(.top, Layout.progressGap)
            }
            AgentStatusLine(
                text: Layout.statusText(state),
                shimmer: state.phase == .running && !reduceMotion,
                tint: tint
            )
            .padding(.top, Layout.statusGap)
            if Layout.hasButtonRow(state) {
                Spacer(minLength: 0)
                button
                    .frame(height: Layout.buttonHeight)
                    .padding(.bottom, Layout.bottom)
            }
        }
        .padding(.horizontal, Layout.margin(state))
        .padding(.top, notchHeight + Layout.top)
        .frame(width: size.width, height: size.height, alignment: .top)
    }

    private var header: some View {
        HStack(spacing: Layout.headerSpacing) {
            if appName != nil {
                AgentMark(state: state, size: Layout.iconSize)
                    .accessibilityHidden(true)
            } else {
                LiveGlyph(live: .agent(state), size: 18)
                    .accessibilityHidden(true)
            }
            HStack(spacing: 6) {
                Text(state.title)
                    .islandFont(Layout.titleSize, weight: .medium)
                    .foregroundStyle(Color.white.opacity(0.6))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(state.title)
                if Layout.showsPhaseWord(state) {
                    Text(Layout.phaseWord(state.phase))
                        .islandFont(Layout.phaseSize, weight: .medium)
                        .foregroundStyle(tint)
                        .lineLimit(1)
                        .fixedSize()
                }
                if let badge = state.stepBadge {
                    Text(badge)
                        .font(.system(size: Layout.phaseSize, weight: .semibold).monospacedDigit())
                        .foregroundStyle(tint)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            Spacer(minLength: 0)
            if !dismissIsTheButton {
                Button { onAction(.dismiss) } label: {
                    GlyphImage(.close, pointSize: 12)
                }
                .buttonStyle(RoundControlStyle(
                    fill: Color.white, increaseContrast: increaseContrast, side: Layout.dismissSide
                ))
                .accessibilityLabel(localized("Dismiss"))
                .help(localized("Dismiss"))
            }
        }
    }

    @ViewBuilder
    private var button: some View {
        if let bundleID = state.appBundleID, let appName {
            Button(localized("Show %@", appName)) { onAction(.openApp(bundleID)) }
                .buttonStyle(AgentCapsuleStyle(fill: tint, increaseContrast: increaseContrast))
        } else {
            Button(localized("Dismiss")) { onAction(.dismiss) }
                .buttonStyle(AgentCapsuleStyle(fill: .white, increaseContrast: increaseContrast))
        }
    }

    private func progressBar(_ fraction: Double) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.14))
                Capsule()
                    .fill(tint)
                    .frame(width: max(4, proxy.size.width * CGFloat(fraction)))
                    .animation(reduceMotion ? Theme.reducedMotion : IslandProgressRing.spring, value: fraction)
            }
        }
        .frame(height: Layout.progressHeight)
    }
}

/// What the agent says, in the island's own face: two lines, and the whole of
/// a longer one (120 characters are accepted) under the pointer. A light
/// crosses it once for each new status while it runs.
private struct AgentStatusLine: View {
    let text: String
    let shimmer: Bool
    let tint: Color

    var body: some View {
        words
            .overlay {
                if shimmer {
                    // A new status is a new sweep. Resetting one sweep's
                    // position and animating it again in the same pass is no
                    // change to SwiftUI, so nothing would move.
                    AgentStatusSweep(tint: tint)
                        .id(text)
                        .mask { words }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .help(text)
    }

    private var words: some View {
        Text(text)
            .islandFont(AgentCardLayout.statusSize, weight: .medium)
            .foregroundStyle(Color.white)
            .lineLimit(AgentCardLayout.statusLines)
            .truncationMode(.tail)
            .multilineTextAlignment(.leading)
            // Its two lines are counted into the card's height; a tight stack
            // would rather give it one.
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One pass of light, left to right, and then nothing: it used to repeat for
/// as long as the task ran, which for a build is minutes of redrawing.
private struct AgentStatusSweep: View {
    let tint: Color

    @State private var position: CGFloat = -0.6

    var body: some View {
        GeometryReader { proxy in
            LinearGradient(
                stops: [
                    .init(color: tint.opacity(0), location: 0),
                    .init(color: tint.opacity(0.65), location: 0.5),
                    .init(color: tint.opacity(0), location: 1),
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: proxy.size.width * 0.55)
            .offset(x: position * proxy.size.width)
            .onAppear {
                withAnimation(.linear(duration: 1.4)) { position = 1.05 }
            }
        }
    }
}

/// The card's one labelled button: a capsule across it, filled as the round
/// controls are, its words white so that they read on every phase's colour.
private struct AgentCapsuleStyle: ButtonStyle {
    let fill: Color
    let increaseContrast: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .islandFont(14, weight: .semibold)
            .foregroundStyle(Color.white)
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(fill.opacity(0.25 * (configuration.isPressed ? 1.6 : 1)), in: Capsule())
            .overlay {
                if increaseContrast { Capsule().strokeBorder(Color.white.opacity(0.6), lineWidth: 1) }
            }
            .contentShape(Capsule())
            .panelFocusRing(Capsule())
            .animation(Theme.contentAnimation, value: configuration.isPressed)
    }
}
