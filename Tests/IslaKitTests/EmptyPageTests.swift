import AppKit
import SwiftUI
import XCTest
@testable import IslaKit

/// The empty Shelf and Clipboard (spec §19.7, §19.8; boards `PanelShelfEmpty`,
/// `PanelClipboardEmpty`, `PanelClipboardOff`): one pattern of glyph, title and
/// line in a panel 196 tall, 212 where it carries an action, in place of the
/// 316 a list is given. What is held here is what a person would see: the
/// outline's height follows what the page holds and moves when that changes,
/// and every string of every state fits the panel at each width in both
/// languages.
extension ProbeStores {
    /// One file on the Shelf and one entry in the history, so the two pages
    /// are the full 316 a test about something else expects.
    func fillShelfAndClipboard(shelf keepsAFile: Bool = true, clipboard copies: Bool = true) {
        if keepsAFile {
            stores.shelf.requestThumbnail = { _, done in done(nil) }
            stores.shelf.makeBookmark = { _ in nil }
            let url = temp.appendingPathComponent("kept.txt")
            FileManager.default.createFile(atPath: url.path, contents: Data("x".utf8))
            stores.shelf.add([url])
        }
        if copies { record([.text("copied")], into: stores.clipboard) }
    }
}

@MainActor
final class EmptyPageTests: XCTestCase {
    typealias Surface = NotchViewModel.Surface
    private let notch = CGSize(width: 185, height: 38)

    private var savedArguments: [String: Any] = [:]

    override func setUp() {
        super.setUp()
        savedArguments = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
    }

    override func tearDown() {
        UserDefaults.standard.setVolatileDomain(savedArguments, forName: UserDefaults.argumentDomain)
        LabLocalization.use("en")
        super.tearDown()
    }

