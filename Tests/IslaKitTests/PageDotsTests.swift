import XCTest
@testable import IslaKit

/// The row of dots under every page (spec §19.16): where it sits, what each
/// dot answers, how it reads to VoiceOver, and that a dot turns the page
/// without the keyboard.
@MainActor
final class PageDotsTests: XCTestCase {
    typealias Surface = NotchViewModel.Surface

    /// Stores of the suite's own: the default ones read the owner's Shelf
    /// folder and general pasteboard, and a dot to the tray refreshes it.
    private var isolated: ProbeStores!

    override func setUp() {
        super.setUp()
        isolated = ProbeFixtures.isolatedStores()
    }

    override func tearDown() {
        isolated.release()
        isolated = nil
        LabLocalization.use("en")
        super.tearDown()
    }

    // MARK: Where it sits

    /// Four 6 pt dots on a 24 pt pitch, centred on the shape, their centre
    /// 10 above its bottom, on every page at every width and notch.
    func testTheRowSitsUnderEveryPage() {
        for bodyWidth in [CGFloat(480), 560, 620] {
            for notchWidth in [CGFloat(180), 185, 200, 220, 240] {
                for notchHeight in [CGFloat(24), 32, 38] {
                    for page in Surface.pages {
                        let notch = CGSize(width: notchWidth, height: notchHeight)
                        let body = SurfaceLayout.bodySize(for: page, bodyWidth: bodyWidth, notch: notch)
                        let at = "\(page) at \(bodyWidth), notch \(notchWidth) × \(notchHeight)"
                        let centres = PageDotsLayout.centres(bodySize: body)
                        XCTAssertEqual(centres.count, 4, at)
                        for centre in centres {
                            XCTAssertEqual(centre.y, body.height - 10, accuracy: 0.0001, at)
                        }
                        for (left, right) in zip(centres, centres.dropFirst()) {
                            XCTAssertEqual(right.x - left.x, 24, accuracy: 0.0001, at)
                        }
                        XCTAssertEqual((centres[0].x + centres[3].x) / 2, body.width / 2, accuracy: 0.0001, at)
                        // The dots lie in their own band: nothing of a page's
                        // content is under them.
                        let band = body.height - SurfaceLayout.pageDotsBand
                        for dot in centres.map({
                            CGRect(
                                x: $0.x - PageDotsLayout.dotSide / 2, y: $0.y - PageDotsLayout.dotSide / 2,
                                width: PageDotsLayout.dotSide, height: PageDotsLayout.dotSide
                            )
                        }) {
                            XCTAssertEqual(dot.size, CGSize(width: 6, height: 6), at)
                            XCTAssertGreaterThanOrEqual(dot.minY, band, at)
                            XCTAssertLessThanOrEqual(dot.maxY, body.height, at)
                        }
                    }
                }
            }
        }
    }

    /// Each dot answers a 24 × 24 target, centred on it across and holding it
    /// whole; side by side the targets meet, and the row's stays inside the
    /// shape.
    func testEachDotAnswersATwentyFourPointTarget() {
        let body = SurfaceLayout.bodySize(for: .clipboard, bodyWidth: 560, notch: CGSize(width: 185, height: 38))
        let targets = PageDotsLayout.hitFrames(bodySize: body)
        let centres = PageDotsLayout.centres(bodySize: body)
        for (target, centre) in zip(targets, centres) {
            XCTAssertEqual(target.size, CGSize(width: 24, height: 24))
            XCTAssertEqual(target.midX, centre.x, accuracy: 0.0001)
            XCTAssertGreaterThanOrEqual(centre.y - PageDotsLayout.dotSide / 2, target.minY)
            XCTAssertLessThanOrEqual(centre.y + PageDotsLayout.dotSide / 2, target.maxY)
        }
        for (left, right) in zip(targets, targets.dropFirst()) {
            XCTAssertEqual(left.maxX, right.minX, accuracy: 0.0001, "no gap between two targets")
        }
        XCTAssertLessThanOrEqual(PageDotsLayout.rowFrame(bodySize: body).maxY, body.height)
    }

