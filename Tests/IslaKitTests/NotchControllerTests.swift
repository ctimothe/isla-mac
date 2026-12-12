import XCTest
@testable import IslaKit

final class NotchControllerTests: XCTestCase {
    /// The Edit Lyrics sheet holds the panel open. The pointer watcher counted
    /// drags, menus and held presses as reasons to stay, but not a sheet, so
    /// moving down to the editor's lower fields left the hover rect and folded
    /// the panel, unsaved edits and all (G-012).
    func testAnAttachedSheetHoldsThePanelOpen() {
        XCTAssertTrue(NotchController.holdsOpen(
            receivingDrag: false, draggingOut: false, menuOpen: false, pressHeld: false, sheetAttached: true
        ))
        XCTAssertFalse(NotchController.holdsOpen(
            receivingDrag: false, draggingOut: false, menuOpen: false, pressHeld: false, sheetAttached: false
        ), "and nothing at all holds nothing")
        for reason in 0..<4 {
            XCTAssertTrue(NotchController.holdsOpen(
                receivingDrag: reason == 0, draggingOut: reason == 1, menuOpen: reason == 2,
                pressHeld: reason == 3, sheetAttached: false
            ), "the reasons that held it before still do")
        }
    }
}

/// The rects the controller cuts for an open panel follow the body as it grows
/// and shrinks (spec §19.6–§19.8), and shrink only once the body has stopped
/// moving (review 2026-10-15: a 0.4 s hole where clicks on the still-drawn
/// lower part went to the app beneath, and a pointer resting there folded the
/// panel). The body changes size when the surface does — Tools is 480 × 204 and
/// Settings `bw` × 400 — which is what Expand and Collapse used to do.
@MainActor
final class NotchControllerRectTests: XCTestCase {
    private func rig() throws -> (NotchController, NotchViewModel, NotchRootView) {
        let vm = NotchViewModel(geometry: try LabGeometry.make(), stores: NotchStores())
        let root = NotchRootView(frame: CGRect(origin: .zero, size: vm.geometry.windowSize))
        let controller = NotchController()
        controller.attachForTesting(viewModel: vm, rootView: root)
        vm.isOpen = true
        vm.open(.player)
        return (controller, vm, root)
    }

    /// Folding the panel gives the keyboard back, whatever surface held it.
    /// Since R8 removed Clipboard's search toggle, `setOpen(false)` is the one
    /// place that does it on a close (R8 review), so it is held here through
    /// ⌃⌥⌘I's route, the command that closes an open panel.
    func testClosingThePanelGivesTheKeyboardBack() throws {
        let (controller, vm, _) = try rig()
        for surface in [NotchViewModel.Surface.clipboard, .translate] {
            vm.isOpen = true
            vm.open(surface)
            XCTAssertTrue(vm.wantsKeyboard, "\(surface)")
            controller.toggle()
            XCTAssertFalse(vm.wantsKeyboard, "closing on \(surface) gives the keyboard back")
        }
    }

    /// ⌃⌥⌘V opens Clipboard with the keyboard, pinned like every command,
    /// from any surface; pressed again on Clipboard it closes and gives the
    /// keyboard back (spec §19.8). Over the lock it opens nothing.
    func testTheClipboardKeyIsTheWholeRoundTrip() throws {
        let (controller, vm, _) = try rig()
        vm.isOpen = false
        controller.toggleClipboard()
        XCTAssertTrue(vm.isOpen)
        XCTAssertEqual(vm.presented, .clipboard)
        XCTAssertTrue(vm.wantsKeyboard)
        XCTAssertTrue(vm.isPinnedOpen, "the hand that asked is on the keyboard")

        vm.open(.tray)
        controller.toggleClipboard()
        XCTAssertEqual(vm.presented, .clipboard, "from another surface it goes to Clipboard rather than closing")

        controller.toggleClipboard()
        // The keyboard goes at once and the fold one main-queue pass later
        // (`setOpen(false)`), so the fold is read after that pass. Asserted
        // straight away it saw the panel still open, and the lock half below
        // then closed that panel instead of refusing (gate run, 2026-10-18).
        XCTAssertFalse(vm.wantsKeyboard, "the keyboard goes back in the same pass")
        drainMain()
        XCTAssertFalse(vm.isOpen, "pressed again on Clipboard it closes")

        vm.isLockedPresentation = true
        controller.toggleClipboard()
        XCTAssertFalse(vm.isOpen, "nothing opens over the lock")
        XCTAssertEqual(vm.lockedHoverNudges, 1, "the refusal is the island's shake")
    }