    /// The history switch lives in the standard defaults, which a test never
    /// writes: it is answered from the argument domain, in memory, and put
    /// back in `tearDown`.
    private func setHistory(_ on: Bool) {
        var arguments = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        arguments[NotchViewModel.clipboardHistoryKey] = on
        UserDefaults.standard.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain)
    }

    // MARK: - The heights

    /// 196 and 212 on a 38 pt notch, moving with the notch as every height
    /// does; the width is the panel's, and a full page keeps its 316.
    func testAnEmptyPageIsShortOnEveryNotch() {
        for height in [CGFloat(32), 38, 50] {
            let notch = CGSize(width: 185, height: height)
            for surface in [Surface.tray, .clipboard] {
                let full = SurfaceLayout.bodySize(for: surface, bodyWidth: 560, notch: notch)
                let empty = SurfaceLayout.bodySize(for: surface, bodyWidth: 560, notch: notch, fill: .empty)
                let action = SurfaceLayout.bodySize(for: surface, bodyWidth: 560, notch: notch, fill: .emptyWithAction)
                XCTAssertEqual(full.height, 316 - 38 + height, accuracy: 0.001, "\(surface) full")
                XCTAssertEqual(empty.height, 196 - 38 + height, accuracy: 0.001, "\(surface) empty")
                XCTAssertEqual(action.height, 212 - 38 + height, accuracy: 0.001, "\(surface) with an action")
                XCTAssertEqual(empty.width, full.width, "\(surface): the width does not change")
            }
        }
    }

    /// Only the two pages that can be empty answer to it.
    func testNoOtherSurfaceChangesItsSize() {
        for surface in Surface.allCases where surface != .tray && surface != .clipboard {
            XCTAssertEqual(
                SurfaceLayout.bodySize(for: surface, bodyWidth: 560, notch: notch, fill: .empty),
                SurfaceLayout.bodySize(for: surface, bodyWidth: 560, notch: notch),
                "\(surface)"
            )
        }
    }

    /// The panel's contents are what is left under the header and over the
    /// dots, and the window is still cut for the tallest body: no empty page
    /// asks for more than a full one.
    func testTheEmptyContentIsTheBodyLessTheHeaderAndTheDots() {
        XCTAssertEqual(SurfaceLayout.emptyPageContentHeight, 142)
        XCTAssertEqual(SurfaceLayout.emptyActionPageContentHeight, 158)
        XCTAssertLessThan(SurfaceLayout.emptyActionPageHeight, SurfaceLayout.toolPageHeight + SurfaceLayout.pageDotsBand)
    }

    /// Between two pages the outline is the mix of their sizes, with each
    /// page's own fill: an empty Shelf beside a full Clipboard is 196 to 316.
    func testTheOutlineMixesTheFillsOfTheTwoPages() {
        let pages: [Surface] = [.tray, .clipboard]
        func size(_ position: CGFloat) -> CGSize {
            SurfaceLayout.travelSize(
                pages: pages, position: position, bodyWidth: 560, notch: notch,
                fill: { $0 == .tray ? .empty : .full }
            )
        }
        XCTAssertEqual(size(0).height, 196, accuracy: 0.001)
        XCTAssertEqual(size(1).height, 316, accuracy: 0.001)
        XCTAssertEqual(size(0.5).height, 256, accuracy: 0.001)
    }

    // MARK: - What decides the fill

    private func makeModel(_ isolated: ProbeStores) throws -> NotchViewModel {
        NotchViewModel(geometry: try LabGeometry.make(), stores: isolated.stores, defaults: isolated.suite)
    }

    private func keepAFile(on isolated: ProbeStores) { isolated.fillShelfAndClipboard(clipboard: false) }

    /// The Shelf is 196 with nothing on it and 316 with a file, and the panel
    /// follows the file's arrival and its removal while it is open.
    func testTheShelfFollowsWhatItHolds() throws {
        let isolated = ProbeFixtures.isolatedStores()
        defer { isolated.release() }
        let vm = try makeModel(isolated)
        vm.open(.tray)
        let notchHeight = vm.geometry.notchSize.height
        XCTAssertEqual(vm.openBodySize.height, 196 - 38 + notchHeight, accuracy: 0.001)

        keepAFile(on: isolated)
        XCTAssertEqual(vm.openBodySize.height, 316 - 38 + notchHeight, accuracy: 0.001)

        isolated.stores.shelf.remove(isolated.stores.shelf.items[0])
        XCTAssertEqual(vm.openBodySize.height, 196 - 38 + notchHeight, accuracy: 0.001)
    }

    /// Clipboard: 196 with nothing copied, 212 with history off or with macOS
    /// refusing the pasteboard before anything was kept, and 316 as soon as
    /// there is a list, a refusal included (the bar then sits over the list).
    func testClipboardFollowsWhatItHolds() throws {
        let isolated = ProbeFixtures.isolatedStores()
        defer { isolated.release() }
        let clipboard = isolated.stores.clipboard
        let vm = try makeModel(isolated)
        vm.open(.clipboard)
        let notchHeight = vm.geometry.notchSize.height
        func height(_ whole: CGFloat) -> CGFloat { whole - 38 + notchHeight }

        XCTAssertEqual(vm.clipboardPage, .empty)
        XCTAssertEqual(vm.openBodySize.height, height(196), accuracy: 0.001)

        setHistory(false)
        XCTAssertEqual(vm.clipboardPage, .historyOff)
        XCTAssertEqual(vm.openBodySize.height, height(212), accuracy: 0.001)
        setHistory(true)

        clipboard.accessBehavior = { .denied }
        clipboard.recheckAccess()
        XCTAssertEqual(vm.clipboardPage, .blocked)
        XCTAssertEqual(vm.openBodySize.height, height(212), accuracy: 0.001)

        isolated.record([.text("copied before the refusal")], into: clipboard)
        XCTAssertEqual(vm.clipboardPage, .list)
        XCTAssertEqual(vm.openBodySize.height, height(316), accuracy: 0.001)
        XCTAssertTrue(vm.clipboardPage.hasControls)

        clipboard.accessBehavior = { .allowed }
        clipboard.recheckAccess()
        clipboard.clearAll()
        XCTAssertEqual(vm.clipboardPage, .empty)
        XCTAssertFalse(vm.clipboardPage.hasControls, "no search over nothing")
    }

    /// The controller is told when a page's height changes with nothing else
    /// changing: a file arriving, the first copy, a refusal, the history
    /// switch.
    func testTheControllerIsToldWhenAPageChangesHeight() throws {
        let isolated = ProbeFixtures.isolatedStores()
        defer { isolated.release() }
        let vm = try makeModel(isolated)
        var told = 0
        let token = vm.pageFillChanges.sink { told += 1 }
        defer { token.cancel() }
        let initial = told

        keepAFile(on: isolated)
        XCTAssertGreaterThan(told, initial, "a file kept")
        let afterFile = told
        isolated.record([.text("first")], into: isolated.stores.clipboard)
        XCTAssertGreaterThan(told, afterFile, "the first copy")
        let afterCopy = told
        vm.setClipboardHistory(false)
        XCTAssertGreaterThan(told, afterCopy, "the history switch")
        vm.setClipboardHistory(true)
    }

    // MARK: - The pages as drawn

    /// Opens `surface` hosted whole, with `prepare` run on the stores first.
    private func open(
        _ surface: Surface, width: CGFloat, language: String,
        prepare: (ProbeStores) -> Void,
        check: (_ vm: NotchViewModel, _ root: AXNode, _ body: CGRect) throws -> Void
    ) async throws {
        var arguments = savedArguments
        arguments[NotchViewModel.bodyWidthKey] = Double(width)
        UserDefaults.standard.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain)
        LabLocalization.use(language)
        let isolated = ProbeFixtures.isolatedStores()
        defer { isolated.release() }
        prepare(isolated)
        let vm = NotchViewModel(geometry: try LabGeometry.make(physical: true), stores: isolated.stores, defaults: isolated.suite)
        let size = CGSize(width: VisualLab.windowSize.width, height: vm.geometry.windowSize.height)
        let host = AXProbe.present(NotchContentView(vm: vm).defaultAppStorage(isolated.suite), size: size)
        vm.isOpen = true
        vm.surface = surface
        let root = await AXProbe.read(host, settle: 0.4)
        let bodySize = vm.bodySize
        try check(vm, root, CGRect(x: (size.width - bodySize.width) / 2, y: 0, width: bodySize.width, height: bodySize.height))
    }

    private struct EmptyCase {
        let name: String
        let surface: Surface
        let height: CGFloat
        let words: [String]
        let action: String?
        let prepare: (ProbeStores) -> Void
    }

    private var cases: [EmptyCase] {
        let denied = "macOS is not letting Isla read what you copy, so nothing new is kept."
        return [
            EmptyCase(
                name: "the empty Shelf", surface: .tray, height: 196,
                words: ["Nothing on the Shelf", "Drop files here to keep them handy."], action: nil,
                prepare: { _ in }
            ),
            EmptyCase(
                name: "the empty Clipboard", surface: .clipboard, height: 196,
                words: ["Clipboard History", "Copied text and images will appear here."], action: nil,
                prepare: { _ in }
            ),
            EmptyCase(
                name: "Clipboard with history off", surface: .clipboard, height: 212,
                words: ["Clipboard History", "Clipboard history is off in Settings."], action: "Turn On",
                prepare: { _ in self.setHistory(false) }
            ),
            EmptyCase(
                name: "Clipboard with macOS refusing", surface: .clipboard, height: 212,
                words: ["Clipboard History", denied], action: "Open Privacy Settings",
                prepare: { isolated in
                    isolated.stores.clipboard.accessBehavior = { .denied }
                    isolated.stores.clipboard.recheckAccess()
                }
            ),
        ]
    }

    /// Every string of every empty page is drawn whole (no ellipsis) inside
    /// the panel, above the dots and clear of the gear, at 480, 560 and 620
    /// in English and Russian; the panel is the height the board draws; and
    /// there is no search row over nothing to search.
    func testEveryEmptyPageFitsAtEveryWidthInBothLanguages() async throws {
        for language in ["en", "ru"] {
            for width in [CGFloat(480), 560, 620] {
                for empty in cases {
                    let what = "\(empty.name) at \(Int(width)) in \(language)"
                    try await open(empty.surface, width: width, language: language, prepare: empty.prepare) { vm, root, body in
                        XCTAssertEqual(
                            body.height, empty.height - 38 + vm.geometry.notchSize.height, accuracy: 0.001,
                            "\(what): the panel's height"
                        )
                        XCTAssertTrue((196...212).contains(body.height + 38 - vm.geometry.notchSize.height), "\(what)")
                        let row = PageDotsLayout.rowFrame(bodySize: body.size).offsetBy(dx: body.minX, dy: body.minY)
                        let gear = root.all { $0.role == "AXButton" && $0.label == localized("Settings") }.first?.frame

                        for word in empty.words {
                            let text = localized(word)
                            let node = try XCTUnwrap(
                                root.flattened.first { $0.label == text || $0.value == text },
                                "\(what): \"\(text)\" is on the page\n\(root.dump)"
                            )
                            let frame = try XCTUnwrap(node.frame)
                            XCTAssertTrue(body.insetBy(dx: -1, dy: -1).contains(frame), "\(what): \"\(text)\" \(frame) leaves \(body)")
                            XCTAssertFalse(frame.intersects(row), "\(what): \"\(text)\" is in the dots' row")
                            if let gear { XCTAssertFalse(frame.intersects(gear), "\(what): \"\(text)\" is on the gear") }
                            // Whole: as tall as the text needs at the width it was given.
                            let isTitle = word == empty.words.first
                            let size = isTitle ? EmptyPageLayout.titleSize : EmptyPageLayout.lineSize
                            let needed = NSHostingView(rootView: Text(text)
                                .font(.system(size: size, weight: isTitle ? .semibold : .regular))
                                .frame(width: frame.width, alignment: .center)
                                .fixedSize(horizontal: false, vertical: true)).fittingSize.height
                            XCTAssertGreaterThanOrEqual(
                                frame.height, needed - 0.5,
                                "\(what): \"\(text)\" is cut (\(frame.width) wide, \(frame.height) of \(needed) tall)"
                            )
                        }

                        if let action = empty.action {
                            let button = try XCTUnwrap(
                                root.all(role: "AXButton").first { $0.label == localized(action) || $0.title == localized(action) },
                                "\(what): the \"\(action)\" button\n\(root.dump)"
                            )
                            let frame = try XCTUnwrap(button.frame)
                            XCTAssertTrue(body.insetBy(dx: -1, dy: -1).contains(frame), "\(what): the button \(frame) leaves \(body)")
                            XCTAssertFalse(frame.intersects(row), "\(what): the button is in the dots' row")
                            XCTAssertEqual(frame.height, EmptyPageLayout.actionHeight, accuracy: 0.5, "\(what): the pill is 24 tall")
                        } else {
                            let below = root.all(role: "AXButton").filter {
                                ($0.frame?.minY ?? 0) > vm.geometry.notchSize.height
                            }
                            XCTAssertTrue(below.isEmpty, "\(what): nothing to press under the header\n\(root.dump)")
                        }
                        XCTAssertTrue(root.all(role: "AXTextField").isEmpty, "\(what): no search field over nothing\n\(root.dump)")
                    }
                }
            }
        }
    }
}
