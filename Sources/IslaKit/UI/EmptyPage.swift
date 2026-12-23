import SwiftUI

/// The one empty page (spec §19.7, §19.8; boards `PanelShelfEmpty`,
/// `PanelClipboardEmpty`, `PanelClipboardOff`): the page's glyph, a title and
/// one line, and where there is one thing to do, a pill under them. The Shelf
/// with no files, Clipboard with nothing copied, with history off and with
/// macOS refusing the pasteboard, and Translate's History with nothing kept,
/// are the same view with other words, so a sixth empty page cannot drift
/// from the five (owner, 2026-10-25: an empty
/// state is a glyph and a sentence; 2026-12-10: and a title, and a short
/// panel to hold it).
///
/// It fills the panel's content, between the header row and the dots, whose
/// height the surface asked for (`SurfaceLayout.PageFill`): the numbers are
/// the boards' and are measured from the top, because a block centred in the
/// content would sit 16 pt lower with an action than without, and the board
/// puts the glyph 4 pt higher.
struct EmptyPage: View {
    struct Action {
        let title: String
        let perform: () -> Void
    }

    let glyph: IslandGlyph
    let title: String
    let line: String
    var action: Action?

    var body: some View {
        VStack(spacing: EmptyPageLayout.gap) {
            GlyphImage(glyph, size: EmptyPageLayout.glyphSize)
                .foregroundStyle(Color.white.opacity(Theme.emptyPageGlyphOpacity(
                    increaseContrast: SystemAppearance.shared.increaseContrast
                )))
                .accessibilityHidden(true)
            Text(title)
                .font(.system(size: EmptyPageLayout.titleSize, weight: .semibold))
                .tracking(Theme.tracking(forSize: EmptyPageLayout.titleSize))
                .foregroundStyle(.white.opacity(Theme.emptyPageTitleOpacity))
                .lineLimit(2)
                .padding(.top, EmptyPageLayout.titleLift)
            Text(line)
                .font(.system(size: EmptyPageLayout.lineSize, weight: .regular))
                .tracking(Theme.tracking(forSize: EmptyPageLayout.lineSize))
                .foregroundStyle(.white.opacity(Theme.emptyPageLineOpacity))
                .lineLimit(3)
            if let action {
                Button(action.title, action: action.perform)
                    .buttonStyle(OfferButtonStyle(fixedHeight: EmptyPageLayout.actionHeight))
                    .padding(.top, EmptyPageLayout.actionLift)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, EmptyPageLayout.sideInset)
        .padding(.top, action == nil ? EmptyPageLayout.glyphTop : EmptyPageLayout.glyphTopWithAction)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// The empty page's numbers, from the boards, in the content's coordinates
/// (the board's y less the header row's 38).
enum EmptyPageLayout {
    /// The glyph: its 24 unit box drawn at 30.
    static let glyphSize: CGFloat = 30
    /// Glyph, title, line and pill stand 6 apart; the title takes 4 more
    /// under the glyph and the pill 8 more under the line.
    static let gap: CGFloat = 6
    static let titleLift: CGFloat = 4
    static let actionLift: CGFloat = 8
    static let titleSize: CGFloat = 13
    static let lineSize: CGFloat = 12
    static let actionHeight: CGFloat = 24

    /// The glyph's top: board y 62 on a page with no action, 58 with one.
    static let glyphTop: CGFloat = 62 - SurfaceLayout.referenceNotchHeight
    static let glyphTopWithAction: CGFloat = 58 - SurfaceLayout.referenceNotchHeight

    /// The room a line keeps either side before it wraps: wide enough that
    /// the longest English line is one line at the narrowest panel, 480.
    static let sideInset: CGFloat = 24
}
