import CoreGraphics
import Foundation

extension NotchViewModel {
    /// What the open island shows (spec §19.1, §19.6–§19.8, §19.16). It
    /// replaced the five tabs and their rail (§19.11): a click opens what the
    /// island shows, and every other way in names the surface it wants.
    ///
    /// Two of the eight are presented rather than chosen: the drop surface
    /// while files are dragged to the notch (`isDropTargeted`), and the welcome
    /// for one launch (`isShowingWelcome`). Each lies over the surface chosen
    /// underneath, which comes back when it ends; `open(_:)` refuses both.
    ///
    /// Tools, the small grid a click on the bare notch used to open, is
    /// withdrawn (§19.16): with every place one swipe or one dot away, a fourth
    /// road to the same places was noise.
    enum Surface: String, CaseIterable, Identifiable {
        case player, stage, tray, drop, clipboard, translate, settings, welcome
        var id: String { rawValue }

        /// The four pages, in their one order, left to right (§19.16). The
        /// order never changes and no page is ever missing — Music with no
        /// song is the empty player, an empty Shelf says how to fill it — so
        /// a swipe always lands where it landed last time. The stage and
        /// Settings sit a level below a page and are not in the row.
        static let pages: [Surface] = [.player, .tray, .clipboard, .translate]

        /// Where this surface sits in `pages`, or nil for one that is not a page.
        var pageIndex: Int? { Self.pages.firstIndex(of: self) }
        var isPage: Bool { pageIndex != nil }

        /// The name the island's value and the surface's group carry for
        /// VoiceOver.
        var title: String {
            switch self {
            case .player: return localized("Music")
            case .stage: return localized("Lyrics")
            case .tray, .drop: return localized("Shelf")
            case .clipboard: return localized("Clipboard")
            case .translate: return localized("Translate")
            case .settings: return localized("Settings")
            case .welcome: return localized("Welcome")
            }
        }

        /// The glyph its header row leads with, where it has one (§19.8).
        var symbol: String? {
            switch self {
            // Filled, as the Shelf's `tray.full.fill` is: the three outline
            // symbols beside it read as somebody else's icons (owner's review,
            // 2026-10-18).
            case .clipboard: return "list.clipboard.fill"
            case .translate: return "character.bubble.fill"
            case .settings: return "gearshape.fill"
            case .tray: return "tray.full.fill"
            case .player, .stage, .drop, .welcome: return nil
            }
        }

        /// Surfaces with a field that has the keyboard when they open: Translate,
        /// and Clipboard, whose search field types from the first key (§19.8).
        var takesKeyboard: Bool { self == .clipboard || self == .translate }

        /// The shoulder: 24 for the drop surface, 34 for every other surface.
        /// The tray had the drop surface's 24 / 34 while it was a strip; at
        /// the three tools' shared size it takes theirs, so turning between
        /// them changes no corner either (§19.7, amended 2026-10-18).
        var topRadius: CGFloat {
            switch self {
            case .drop: return 24
            default: return 34
            }
        }

        var bottomRadius: CGFloat {
            switch self {
            case .drop: return 34
            default: return 44
            }
        }
    }

    /// What a click on the island does (§19.1's first table).
    enum IslandClick: Equatable {
        /// Opens the surface.
        case open(Surface)
        /// An alert folds, and the island returns to what is live.
        case foldAlert
        /// A timer, a recording or a download answers in place (plan
        /// 2026-11-14): the timer's controls, the app recording, the folder.
        case live(LiveActivity)
        /// Nothing: the update alert is answered by its buttons alone
        /// (§19.1's table), and a click beside them is not an answer.
        case nothing
    }

    /// - Parameter activity: what the island shows.
    /// - Parameter live: the live activity under it, which a folded alert
    ///   gives the island back to.
    /// - Parameter hasTrack: whether there is a song at all, playing or paused.
    /// - Parameter lastPage: the page last shown since launch, which the bare
    ///   notch with no song opens (§19.16).
    nonisolated static func click(
        on activity: IslandActivity, live: IslandActivity, hasTrack: Bool = false, lastPage: Surface = .player
    ) -> IslandClick {
        switch activity {
        case .hud, .confirmation, .ambient: return .foldAlert
        case .update: return .nothing
        case .peek: return .open(.player)
        // A camera alone names no app (CoreMediaIO says only that a camera
        // runs), so there is nothing to bring forward: the click opens the
        // panel as the bare notch's would, rather than doing nothing (Codex
        // review 2026-11-14).
        case .live(.recording(let state)) where state.microphoneApps.isEmpty:
            return .open(openTarget(live: live, hasTrack: hasTrack, lastPage: lastPage))
        case .live(let live): return .live(live)
        case .music, .shelf, .none: return .open(openTarget(live: live, hasTrack: hasTrack, lastPage: lastPage))
        }
    }

