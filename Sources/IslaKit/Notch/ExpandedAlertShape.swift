import CoreGraphics

/// An expanded alert's outline (spec §19.2, §19.5): the reference's measured
/// shape, and how it becomes Isla's on a notch of any size.
///
/// The reference measured each alert as a whole shape — shoulders included, on
/// its 38 pt notch. Isla's island is the body between the shoulders, hung from
/// a notch `nw` × `H`, so each alert keeps its measured width (less its two
/// shoulders) unless the notch needs more — never narrower than `nw + 20`, ten
/// points of black either side of the camera — and keeps the depth it reaches
/// below the notch, not its total height. Its content sits in that depth,
/// below the camera, so a position is the reference's less 38 plus `H`.
///
/// Positions in the spec run from the shape's left edge, or as `right n` from
/// its right; `x(_:)` and `trailing(_:)` turn them into the body's. A shape
/// wider than the reference keeps its leading content where it was and moves
/// its trailing content with the edge.
struct ExpandedAlertShape: Equatable {
    let reference: CGSize
    let topRadius: CGFloat
    let bottomRadius: CGFloat

    /// The notch the reference was measured on.
    static let referenceNotchHeight: CGFloat = 38
    /// The narrowest an expanded alert's body may be, past the notch.
    static let widthPastTheNotch: CGFloat = 20

    /// §19.5 c, headphones connected: the Small step of the three-step scale
    /// (306 × 108 at 18 / 36, the design canvas of 2026-12-10), shared with
    /// Full Battery and Timer Done. It was 370.3 × 95 at 20 / 38.
    static let headphones = ExpandedAlertShape.batteryFull
    /// §19.5 d, volume and brightness.
    static let volume = ExpandedAlertShape(
        reference: CGSize(width: 245.4, height: 103), topRadius: 18.67, bottomRadius: 22.67
    )
    /// §19.5 f, an update ready to install: the Large step of the scale, 336 ×
    /// 158 at 24 / 36 (the same radii as Medium, the card taller by the
    /// buttons). It was 335.4 × 158.
    static let update = ExpandedAlertShape(
        reference: CGSize(width: 336, height: 158), topRadius: 24, bottomRadius: 36
    )

    /// How far below the notch the shape reaches.
    var depth: CGFloat { reference.height - Self.referenceNotchHeight }

    /// The body: the measured width or the notch's floor, whichever is wider,
    /// never wider than the panel it would open into.
    func bodySize(notchSize: CGSize, bodyWidth: CGFloat) -> CGSize {
        let measured = reference.width - 2 * topRadius
        let width = min(max(measured, notchSize.width + Self.widthPastTheNotch), bodyWidth)
        return CGSize(width: width, height: notchSize.height + depth)
    }

    /// A spec x, from the shape's left edge, in the body's coordinates.
    func x(_ shapeX: CGFloat) -> CGFloat { shapeX - topRadius }

    /// A spec `right n` as the body's trailing inset.
    func trailing(_ right: CGFloat) -> CGFloat { right - topRadius }

    /// A spec y, measured under the reference's notch, under one `notchHeight`
    /// tall.
    func y(_ shapeY: CGFloat, notchHeight: CGFloat) -> CGFloat {
        shapeY - Self.referenceNotchHeight + notchHeight
    }
}

