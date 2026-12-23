import AppKit
import SwiftUI

/// The update alert on the island (spec §19.5 f): the glyph, "Isla %@ is
/// ready", the release's first sentence and what Install will do, and Later
/// beside Install, which is solid in a blue dark enough for its white word.
///
/// Its own view, observing the installer, so a download's progress redraws
/// these few lines and not the whole island. What it shows is
/// `UpdateAlertStage`'s, and where each part sits is `UpdateAlertLayout`'s —
/// both pure, both tested; this only draws them. Once Install is pressed the
/// alert stays and follows the install, until Isla restarts as the new
/// version or says why it could not (plan 2026-10-19): the buttons give way
/// in place to a 6 pt bar, the title to the step and the line to its bytes.
///
/// To VoiceOver, the island's own container holds it, named by its title
/// (`IslandAccessibility`, which contains rather than hides it while the alert
/// is up), with the lines and buttons inside: the island's usual "Isla" button
/// would hide them, and an alert that cannot be answered by someone who cannot
/// see it is not a choice.
@MainActor
struct UpdateAlertView: View {
    let offer: UpdateOffer
    let size: CGSize
    let notchHeight: CGFloat
    @ObservedObject var installer: UpdateInstaller
    @ObservedObject private var appearance = SystemAppearance.shared
    let onAction: (UpdateAlertAction) -> Void

    private typealias Layout = UpdateAlertLayout

    init(
        offer: UpdateOffer, size: CGSize, notchHeight: CGFloat,
        installer: UpdateInstaller? = nil, onAction: @escaping (UpdateAlertAction) -> Void
    ) {
        self.offer = offer
        self.size = size
        self.notchHeight = notchHeight
        self.installer = installer ?? .shared
        self.onAction = onAction
    }

    var stage: UpdateAlertStage {
        UpdateAlertStage.make(phase: installer.phase, installerRelease: installer.release, offer: offer)
    }

    var body: some View {
        let stage = self.stage
        let glyph = Layout.glyphFrame(notchHeight: notchHeight)
        ZStack(alignment: .topLeading) {
            GlyphImage(IslandGlyph(rawValue: Layout.glyphSymbol) ?? .downloadFilled)
                .foregroundStyle(Theme.updateBlue.gradient)
                .frame(width: glyph.width, height: glyph.height)
                .offset(x: glyph.minX, y: glyph.minY)
                .accessibilityHidden(true)
            words(stage)
            controls(stage)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private var textWidth: CGFloat { Layout.textWidth(islandWidth: size.width) }

    /// The title and the lines under it: on the reference's baselines while
    /// each fits one line, in a block centred on the glyph when the words need
    /// more (`UpdateAlertTextFlow`, Russian's case).
    @ViewBuilder
    private func words(_ stage: UpdateAlertStage) -> some View {
        let title = stage.title(offerVersion: offer.version)
        let flow = UpdateAlertTextFlow.make(
            title: title, lines: stage.lines(summary: offer.summary), width: textWidth
        )
        if flow.flows {
            let frame = Layout.flowFrame(islandWidth: size.width, notchHeight: notchHeight)
            VStack(alignment: .leading, spacing: Layout.flowGap) {
                titleText(title, lines: flow.titleLines)
                    .lineSpacing(UpdateAlertTextFlow.spacing(
                        size: Layout.titleSize, weight: .semibold, pitch: Layout.flowTitleLeading
                    ))
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(flow.rows.enumerated()), id: \.offset) { _, row in
                        detailText(row, pitch: Layout.flowDetailLeading)
                    }
                }
            }
            .frame(width: frame.width, height: frame.height, alignment: .leading)
            .offset(x: frame.minX, y: frame.minY)
        } else {
            titleText(title, lines: 1)
                .frame(width: textWidth, alignment: .leading)
                .islandBaseline(Layout.titleBaseline(notchHeight: notchHeight))
                .offset(x: Layout.textLeading)
            // Each row stands on the line after the lines the rows before it
            // took.
            let firsts = flow.rows.reduce(into: [0]) { $0.append(($0.last ?? 0) + $1.lines) }
            ForEach(Array(flow.rows.enumerated()), id: \.offset) { index, row in
                detailText(row, pitch: Layout.detailLineHeight)
                    .frame(width: textWidth, alignment: .leading)
                    .islandBaseline(Layout.detailBaseline(line: firsts[index], notchHeight: notchHeight))
                    .offset(x: Layout.textLeading)
            }
        }
    }