    /// ⌃⌥⌘T used to read the clipboard itself and hand the string over: read
    /// before the lock's refusal, and a read macOS refused arrived as "no
    /// text". The read now comes after the open is admitted, the Paste
    /// button's way.
    func testTheTranslateKeyReadsTheClipboardOnlyOnceAdmittedAndSaysWhenRefused() throws {
        let (controller, vm, _) = try rig()
        let board = NSPasteboard(name: NSPasteboard.Name("NotchControllerTests.\(UUID().uuidString)"))
        defer { board.releaseGlobally() }
        vm.translator.pasteboard = board
        vm.translator.pasteboardAccessOverride = { .allowed }
        board.clearContents()
        board.setString("Good morning", forType: .string)

        controller.translateClipboardCommanded()
        XCTAssertEqual(vm.presented, .translate)
        XCTAssertEqual(vm.translator.input, "Good morning")

        // Refused by macOS: said as a refusal, and the field keeps its text.
        vm.translator.pasteboardAccessOverride = { .denied }
        board.clearContents()
        controller.translateClipboardCommanded()
        XCTAssertEqual(vm.translator.notice, Translator.pasteRefusedSentence)
        XCTAssertEqual(vm.translator.input, "Good morning")

        // Over the lock nothing is read at all.
        vm.translator.pasteboardAccessOverride = { .allowed }
        board.setString("a secret", forType: .string)
        vm.isLockedPresentation = true
        var reads = 0
        vm.translator.pasteboardAccessOverride = { reads += 1; return .allowed }
        controller.translateClipboardCommanded()
        XCTAssertEqual(reads, 0, "refused before the clipboard is touched")
        XCTAssertEqual(vm.translator.input, "Good morning")
    }

    /// Lets the deferred half of a close land.
    private func drainMain() {
        let drained = expectation(description: "main queue drained")
        DispatchQueue.main.async { drained.fulfill() }
        wait(for: [drained], timeout: 2)
    }

    /// The active rect and the close rect a body of `size` should get.
    private func expected(_ vm: NotchViewModel, size: CGSize) -> (active: CGSize, close: CGSize) {
        let slack = vm.openTopRadius
        let active = NotchRootView.reachingTopEdge(
            vm.geometry.contentRect(for: size).insetBy(dx: -slack, dy: 0),
            windowHeight: vm.geometry.windowSize.height
        )
        return (active.size, vm.geometry.hoverRect(for: size).size)
    }

    private func bodySize(_ vm: NotchViewModel, _ surface: NotchViewModel.Surface) -> CGSize {
        // As full as the page is: an empty Shelf or Clipboard is the short
        // empty pattern, and the reach is cut over what is drawn.
        SurfaceLayout.bodySize(for: surface, bodyWidth: vm.geometry.expandedSize.width, notch: vm.geometry.notchSize,
                               fill: vm.pageFill(of: surface))
    }

    func testTheOpenRectsFollowASurfaceChangeAtOnceAndShrinkOnceTheBodyHasSettled() throws {
        let (controller, vm, root) = try rig()
        let player = bodySize(vm, .player)
        let settings = bodySize(vm, .settings)
        XCTAssertLessThan(player.height, settings.height, "the two surfaces differ in height")
        controller.refreshOpenRects(bodySettled: true)
        XCTAssertEqual(vm.openBodySize, player)
        XCTAssertEqual(root.activeRect.size, expected(vm, size: player).active, "open at the player")
        XCTAssertEqual(controller.pointer.closeRect.size, expected(vm, size: player).close)

        // Settings, the taller: the rects reach it on the turn the surface changes.
        vm.open(.settings)
        XCTAssertEqual(vm.openBodySize, settings)
        controller.refreshOpenRects()
        XCTAssertEqual(root.activeRect.size, expected(vm, size: settings).active, "growing is immediate")
        XCTAssertEqual(controller.pointer.closeRect.size, expected(vm, size: settings).close)

        // Back to the player: the body springs for 0.5 s, and the rects keep Settings'
        // size meanwhile.
        vm.open(.player)
        controller.refreshOpenRects()
        XCTAssertEqual(root.activeRect.size, expected(vm, size: settings).active,
                       "the still-drawn lower half keeps its clicks, and the pointer on it its panel")
        XCTAssertEqual(controller.pointer.closeRect.size, expected(vm, size: settings).close)

        // …and the player's once it has stopped.
        controller.refreshOpenRects(bodySettled: true)
        XCTAssertEqual(root.activeRect.size, expected(vm, size: player).active)
        XCTAssertEqual(controller.pointer.closeRect.size, expected(vm, size: player).close)
    }

