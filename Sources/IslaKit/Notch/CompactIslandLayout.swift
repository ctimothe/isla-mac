import CoreGraphics

/// Where everything sits inside the compact island (spec §19.4; a new track is
/// an expanded alert since §3.5's amendment of 2026-11-15, `NewTrackAlertLayout`).
///
/// Island-local coordinates: the origin is the top-left of the island's *body* —
/// the shoulders' slack outside it is not counted — and y grows downward, the
/// way SwiftUI measures. The spec writes its positions from the *shape's* edge,
/// shoulders included, because that is how the reference screenshots were
/// measured; each constant below is stated in the spec's terms and turned into
/// the body's by subtracting `shoulder`, so the number in the code is the
/// number in the spec. Pure, so the view that draws them and the test that
/// holds them cannot describe two islands.
///
/// Everything is vertically centred in the island's height `H`. That keeps the
/// reference's rows — the cover 8 from the top of a 38 pt island, the bars 10 —
/// on the notch of another height (32 pt at some display scalings), where a
/// fixed offset would push the cover into the menu bar's top edge. Below 32 —
/// the 24 pt notch Isla draws on a display without one — the cover is 16 and
/// every glyph is three quarters of its size, or a 22 pt cover would leave one
/// point above and below.
enum CompactIslandLayout {
    /// The outline's shoulder, which the spec's positions include and this
    /// layout's do not.
    static var shoulder: CGFloat { Theme.collapsedTopRadius }

    /// Three quarters on an island shorter than 32, else full size.
    static func glyphScale(height: CGFloat) -> CGFloat {
        height < 32 ? 0.75 : 1
    }

    // MARK: Cover

    /// The cover's left edge: 17.3 from the shape's.
    static let coverLeading: CGFloat = 17.3
    static var coverInset: CGFloat { coverLeading - shoulder }

    /// 22 pt at radius 5 — the morph's compact end, `Theme.artworkMetrics` —
    /// or 16 at 4 on the short island.
    static func coverSide(height: CGFloat) -> CGFloat {
        glyphScale(height: height) < 1 ? 16 : Theme.artworkMetrics(isOpen: false).side
    }

    static func coverRadius(height: CGFloat) -> CGFloat {
        glyphScale(height: height) < 1 ? 4 : Theme.artworkMetrics(isOpen: false).cornerRadius
    }

    // MARK: Equalizer

    /// Six bars 2.2 wide across an 18 pt box, ending 19.3 from the shape's
    /// right edge. The spec gives the box and the bars; the gap is what is
    /// left, 0.96.
    static let equalizerBarCount = 6
    static let equalizerBarWidth: CGFloat = 2.2
    static let equalizerSide: CGFloat = 18
    static var equalizerBarSpacing: CGFloat {
        (equalizerSide - CGFloat(equalizerBarCount) * equalizerBarWidth) / CGFloat(equalizerBarCount - 1)
    }
    static let equalizerTrailing: CGFloat = 19.3
    static var equalizerTrailingInset: CGFloat { equalizerTrailing - shoulder }

    /// How far a wing's text stays from the camera's cutout.
    static let cutoutClearance: CGFloat = 8

    // MARK: The Shelf (spec §19.4)

    /// `tray.full.fill`, 26 × 20 at (17.3, 9).
    static let shelfGlyphSize = CGSize(width: 26, height: 20)

    static func shelfGlyphFrame(height: CGFloat) -> CGRect {
        let scale = glyphScale(height: height)
        let size = CGSize(width: shelfGlyphSize.width * scale, height: shelfGlyphSize.height * scale)
        return CGRect(x: coverInset, y: (height - size.height) / 2, width: size.width, height: size.height)
    }

    /// The count, SF Pro Rounded 16, tabular, ending 18.3 from the shape's
    /// right edge.
    static let shelfCountFontSize: CGFloat = 16
    static let shelfCountTrailing: CGFloat = 18.3
    static var shelfCountTrailingInset: CGFloat { shelfCountTrailing - shoulder }

    // MARK: Charging (spec §5.5)

    /// "Charging", 15 medium, white, from 18.5; the level 15 semibold with
    /// tabular digits. Apple's own Charging island, measured at 3× from a
    /// full-size iPhone screenshot (docs/design/research/apple-island-battery-
    /// alert-motion.md, "The Charging island", 2026-12-10): cap height 31 px
    /// and a 4.6 px stem make SF 15 medium, the digits' 5.4 px stem semibold.
    /// The left wing was 14 regular at 0.88 until then, and read greyer than
    /// the iPhone's word beside it.
    static let chargingTextLeading: CGFloat = 18.5
    static var chargingTextInset: CGFloat { chargingTextLeading - shoulder }
    static let chargingTextSize: CGFloat = 15

    /// The level, then 6 pt (18 px at 3× on the same screenshot), then the
    /// battery.
    static let levelToBatteryGap: CGFloat = 6

    /// A drawn battery, not `battery.100`: the symbol's fill steps in quarters,
    /// and the level is the thing this activity exists to show. Apple's
    /// island's battery, measured on the same screenshot: a body 99 × 52 px
    /// (33 × 17.33) whose corner fits a continuous 6.33; a cap 6 × 19 px
    /// (2 × 6.33) with round ends, 5 px (1.67) from the body. It still ends
    /// 19.3 from the shape's right edge, where the equalizer ends.
    static let batteryBodySize = CGSize(width: 33, height: 17.33)
    static let batteryRadius: CGFloat = 6.33
    static let batteryCapGap: CGFloat = 1.67
    static let batteryCapSize = CGSize(width: 2, height: 6.33)
    static let batteryCapRadius: CGFloat = 1
    static let batteryTrailing: CGFloat = 19.3
    /// The track in the tint where Apple's own was not measured: the red at
    /// 20 percent or below, the white of a battery that only holds, and
    /// everything under Increase Contrast. A green charge takes Apple's
    /// opaque track instead (`Theme.chargingBatteryTrack`).
    static let batteryTrackOpacity: Double = 0.30

    /// The level's share of the body, never past either end of it.
    static func batteryFillWidth(level: Int, bodyWidth: CGFloat) -> CGFloat {
        bodyWidth * CGFloat(min(max(level, 0), 100)) / 100
    }
}