    /// The row is inside the clickable region on every page: the open rects
    /// are cut from the outline, and the row is in the outline.
    func testTheRowIsInsideTheClickableRegion() throws {
        let vm = NotchViewModel(geometry: try LabGeometry.make(), stores: isolated.stores)
        let root = NotchRootView(frame: CGRect(origin: .zero, size: vm.geometry.windowSize))
        let controller = NotchController()
        controller.pointer.buttonsHeld = { false }
        controller.attachForTesting(viewModel: vm, rootView: root)
        vm.isOpen = true
        for page in Surface.pages {
            vm.turnPage(to: page)
            controller.refreshOpenRects(bodySettled: true)
            let body = vm.openBodySize
            let content = vm.geometry.contentRect(for: body)
            let row = PageDotsLayout.rowFrame(bodySize: body)
            // Body coordinates run down from the body's top; the window's run
            // up from its bottom.
            let inWindow = CGRect(
                x: content.minX + row.minX, y: content.maxY - row.maxY, width: row.width, height: row.height
            )
            XCTAssertTrue(root.activeRect.contains(inWindow), "\(page): \(inWindow) in \(root.activeRect)")
        }
    }

    // MARK: How it looks

    func testTheCurrentDotIsBrightestAndTheOthersBrightenUnderThePointer() {
        func opacity(_ index: Int, hovering: Bool) -> Double {
            PageDots.opacity(index: index, current: 1, hovering: hovering, increaseContrast: false)
        }
        XCTAssertEqual(opacity(1, hovering: false), 0.90)
        XCTAssertEqual(opacity(1, hovering: true), 0.90)
        XCTAssertEqual(opacity(0, hovering: false), 0.40)
        XCTAssertEqual(opacity(0, hovering: true), 0.55)
    }

    /// The current dot is the page nearest where the pages are drawn: it
    /// changes half way through a swipe, not when the fingers lift.
    func testTheCurrentDotFollowsTheTravel() {
        let strip = PageStrip(pages: Surface.pages, widths: [492, 413, 560, 560])
        func leg(_ position: CGFloat) -> PageTravel.Leg { PageTravel.Leg(strip: strip, position: position, reach: 0...2) }
        XCTAssertEqual(PageDots.current(leg: nil, presented: .clipboard), 2)
        XCTAssertEqual(PageDots.current(leg: leg(1.4), presented: .player), 1)
        XCTAssertEqual(PageDots.current(leg: leg(1.6), presented: .player), 2)
        XCTAssertEqual(PageDots.current(leg: leg(-0.2), presented: .player), 0)
        let jump = PageTravel.Leg(
            strip: PageStrip(pages: [.player, .translate], widths: [492, 560]), position: 0.7, reach: 0...1
        )
        XCTAssertEqual(PageDots.current(leg: jump, presented: .translate), 3, "a jump's page, by its place in the row")
    }

    func testEachDotIsNamedForItsPage() {
        XCTAssertEqual(Surface.pages.map(PageDots.tooltip(for:)), ["Music", "Shelf", "Clipboard", "Translate"])
        LabLocalization.use("ru")
        XCTAssertEqual(Surface.pages.map(PageDots.tooltip(for:)), ["Музыка", "Полка", "Буфер обмена", "Перевод"])
    }

    // MARK: VoiceOver

    func testTheRowReadsAsOneAdjustableValue() {
        XCTAssertEqual(PageDots.accessibilityValue(current: 1), "Page 2 of 4, Shelf")
        XCTAssertEqual(PageDots.accessibilityLabel(), "Pages")
        LabLocalization.use("ru")
        XCTAssertEqual(PageDots.accessibilityValue(current: 3), "Страница 4 из 4, Перевод")
        XCTAssertEqual(PageDots.accessibilityLabel(), "Страницы")
    }