/// The outline's radii for what the shut island shows: each expanded alert its
/// own (the new track the pop-up's, §3.5 amended 2026-11-15), every compact
/// activity the reference's 8.67 / 12.67. One function, read by the shape and by both hit
/// rects, so the black and the clickable cannot disagree about the shoulders.
enum IslandShapeRadii {
    static func closed(for activity: IslandActivity, liveControls: Bool = false) -> (top: CGFloat, bottom: CGFloat) {
        if liveControls {
            return (LiveActivityLayout.controlsShape.topRadius, LiveActivityLayout.controlsShape.bottomRadius)
        }
        switch activity {
        case .hud:
            return (HUDLayout.shape.topRadius, HUDLayout.shape.bottomRadius)
        case .peek:
            return (NewTrackAlertLayout.shape.topRadius, NewTrackAlertLayout.shape.bottomRadius)
        case .ambient(.headphones):
            return (ExpandedAlertShape.headphones.topRadius, ExpandedAlertShape.headphones.bottomRadius)
        case .ambient(.batteryLow):
            return (ExpandedAlertShape.batteryLow.topRadius, ExpandedAlertShape.batteryLow.bottomRadius)
        case .ambient(.batteryFull), .ambient(.timerDone):
            return (ExpandedAlertShape.batteryFull.topRadius, ExpandedAlertShape.batteryFull.bottomRadius)
        case .update:
            return (ExpandedAlertShape.update.topRadius, ExpandedAlertShape.update.bottomRadius)
        case .confirmation, .ambient(.charging), .music, .shelf, .live, .none:
            return (Theme.collapsedTopRadius, Theme.collapsedBottomRadius)
        }
    }
}

/// Where the headphones alert's parts sit (spec §19.5 c). Body-local, from the
/// design canvas's shape-relative numbers (board `IslandHeadphones`, on the
/// Small shape, which is 13 pt shorter than the shape these were measured on:
/// every y moved down by half of that, so the block stays centred).
enum HeadphonesAlertLayout {
    static let shape = ExpandedAlertShape.headphones

    /// The device's own symbol, hierarchical, white at 0.85, 43 × 34 at
    /// (40.6, 45.25).
    static let glyphSize = CGSize(width: 43, height: 34)
    static let glyphOpacity: Double = 0.85

    static func glyphFrame(notchHeight: CGFloat) -> CGRect {
        CGRect(origin: CGPoint(x: shape.x(40.6), y: shape.y(45.25, notchHeight: notchHeight)), size: glyphSize)
    }

    /// "Connected" and the name both start at x 102.4.
    static var textLeading: CGFloat { shape.x(102.4) }

    /// "Connected", 13 medium, white 0.55 (it was 0.40: small text never goes
    /// under 0.50), baseline 60.5.
    static let connectedSize: CGFloat = 13
    static let connectedOpacity: Double = 0.55
    static func connectedBaseline(notchHeight: CGFloat) -> CGFloat { shape.y(60.5, notchHeight: notchHeight) }

    /// The name, 15 regular, white 0.82, baseline 81.5.
    static let nameSize: CGFloat = 15
    static let nameOpacity: Double = 0.82
    static func nameBaseline(notchHeight: CGFloat) -> CGFloat { shape.y(81.5, notchHeight: notchHeight) }

    /// The name truncates at its tail where the shape's content margin ends,
    /// right 40, the margin its glyph keeps on the left. The battery ring that
    /// once ended it at right 37.7 is R9's (§19.15) and the canvas's board
    /// draws none: with no level to show the name takes its width.
    static let nameTrailing: CGFloat = 40
    static func nameWidth(islandWidth: CGFloat) -> CGFloat {
        max(0, islandWidth - textLeading - shape.trailing(nameTrailing))
    }
}

/// Where a new track's parts sit (spec §3.5, amended 2026-11-15; owner: "exactly
/// how the volume changer is shown, just under the physical notch"). It is the
/// pop-up — its shape, and its rows read with the song in them: the title where
/// the output's name is, the cover where the symbol is, the artist along the
/// bar and the equalizer where the number is. Body-local, from the reference's
/// shape-relative numbers, so a wider pop-up keeps the leading content where it
/// was and takes the equalizer with its right edge, as the pop-up takes its
/// number.
enum NewTrackAlertLayout {
    /// The pop-up's own shape, not a copy of its numbers: the two cannot drift.
    static var shape: ExpandedAlertShape { HUDLayout.shape }

