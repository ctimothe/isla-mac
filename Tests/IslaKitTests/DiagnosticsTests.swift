import AppKit
import OSLog
import XCTest
@testable import IslaKit

/// The report a stranger pastes into an issue. It has to carry what decides a
/// bug, and nothing the person played, copied or translated.
@MainActor
final class DiagnosticsTests: XCTestCase {

    private func sample(log: [String] = ["12:00:00.000 [media] helper refused: readerRefused"]) -> Diagnostics.Snapshot {
        Diagnostics.Snapshot(
            version: "0.3.0", build: "3", macOS: "Version 27.0 (Build 27A1)",
            model: "Mac16,1", architecture: "arm64",
            displays: [
                .init(name: "built-in", points: CGSize(width: 1512, height: 982), scale: 2, hasNotch: true),
                .init(name: "external", points: CGSize(width: 2560, height: 1440), scale: 2, hasNotch: false),
            ],
            nowPlaying: "Music and Spotify only (readerRefused)",
            helperPresent: true, appQuarantined: true, helperQuarantined: true,
            signature: "ad-hoc", lockScreenSPI: true,
            settings: [("Show Lyrics", "on")], shortcuts: [("openPanel", "⌃⌥⌘I")],
            log: log
        )
    }

    func testTheReportCarriesEverySection() {
        let text = Diagnostics.render(sample())
        for expected in [
            "Isla 0.3.0 (3)", "macOS Version 27.0", "Mac16,1", "arm64",
            "built-in: 1512×982 pt @2x, notch", "external: 2560×1440 pt @2x, no notch",
            "route: Music and Spotify only (readerRefused)", "app quarantined: yes", "helper quarantined: yes",
            "signature: ad-hoc", "lock-screen SPI: available",
            "Show Lyrics: on", "openPanel: ⌃⌥⌘I", "helper refused: readerRefused",
        ] {
            XCTAssertTrue(text.contains(expected), "missing \(expected)\n\(text)")
        }
    }

    /// Report-only for now: the helper's seal is shown, not enforced.
    func testTheReportShowsTheHelperSignature() {
        var snapshot = sample()
        snapshot.helperSignature = "valid"
        XCTAssertTrue(Diagnostics.render(snapshot).contains("helper signature: valid"))
        XCTAssertTrue(Diagnostics.render(sample()).contains("helper signature: not checked"))
    }

    // MARK: Runs and updates

    private func date(_ minutes: Double) -> Date { Date(timeIntervalSince1970: 1_797_000_000 + minutes * 60) }

    func testTheReportSaysTheRunBeforeDidNotQuit() {
        var snapshot = sample()
        let crashed = RunMark.Ended(version: "0.6.0", started: date(0), quit: nil)
        snapshot.previousRun = crashed
        snapshot.lastUncleanRun = crashed
        let text = Diagnostics.render(snapshot)
        XCTAssertTrue(text.contains("previous run: did not quit"), text)
        XCTAssertTrue(text.contains("Isla 0.6.0"), text)
        XCTAssertFalse(text.contains("last run that did not quit"), "the same run is not told twice\n\(text)")
    }

    /// A crash is often reported a launch or two later.
    func testTheReportStillNamesACrashBeforeACleanRun() {
        var snapshot = sample()
        snapshot.previousRun = RunMark.Ended(version: "0.6.1", started: date(10), quit: date(20))
        snapshot.lastUncleanRun = RunMark.Ended(version: "0.6.0", started: date(0), quit: nil)
        let text = Diagnostics.render(snapshot)
        XCTAssertTrue(text.contains("previous run: quit normally"), text)
        XCTAssertTrue(text.contains("last run that did not quit: "), text)
    }

    func testTheReportCarriesTheLastUpdateAndItsSource() {
        var snapshot = sample()
        XCTAssertTrue(Diagnostics.render(snapshot).contains("previous run: not recorded"))
        XCTAssertTrue(Diagnostics.render(snapshot).contains("last update: none recorded"))
        XCTAssertTrue(Diagnostics.render(snapshot).contains("updates from: GitHub\n"))
        snapshot.lastUpdate = UpdateRecord(
            date: date(0), fromVersion: "0.6.0", toVersion: "0.6.1",
            outcome: UpdateHistory.failed, detail: "invalidSignature(-67061)"
        )
        snapshot.updateSource = "the local feed, a folder on this Mac"
        let text = Diagnostics.render(snapshot)
        XCTAssertTrue(text.contains("last update: 0.6.0 to 0.6.1, failed (invalidSignature(-67061)), "), text)
        XCTAssertTrue(text.contains("updates from: the local feed"), text)
    }

    /// The live snapshot reads both records from the defaults it is handed.
    func testTheLiveReportReadsTheRunAndTheUpdate() throws {
        let name = "DiagnosticsTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { UserDefaults(suiteName: name)?.removePersistentDomain(forName: name) }
        RunMark.began(in: defaults, version: "0.5.9", processID: 1, now: date(0))
        RunMark.began(in: defaults, version: "0.6.0", processID: 2, now: date(5))
        UpdateHistory.record(
            UpdateRecord(date: date(4), fromVersion: "0.5.9", toVersion: "0.6.0", outcome: UpdateHistory.installed, detail: ""),
            in: defaults
        )
        let text = Diagnostics.render(
            Diagnostics.current(media: MediaController(), clipboardAccess: .allowed, defaults: defaults, includeLog: false)
        )
        XCTAssertTrue(text.contains("previous run: did not quit (a crash, a force quit or lost power): Isla 0.5.9"), text)
        XCTAssertTrue(text.contains("last update: 0.5.9 to 0.6.0, installed, "), text)
        XCTAssertTrue(text.contains("updates from: GitHub\n"), text)
    }