    /// VoiceOver finds the row after the page's own content, as one
    /// adjustable element, and its increment turns the page.
    func testVoiceOverReadsTheRowAfterThePageAndAdjustsIt() async throws {
        let isolated = ProbeFixtures.isolatedStores()
        defer { isolated.release() }
        let vm = NotchViewModel(geometry: try LabGeometry.make(), stores: isolated.stores)
        vm.pageTravel.clock = ManualPageClock()
        vm.isOpen = true
        vm.open(.tray)
        let size = CGSize(width: VisualLab.windowSize.width, height: vm.geometry.windowSize.height)
        let root = await AXProbe.tree(of: NotchContentView(vm: vm).defaultAppStorage(isolated.suite), size: size)
        let nodes = root.flattened
        let row = try XCTUnwrap(nodes.firstIndex { $0.label == "Pages" }, root.dump)
        XCTAssertEqual(nodes[row].role, "AXSlider", "what macOS knows as adjustable")
        // A slider's AXValue is its number; what VoiceOver says is the value's
        // description.
        let spoken = nodes[row].element.value(forKey: "accessibilityValueDescription") as? String
        XCTAssertEqual(spoken, "Page 2 of 4, Shelf", root.dump)
        XCTAssertTrue(nodes[row].actionNames.contains("AXIncrement"), root.dump)
        XCTAssertTrue(nodes[row].actionNames.contains("AXDecrement"), root.dump)
        let page = try XCTUnwrap(nodes.firstIndex { $0.label == "Shelf" }, root.dump)
        XCTAssertLessThan(page, row, "the page reads first")
        _ = nodes[row].element.perform(NSSelectorFromString("accessibilityPerformIncrement"))
        XCTAssertEqual(vm.surface, .clipboard)
        XCTAssertFalse(vm.wantsKeyboard)

        // Read straight after the increment, before the pages have moved: the
        // value is the page chosen, not the one the slide has not yet left —
        // VoiceOver says the value as soon as the action returns (R8b review P4).
        let after = await AXProbe.tree(of: NotchContentView(vm: vm).defaultAppStorage(isolated.suite), size: size)
        let slider = try XCTUnwrap(after.flattened.first { $0.label == "Pages" }, after.dump)
        XCTAssertEqual(
            slider.element.value(forKey: "accessibilityValueDescription") as? String, "Page 3 of 4, Clipboard", after.dump
        )
    }

    /// R8b-H5's other half, through the element VoiceOver finds: its decrement
    /// and increment turn one page each and stop at the ends — nothing left of
    /// Music, nothing right of Translate — and the value VoiceOver reads after
    /// each is the page it reached. (Opened onto Translate by VoiceOver and
    /// moving into the editor taking the keyboard needs the real screen reader.)
    func testTheAdjustableRowTurnsOnePageAndStopsAtBothEndsThroughVoiceOver() async throws {
        let isolated = ProbeFixtures.isolatedStores()
        defer { isolated.release() }
        let vm = NotchViewModel(geometry: try LabGeometry.make(), stores: isolated.stores)
        vm.pageTravel.clock = ManualPageClock()
        vm.isOpen = true
        vm.open(.player)
        let size = CGSize(width: VisualLab.windowSize.width, height: vm.geometry.windowSize.height)

        func slider() async throws -> AXNode {
            let root = await AXProbe.tree(of: NotchContentView(vm: vm).defaultAppStorage(isolated.suite), size: size)
            return try XCTUnwrap(root.flattened.first { $0.label == "Pages" }, root.dump)
        }
        func spoken(_ node: AXNode) -> String? {
            node.element.value(forKey: "accessibilityValueDescription") as? String
        }
        func adjust(_ selector: String) async throws -> String? {
            let node = try await slider()
            _ = node.element.perform(NSSelectorFromString(selector))
            return spoken(try await slider())
        }

        let first = try await slider()
        XCTAssertEqual(spoken(first), "Page 1 of 4, Music")
        var reads: [String?] = []
        reads.append(try await adjust("accessibilityPerformDecrement"))
        XCTAssertEqual(vm.surface, .player, "nothing left of Music")
        for _ in 0..<5 { reads.append(try await adjust("accessibilityPerformIncrement")) }
        XCTAssertEqual(vm.surface, .translate, "and nothing right of Translate")
        reads.append(try await adjust("accessibilityPerformDecrement"))
        XCTAssertEqual(vm.surface, .clipboard)
        XCTAssertEqual(reads, [
            "Page 1 of 4, Music",
            "Page 2 of 4, Shelf", "Page 3 of 4, Clipboard", "Page 4 of 4, Translate",
            "Page 4 of 4, Translate", "Page 4 of 4, Translate",
            "Page 3 of 4, Clipboard",
        ], "what VoiceOver reads after each")
        XCTAssertFalse(vm.wantsKeyboard, "a page turned by VoiceOver does not take the keyboard")
    }

