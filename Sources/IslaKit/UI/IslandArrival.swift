import SwiftUI

/// How content arrives on the island and leaves it (redesign spec §19.3).
///
/// Content does not fade onto the black shape: it comes into focus with it.
/// An expanded activity's or a surface's content starts at opacity 0, blur 12
/// and scale (0.6, 0.2) anchored at (0.5, 0.4) of its frame — squashed toward a
/// point a little above its middle, the way the reference's alerts unfold out
/// of the notch's line; a compact activity's starts at opacity 0, blur 12 and
/// 0.8 of its width, since a compact activity only ever grows sideways. Both
/// ride the change's spring (`IslandMotion`) and leave by the same path
/// reversed. When one activity turns into another the old content leaves while
/// the outline moves and the new arrives on the same curve, so the two are
/// never both at full opacity.
///
/// Reduce Motion keeps the change and drops the travel: a crossfade, with no
/// blur and no scale.
///
/// A value rather than a transition so the numbers are tests
/// (`MotionValuesTests`); `Theme.expandedArrival` and `Theme.compactArrival`
/// build the transitions from it, and `PillPresence` the compact content's
/// state-driven form.
struct IslandArrival: Equatable {
    var opacity: Double
    var blur: CGFloat
    var scale: CGSize
    var anchor: UnitPoint

    /// Arrived: fully drawn, in focus, at its own size. Anchored where its
    /// arrival was, so the scale interpolates about one point.
    static func arrived(anchor: UnitPoint = .center) -> IslandArrival {
        IslandArrival(opacity: 1, blur: 0, scale: CGSize(width: 1, height: 1), anchor: anchor)
    }

    /// The anchor an expanded arrival grows from: across the middle, a little
    /// above centre.
    static let expandedAnchor = UnitPoint(x: 0.5, y: 0.4)

    /// The blur content comes into focus from (amended 2026-11-14). It was 30
    /// for an expanded arrival and 15 for a compact one; islandcn measured
    /// the phone's incoming content at 12 on both (`appearExpand.enterBlur`,
    /// `appear.enterBlur`), and at 30 an alert's title read as a smear for
    /// the first third of its arrival. islandcn's compact circle also grows
    /// from 0.95 of its height; not here, where the compact pill is the
    /// notch's own height and never grows downward (`PillFoldTests`).
    static let expandedBlur: CGFloat = 12
    static let compactBlur: CGFloat = 12

    /// An expanded activity's or a surface's content before it arrives.
    static func expanded(reduceMotion: Bool) -> IslandArrival {
        reduceMotion
            ? IslandArrival(opacity: 0, blur: 0, scale: CGSize(width: 1, height: 1), anchor: expandedAnchor)
            : IslandArrival(opacity: 0, blur: expandedBlur, scale: CGSize(width: 0.6, height: 0.2), anchor: expandedAnchor)
    }

    /// A compact activity's content before it arrives.
    static func compact(reduceMotion: Bool) -> IslandArrival {
        reduceMotion
            ? IslandArrival(opacity: 0, blur: 0, scale: CGSize(width: 1, height: 1), anchor: .center)
            : IslandArrival(opacity: 0, blur: compactBlur, scale: CGSize(width: 0.8, height: 1), anchor: .center)
    }
}

/// Draws content at one end of an arrival.
struct IslandArrivalEffect: ViewModifier {
    let look: IslandArrival

    func body(content: Content) -> some View {
        content
            .blur(radius: look.blur)
            .scaleEffect(x: look.scale.width, y: look.scale.height, anchor: look.anchor)
            .opacity(look.opacity)
    }
}

extension Theme {
    /// An expanded activity's or a surface's content arriving and leaving
    /// (spec §19.3). The curve is the transaction's — the outline's spring.
    static func expandedArrival(reduceMotion: Bool) -> AnyTransition {
        .modifier(
            active: IslandArrivalEffect(look: .expanded(reduceMotion: reduceMotion)),
            identity: IslandArrivalEffect(look: .arrived(anchor: IslandArrival.expandedAnchor))
        )
    }

    /// A compact activity's content arriving and leaving (spec §19.3).
    static func compactArrival(reduceMotion: Bool) -> AnyTransition {
        .modifier(
            active: IslandArrivalEffect(look: .compact(reduceMotion: reduceMotion)),
            identity: IslandArrivalEffect(look: .arrived())
        )
    }
}

/// Content replaced inside a shape that stays: a header's title when the page
/// changes, the gear turning into the close, a song's words for the next
/// song's (spec §19.3, the design canvas's motion sheet). Apple's default
/// content transition for Live Activities is a blur, and the canvas asks for
/// it in place of the cross-fade these used: the old content blurs out
/// quickly, and the new comes into focus from a 6 pt blur once the shape is
/// most of the way there, 0.16 s late, so the two are never both legible at
/// once and neither stretches with the outline.
///
/// Values rather than a bare transition so the numbers are tests
/// (`MotionValuesTests`). Reduce Motion: the plain fade.
enum ContentSwap {
    static let blur: CGFloat = 6
    static let outDuration: TimeInterval = 0.14
    static let inDuration: TimeInterval = 0.22
    static let inDelay: TimeInterval = 0.16

    static let removal = Animation.easeOut(duration: outDuration)
    static let insertion = Animation.easeOut(duration: inDuration).delay(inDelay)

    /// The look at the far end of a swap: transparent and out of focus.
    static func gone(reduceMotion: Bool) -> IslandArrival {
        IslandArrival(opacity: 0, blur: reduceMotion ? 0 : blur, scale: CGSize(width: 1, height: 1), anchor: .center)
    }
}

extension Theme {
    /// Content replaced inside a shape (`ContentSwap`). Each side carries its
    /// own timing, so the swap reads the same whatever transaction the change
    /// arrived in; under Reduce Motion it is the fade the transaction brings.
    static func contentSwap(reduceMotion: Bool) -> AnyTransition {
        if reduceMotion { return .opacity }
        let swap = AnyTransition.modifier(
            active: IslandArrivalEffect(look: ContentSwap.gone(reduceMotion: false)),
            identity: IslandArrivalEffect(look: .arrived())
        )
        return .asymmetric(
            insertion: swap.animation(ContentSwap.insertion),
            removal: swap.animation(ContentSwap.removal)
        )
    }
}