    /// A swipe (§19.16) cuts the clickable region once, over every page it
    /// can reach, as it begins, and back to the page's own the moment it is at
    /// rest: the outline the fingers draw is never outside it, and nothing is
    /// held after it has stopped.
    func testASwipeCutsTheRectsOverItsReachAndBackAtRest() throws {
        let (controller, vm, root) = try rig()
        let clock = ManualPageClock()
        vm.pageTravel.clock = clock
        controller.refreshOpenRects(bodySettled: true)
        let player = bodySize(vm, .player), tray = bodySize(vm, .tray)
        XCTAssertFalse(vm.pageScroll(PageScroll(deltaX: 0, deltaY: 0, phase: .began), over: true))
        XCTAssertTrue(vm.pageScroll(PageScroll(deltaX: -12, deltaY: 0, phase: .changed), over: true))
        drainMain()
        let reach = CGSize(width: max(player.width, tray.width), height: max(player.height, tray.height))
        XCTAssertEqual(root.activeRect.size, expected(vm, size: reach).active, "Music and the Shelf, together")
        XCTAssertEqual(controller.pointer.closeRect.size, expected(vm, size: reach).close)

        XCTAssertTrue(vm.pageScroll(PageScroll(deltaX: -400, deltaY: 0, phase: .changed), over: true))
        XCTAssertTrue(vm.pageScroll(PageScroll(deltaX: 0, deltaY: 0, phase: .ended, time: 5), over: true))
        for _ in 0..<600 where clock.isRunning { clock.advance(1.0 / 120) }
        drainMain()
        XCTAssertEqual(vm.presented, .tray)
        XCTAssertEqual(root.activeRect.size, expected(vm, size: tray).active, "the tray's own, at once")
        XCTAssertEqual(controller.pointer.closeRect.size, expected(vm, size: tray).close)
    }

    /// A swipe that catches a dot's travel can reach further than the dot's
    /// two pages: the clickable region is cut again over the new reach, not
    /// only when a travel starts and ends (R8b review F4).
    func testASwipeCatchingADotsTravelRecutsOverItsReach() throws {
        let (controller, vm, root) = try rig()
        let clock = ManualPageClock()
        vm.pageTravel.clock = clock
        controller.refreshOpenRects(bodySettled: true)
        vm.travel(to: .tray, reduceMotion: false)
        drainMain()
        for _ in 0..<30 { clock.advance(1.0 / 120) }
        XCTAssertGreaterThan(try XCTUnwrap(vm.pageTravel.leg?.position), 0.5, "past half way to the Shelf")
        XCTAssertFalse(vm.pageScroll(PageScroll(deltaX: 0, deltaY: 0, phase: .began), over: true))
        XCTAssertTrue(vm.pageScroll(PageScroll(deltaX: -12, deltaY: 0, phase: .changed), over: true))
        drainMain()
        let reach = [NotchViewModel.Surface.player, .tray, .clipboard].map { bodySize(vm, $0) }.reduce(CGSize.zero) {
            CGSize(width: max($0.width, $1.width), height: max($0.height, $1.height))
        }
        XCTAssertEqual(root.activeRect.size, expected(vm, size: reach).active, "Music, the Shelf and Clipboard")
    }

    /// The shrink arrives on its own after the spring, and a newer change in
    /// the meantime outdates it.
    func testTheShrinkIsScheduledForTheEndOfTheSpringAndOutdatedByANewerRefresh() async throws {
        let (controller, vm, root) = try rig()
        let player = bodySize(vm, .player)
        let settings = bodySize(vm, .settings)
        vm.open(.settings)
        controller.refreshOpenRects()
        vm.open(.player)
        controller.refreshOpenRects()
        XCTAssertEqual(root.activeRect.size, expected(vm, size: settings).active)
        try await Task.sleep(for: .seconds(Theme.expandSettle + 0.25))
        XCTAssertEqual(root.activeRect.size, expected(vm, size: player).active, "the pass after the spring shrank it")

        vm.open(.settings)
        controller.refreshOpenRects()
        vm.open(.player)
        controller.refreshOpenRects()
        vm.open(.settings)
        controller.refreshOpenRects()
        try await Task.sleep(for: .seconds(Theme.expandSettle + 0.25))
        XCTAssertEqual(root.activeRect.size, expected(vm, size: settings).active,
                       "a pass scheduled before the person went back to Settings must not cut a body that is tall")
    }