    /// The stage with no song is drawn as the empty player, so Music's dot is
    /// the current one there and does nothing. It used to travel a strip of
    /// two Music pages — two panes under one identity, and the player sliding
    /// in from one width to the left for nothing (R8b review F3).
    func testMusicsDotOnTheStageWithNoSongDoesNothing() throws {
        let clock = ManualPageClock()
        let vm = try openModel(on: .stage, clock: clock)
        XCTAssertEqual(vm.presented, .player)
        vm.travel(to: .player, reduceMotion: false)
        XCTAssertNil(vm.pageTravel.leg)
        XCTAssertFalse(clock.isRunning)
    }

    // MARK: Turning by a dot

    private func openModel(on page: Surface, clock: ManualPageClock) throws -> NotchViewModel {
        let vm = NotchViewModel(geometry: try LabGeometry.make(), stores: isolated.stores)
        vm.pageTravel.clock = clock
        vm.isOpen = true
        vm.open(page)
        return vm
    }

    /// A dot turns the page at once, on the island's spring, and never takes
    /// the keyboard; leaving a page that had it gives it back.
    func testADotTurnsThePageWithoutTheKeyboard() throws {
        let clock = ManualPageClock()
        let vm = try openModel(on: .clipboard, clock: clock)
        XCTAssertTrue(vm.wantsKeyboard, "⌃⌥⌘V's Clipboard has it")
        vm.travel(to: .translate, reduceMotion: false)
        XCTAssertEqual(vm.surface, .translate)
        XCTAssertFalse(vm.wantsKeyboard)
        XCTAssertEqual(vm.travellingLeg?.mounted, [.clipboard], "it starts where it was")
        XCTAssertTrue(clock.isRunning)
        clock.advance(0.1)
        XCTAssertEqual(vm.travellingLeg?.mounted, [.clipboard, .translate])
        for _ in 0..<600 where clock.isRunning { clock.advance(1.0 / 120) }
        XCTAssertNil(vm.pageTravel.leg)
        XCTAssertEqual(vm.presented, .translate)
    }

    /// A dot two or three pages along travels straight there: only the page
    /// it leaves and the one it reaches are drawn on the way, and the outline
    /// moves between their two sizes alone.
    func testAFarDotTravelsStraightThere() throws {
        let clock = ManualPageClock()
        let vm = try openModel(on: .player, clock: clock)
        vm.travel(to: .translate, reduceMotion: false)
        clock.advance(0.1)
        XCTAssertEqual(vm.travellingLeg?.mounted, [.player, .translate])
        XCTAssertEqual(vm.travellingLeg?.reachable, [.player, .translate])
        let player = vm.openSize(of: .player), translate = vm.openSize(of: .translate)
        XCTAssertEqual(
            vm.openBodySize,
            CGSize(width: max(player.width, translate.width), height: max(player.height, translate.height))
        )
    }

    /// Under Reduce Motion nothing slides: the page is replaced in place, the
    /// crossfade every pane swap has.
    func testUnderReduceMotionADotCrossfades() throws {
        let clock = ManualPageClock()
        let vm = try openModel(on: .player, clock: clock)
        vm.travel(to: .tray, reduceMotion: true)
        XCTAssertEqual(vm.surface, .tray)
        XCTAssertNil(vm.pageTravel.leg)
        XCTAssertFalse(clock.isRunning)
    }

    /// The current page's own dot, and a dot pressed with nothing but a page
    /// under it, do nothing.
    func testTheCurrentDotAndAnythingButAPageDoNothing() throws {
        let clock = ManualPageClock()
        let vm = try openModel(on: .tray, clock: clock)
        vm.travel(to: .tray, reduceMotion: false)
        XCTAssertNil(vm.pageTravel.leg)
        vm.open(.settings)
        vm.travel(to: .player, reduceMotion: false)
        XCTAssertEqual(vm.surface, .settings, "Settings has no dots")
    }