    /// Hidden from VoiceOver whatever it says: the island's container is named
    /// by "Isla %@ is ready" (`IslandAccessibility`), and while the install
    /// runs the progress bar is named by the step, which this is.
    private func titleText(_ title: String, lines: Int) -> some View {
        Text(title)
            .islandFont(Layout.titleSize, weight: .semibold)
            .foregroundStyle(Color.white)
            .lineLimit(lines)
            .truncationMode(.tail)
            // A step of the install changes the words in place.
            .contentTransition(.opacity)
            .animation(Theme.contentAnimation, value: title)
            .accessibilityHidden(true)
    }

    /// Tabular digits, so a download's bytes do not shiver as they count.
    private func detailText(_ row: UpdateAlertTextFlow.Row, pitch: CGFloat) -> some View {
        Text(row.text)
            .islandFont(Layout.detailSize, weight: .medium)
            .monospacedDigit()
            .foregroundStyle(Color.white.opacity(Layout.detailOpacity))
            .lineLimit(row.lines)
            .lineSpacing(UpdateAlertTextFlow.spacing(size: Layout.detailSize, weight: .medium, pitch: pitch))
            .truncationMode(.tail)
    }

    @ViewBuilder
    private func controls(_ stage: UpdateAlertStage) -> some View {
        if let primary = stage.primary {
            Button(UpdateAlertAction.later.title) { onAction(.later) }
                .buttonStyle(UpdateAlertButtonStyle(
                    fill: Theme.updateLaterFill, fillOpacity: Layout.buttonFillOpacity, title: .white,
                    increaseContrast: appearance.increaseContrast
                ))
                .placedAt(Layout.laterFrame(notchHeight: notchHeight))
            Button(primary.title) { onAction(primary) }
                .buttonStyle(UpdateAlertButtonStyle(
                    fill: Theme.updateInstallFill, fillOpacity: Layout.defaultFillOpacity, title: .white,
                    increaseContrast: appearance.increaseContrast
                ))
                // Return, once the panel has the keyboard: a press meant for
                // another app never reaches a panel that is not key, and an
                // alert fading out under an opening panel has no offer left
                // to answer (`NotchViewModel.isOpen` clears it). Later has no
                // `.cancelAction`, because `NotchPanel.sendEvent` takes every
                // Escape before SwiftUI could hear it.
                .keyboardShortcut(.defaultAction)
                .placedAt(Layout.installFrame(islandWidth: size.width, notchHeight: notchHeight))
        } else if let progress = stage.progress {
            let frame = Layout.progressFrame(islandWidth: size.width, notchHeight: notchHeight)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(Layout.progressTrackOpacity))
                Capsule().fill(Theme.updateBlue)
                    .frame(width: frame.width * progress)
            }
            .animation(Theme.contentAnimation, value: progress)
            .placedAt(frame)
            // Read as a progress indicator, named by the step, with its
            // percent. Two capsules given a label and a `Text` value came out
            // as an unknown element with no value, so VoiceOver heard the
            // step and never how far it had got (MomentAccessibilityTests,
            // 2026-10-29).
            .accessibilityRepresentation {
                ProgressView(value: progress) { Text(stage.title(offerVersion: offer.version)) }
            }
        }
    }
}

/// A capsule 35 tall, its word 14 semibold (§19.5 f): Later in its colour at
/// 0.22, Install solid; pressed, the faint one deepens and the solid one dims.
/// Increase Contrast rings it in its word's colour, as the island's stroke
/// strengthens.
private struct UpdateAlertButtonStyle: ButtonStyle {
    let fill: Color
    let fillOpacity: Double
    let title: Color
    let increaseContrast: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .islandFont(UpdateAlertLayout.buttonTitleSize, weight: .semibold)
            .foregroundStyle(title)
            .lineLimit(1)
            // "Повторить попытку" is wider than the 128 pt capsule at 14 pt.
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(fill.opacity(configuration.isPressed ? pressedOpacity : fillOpacity), in: Capsule())
            .overlay {
                if increaseContrast { Capsule().strokeBorder(title.opacity(0.6), lineWidth: 1) }
            }
            .contentShape(Capsule())
            .panelFocusRing(Capsule())
            .animation(Theme.contentAnimation, value: configuration.isPressed)
    }

    private var pressedOpacity: Double { fillOpacity < 1 ? fillOpacity * 1.6 : 0.8 }
}
