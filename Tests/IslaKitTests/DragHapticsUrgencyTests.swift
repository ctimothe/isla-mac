import XCTest
@testable import IslaKit

/// Three rules from the design review of 2026-12-23: a dragged link is not
/// text to translate, a pull ticks once however it commits, and what is urgent
/// is the same list on the shut island, under the open panel and across a
/// Space change.
@MainActor
final class DragHapticsUrgencyTests: XCTestCase {
    private let headphones = AmbientActivity.headphones(name: "AirPods Pro", symbol: "airpods.pro")
    private let timerDone = AmbientActivity.timerDone(duration: 60)

    override func setUp() {
        super.setUp()
        LabLocalization.use("en")
    }

    // MARK: What a drag brings

    func testADraggedLinkIsNotText() {
        func payload(link: Bool = false, _ string: String?) -> NotchRootView.DragPayloadKind? {
            NotchRootView.dragPayload(carriesFiles: false, carriesLink: link, string: string)
        }
        XCTAssertNil(payload("https://example.com/a?b=c"))
        XCTAssertNil(payload("  HTTP://Example.com \n"))
        XCTAssertNil(payload("www.example.com/page"))
        XCTAssertNil(payload("mailto:someone@example.com"))
        XCTAssertNil(payload("https://example.com\nhttps://example.org"), "several links are still only links")
        XCTAssertNil(payload(link: true, "Read the article"), "a link carried by its title")
        XCTAssertNil(payload(nil))
        XCTAssertNil(payload("  \n"))
    }

    func testTextAroundALinkIsStillText() {
        for text in ["Bonjour le monde", "See https://example.com for more", "Note:this", "either://", "Node.js", "www."] {
            XCTAssertEqual(
                NotchRootView.dragPayload(carriesFiles: false, carriesLink: false, string: text), .text, text
            )
        }
    }

    func testFilesWinOverTheAddressTheyCarry() {
        XCTAssertEqual(
            NotchRootView.dragPayload(carriesFiles: true, carriesLink: true, string: "https://example.com/a.png"), .files
        )
    }

    func testNoTextIsTakenWhileThePanelIsTyping() {
        XCTAssertNil(NotchRootView.offered(.text, panelIsTyping: true), "it would replace what is being typed")
        XCTAssertEqual(NotchRootView.offered(.text, panelIsTyping: false), .text)
        XCTAssertEqual(NotchRootView.offered(.files, panelIsTyping: true), .files, "files go to the Shelf")
        XCTAssertNil(NotchRootView.offered(nil, panelIsTyping: false))
    }

    // MARK: The pull's tick

    /// Plays a pull the way `NotchViewModel.pullScroll` does, counting the
    /// times the latch turns on: each is one tick.
    private func ticks(
        _ pull: inout IslandPull, from start: TimeInterval = 0, each: CGFloat, steps: Int,
        lift: TimeInterval = 0.005, end: ScrollSample.Phase = .ended, locked: Bool = false
    ) -> (count: Int, outcome: IslandPull.Outcome) {
        let context = IslandPull.Context(isOpen: false, locked: locked, region: .island)
        func event(_ phase: ScrollSample.Phase, _ down: CGFloat, _ time: TimeInterval) -> PageScroll {
            PageScroll(
                deltaX: 0, deltaY: down, phase: phase, momentumPhase: .none,
                precise: true, time: start + time, invertedFromDevice: true
            )
        }
        var events = [event(.began, 0, 0)]
        for step in 1...steps { events.append(event(.changed, each, Double(step) * 0.01)) }
        events.append(event(end, 0, Double(steps) * 0.01 + lift))
        var count = 0
        var outcome = IslandPull.Outcome.pass
        for event in events {
            let was = pull.latched
            outcome = pull.handle(event, context)
            if !was, pull.latched { count += 1 }
        }
        return (count, outcome)
    }