    /// VoiceOver's increment and decrement turn one page, and stop at the ends.
    func testIncrementAndDecrementTurnOnePage() throws {
        let clock = ManualPageClock()
        let vm = try openModel(on: .player, clock: clock)
        vm.adjustPage(by: 1, reduceMotion: false)
        XCTAssertEqual(vm.surface, .tray)
        vm.adjustPage(by: -1, reduceMotion: false)
        XCTAssertEqual(vm.surface, .player)
        vm.adjustPage(by: -1, reduceMotion: false)
        XCTAssertEqual(vm.surface, .player, "nothing left of Music")
        XCTAssertFalse(vm.wantsKeyboard)
    }

    /// A dot pressed while a swipe's page is still settling re-aims it from
    /// where it is on screen, at the speed it had, rather than snapping.
    func testADotDuringASettleReAimsFromTheScreen() throws {
        let clock = ManualPageClock()
        let vm = try openModel(on: .player, clock: clock)
        vm.travel(to: .tray, reduceMotion: false)
        clock.advance(0.06)
        let onScreen = try XCTUnwrap(vm.pageTravel.leg?.position)
        vm.travel(to: .clipboard, reduceMotion: false)
        XCTAssertEqual(try XCTUnwrap(vm.pageTravel.leg?.position), onScreen, accuracy: 0.0001)
        XCTAssertEqual(vm.surface, .clipboard)
        for _ in 0..<600 where clock.isRunning { clock.advance(1.0 / 120) }
        XCTAssertNil(vm.pageTravel.leg)
    }

    /// A second dot during a straight leg, for a page beyond the leg's far
    /// end, carries the pages on from where they are on screen at the speed
    /// they have: the same two pages in the same places, the outline the size
    /// it was, the new page added past the end it lies beyond. Ending the
    /// first leg put the outline at the first dot's page in one frame, on the
    /// ordinary double press across the row (R8b review F5).
    func testASecondDotBeyondAStraightLegCarriesThePagesOn() throws {
        let clock = ManualPageClock()
        let vm = try openModel(on: .player, clock: clock)
        vm.travel(to: .clipboard, reduceMotion: false)
        clock.advance(0.06 - 1.0 / 120)
        let ahead = try frame(vm)
        clock.advance(1.0 / 120)
        let before = try XCTUnwrap(vm.travellingLeg)
        let drawn = vm.drawnOpenBodySize
        let speed = try XCTUnwrap(vm.pageTravel.settle?.velocity(at: clock.now))
        func x(of page: Surface, on leg: PageTravel.Leg) throws -> CGFloat {
            let index = try XCTUnwrap(leg.strip.pages.firstIndex(of: page))
            return leg.strip.x(ofPage: index, at: leg.position, outlineWidth: drawn.width)
        }

        vm.travel(to: .translate, reduceMotion: false)
        XCTAssertEqual(vm.surface, .translate)
        let after = try XCTUnwrap(vm.travellingLeg)
        XCTAssertEqual(after.strip.pages, [.player, .clipboard, .translate])
        XCTAssertEqual(after.mounted, before.mounted, "the same two pages on screen")
        for page in before.mounted {
            XCTAssertEqual(try x(of: page, on: after), try x(of: page, on: before), accuracy: 0.0001, "\(page) where it was")
        }
        XCTAssertEqual(vm.drawnOpenBodySize.width, drawn.width, accuracy: 0.0001)
        XCTAssertEqual(vm.drawnOpenBodySize.height, drawn.height, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(vm.pageTravel.settle?.velocity(at: clock.now)), speed, accuracy: 0.0001)
        XCTAssertTrue(after.reachable.contains(.translate), "the clickable region covers the page it is going to")
        try settleWatching(vm, clock, before: ahead)
        XCTAssertEqual(vm.presented, .translate)
    }