    /// The title, in the output name's type and place: 15 regular, white 0.90,
    /// x 34, baseline 58, truncating at its tail at right 34.
    static var titleSize: CGFloat { HUDLayout.titleSize }
    static var titleOpacity: Double { HUDLayout.titleOpacity }
    static var titleLeading: CGFloat { HUDLayout.titleLeading }
    static func titleBaseline(notchHeight: CGFloat) -> CGFloat { HUDLayout.titleBaseline(notchHeight: notchHeight) }
    static func titleWidth(islandWidth: CGFloat) -> CGFloat { HUDLayout.titleWidth(islandWidth: islandWidth) }

    /// The cover, 20 × 20 at radius 5, on the title's leading edge (x 34) and
    /// centred on the bar's line (y 80.5): at (34, 70.5). The symbol it stands
    /// in for starts at 35.5 because a speaker's drawing has a margin; a cover
    /// is ink to its edge, so it takes the title's line instead.
    static let coverSide: CGFloat = 20
    static let coverRadius: CGFloat = 5
    static func coverFrame(notchHeight: CGFloat) -> CGRect {
        CGRect(x: shape.x(34), y: shape.y(70.5, notchHeight: notchHeight), width: coverSide, height: coverSide)
    }

    /// The artist along the bar: 13 regular, white 0.55, 10 past the cover,
    /// baseline 85 — its capitals centred on the bar's line.
    static let artistSize: CGFloat = 13
    static let artistOpacity: Double = 0.55
    static let artistGap: CGFloat = 10
    static var artistLeading: CGFloat { shape.x(34) + coverSide + artistGap }
    static func artistBaseline(notchHeight: CGFloat) -> CGFloat { shape.y(85, notchHeight: notchHeight) }
    /// It truncates at its tail 10 before the equalizer.
    static func artistWidth(islandWidth: CGFloat) -> CGFloat {
        max(0, equalizerMinX(islandWidth: islandWidth) - artistGap - artistLeading)
    }

    /// The compact island's own equalizer (18 pt, the cover's tint while
    /// playing), ending where the number ends (right 34.5), centred on the
    /// bar's line.
    static var equalizerSide: CGFloat { CompactIslandLayout.equalizerSide }
    private static func equalizerMinX(islandWidth: CGFloat) -> CGFloat {
        islandWidth - HUDLayout.numberTrailingInset - equalizerSide
    }
    static func equalizerFrame(islandWidth: CGFloat, notchHeight: CGFloat) -> CGRect {
        let line = shape.y(80.5, notchHeight: notchHeight)
        return CGRect(
            x: equalizerMinX(islandWidth: islandWidth), y: line - equalizerSide / 2,
            width: equalizerSide, height: equalizerSide
        )
    }
}

/// Where the update alert's parts sit (spec §19.5 f). Body-local, from the
/// reference's shape-relative numbers. A shape wider than the reference — a
/// notch that needs more — keeps the glyph, the text and Later where they
/// were and takes Install with its right edge.
enum UpdateAlertLayout {
    static let shape = ExpandedAlertShape.update

    /// `arrow.down.circle.fill`, 38 × 38 at (45.5, 56), in the blue gradient.
    static let glyphSize = CGSize(width: 38, height: 38)
    static let glyphSymbol = "arrow.down.circle.fill"

    static func glyphFrame(notchHeight: CGFloat) -> CGRect {
        CGRect(origin: CGPoint(x: shape.x(45.5), y: shape.y(56, notchHeight: notchHeight)), size: glyphSize)
    }

    /// The title and the lines under it start at x 105.
    static var textLeading: CGFloat { shape.x(105) }

    /// The text ends where Install does, right 35, and truncates there.
    static func textWidth(islandWidth: CGFloat) -> CGFloat {
        max(0, islandWidth - textLeading - shape.trailing(buttonsRight))
    }