    /// What ⌃⌥⌘I, Open on Hover and a click on a live activity open: the
    /// player for the song, the tray for the Shelf, and on the bare notch with
    /// no song the page last shown since launch — Music at launch (§19.16).
    /// That used to be Tools, which is withdrawn; the page somebody was last
    /// on is where they were, so it is where the notch takes them back to.
    ///
    /// A song paused long enough for the island to fold is not live (§19.1),
    /// but it is still a song: the bare notch over it opens the player, paused,
    /// where play is one click away, whatever page was last shown.
    nonisolated static func openTarget(
        live: IslandActivity, hasTrack: Bool = false, lastPage: Surface = .player
    ) -> Surface {
        switch live {
        case .peek, .music: return .player
        case .shelf: return .tray
        case .hud, .confirmation, .ambient, .update, .live, .none: return hasTrack ? .player : (lastPage.isPage ? lastPage : .player)
        }
    }
}

/// Each surface's one size (spec §19.6–§19.8). Positions on the player and the
/// tray are the reference's, measured from the shape's left edge with its
/// shoulders (§19.2), so their bodies are the reference less two shoulders; the
/// summoned surfaces are written in the body's own coordinates and run the
/// panel's width (`bw`). Every height is the reference's at a 38 pt notch, and
/// moves with the notch as the expanded alerts' do, so content keeps its
/// distance from the header row on every Mac. A page is `pageDotsBand` taller
/// than its reference, for the row of dots under it (§19.16); nothing else on
/// it moves.
enum SurfaceLayout {
    static let referenceNotchHeight: CGFloat = 38
    static let playerReference = CGSize(width: 425.4, height: 198)
    static let trayReference = CGSize(width: 433.3, height: 158)
    static let stageHeight: CGFloat = 400
    static let dropHeight: CGFloat = 176
    /// Shelf, Clipboard and Translate share one body: the panel's width and
    /// this height, Clipboard's (§19.16, amended 2026-10-18). Turning between
    /// the three changed the outline's size on every turn — the Shelf was a
    /// 385-wide strip, Translate 32 shorter — and moved the dots under the
    /// pointer; one size moves nothing but the content. Music keeps its own
    /// measured shape.
    static let toolPageHeight: CGFloat = 300
    static let clipboardHeight: CGFloat = toolPageHeight
    static let translateHeight: CGFloat = toolPageHeight
    static let settingsHeight: CGFloat = 400
    /// §19.2: an expanded shape is never narrower than the notch plus 20.
    static let widthPastTheNotch: CGFloat = 20
    /// The band under every page that holds its dots (§19.16). Added to the
    /// page rather than squeezed out of it: the player and the tray are
    /// measured shapes, and Clipboard's last row and Translate's cards would
    /// otherwise sit on the dots.
    static let pageDotsBand: CGFloat = 16

    /// How much of its height a page uses (spec §19.7, §19.8). The Shelf and
    /// Clipboard are the two pages that can be empty, and an empty one is not
    /// a smaller list: it is the one pattern of glyph, title and line
    /// (`EmptyPage`), which drawn in the 316 pt panel of a full list floated
    /// in a hall with nothing around it. The window is still cut once for the
    /// tallest body and never resized; only the outline and the rects follow
    /// this, as they follow the surface.
    enum PageFill: Equatable {
        /// The page's own height: the list, the grid, the cards.
        case full
        /// The empty pattern: 196 tall in all, dots included.
        case empty
        /// The empty pattern with its one action under the line (Turn On,
        /// Open Privacy Settings): 212 tall in all.
        case emptyWithAction
    }

    /// The panel's whole height with the empty pattern, and with an action
    /// under it, at a 38 pt notch (boards `PanelShelfEmpty`, `PanelClipboardOff`).
    static let emptyPageHeight: CGFloat = 196
    static let emptyActionPageHeight: CGFloat = 212

    /// The content under the header row and over the dots' band in each, on
    /// any notch: the heights less the reference notch and the band.
    static let emptyPageContentHeight: CGFloat = emptyPageHeight - referenceNotchHeight - pageDotsBand
    static let emptyActionPageContentHeight: CGFloat = emptyActionPageHeight - referenceNotchHeight - pageDotsBand