    /// A second dot for a page that lies between a straight leg's two pages
    /// in the row: it cannot join at either end without arriving from the
    /// wrong side of a neighbour, so the pages go on to one of the two and,
    /// as that one reaches its place — every other page wholly out of sight —
    /// set off for the new page from its own side, on a strip of those two
    /// alone. Nothing jumps and the row never bends (R8b re-review N2, P2).
    /// Which of the two: the one the pages are heading for, by where their
    /// speed would carry them, so they turn once rather than twice (P6).
    func testASecondDotBetweenAStraightLegsPagesGoesByTheOneTheyAreHeadingFor() throws {
        let clock = ManualPageClock()
        let vm = try openModel(on: .player, clock: clock)
        vm.travel(to: .translate, reduceMotion: false)
        clock.advance(0.06 - 1.0 / 120)
        let before = try frame(vm)
        clock.advance(1.0 / 120)
        XCTAssertLessThan(try XCTUnwrap(vm.travellingLeg?.position), 0.5, "still nearer Music, but heading away")
        vm.travel(to: .tray, reduceMotion: false)
        XCTAssertEqual(vm.surface, .tray)
        let strips = try settleWatching(vm, clock, before: before)
        XCTAssertEqual(strips, [[.player, .translate], [.tray, .translate]], "on to Translate, then the Shelf from its left")
        XCTAssertEqual(vm.presented, .tray)

        let unmoved = try openModel(on: .player, clock: clock)
        unmoved.travel(to: .translate, reduceMotion: false)
        unmoved.travel(to: .tray, reduceMotion: false)
        XCTAssertEqual(try settleWatching(unmoved, clock), [[.player, .translate], [.player, .tray]], "not yet moving: from Music")
    }

    /// The hand-off at a page inside the row: on a strip of the whole row,
    /// the pages' overshoot past it showed the page beyond for a few frames,
    /// on the far side from where they were going (R8b re-review P2).
    func testTheHandOffAtAPageInsideTheRowShowsNothingBeyondIt() throws {
        let clock = ManualPageClock()
        let vm = try openModel(on: .player, clock: clock)
        vm.travel(to: .clipboard, reduceMotion: false)
        var ahead = try frame(vm)
        while (vm.travellingLeg?.position ?? 1) < 0.97 {
            ahead = try frame(vm)
            clock.advance(1.0 / 120)
        }
        vm.travel(to: .tray, reduceMotion: false)
        let strips = try settleWatching(vm, clock, before: ahead)
        XCTAssertEqual(strips, [[.player, .clipboard], [.tray, .clipboard]])
        XCTAssertEqual(vm.presented, .tray)
    }

    /// A dot pressed while two fingers hold a straight leg past its far end:
    /// the pages come back from the rubber band to that end and set off from
    /// there, rather than reading the band as a way toward the new page —
    /// which drew it in where there had been nothing (R8b re-review N3).
    func testADotOffAStretchedLegComesBackFromTheBandFirst() throws {
        let clock = ManualPageClock()
        let vm = try openModel(on: .player, clock: clock)
        vm.travel(to: .clipboard, reduceMotion: false)
        for _ in 0..<600 where (vm.travellingLeg?.position ?? 1) < 0.9 { clock.advance(1.0 / 120) }
        func scroll(_ dx: CGFloat, _ phase: ScrollSample.Phase = .changed) -> PageScroll {
            PageScroll(deltaX: dx, deltaY: 0, phase: phase, momentumPhase: .none, precise: true, time: 0)
        }
        _ = vm.pageScroll(scroll(0, .began), over: true)
        _ = vm.pageScroll(scroll(-10), over: true)
        _ = vm.pageScroll(scroll(-200), over: true)
        XCTAssertGreaterThan(try XCTUnwrap(vm.travellingLeg?.position), 1, "held past Clipboard")
        vm.travel(to: .translate, reduceMotion: false)
        let strips = try settleWatching(vm, clock)
        XCTAssertEqual(strips, [[.player, .clipboard], [.clipboard, .translate]], "back to Clipboard, then on")
        XCTAssertEqual(vm.presented, .translate)
    }

