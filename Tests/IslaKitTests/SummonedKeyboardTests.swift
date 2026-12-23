import AppKit
import Combine
import XCTest
@testable import IslaKit

/// Who gets the keyboard on a surface with no field of its own, and how long
/// a commanded Translate stays (accessibility review 2026-12-23, A2, A6, A12).
@MainActor
final class SummonedKeyboardTests: XCTestCase {
    private var isolated: ProbeStores!
    private var vm: NotchViewModel!
    private var controller: NotchController!
    private var root: NotchRootView!

    override func setUp() async throws {
        try await super.setUp()
        isolated = ProbeFixtures.isolatedStores()
        vm = NotchViewModel(geometry: try LabGeometry.make(), stores: isolated.stores, defaults: isolated.suite)
        vm.pageTravel.clock = ManualPageClock()
        vm.keyPressIsActing = { false }
        root = NotchRootView(frame: CGRect(origin: .zero, size: vm.geometry.windowSize))
        controller = NotchController()
        controller.attachForTesting(viewModel: vm, rootView: root)
        // Off the island and off the open body: the hand is on the keyboard.
        controller.pointerLocation = { CGPoint(x: -1_000_000, y: -1_000_000) }
        vm.navigatesByKeyboard = { true }
    }

    override func tearDown() async throws {
        controller.pointer.stop()
        isolated.release()
        controller = nil
        root = nil
        vm = nil
        isolated = nil
        try await super.tearDown()
    }

    private func close() {
        controller.setOpen(false)
        let drained = expectation(description: "the fold has landed")
        DispatchQueue.main.async { drained.fulfill() }
        wait(for: [drained], timeout: 2)
        XCTAssertFalse(vm.isOpen)
        XCTAssertFalse(vm.wantsKeyboard, "closing gives the keyboard back")
    }

    /// Every road by name reaches a page Tab can use, pinned.
    func testASummonedSurfaceHasTheKeyboard() {
        controller.toggle()
        XCTAssertTrue(vm.wantsKeyboard, "⌃⌥⌘I")
        XCTAssertTrue(vm.isPinnedOpen)
        close()

        controller.toggleLyrics()
        XCTAssertTrue(vm.wantsKeyboard, "⌃⌥⌘L")
        controller.toggleLyrics()
        XCTAssertEqual(vm.surface, .player)
        XCTAssertTrue(vm.wantsKeyboard, "and pressed again, back on the player")
        close()

        let rows: [(IslandMenuItem.Kind, NotchViewModel.Surface)] = [(.shelf, .tray), (.settings, .settings)]
        for (kind, surface) in rows {
            controller.performMenu(kind, fromOpenPanel: false)
            XCTAssertEqual(vm.presented, surface)
            XCTAssertTrue(vm.wantsKeyboard, "the menu's \(surface)")
            XCTAssertTrue(vm.isPinnedOpen)
            close()
        }
    }

    /// ⌃⌥⌘L is pressed to read along while typing somewhere else. With no way
    /// for Tab to reach a button, a key panel would only swallow that typing.
    func testWithoutKeyboardNavigationASummonsLeavesTheTypingAlone() {
        vm.navigatesByKeyboard = { false }
        controller.toggleLyrics()
        XCTAssertTrue(vm.isOpen)
        XCTAssertFalse(vm.wantsKeyboard)
        close()
        controller.performMenu(.settings, fromOpenPanel: false)
        XCTAssertFalse(vm.wantsKeyboard)
        close()
        controller.toggleClipboard()
        XCTAssertTrue(vm.wantsKeyboard, "a surface that types takes it either way")
    }

    /// The invariant: nothing the pointer does takes the keyboard, whatever
    /// the person's settings.
    func testThePointerNeverTakesTheKeyboard() {
        for page in NotchViewModel.Surface.pages {
            vm.isOpen = false
            vm.lastPage = page
            vm.surface = page
            vm.pointerArrived()
            XCTAssertFalse(vm.wantsKeyboard, "\(page): the pointer arriving")
            vm.clickOpened(opening: page) { _ in true }
            XCTAssertFalse(vm.wantsKeyboard, "\(page): a click")
            vm.isOpen = true
            vm.turnPage(to: page)
            XCTAssertFalse(vm.wantsKeyboard, "\(page): a swipe")
        }
        vm.travel(to: .player, reduceMotion: true)
        XCTAssertFalse(vm.wantsKeyboard, "a dot")
        vm.pressGear()
        XCTAssertEqual(vm.surface, .settings)
        XCTAssertFalse(vm.wantsKeyboard, "the gear")
    }