    /// The band's share of `surface`'s height: the band on a page, nothing
    /// anywhere else.
    static func dotsBand(for surface: NotchViewModel.Surface) -> CGFloat {
        surface.isPage ? pageDotsBand : 0
    }

    /// A reference y at a 38 pt notch, on this notch.
    static func y(_ spec: CGFloat, notchHeight: CGFloat) -> CGFloat {
        spec - referenceNotchHeight + notchHeight
    }

    /// A reference frame, in the content's own coordinates: the content starts
    /// under the header row, so every y below it is the reference's less 38 on
    /// any notch, and x is the body's own — there is no rail to the left of it
    /// any more.
    static func inContent(_ spec: CGRect) -> CGRect {
        spec.offsetBy(dx: 0, dy: -referenceNotchHeight)
    }

    /// A control in the header row, drawn at `spec`'s size and centred on the
    /// row whatever its height: the reference centres everything on a 38 pt
    /// row (a 26 pt well at y 6, a 16 pt line at 11), and a 32 pt notch keeps
    /// the centring rather than the offset.
    static func headerCentreY(notchHeight: CGFloat) -> CGFloat { notchHeight / 2 }

    /// The gear's left edge: 26 wide, ending 20 from the body's right edge
    /// (§19.8, §19.16).
    static func gearX(bodyWidth: CGFloat) -> CGFloat { bodyWidth - 46 }

    /// The outline between pages (§19.16): at `position` along `pages`, each
    /// page's own size at rest, and the two either side of it mixed by the
    /// travel between them, so the outline's width and height move in step
    /// with the content. A rubber band past an end keeps the end page's size.
    static func travelSize(
        pages: [NotchViewModel.Surface], position: CGFloat, bodyWidth: CGFloat, notch: CGSize,
        fill: (NotchViewModel.Surface) -> PageFill = { _ in .full }
    ) -> CGSize {
        let last = pages.count - 1
        let clamped = min(max(position, 0), CGFloat(last))
        let lower = min(Int(clamped.rounded(.down)), last)
        let leaving = bodySize(for: pages[lower], bodyWidth: bodyWidth, notch: notch, fill: fill(pages[lower]))
        guard lower < last else { return leaving }
        let arriving = bodySize(
            for: pages[lower + 1], bodyWidth: bodyWidth, notch: notch, fill: fill(pages[lower + 1])
        )
        let fraction = clamped - CGFloat(lower)
        return CGSize(
            width: leaving.width + (arriving.width - leaving.width) * fraction,
            height: leaving.height + (arriving.height - leaving.height) * fraction
        )
    }

    /// - Parameter fill: how much of its height the page uses. Only the Shelf
    ///   and Clipboard answer to it; every other surface has the one size.
    static func bodySize(
        for surface: NotchViewModel.Surface, bodyWidth bw: CGFloat, notch: CGSize, fill: PageFill = .full
    ) -> CGSize {
        let h = notch.height
        let floor = notch.width + widthPastTheNotch
        let band = dotsBand(for: surface)
        // The empty pattern's heights are whole-panel numbers (dots band
        // included), moved with the notch like every other height.
        if fill != .full, surface == .tray || surface == .clipboard {
            let total = fill == .empty ? emptyPageHeight : emptyActionPageHeight
            let width = surface == .tray ? max(bw, ShelfLayout.bodyWidth(notchWidth: notch.width)) : bw
            return CGSize(width: width, height: y(total, notchHeight: h))
        }
        switch surface {
        case .player:
            return CGSize(
                width: max(playerReference.width - 2 * surface.topRadius, floor),
                height: y(playerReference.height, notchHeight: h) + band
            )
        case .tray:
            // The header's minimum (`ShelfLayout.bodyWidth(notchWidth:)`) is
            // under the narrowest panel on every notch §19.12 names; kept so a
            // wider notch still cannot run Remove All into it.
            return CGSize(
                width: max(bw, ShelfLayout.bodyWidth(notchWidth: notch.width)),
                height: y(toolPageHeight, notchHeight: h) + band
            )
        case .stage: return CGSize(width: bw, height: y(stageHeight, notchHeight: h))
        case .drop: return CGSize(width: bw, height: y(dropHeight, notchHeight: h))
        case .clipboard: return CGSize(width: bw, height: y(clipboardHeight, notchHeight: h) + band)
        case .translate: return CGSize(width: bw, height: y(translateHeight, notchHeight: h) + band)
        case .settings: return CGSize(width: bw, height: y(settingsHeight, notchHeight: h))
        case .welcome: return CGSize(width: bw, height: NotchMetrics.standardBodyHeight)
        }
    }
}