    /// Settles the pages frame by frame, failing on any frame where the
    /// outline or a page on screen changed speed more than a spring does in
    /// one frame — a snap is a spike there, however fast the pages travel —
    /// where a page came on screen that does not lie between the pages shown
    /// so far and the one the dot asked for, or where a strip held
    /// its pages out of the row's order. Returns every strip the leg was on.
    /// `before` is a frame taken one frame ahead of the press, so a snap at
    /// the press itself shows too.
    @discardableResult
    private func settleWatching(
        _ vm: NotchViewModel, _ clock: ManualPageClock, before: Frame? = nil
    ) throws -> [[Surface]] {
        var strips: [[Surface]] = []
        var frames: [Frame] = before.map { [$0] } ?? []
        let target = try XCTUnwrap(vm.surface.pageIndex)
        for _ in 0..<1200 where clock.isRunning {
            if let leg = vm.travellingLeg {
                if strips.last != leg.strip.pages { strips.append(leg.strip.pages) }
                let places = leg.strip.pages.compactMap(\.pageIndex)
                XCTAssertEqual(places, places.sorted(), "\(leg.strip.pages) keeps the row's order")
            }
            frames.append(try frame(vm))
            // A spring that overshoots brings back a page it showed before;
            // anything else coming on screen lies between where the pages
            // have been and where they go.
            let rows = frames.dropLast().flatMap(\.x.keys).compactMap(\.pageIndex) + [target]
            for page in frames[frames.count - 1].x.keys where frames.count > 1 {
                let row = try XCTUnwrap(page.pageIndex)
                XCTAssertTrue(
                    (rows.min()!...rows.max()!).contains(row), "\(page) came on screen beyond where the pages go"
                )
            }
            if frames.count >= 3 {
                let (a, b, c) = (frames[frames.count - 3], frames[frames.count - 2], frames[frames.count - 1])
                func change(_ value: (Frame) -> CGFloat?) -> CGFloat? {
                    guard let a = value(a), let b = value(b), let c = value(c) else { return nil }
                    return abs((c - b) - (b - a))
                }
                XCTAssertLessThan(change { $0.size.width } ?? 0, 12, "the outline's width jumped")
                XCTAssertLessThan(change { $0.size.height } ?? 0, 12, "the outline's height jumped")
                for page in c.x.keys {
                    XCTAssertLessThan(change { $0.x[page] } ?? 0, 20, "\(page) jumped")
                }
            }
            clock.advance(1.0 / 120)
        }
        XCTAssertNil(vm.pageTravel.leg, "at rest")
        return strips
    }

    private struct Frame { var size: CGSize; var x: [Surface: CGFloat] }

    /// The outline and where each page on screen is drawn, now.
    private func frame(_ vm: NotchViewModel) throws -> Frame {
        let size = vm.drawnOpenBodySize
        var x: [Surface: CGFloat] = [:]
        if let leg = vm.travellingLeg {
            for page in leg.mounted {
                let index = try XCTUnwrap(leg.strip.pages.firstIndex(of: page))
                x[page] = leg.strip.x(ofPage: index, at: leg.position, outlineWidth: size.width)
            }
        }
        return Frame(size: size, x: x)
    }

    /// Where a page joins a straight leg it does not hold: beyond either end
    /// in the row's order, at that end, `shift` being how far the pages
    /// already on the strip moved along it. Between two of the leg's pages,
    /// by the one nearer where the pages are heading; past either end, by
    /// that end.
    func testWhereAPageJoinsAStraightLeg() {
        let row = Surface.pages
        let early = PageStrip(pages: [.player, .clipboard], widths: [492, 560])
        XCTAssertEqual(
            early.joining(.translate, width: 560, row: row, at: 0.3),
            .end(PageStrip(pages: [.player, .clipboard, .translate], widths: [492, 560, 560]), shift: 0)
        )
        let late = PageStrip(pages: [.tray, .translate], widths: [413, 560])
        XCTAssertEqual(
            late.joining(.player, width: 492, row: row, at: 0.8),
            .end(PageStrip(pages: [.player, .tray, .translate], widths: [492, 413, 560]), shift: 1)
        )
        let wide = PageStrip(pages: [.player, .translate], widths: [492, 560])
        XCTAssertEqual(wide.joining(.tray, width: 413, row: row, at: 0.3), .via(0))
        XCTAssertEqual(wide.joining(.clipboard, width: 560, row: row, at: 0.7), .via(1))
        XCTAssertEqual(
            wide.joining(.tray, width: 413, row: row, at: 0.3, heading: 1.4), .via(1), "by where they are heading"
        )
        XCTAssertEqual(early.joining(.translate, width: 560, row: row, at: 1.2), .via(1), "held past Clipboard")
        XCTAssertEqual(late.joining(.player, width: 492, row: row, at: -0.1), .via(0), "held past the Shelf")
    }
}
