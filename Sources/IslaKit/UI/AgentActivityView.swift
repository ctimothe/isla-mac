import AppKit
import SwiftUI

/// Actions raised by the expanded Agent live activity card.
enum AgentControl: Equatable {
    case openApp(String)
    case dismiss
}

/// Compact right-wing readout for an Agent activity: step count (`2/5`),
/// progress ring, or a calm pulsing lagoon dot when indeterminate.
struct AgentCompactValue: View {
    let state: AgentActivityState
    let reduceMotion: Bool

    @State private var pulsing = false

    private var tint: Color { LiveActivityLayout.agentTint(for: state.phase) }

    var body: some View {
        switch state.phase {
        case .done:
            GlyphImage(.checkCircle, pointSize: 15)
                .foregroundStyle(tint)
        case .failed:
            GlyphImage(.alertCircle, pointSize: 15)
                .foregroundStyle(tint)
        case .running, .needsInput:
            if let badge = state.stepBadge {
                Text(badge)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced).monospacedDigit())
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

/// Expanded Agent card on the island: originating app icon or lagoon badge,
/// title, monospaced status with calm shimmer while running, thin progress bar,
/// and Open App / Dismiss controls.
struct AgentControlsView: View {
    let state: AgentActivityState
    let size: CGSize
    let notchHeight: CGFloat
    let increaseContrast: Bool
    let reduceMotion: Bool
    let onAction: (AgentControl) -> Void

    @ObservedObject private var icons = AppIcons.shared

    private var tint: Color { LiveActivityLayout.agentTint(for: state.phase) }

    private var owningApp: AppIcons.Installed? {
        guard let bundleID = state.appBundleID else { return nil }
        return icons.app(LiveActivityHub.owningApp(of: bundleID))
    }

    private var subtitle: String {
        if !state.status.isEmpty { return state.status }
        switch state.phase {
        case .running: return localized("Working…")
        case .needsInput: return localized("Needs input")
        case .done: return localized("Done")
        case .failed: return localized("Failed")
        }
    }

    var body: some View {
        let shape = LiveActivityLayout.controlsShape
        let app = owningApp
        HStack(alignment: .center, spacing: 12) {
            if let app {
                Button { onAction(.openApp(app.bundleID)) } label: {
                    Image(nsImage: app.icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(localized("Show %@", app.name))
            } else {
                LiveGlyph(live: .agent(state), size: 22)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(state.title)
                        .islandFont(13, weight: .medium)
                        .foregroundStyle(state.phase == .running ? Color.white.opacity(0.6) : tint)
                        .lineLimit(1)
                    if let badge = state.stepBadge {
                        Text(badge)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced).monospacedDigit())
                            .foregroundStyle(tint)
                            .lineLimit(1)
                    }
                }
                AgentStatusLine(
                    text: subtitle,
                    shimmer: state.phase == .running && !reduceMotion,
                    tint: tint
                )
                if let fraction = state.effectiveProgress, state.phase == .running || state.phase == .needsInput {
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.14))
                            Capsule()
                                .fill(tint)
                                .frame(width: max(4, proxy.size.width * CGFloat(fraction)))
                                .animation(reduceMotion ? Theme.reducedMotion : IslandProgressRing.spring, value: fraction)
                        }
                    }
                    .frame(height: 3)
                    .padding(.top, 2)
                }
            }

            Spacer(minLength: 8)

            if let bundleID = state.appBundleID {
                let name = app?.name ?? MicrophoneControlsView.name(of: bundleID)
                roundButton(
                    symbol: "arrow.up.forward.app",
                    label: localized("Show %@", name),
                    fill: tint
                ) { onAction(.openApp(bundleID)) }
            }

            roundButton(
                symbol: "xmark",
                label: localized("Dismiss"),
                fill: Color.white
            ) { onAction(.dismiss) }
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
        .buttonStyle(AgentRoundButtonStyle(fill: fill, increaseContrast: increaseContrast))
        .accessibilityLabel(label)
        .help(label)
    }
}

/// Monospaced status line with a calm lagoon shimmer sweep while running.
private struct AgentStatusLine: View {
    let text: String
    let shimmer: Bool
    let tint: Color

    @State private var phase: CGFloat = -0.6

    var body: some View {
        let base = Text(text)
            .font(.system(size: 14, weight: .semibold, design: .monospaced))
            .foregroundStyle(Color.white)
            .lineLimit(1)
            .truncationMode(.tail)
        if shimmer {
            base
                .overlay {
                    GeometryReader { proxy in
                        let width = max(proxy.size.width, 1)
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0),
                                .init(color: tint.opacity(0.65), location: 0.5),
                                .init(color: .clear, location: 1),
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: width * 0.55)
                        .offset(x: phase * width)
                        .onAppear {
                            phase = -0.6
                            withAnimation(.linear(duration: 2.2).repeatForever(autoreverses: false)) {
                                phase = 1.2
                            }
                        }
                    }
                    .mask(base)
                    .allowsHitTesting(false)
                }
        } else {
            base
        }
    }
}

/// Mirrors `RoundControlStyle` in `LiveActivityViews` for Agent controls.
private struct AgentRoundButtonStyle: ButtonStyle {
    let fill: Color
    let increaseContrast: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(fill)
            .frame(width: 44, height: 44)
            .background(fill.opacity(0.25 * (configuration.isPressed ? 1.6 : 1)), in: Circle())
            .overlay {
                if increaseContrast { Circle().strokeBorder(fill.opacity(0.6), lineWidth: 1) }
            }
            .contentShape(Circle())
            .animation(Theme.contentAnimation, value: configuration.isPressed)
    }
}