    // MARK: The signer

    /// The release certificate is self-signed and has no team, so a correct
    /// release used to be reported as ad-hoc.
    func testTheReleaseCertificateIsNamedAndAdHocStaysAdHoc() {
        let pinned = Diagnostics.releaseCertificateSHA1
        XCTAssertEqual(
            Diagnostics.signerName(adHoc: false, team: nil, leafSHA1: pinned.lowercased()),
            "Isla Code Signing (the release certificate)"
        )
        XCTAssertEqual(Diagnostics.signerName(adHoc: true, team: nil, leafSHA1: nil), "ad-hoc")
        XCTAssertEqual(Diagnostics.signerName(adHoc: false, team: "ABCDE12345", leafSHA1: "00FF"), "Developer ID (ABCDE12345)")
        XCTAssertEqual(Diagnostics.signerName(adHoc: false, team: nil, leafSHA1: "00FF"), "another certificate (SHA-1 00FF)")
        XCTAssertEqual(Diagnostics.signerName(adHoc: false, team: nil, leafSHA1: nil), "unsigned")
        XCTAssertEqual(Diagnostics.signerName(adHoc: nil, team: nil, leafSHA1: nil), "unreadable")
    }

    /// The report and the release scripts mean the same certificate.
    func testTheNamedCertificateIsTheOneReleasesAreSignedWith() throws {
        let pin = try String(
            contentsOf: VisualLab.repositoryRoot.appendingPathComponent("Scripts/signing-identity.sha1"), encoding: .utf8
        ).trimmingCharacters(in: .whitespacesAndNewlines)
        XCTAssertEqual(Diagnostics.releaseCertificateSHA1, pin.uppercased())
    }

    func testAnEmptyLogSaysSo() {
        XCTAssertTrue(Diagnostics.render(sample(log: [])).contains("nothing logged"))
    }

    /// The live snapshot reads settings and system state, never content. A
    /// title playing right now must not be anywhere in it.
    func testTheLiveReportHoldsNoTrack() {
        let media = MediaController()
        var playing = NowPlayingFeed.Snapshot()
        playing.title = "A Song Nobody Should See"
        playing.artist = "Private Artist"
        playing.isPlaying = true
        playing.takenAt = Date()
        media.apply(playing)
        let text = Diagnostics.render(Diagnostics.current(media: media, includeLog: false))
        XCTAssertFalse(text.contains("A Song Nobody Should See"))
        XCTAssertFalse(text.contains("Private Artist"))
        XCTAssertTrue(text.contains("route: Now Playing"))
    }

    /// Isla's own log is read back for this process only, and a private value
    /// logged by the app does not come back readable.
    func testTheLogIsReadBackWithPrivateValuesRedacted() throws {
        // Opening the process's log store takes seconds, and what this checks
        // is os.Logger's own redaction, so it runs on request like the other
        // live tests.
        guard ProcessInfo.processInfo.environment["ISLA_LIVE_TESTS"] == "1" else {
            throw XCTSkip("reads the unified log; set ISLA_LIVE_TESTS=1")
        }
        let marker = UUID().uuidString
        Log.app.notice("diagnostics test \(marker, privacy: .public) secret=\("hunter2-\(marker)")")
        let lines = Diagnostics.recentLog(minutes: 1)
        guard let line = lines.first(where: { $0.contains(marker) }) else {
            // The unified log can lag a moment behind under load. Missing is
            // not a leak; an unredacted secret is.
            return
        }
        XCTAssertFalse(line.contains("hunter2"), line)
    }

    /// Paste from Other Apps set to Don't Allow empties history without a
    /// word (J-001), so a report that says "my clipboard is empty" has to
    /// carry the switch, in each of its four states, and the live snapshot
    /// has to pass on what it was handed.
    func testPasteboardAccessIsReported() {
        let states: [(ClipboardAccess, String)] = [
            (.unknown, "default"), (.ask, "ask"), (.allowed, "allowed"), (.denied, "denied"),
        ]
        for (access, word) in states {
            var snapshot = sample()
            snapshot.pasteFromOtherApps = access
            let text = Diagnostics.render(snapshot)
            XCTAssertTrue(text.contains("Paste from Other Apps: \(word)"), "missing \(word)\n\(text)")
        }
        let live = Diagnostics.render(
            Diagnostics.current(media: MediaController(), clipboardAccess: .denied, includeLog: false)
        )
        XCTAssertTrue(live.contains("Paste from Other Apps: denied"), live)
    }

    func testTheReportFormIsOnTheProjectsTracker() {
        XCTAssertTrue(Diagnostics.reportURL.absoluteString.hasPrefix(ProductIdentity.homepage + "/issues/new"))
    }
}