    func testAFlickTicksOnceAsASlowPullDoes() {
        var flick = IslandPull()
        let quick = ticks(&flick, each: 12, steps: 2)
        XCTAssertEqual(quick.outcome, .open(nil), "24 pt of travel, committed by its speed")
        XCTAssertEqual(quick.count, 1)

        var slow = IslandPull()
        let pulled = ticks(&slow, each: 6, steps: 8)
        XCTAssertEqual(pulled.outcome, .open(nil))
        XCTAssertEqual(pulled.count, 1, "at 32 pt, and not again at the release")

        let again = ticks(&flick, from: 1, each: 12, steps: 2)
        XCTAssertEqual(again.count, 1, "the next flick ticks for itself")
    }

    func testAPullThatDoesNothingNeverTicks() {
        var held = IslandPull()
        let short = ticks(&held, each: 12, steps: 2, lift: 1)
        XCTAssertEqual(short.outcome, .settle, "held still short of the distance")
        XCTAssertEqual(short.count, 0)

        var cancelled = IslandPull()
        let taken = ticks(&cancelled, each: 12, steps: 2, end: .cancelled)
        XCTAssertEqual(taken.outcome, .settle)
        XCTAssertEqual(taken.count, 0)

        var refused = IslandPull()
        let locked = ticks(&refused, each: 12, steps: 4, locked: true)
        XCTAssertEqual(locked.outcome, .refuse)
        XCTAssertEqual(locked.count, 0, "nothing opens over the lock screen")
    }

    // MARK: What is urgent

    private func rig() throws -> (NotchController, NotchViewModel, ProbeStores) {
        let isolated = ProbeFixtures.isolatedStores()
        let vm = NotchViewModel(geometry: try LabGeometry.make(), stores: isolated.stores)
        let root = NotchRootView(frame: CGRect(origin: .zero, size: vm.geometry.windowSize))
        let controller = NotchController()
        controller.attachForTesting(viewModel: vm, rootView: root)
        controller.momentsQuietForTesting = false
        return (controller, vm, isolated)
    }

    func testOnlyHeadphonesGiveWayToAFullScreenApp() {
        XCTAssertFalse(headphones.isUrgent)
        XCTAssertTrue(timerDone.isUrgent)
        XCTAssertTrue(
            AmbientActivity.charging(level: 80, isCharging: true, port: .usbC, watts: 61, hold: nil).isUrgent
        )
    }

    /// The panel closes on a Space change; a timer's end in its capsule was
    /// cleared with it and never said again.
    func testATimersEndInTheCapsuleMovesToTheShutIslandOnASpaceChange() async throws {
        let (controller, vm, isolated) = try rig()
        defer { isolated.release() }
        vm.isOpen = true
        controller.presentAmbient(timerDone)
        XCTAssertEqual(vm.stripNotice, .ambient(timerDone))
        controller.activeSpaceChanged()
        XCTAssertNil(vm.stripNotice)
        // The panel closes one run-loop pass later (`setOpen`), and the shut
        // island takes the notice only then.
        let deadline = Date().addingTimeInterval(3)
        while vm.ambient == nil, Date() < deadline { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.ambient, timerDone)
        XCTAssertFalse(vm.isOpen)
    }

    func testHeadphonesInTheCapsuleEndWithTheirSpace() async throws {
        let (controller, vm, isolated) = try rig()
        defer { isolated.release() }
        vm.isOpen = true
        XCTAssertTrue(controller.presentInStrip(.ambient(headphones)))
        controller.activeSpaceChanged()
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertNil(vm.stripNotice)
        XCTAssertNil(vm.ambient)
    }

    func testAnAudienceStillQuietsWhatIsUrgent() throws {
        let (controller, vm, isolated) = try rig()
        defer { isolated.release() }
        controller.momentsQuietForTesting = true
        vm.ambient = timerDone
        controller.activeSpaceChanged()
        XCTAssertNil(vm.ambient, "a mirrored display: not even a timer's end")
        vm.isOpen = true
        controller.presentAmbient(timerDone)
        XCTAssertNil(vm.stripNotice)
    }
}
