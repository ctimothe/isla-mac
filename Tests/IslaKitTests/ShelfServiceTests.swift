import AppKit
import XCTest
@testable import IslaKit

/// "Add to Isla Shelf", the way onto the Shelf that is not a drag, and what the
/// Shelf says about the copies Isla itself saved (review 2026-12-23, A9 and M4).
@MainActor
final class ShelfServiceTests: XCTestCase {
    private var spoken: [String] = []
    private var savedSink: ((String) -> Void)?

    override func setUp() {
        super.setUp()
        spoken = []
        savedSink = Announcer.shared.sink
        Announcer.shared.sink = { [unowned self] in spoken.append($0) }
        Announcer.shared.forget()
        _ = ArmedConfirmations.shared.disarmAll()
    }

    override func tearDown() {
        _ = ArmedConfirmations.shared.disarmAll()
        if let savedSink { Announcer.shared.sink = savedSink }
        Announcer.shared.forget()
        super.tearDown()
    }

    private func rig() throws -> (NotchController, NotchViewModel, ProbeStores) {
        let isolated = ProbeFixtures.isolatedStores()
        let vm = NotchViewModel(geometry: try LabGeometry.make(), stores: isolated.stores)
        vm.shelf.requestThumbnail = { _, done in done(nil) }
        vm.shelf.makeBookmark = { _ in nil }
        vm.shelf.ownCopiesRoot = isolated.temp.appendingPathComponent("Dropped", isDirectory: true)
        let controller = NotchController()
        controller.attachForTesting(viewModel: vm, rootView: NotchRootView(frame: .zero))
        return (controller, vm, isolated)
    }

    // MARK: - The service

    func testTheServiceTakesTheFilesItWasHandedAndNothingElse() {
        let board = NSPasteboard(name: .init("ShelfServiceTests.\(UUID())"))
        defer { board.releaseGlobally() }
        let files = ["a.txt", "b.txt"].map { URL(fileURLWithPath: "/tmp/isla-service-\($0)") }
        board.clearContents()
        XCTAssertTrue(board.writeObjects(files.map { $0 as NSURL }))
        XCTAssertEqual(AppDelegate.files(on: board).map(\.path), files.map(\.path))

        board.clearContents()
        XCTAssertTrue(board.writeObjects([NSURL(string: "https://example.com/a.txt")!]))
        XCTAssertEqual(AppDelegate.files(on: board), [], "a link is not a file")
        board.clearContents()
        XCTAssertEqual(AppDelegate.files(on: board), [])
    }

    /// The name in Info.plist's NSMessage is only a string there.
    func testTheDelegateAnswersTheMessageTheBundleNames() {
        XCTAssertTrue(AppDelegate.instancesRespond(to: NSSelectorFromString("addToShelf:userData:error:")))
    }

    func testFilesFromTheServiceAreKeptAsADropIs() throws {
        let (controller, vm, isolated) = try rig()
        defer { isolated.release(); controller.teardown() }
        let file = URL(fileURLWithPath: "/tmp/isla-service-kept.txt")

        controller.addFilesToShelf([file])
        XCTAssertEqual(vm.shelf.items.map(\.url), [file])
        XCTAssertEqual(vm.shelf.items.first?.origin, .placed, "a person put it there")
        XCTAssertFalse(vm.isOpen, "adding opens nothing")
        XCTAssertEqual(spoken, ["Added to Shelf"])

        controller.addFilesToShelf([file])
        XCTAssertEqual(vm.shelf.items.count, 1)
        XCTAssertEqual(spoken.last, "Already on the Shelf")
    }

    func testOverTheShieldFilesAreAddedWithoutAWord() throws {
        let (controller, vm, isolated) = try rig()
        defer { isolated.release(); controller.teardown() }
        vm.isLockedPresentation = true
        spoken = []

        controller.addFilesToShelf([URL(fileURLWithPath: "/tmp/isla-service-locked.txt")])
        XCTAssertEqual(vm.shelf.items.count, 1, "found on the Shelf after the unlock")
        XCTAssertFalse(vm.isOpen)
        XCTAssertNil(vm.confirmation)
        XCTAssertEqual(spoken, [])
    }

