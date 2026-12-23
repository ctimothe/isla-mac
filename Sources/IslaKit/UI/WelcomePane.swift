import SwiftUI

/// Shown once, inside the panel body, on the first launch of a fresh account.
///
/// Not a window and not a tab. The 2026-08-25 amendment withdrew the status
/// item, its menu and a short-lived main window on the grounds that the panel's
/// own Settings tab was already the front door; a welcome in a window would
/// reopen exactly that question, and a sixth tab would be a place to navigate to
/// for something that exists for one launch. So this is the body, for one
/// launch, and then never again.
///
/// Two columns (design target, board `PanelWelcome`, 2026-12-10). On the left,
/// the three gestures that are the whole of how the island is used, at 13 pt,
/// each led by its glyph on a small tile: a click opens it, a sideways swipe
/// goes to the other pages, files dragged to the notch are kept. The place is
/// "the notch" in every line, because the message beside them says it too and
/// one thing under two names reads as two things. The swipe names the pages:
/// nothing else in the app says what lies behind the dots. On the
/// right, what somebody who just launched an invisible app needs: that it is
/// running, how to get back to it once this closes, and the one button, a full
/// 32 pt Get Started in the accent. The way back is not a courtesy — an
/// `LSUIElement` app does not appear in Force Quit, so a user who cannot find
/// the panel again cannot find Quit either.
///
/// The shortcuts legend and the privacy line used to sit here. They live in
/// Settings now (the four keys in General, "Nothing but update checks leaves
/// your Mac unasked." under About's version), where somebody looks for them on
/// purpose; on this screen they were the part a first-time reader skipped.
struct WelcomePane: View {
    /// What Get Started does. A closure rather than the whole `NotchViewModel`,
    /// because the one thing this pane asks of the app is "the welcome has been
    /// read" — and taking the model for it made the pane unrenderable without a
    /// screen, since a `NotchViewModel` needs a `NotchGeometry` and there is no
    /// geometry without a display. That made the fit check below — the only
    /// guard against shipping a pane with its button cut off — skip itself on
    /// every headless CI machine, which is exactly where a layout regression
    /// would otherwise be caught before a human ever saw it.
    var onDismiss: () -> Void

    /// The strings, resolved through the app's own tables by default.
    ///
    /// Handed in rather than written into the `Text`s so a test can render this
    /// pane with the *Russian* table and measure whether it still fits the body:
    /// under `swift test` there is no bundle carrying the `.lproj` folders, so
    /// `Text`'s own lookup silently falls back to the key and a fit check on it
    /// would only ever measure English. Russian here runs about a third longer,
    /// which is where a layout laid out in English overflows.
    var copy: Copy = .fromTables

    struct Copy {
        var running: String
        var comeBack: String
        var click: String
        var swipe: String
        var drag: String
        var action: String

        /// English — and therefore also the keys, since in this project the keys
        /// *are* the English text.
        static let english = Copy(
            running: "Isla is running.",
            comeBack: "No Dock or menu-bar icon. Click the notch to come back.",
            click: "Click the notch to open Isla.",
            swipe: "Swipe sideways for the Shelf, Clipboard and Translate.",
            drag: "Drag files to the notch to keep them on the Shelf.",
            action: "Get Started"
        )

        /// The same, looked up in whichever table the app ended up running in.
        static var fromTables: Copy { english.mapped(localized) }

        /// Every string put through one lookup. One list of fields, so a test
        /// reading the Russian table off disk and the app reading it through
        /// the bundle cannot disagree about which strings there are.
        func mapped(_ look: (String) throws -> String) rethrows -> Copy {
            Copy(
                running: try look(running),
                comeBack: try look(comeBack),
                click: try look(click),
                swipe: try look(swipe),
                drag: try look(drag),
                action: try look(action)
            )
        }

        var all: [String] { [running, comeBack, click, swipe, drag, action] }
    }

    /// The body's margins: 24 at the sides (the board's left column starts at
    /// x 24 and the right one ends 24 short of the edge), 12 under the header
    /// row, and 14 at the foot.
    static let margins = EdgeInsets(top: 12, leading: 24, bottom: 14, trailing: 24)
    /// Between the gestures and the message: the board's 340 − (24 + 300).
    static let columnGap: CGFloat = 16
    /// The gestures' share of the width the two columns divide: the board's 300
    /// of the 496 a 560 body leaves. The message takes the rest, and the
    /// gestures wrap inside their share rather than pushing it off the body,
    /// which Russian at 480 would.
    static let legendShare: CGFloat = 0.605
    /// Between the gesture rows, and between a row's tile and its words.
    static let rowSpacing: CGFloat = 10
    static let tileSide: CGFloat = 28
    static let tileRadius: CGFloat = 8
    static let tileGap: CGFloat = 12
    /// A row is never shorter than this; a Russian line that wraps to two is
    /// taller by itself (17 pt leading).
    static let rowMinHeight: CGFloat = 30
    /// Get Started: a pill 32 tall, the board's 16 radius.
    static let buttonHeight: CGFloat = 32