    /// "Isla %@ is ready", 14 semibold, white, baseline 64.
    static let titleSize: CGFloat = 14
    static func titleBaseline(notchHeight: CGFloat) -> CGFloat { shape.y(64, notchHeight: notchHeight) }

    /// 11 medium, white 0.55, a line height of 14 from baseline 81.5: the
    /// summary, then "Isla restarts when it is done."
    static let detailSize: CGFloat = 11
    static let detailOpacity: Double = 0.55
    static let detailLineHeight: CGFloat = 14
    static func detailBaseline(line: Int, notchHeight: CGFloat) -> CGFloat {
        shape.y(81.5, notchHeight: notchHeight) + CGFloat(line) * detailLineHeight
    }

    /// The buttons: capsules 35 tall at y 113. Later 128 wide at x 35, Install
    /// 128 wide at x 173 — on the reference, right 35.
    static let buttonHeight: CGFloat = 35
    static let laterWidth: CGFloat = 128
    static let installWidth: CGFloat = 128
    static let buttonsRight: CGFloat = 336 - 173 - 128
    static let buttonTitleSize: CGFloat = 14
    /// Later's capsule, grey 0.22; Install's is solid blue
    /// (`Theme.updateInstallFill`) with white type, so the default action
    /// stands apart (it was blue 0.22, as Later's).
    static let buttonFillOpacity: Double = 0.22
    static let defaultFillOpacity: Double = 1

    static func laterFrame(notchHeight: CGFloat) -> CGRect {
        CGRect(x: shape.x(35), y: shape.y(113, notchHeight: notchHeight), width: laterWidth, height: buttonHeight)
    }

    static func installFrame(islandWidth: CGFloat, notchHeight: CGFloat) -> CGRect {
        CGRect(
            x: islandWidth - shape.trailing(buttonsRight) - installWidth, y: shape.y(113, notchHeight: notchHeight),
            width: installWidth, height: buttonHeight
        )
    }

    /// While the install runs the buttons give way to its progress in place
    /// (canvas boards AlertUpdateDownloading and AlertUpdateInstalling): a 6 pt
    /// bar from Later's left edge to Install's right edge, at y 127, 3 pt
    /// above the line through the buttons' middle (130.5) as the boards draw
    /// it. The outline does not change size, so nothing jumps under the
    /// pointer.
    static let progressHeight: CGFloat = 6
    static let progressTop: CGFloat = 127
    static let progressTrackOpacity: Double = 0.18

    static func progressFrame(islandWidth: CGFloat, notchHeight: CGFloat) -> CGRect {
        let later = laterFrame(notchHeight: notchHeight)
        let install = installFrame(islandWidth: islandWidth, notchHeight: notchHeight)
        return CGRect(
            x: later.minX, y: shape.y(progressTop, notchHeight: notchHeight),
            width: install.maxX - later.minX, height: progressHeight
        )
    }

    /// The text block when it must flow (canvas board AlertUpdateRu): in
    /// Russian the title and the line under it do not fit one line each
    /// beside the glyph, and a longer version number wraps the English title
    /// too. The block is 70 pt tall from y 40, centred on the glyph; the title
    /// may take two lines at 17 pt leading, the line under it two at 13 pt,
    /// 4 pt apart — two and two take 64. Otherwise the words keep the fixed
    /// baselines above.
    static let flowTop: CGFloat = 40
    static let flowHeight: CGFloat = 70
    static let flowTitleLeading: CGFloat = 17
    static let flowDetailLeading: CGFloat = 13
    static let flowGap: CGFloat = 4
    static let flowTitleLines = 2
    static let flowDetailLines = 2

    static func flowFrame(islandWidth: CGFloat, notchHeight: CGFloat) -> CGRect {
        CGRect(
            x: textLeading, y: shape.y(flowTop, notchHeight: notchHeight),
            width: textWidth(islandWidth: islandWidth), height: flowHeight
        )
    }
}
