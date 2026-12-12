import AppKit
import XCTest
@testable import IslaKit

/// The update alert after Install and in Russian (canvas boards
/// AlertUpdateDownloading, AlertUpdateInstalling and AlertUpdateRu): the alert
/// stays through the whole install and shows its progress in place, and its
/// words flow when they do not fit one line each.
@MainActor
final class UpdateAlertInstallTests: XCTestCase {
    private func release(_ version: String = "0.5.1") -> UpdateCheck.Release {
        UpdateCheck.Release(
            version: version,
            page: URL(string: "https://github.com/ctimothe/isla-mac/releases/tag/v\(version)")!,
            notes: "Lyrics hold still under a resting hand.",
            dmg: .init(name: "Isla-\(version).dmg", url: URL(fileURLWithPath: "/tmp/isla-feed/Isla.dmg"), size: 6_200_000),
            signature: .init(name: "Isla-\(version).dmg.sig", url: URL(fileURLWithPath: "/tmp/isla-feed/Isla.dmg.sig"), size: 88)
        )
    }

    private func defaults() -> UserDefaults {
        let name = "isla-tests-update-install-\(UUID().uuidString)"
        let suite = UserDefaults(suiteName: name)!
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: name) }
        return suite
    }

    /// The text's width on the narrowest body the alert takes (a notch of 180).
    private var textWidth: CGFloat {
        let body = NotchViewModel.updateBodySize(notchSize: CGSize(width: 180, height: 38), bodyWidth: 560)
        return UpdateAlertLayout.textWidth(islandWidth: body.width)
    }

    // MARK: It stays

    /// Install, then every step of the install: the alert stays on the island,
    /// is never timed, and says where the install is. A hold that runs out
    /// while the installer is busy — Install pressed in Settings, not on the
    /// alert — folds nothing either.
    func testTheAlertStaysThroughTheWholeInstallAndShowsItsProgress() throws {
        let vm = NotchViewModel(geometry: try LabGeometry.make(), stores: NotchStores())
        let controller = NotchController()
        controller.pointer.buttonsHeld = { false }
        controller.attachForTesting(
            viewModel: vm, rootView: NotchRootView(frame: CGRect(origin: .zero, size: vm.geometry.windowSize))
        )
        controller.pointerLocation = { CGPoint(x: -10_000, y: -10_000) }
        controller.updateMomentsQuiet = { false }
        controller.updateScreenLocked = { false }
        let memory = UpdateOfferMemory(defaults: defaults())
        controller.updateOfferMemory = memory
        let offered = release()
        controller.availableUpdate = { offered }
        controller.installerState = { (.idle, nil) }
        controller.installUpdate = { _, _ in }
        controller.quitApp = { XCTFail("a test never quits") }
        controller.updateOfferHold = 0.1

        controller.considerUpdateOffer()
        let offer = try XCTUnwrap(vm.updateOffer, "offered on an idle island")
        XCTAssertEqual(controller.updateStage(for: offer), .offer)

        // The installer starts by itself — as it does from Update Now in
        // Settings — while the offer's own 0.1 s hold is still running.
        controller.installerState = { (.downloading(received: 3_100_000, total: 6_200_000), offered) }
        controller.updateStateChanged()
        let deadline = Date().addingTimeInterval(0.5)
        while Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        XCTAssertNotNil(vm.updateOffer, "the hold does not fold an alert whose install has begun")
        XCTAssertTrue(memory.isUnanswered("0.5.1"), "and it is not counted as answered")
        guard case .working(let title, let line, let progress) = controller.updateStage(for: offer) else {
            return XCTFail("a download is shown as work in the alert")
        }
        XCTAssertEqual(title, localized("Downloading Isla %@…", "0.5.1"))
        XCTAssertEqual(line, localized("%@ of %@", UpdatePresentation.size(3_100_000), UpdatePresentation.size(6_200_000)))
        XCTAssertEqual(progress, 0.5, accuracy: 0.001)

        for phase in [UpdateInstaller.Phase.verifying, .installing, .relaunching] {
            controller.installerState = { (phase, offered) }
            controller.updateStateChanged()
            XCTAssertNotNil(vm.updateOffer, "\(phase): still on the island")
            XCTAssertNotNil(controller.updateStage(for: offer).progress, "\(phase): the bar is still there")
        }
    }

    // MARK: Its words

    /// English fits one line each: the words stand on the reference's
    /// baselines, with the summary above what Install does.
    func testEnglishKeepsTheFixedBaselines() {
        let ready = UpdateAlertTextFlow.make(
            title: "Isla 0.5.1 is ready",
            lines: [.init(text: "Lyrics hold still under a resting hand.", wraps: false),
                    .init(text: "Isla restarts when it is done.", wraps: true)],
            width: textWidth
        )
        XCTAssertFalse(ready.flows)
        XCTAssertEqual(ready.titleLines, 1)
        XCTAssertEqual(ready.rows.map(\.lines), [1, 1])
        let installing = UpdateAlertTextFlow.make(
            title: "Installing…", lines: [.init(text: "Isla restarts when it is done.", wraps: true)], width: textWidth
        )
        XCTAssertFalse(installing.flows)
    }

    /// In Russian the title takes two lines and the line under it two, and
    /// the block still fits the 70 pt above the buttons, with what the
    /// release says about itself dropped before what Install does is clipped.
    func testRussianFlowsAndFitsAboveTheButtons() throws {
        let ru = try ShelfLayoutTests.russianTable()
        func word(_ key: String) throws -> String { try XCTUnwrap(ru[key], "ru.lproj has no \(key)") }
        let version = "0.5.1"
        let note = try word("Isla restarts when it is done.")
        let ready = UpdateAlertTextFlow.make(
            title: String(format: try word("Isla %@ is ready"), version),
            lines: [.init(text: "Lyrics hold still under a resting hand.", wraps: false), .init(text: note, wraps: true)],
            width: textWidth
        )
        XCTAssertTrue(ready.flows, "Russian does not fit one line each")
        XCTAssertEqual(ready.titleLines, 2)
        XCTAssertEqual(ready.rows, [.init(text: note, lines: 2)], "the note is kept whole, the summary gives way")
        let steps: [(String, String?)] = [
            (String(format: try word("Downloading Isla %@…"), version),
             String(format: try word("%@ of %@"), UpdatePresentation.size(3_100_000), UpdatePresentation.size(6_200_000))),
            (try word("Verifying…"), note), (try word("Installing…"), note), (try word("Restarting Isla…"), nil),
        ]
        // What a failure, a manual update and a restart say in the title's
        // place under "is ready": the installer's own sentences, in Russian.
        let sentences = try [
            "The download didn't match Isla's signature, so it was deleted.", "Isla couldn't reach GitHub.",
            "There isn't enough space on the disk.", "Isla couldn't replace itself in its folder.",
            "Isla couldn't open the downloaded update.", "The downloaded app isn't a valid Isla update.",
            "Isla can't update itself from this location.",
            "This update can only be installed from its download page.",
            "Isla has been updated. Quit Isla and open it again to finish.",
        ].map(word)
        let cases: [(String, [UpdateAlertTextFlow.Line])] =
            steps.map { ($0.0, $0.1.map { [.init(text: $0, wraps: true)] } ?? []) }
            + sentences.map { (String(format: try! word("Isla %@ is ready"), version), [.init(text: $0, wraps: true)]) }
        for (title, lines) in cases {
            let flow = UpdateAlertTextFlow.make(title: title, lines: lines, width: textWidth)
            let height = CGFloat(flow.titleLines) * UpdateAlertLayout.flowTitleLeading
                + (flow.rows.isEmpty ? 0 : UpdateAlertLayout.flowGap)
                + CGFloat(flow.rows.reduce(0) { $0 + $1.lines }) * UpdateAlertLayout.flowDetailLeading
            XCTAssertLessThanOrEqual(height, UpdateAlertLayout.flowHeight, "\(title): the block fits above the buttons")
            XCTAssertLessThanOrEqual(flow.rows.reduce(0) { $0 + $1.lines }, 2, "\(title): two lines under the title at most")
            XCTAssertEqual(flow.rows.map(\.text), lines.map(\.text).suffix(flow.rows.count).map { $0 }, "\(title): nothing is reworded")
        }
    }

    /// The most the block holds — two title lines over two lines — is 64 pt in
    /// the board's 70, and sits centred on the glyph.
    func testTheFlowedBlockIsCentredOnTheGlyph() {
        let frame = UpdateAlertLayout.flowFrame(islandWidth: 288, notchHeight: 38)
        XCTAssertEqual(frame.height, 70)
        XCTAssertEqual(frame.midY, UpdateAlertLayout.glyphFrame(notchHeight: 38).midY, accuracy: 0.001)
        XCTAssertEqual(frame.width, 196, accuracy: 0.001, "from the text's left edge to Install's right")
        let most = 2 * UpdateAlertLayout.flowTitleLeading + UpdateAlertLayout.flowGap + 2 * UpdateAlertLayout.flowDetailLeading
        XCTAssertEqual(most, 64)
    }
}