    /// The two columns' widths at a body width.
    static func columns(bodyWidth: CGFloat) -> (legend: CGFloat, message: CGFloat) {
        let room = bodyWidth - margins.leading - margins.trailing - columnGap
        let legend = (room * legendShare).rounded(.down)
        return (legend, room - legend)
    }

    /// One gesture: its glyph and its words.
    struct Gesture: Equatable {
        var glyph: IslandGlyph
        var text: String
    }

    /// The three gestures, in the order the board draws them. The pages are the
    /// one thing on the open panel a person has to be told about: nothing on a
    /// page says another lies beside it until the dots are noticed (§19.16).
    /// What is left, timers and dragged text, is taught on the page it belongs
    /// to, so this stays at three.
    var gestures: [Gesture] {
        [
            Gesture(glyph: .pointerClick, text: copy.click),
            Gesture(glyph: .swap, text: copy.swipe),
            Gesture(glyph: .download, text: copy.drag),
        ]
    }

    var body: some View {
        GeometryReader { proxy in
            let columns = Self.columns(bodyWidth: proxy.size.width)
            HStack(alignment: .top, spacing: Self.columnGap) {
                gestureColumn
                    .frame(width: columns.legend, alignment: .topLeading)
                message
                    .frame(width: columns.message, alignment: .topLeading)
            }
            .padding(Self.margins)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
    }

    private var gestureColumn: some View {
        VStack(alignment: .leading, spacing: Self.rowSpacing) {
            ForEach(gestures, id: \.glyph) { gesture in
                HStack(spacing: Self.tileGap) {
                    GlyphImage(gesture.glyph, pointSize: 16)
                        .foregroundStyle(Color.white.opacity(0.9))
                        .frame(width: Self.tileSide, height: Self.tileSide)
                        .background(
                            Color.white.opacity(0.10),
                            in: RoundedRectangle(cornerRadius: Self.tileRadius, style: .continuous)
                        )
                        .accessibilityHidden(true)
                    Text(gesture.text)
                        .islandFont(13, weight: .medium)
                        .lineSpacing(1)
                        .foregroundStyle(Color.white.opacity(0.85))
                        // Wrapped, never cut: a line that loses its tail loses
                        // the half that says what to do.
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(minHeight: Self.rowMinHeight, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// The order VoiceOver reads the pane in, highest first. Laid out left to
    /// right, the gestures came before the headline; and with no heading on the
    /// pane, moving by headings found nothing (`FirstRunTests`). The headline
    /// and the way back lead, the gestures follow at the default, and the
    /// button comes last, after what it answers. Only the navigation order
    /// moves — `accessibilityChildren` and every pixel keep the layout's.
    enum ReadingOrder {
        static let running: Double = 3
        static let comeBack: Double = 2
        static let action: Double = -1
    }

    private var message: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(copy.running)
                .islandFont(.title)
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
                .accessibilitySortPriority(ReadingOrder.running)

            Text(copy.comeBack)
                .islandFont(12, weight: .regular)
                .lineSpacing(1.5)
                .foregroundStyle(Theme.secondary)
                // A `Text` in a stack whose height is decided elsewhere
                // truncates to one line rather than taking two, so a line this
                // long in a column this narrow would arrive with its tail cut
                // off instead of wrapped.
                .fixedSize(horizontal: false, vertical: true)
                .accessibilitySortPriority(ReadingOrder.comeBack)

            // The stack flows from the top and the slack collects underneath,
            // like every other pane. A `Spacer` holding this button to the floor
            // of the body is what pushed the old single column past the height
            // it had.
            Button(action: onDismiss) {
                Text(copy.action)
                    .islandFont(13, weight: .semibold)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: Self.buttonHeight)
                    .contentShape(Capsule())
            }
            .buttonStyle(WelcomeActionStyle())
            // 10 under the sentence in all, the board's margin-top.
            .padding(.top, 4)
            .accessibilitySortPriority(ReadingOrder.action)
        }
    }
}

/// Get Started: the person's own accent, white type, the full width of its
/// column. The one action on the screen, so it is the one thing in the
/// accent, as the default button is in a system sheet. The accent is the
/// person's (`switchOnFill` is `controlAccentColor`), which is why white type
/// on it is the system's own pairing and not a colour of Isla's.
private struct WelcomeActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Theme.switchOnFill, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
            .panelFocusRing(Capsule())
            .animation(Theme.contentAnimation, value: configuration.isPressed)
    }
}