    /// Width and height each follow the rule on their own: the stage turning
    /// into the player narrows the shape by two hundred points as well.
    func testTheRuleHoldsForWidthAndHeightTogether() {
        let wide = CGSize(width: 620, height: 204)
        let narrow = CGSize(width: 357, height: 400)
        XCTAssertEqual(NotchController.openRectSize(applied: wide, target: narrow, bodySettled: false), CGSize(width: 620, height: 400),
                       "the height grows now, the width waits")
        XCTAssertEqual(NotchController.openRectSize(applied: wide, target: narrow, bodySettled: true), narrow)
        XCTAssertEqual(NotchController.openRectSize(applied: nil, target: narrow, bodySettled: false), narrow)
    }

    func testTheRuleInIsolation() {
        XCTAssertEqual(NotchController.openRectHeight(applied: nil, target: 208, bodySettled: false), 208)
        XCTAssertEqual(NotchController.openRectHeight(applied: 208, target: 400, bodySettled: false), 400, "grow now")
        XCTAssertEqual(NotchController.openRectHeight(applied: 400, target: 208, bodySettled: false), 400, "shrink later")
        XCTAssertEqual(NotchController.openRectHeight(applied: 400, target: 208, bodySettled: true), 208)
        XCTAssertEqual(NotchController.openRectHeight(applied: 400, target: 400, bodySettled: false), 400)
        XCTAssertGreaterThanOrEqual(Theme.expandSettle, Theme.expandResponse, "the spring has stopped by then")
    }

    /// The body shrinks on the outline's spring (spec §19.3), which overshoots
    /// — inward, on a shrink: past its first crossing the shape is smaller than
    /// the body it is going to, so inside the rect cut for it, and the swing
    /// back out is a tenth of a point. Held from the closed form over a
    /// 242 pt fold — the stage's 400 down to the tray's old 158, more than any
    /// surface change makes since the three tools took one size (the stage
    /// down to the player's 214, 186 pt): from the hold on, no drawn point
    /// lies more than half a point outside the smaller rect.
    func testTheShrinkHoldOutlastsTheIslandSpring() {
        let omega = 2 * Double.pi / Theme.islandResponse
        let zeta = Theme.islandDamping
        let damped = omega * (1 - zeta * zeta).squareRoot()
        func progress(_ t: Double) -> Double {
            1 - exp(-zeta * omega * t) * (cos(damped * t) + (zeta * omega / damped) * sin(damped * t))
        }
        let travel = 242.0
        for notchHeight in [CGFloat(24), 32, 38] {
            let heights = NotchViewModel.Surface.allCases.map {
                SurfaceLayout.bodySize(
                    for: $0, bodyWidth: 560, notch: CGSize(width: 185, height: notchHeight)
                ).height
            }
            XCTAssertGreaterThanOrEqual(
                travel, Double(heights.max()! - heights.min()!),
                "the bound covers every fold there is, notch \(notchHeight)"
            )
        }
        for t in stride(from: Theme.expandSettle, through: 3, by: 0.001) {
            // Progress short of 1 is a body still taller than its end.
            let outside = (1 - progress(t)) * travel
            XCTAssertLessThan(outside, 0.5, "at \(t) s the body is \(outside) pt outside its rect")
        }
        XCTAssertLessThan(
            Theme.springRiseTime(response: Theme.islandResponse, damping: zeta, level: 1), Theme.expandSettle,
            "it has crossed its end before the hold ends"
        )
    }

    /// How long a shrink waits for the drawn body (review 2026-10-15).
    func testTheShrinkHoldFollowsTheMotionTheBodyActuallyMakes() {
        XCTAssertEqual(NotchController.shrinkHold(reduceMotion: false, animated: true), Theme.expandSettle)
        XCTAssertEqual(NotchController.shrinkHold(reduceMotion: true, animated: true), Theme.reducedMotionDuration,
                       "the crossfade is 0.24 s, not the spring's 0.5")
        XCTAssertEqual(NotchController.shrinkHold(reduceMotion: false, animated: false), 0)
        XCTAssertEqual(NotchController.shrinkHold(reduceMotion: true, animated: false), 0)
        XCTAssertLessThan(Theme.reducedMotionDuration, Theme.expandSettle)
    }
}
