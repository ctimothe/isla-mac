import AppKit
import Carbon.HIToolbox
import XCTest
@testable import IslaKit

/// What the 2026-12-23 copy review changed that a reader or a listener meets.
final class CopySweepTests: XCTestCase {
    private var root: URL!

    override func setUp() {
        super.setUp()
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root)
        super.tearDown()
    }

    /// The reader's own faults share one sentence: Try Again answers all three.
    /// macOS refusing says so, and nobody is shown the helper's internal name.
    func testANowPlayingFailureIsSaidWithoutTheReader() {
        let own: [NowPlayingRouteFailure] = [.keptStopping, .cannotStart, .reportsNothing]
        XCTAssertEqual(Set(own.map(\.explanation)).count, 1)
        let macOS: [NowPlayingRouteFailure] = [.readerRefused, .routeClosed]
        XCTAssertEqual(Set((own + macOS).map(\.explanation)).count, 3)
        for failure in own + macOS {
            XCTAssertFalse(failure.explanation.contains("reader"), failure.explanation)
            XCTAssertTrue(failure.explanation.contains("Music and Spotify"), "what still works: \(failure.explanation)")
        }
    }

    /// The tokens are renamed into place from a file that was owner-only from
    /// its first byte, so an older, wider file does not lend its mode and no
    /// half-written copy is left beside it.
    func testTheTokenFileIsReplacedOwnerOnlyAndLeavesNothingBeside() throws {
        let support = root.appendingPathComponent("support")
        let fm = FileManager.default
        try fm.createDirectory(at: support, withIntermediateDirectories: true)
        let file = support.appendingPathComponent("spotify-credentials.json")
        XCTAssertTrue(fm.createFile(atPath: file.path, contents: Data("{}".utf8), attributes: [.posixPermissions: 0o644]))
        let store = TokenStore(
            service: "com.ctimothe.isla.tests.\(UUID().uuidString)",
            paths: AppPaths(supportDirectory: support, screenshotDirectory: root.appendingPathComponent("pictures"))
        )
        guard store.write("refreshToken", "secret") == .file else {
            throw XCTSkip("this build stores credentials in the keychain")
        }
        let mode = try fm.attributesOfItem(atPath: file.path)[.posixPermissions] as? NSNumber
        XCTAssertEqual(mode?.int16Value, 0o600)
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: support.path), ["spotify-credentials.json"])
        XCTAssertEqual(store.read("refreshToken"), "secret")
    }

    /// Space has no glyph, so its name is a word, and a word is translated.
    func testTheSpaceKeyHasATranslatedName() {
        let binding = HotKeyBinding(keyCode: UInt32(kVK_Space), modifiers: HotKeyBinding.defaultModifiers)
        XCTAssertEqual(binding.displayString, "⌃⌥⌘" + localized("Space"))
    }
}