    func testAFullShelfMakesRoomAsForADrop() throws {
        let (controller, vm, isolated) = try rig()
        defer { isolated.release(); controller.teardown() }
        vm.shelf.add((0..<ShelfStore.limit).map { URL(fileURLWithPath: "/tmp/isla-service-full-\($0).txt") })
        let late = URL(fileURLWithPath: "/tmp/isla-service-late.txt")

        controller.addFilesToShelf([late])
        XCTAssertEqual(vm.shelf.items.count, ShelfStore.limit)
        XCTAssertTrue(vm.shelf.items.contains { $0.url == late })
        XCTAssertEqual(vm.shelf.notice, .evicted(1))
    }

    // MARK: - Isla's own copies

    func testRemoveAllSaysWhatBecomesOfIslasOwnCopies() throws {
        let (controller, vm, isolated) = try rig()
        defer { isolated.release(); controller.teardown() }
        let copy = vm.shelf.ownCopiesRoot.appendingPathComponent("drop/mail.pdf")
        vm.shelf.add([URL(fileURLWithPath: "/tmp/isla-service-own.txt")])
        vm.shelf.add([URL(fileURLWithPath: "/tmp/isla-service-own-2.txt")])
        XCTAssertFalse(vm.shelf.holdsOwnCopies)
        vm.askToRemoveAll()
        XCTAssertEqual(spoken.last, "Remove all 2 items? Files are untouched.", "ordinary files keep the short line")
        vm.shelfClear.cancel()

        vm.shelf.add([copy])
        XCTAssertTrue(vm.shelf.holdsOwnCopies)
        vm.askToRemoveAll()
        XCTAssertTrue(vm.shelfClear.holdsCopies)
        XCTAssertEqual(
            spoken.last,
            "Remove all 3 items? Files stay where they are; copies Isla saved from Mail, Photos or a browser go to the Trash later."
        )
        XCTAssertEqual(
            ShelfClearConfirmation.question(count: 1, holdsCopies: true),
            "Remove 1 item? It is a copy Isla saved, and goes to the Trash later."
        )
    }

    func testAnEvictedCopyIsNotCalledUntouched() throws {
        let (controller, vm, isolated) = try rig()
        defer { isolated.release(); controller.teardown() }
        let copy = vm.shelf.ownCopiesRoot.appendingPathComponent("drop/photo.txt")
        vm.shelf.add([copy], dates: [copy: Date(timeIntervalSinceNow: -100_000)])
        vm.shelf.add((0..<ShelfStore.limit).map { URL(fileURLWithPath: "/tmp/isla-service-evict-\($0).txt") })
        XCTAssertFalse(vm.shelf.items.contains { $0.url == copy })
        XCTAssertEqual(vm.shelf.notice, .evictedCopies(1))
    }

    /// The longer question in both languages holds in the three lines the tray
    /// gives it at its narrowest, 480.
    func testTheLongerQuestionFitsTheNarrowestTray() throws {
        let key = "Remove all %d items? Files stay where they are; copies Isla saved from Mail, Photos or a browser go to the Trash later."
        let russian = try XCTUnwrap(ShelfLayoutTests.russianTable()[key])
        let font = NSFont.systemFont(ofSize: Theme.TypeRole.body.size, weight: .regular)
        let width: CGFloat = 480 - 48
        for sentence in [key, russian] {
            let box = (String(format: sentence, ShelfStore.limit) as NSString).boundingRect(
                with: CGSize(width: width, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin], attributes: [.font: font]
            )
            XCTAssertLessThanOrEqual(box.height, 3 * ceil(font.ascender - font.descender + font.leading) + 1, sentence)
        }
    }
}