    /// A key keeps what it has and takes nothing: Space on the gear of a
    /// summoned page opens a Settings Tab still reaches, and the same key on
    /// a panel without the keyboard — there is none, but the rule holds —
    /// raises nothing. By the pointer the gear gives the keyboard back.
    func testAWaySomewherePressedWithAKeyKeepsTheKeyboard() {
        controller.toggle()
        vm.keyPressIsActing = { true }
        vm.pressGear()
        XCTAssertEqual(vm.surface, .settings)
        XCTAssertTrue(vm.wantsKeyboard)
        vm.settingsSection = vm.settingsSection == .music ? .general : .music
        XCTAssertTrue(vm.wantsKeyboard, "a section chosen with a key")
        vm.keyPressIsActing = { false }
        vm.settingsSection = vm.settingsSection == .music ? .general : .music
        XCTAssertFalse(vm.wantsKeyboard, "a section clicked")

        vm.keyPressIsActing = { true }
        vm.pressGear()
        XCTAssertFalse(vm.wantsKeyboard, "a key raises nothing by itself")
    }

    /// The panel stays key from one summoned surface to the next: a claim
    /// lowered and raised again orders the panel out and back in between.
    func testSummoningFromAKeyedPageDoesNotLetTheKeyboardGo() {
        controller.toggleClipboard()
        var seen: [Bool] = []
        let sink = vm.$wantsKeyboard.dropFirst().sink { seen.append($0) }
        defer { sink.cancel() }
        controller.performMenu(.settings, fromOpenPanel: true)
        XCTAssertEqual(vm.surface, .settings)
        XCTAssertFalse(seen.contains(false))
        XCTAssertTrue(vm.wantsKeyboard)
    }

    func testNothingIsSummonedOverTheLock() {
        vm.isLockedPresentation = true
        controller.toggle()
        controller.performMenu(.settings, fromOpenPanel: false)
        vm.summon()
        XCTAssertFalse(vm.isOpen)
        XCTAssertFalse(vm.wantsKeyboard)
    }

    /// The welcome opens by itself after launch, over whatever is being typed.
    func testTheWelcomeIsNotASummons() {
        controller.presentWelcome()
        XCTAssertTrue(vm.isShowingWelcome)
        XCTAssertTrue(vm.isOpen)
        XCTAssertFalse(vm.wantsKeyboard)
    }

    /// A recording gives back only what it raised.
    func testARecordingGivesBackOnlyWhatItTook() {
        vm.isOpen = true
        vm.open(.settings)
        vm.claimKeyboardForRecording(true)
        XCTAssertTrue(vm.wantsKeyboard)
        vm.claimKeyboardForRecording(true) // a second field takes it over
        vm.claimKeyboardForRecording(false)
        XCTAssertFalse(vm.wantsKeyboard)

        vm.summon()
        vm.claimKeyboardForRecording(true)
        vm.claimKeyboardForRecording(false)
        XCTAssertTrue(vm.wantsKeyboard, "a summoned Settings keeps it")
    }

    // MARK: - ⌃⌥⌘T (A6)

    /// Translate opened by its key stays like every other hot key's page. It
    /// alone scheduled a fold for 6 s later, over somebody still typing.
    func testACommandedTranslateIsPinnedAndSchedulesNoFold() {
        let pasteboard = isolated.pasteboard
        vm.translator.pasteboard = pasteboard
        vm.translator.pasteboardAccessOverride = { .allowed }
        pasteboard.clearContents()
        pasteboard.setString("Good morning", forType: .string)

        controller.translateClipboardCommanded()
        XCTAssertEqual(vm.presented, .translate)
        XCTAssertTrue(vm.isPinnedOpen)
        XCTAssertNil(controller.collapseCheckWork, "nothing is waiting to fold it")
        XCTAssertEqual(vm.pointerCrossed(inside: false), .standsAsItIs)
        // Walked away from, it goes: a click in another app.
        controller.outsideMouseDown()
        XCTAssertFalse(vm.isPinnedOpen)
        XCTAssertFalse(vm.wantsKeyboard)
    }

    /// The service comes from a selection in another app, so its pointer is
    /// over there too.
    func testTheTranslateServiceIsPinned() {
        controller.translateCommanded("bonjour")
        XCTAssertEqual(vm.translator.input, "bonjour")
        XCTAssertTrue(vm.isPinnedOpen)
        XCTAssertNil(controller.collapseCheckWork)
    }

    /// From the header of an open panel the row leaves the pointer in charge,
    /// as the menu's other rows do.
    func testTranslateFromAnOpenPanelsMenuStaysThePointers() {
        vm.translator.pasteboard = isolated.pasteboard
        vm.translator.pasteboardAccessOverride = { .denied }
        vm.isOpen = true
        controller.performMenu(.translateClipboard, fromOpenPanel: true)
        XCTAssertEqual(vm.presented, .translate)
        XCTAssertFalse(vm.isPinnedOpen)
        XCTAssertNotNil(controller.collapseCheckWork, "with time to read first")
        controller.collapseCheckWork?.cancel()
    }

    // MARK: - The update offer (A12)

    func testTheUpdateOfferStandsLongerUnderVoiceOver() {
        XCTAssertEqual(NotchController.updateHold(20, voiceOver: false), 20)
        XCTAssertEqual(NotchController.updateHold(20, voiceOver: true), 60)
    }
}
