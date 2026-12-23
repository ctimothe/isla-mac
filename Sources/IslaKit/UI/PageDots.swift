import SwiftUI

/// Where the dots under a page sit (spec §19.16), in the body's coordinates:
/// from the open shape's top-left, down. Four 6 pt dots on a 24 pt pitch,
/// centred on the shape, their centre 10 above its bottom, in the 16 pt band
/// each page grew by to hold them.
///
/// The pitch was 14, so each dot answered a 14 × 20 sliver, under the 24 × 24
/// a pointer target needs (WCAG 2.5.8) with a neighbour touching it on either
/// side. Two targets cannot be 24 wide without overlapping unless their dots
/// are 24 apart; the dots themselves and their line are what they were.
enum PageDotsLayout {
    static let dotSide: CGFloat = 6
    static let pitch: CGFloat = 24
    static let hitTarget = CGSize(width: 24, height: 24)
    static let centreAboveBottom: CGFloat = 10
    static var count: Int { NotchViewModel.Surface.pages.count }

    static func centres(bodySize: CGSize) -> [CGPoint] {
        let y = bodySize.height - centreAboveBottom
        let first = bodySize.width / 2 - CGFloat(count - 1) * pitch / 2
        return (0..<count).map { CGPoint(x: first + CGFloat($0) * pitch, y: y) }
    }

    /// Each dot's target: 24 × 24, centred on it across, so the four meet with
    /// no gap between them and a click a little off a dot still lands on one.
    /// Down, it stands on the body's bottom edge, where centring it would put
    /// its last 2 pt outside the island; its top reaches 8 into the page, which
    /// Music, Clipboard and Translate leave empty; on a Shelf that scrolls it
    /// lies over the foot of the row the fade is already cutting.
    static func hitFrames(bodySize: CGSize) -> [CGRect] {
        centres(bodySize: bodySize).map {
            CGRect(
                x: $0.x - hitTarget.width / 2, y: bodySize.height - hitTarget.height,
                width: hitTarget.width, height: hitTarget.height
            )
        }
    }

    static func rowFrame(bodySize: CGSize) -> CGRect {
        hitFrames(bodySize: bodySize).reduce(CGRect.null) { $0.union($1) }
    }
}

/// The row of dots under every page (spec §19.16): where you are among the
/// four places, and a way to each that a mouse without a trackpad's swipe
/// can use.
///
/// Each dot is a button that dims on press as every panel button does; its
/// tooltip is its page's name. The current dot is white 0.90 and the others
/// 0.40, 0.55 while the pointer is over the row; Increase Contrast raises all
/// three (`Theme.pageDotOtherOpacity`). For VoiceOver the row is one
/// adjustable element — "Pages", "Page 2 of 4, Shelf" — whose increment and
/// decrement turn the page, read after the page's own content.
struct PageDots: View {
    typealias Surface = NotchViewModel.Surface

    /// The current page's place in the row: the page nearest where the pages
    /// are drawn, which the bright dot follows.
    let current: Int
    /// The page chosen, which VoiceOver reads. Straight after an increment
    /// the pages have not yet moved, and a value read from where they are
    /// drawn said the page just left (R8b review P4).
    let chosen: Int
    /// The drawn outline, which the row is centred on and stands 10 above.
    let bodySize: CGSize
    /// The header row's height: the content, and this row in it, starts
    /// under it.
    let headerHeight: CGFloat
    let turn: (Surface) -> Void
    let adjust: (Int) -> Void

    @State private var hovering = false
    @ObservedObject private var appearance = SystemAppearance.shared

    var body: some View {
        let row = PageDotsLayout.rowFrame(bodySize: bodySize)
        HStack(spacing: 0) {
            ForEach(Array(Surface.pages.enumerated()), id: \.element) { index, page in
                Button { turn(page) } label: {
                    Circle()
                        .fill(Color.white.opacity(Self.opacity(
                            index: index, current: current, hovering: hovering,
                            increaseContrast: appearance.increaseContrast
                        )))
                        .frame(width: PageDotsLayout.dotSide, height: PageDotsLayout.dotSide)
                        .padding(.bottom, PageDotsLayout.centreAboveBottom - PageDotsLayout.dotSide / 2)
                        .frame(
                            width: PageDotsLayout.hitTarget.width, height: PageDotsLayout.hitTarget.height,
                            alignment: .bottom
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(PanelButtonStyle())
                .help(Self.tooltip(for: page))
            }
        }
        .onContinuousHover { phase in
            if case .active = phase { hovering = true } else { hovering = false }
        }
        .animation(Theme.contentAnimation, value: hovering)
        .animation(Theme.contentAnimation, value: current)
        .offset(x: row.minX, y: row.minY - headerHeight)
        // One adjustable element for the four buttons. A plain element with
        // an adjustable action is vended to AppKit with no role and no value,
        // so VoiceOver had nothing to read; a stepped slider is what macOS
        // knows as adjustable, and says its value aloud as it moves.
        .accessibilityRepresentation {
            Slider(
                value: Binding(
                    get: { Double(chosen) },
                    set: { adjust(Int($0.rounded()) - chosen) }
                ),
                in: 0...Double(Surface.pages.count - 1), step: 1
            ) {
                Text(Self.accessibilityLabel())
            }
            .accessibilityValue(Self.accessibilityValue(current: chosen))
        }
    }

    nonisolated static func opacity(index: Int, current: Int, hovering: Bool, increaseContrast: Bool) -> Double {
        if index == current { return Theme.pageDotCurrentOpacity(increaseContrast: increaseContrast) }
        return Theme.pageDotOtherOpacity(hovering: hovering, increaseContrast: increaseContrast)
    }

    /// The page nearest where the pages are drawn — so the dot moves half way
    /// through a swipe, as the page underneath does — or the one presented.
    static func current(leg: PageTravel.Leg?, presented: Surface) -> Int {
        guard let leg else { return presented.pageIndex ?? 0 }
        let nearest = min(max(Int(leg.position.rounded()), 0), leg.strip.lastIndex)
        return leg.strip.pages[nearest].pageIndex ?? 0
    }

    static func tooltip(for page: Surface) -> String { page.title }

    static func accessibilityLabel() -> String { localized("Pages") }

    static func accessibilityValue(current: Int) -> String {
        let pages = Surface.pages
        let index = min(max(current, 0), pages.count - 1)
        return localized("Page %d of %d, %@", index + 1, pages.count, pages[index].title)
    }
}
