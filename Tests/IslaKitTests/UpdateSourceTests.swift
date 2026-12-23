import Foundation
import XCTest
@testable import IslaKit

/// Where Update Now takes its releases from (`UpdateSource`): GitHub, a
/// rehearsal folder named at launch, or the local feed — a folder on this Mac
/// named by the `updates.localFeed` setting, which the owner's own Mac follows
/// so every change reaches it through Isla's updater rather than a reinstall
/// (plan 2026-10-19). Only the source changes; the signature, the validator,
/// the swap and the relaunch are the ones a GitHub release goes through, and
/// these hold that the setting can point the updater at nothing but a folder
/// that is the user's own and no one else's to write.
@MainActor
final class UpdateSourceTests: XCTestCase {
    private func folder(mode: Int = 0o700) throws -> URL {
        let url = try UpdateTestSupport.folder(self).resolvingSymlinksInPath()
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
        return url
    }

    /// The feed's key as a local build carries it: base64 of 32 bytes.
    private let devKey = UpdateTestSupport.Key().publicBase64

    /// As a build that carries the feed's key, which is what follows one.
    private func resolve(rehearsal: URL? = nil, setting: String?, owner: ((URL) -> UInt32?)? = nil) -> UpdateSource {
        UpdateSource.resolve(
            rehearsal: rehearsal, setting: setting, devKey: devKey, owner: owner ?? UpdateInstaller.ownerID
        )
    }

    // MARK: Which source

    func testWithNothingSetTheReleasesComeFromGitHub() {
        XCTAssertEqual(resolve(setting: nil), .github)
        XCTAssertEqual(resolve(setting: ""), .github)
        XCTAssertNil(UpdateSource.github.folder)
    }

    func testTheSettingNamesTheLocalFeed() throws {
        let feed = try folder()
        XCTAssertEqual(resolve(setting: feed.path), .localFeed(feed))
        XCTAssertEqual(UpdateSource.localFeed(feed).folder, feed)
    }

    /// The rehearsal is a launch-time act of the owner's for one run; it wins
    /// over a standing setting, so a rehearsal is always what it says.
    func testARehearsalNamedAtLaunchWinsOverTheSetting() throws {
        let feed = try folder()
        let rehearsal = try folder()
        XCTAssertEqual(resolve(rehearsal: rehearsal, setting: feed.path), .rehearsal(rehearsal))
        XCTAssertEqual(UpdateSource.rehearsal(rehearsal).folder, rehearsal)
    }

    func testLinksInTheSettingAreResolved() throws {
        let feed = try folder()
        let link = feed.deletingLastPathComponent().appendingPathComponent("feed-link-\(UUID().uuidString)")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: feed)
        addTeardownBlock { try? FileManager.default.removeItem(at: link) }
        XCTAssertEqual(resolve(setting: link.path), .localFeed(feed))
    }

    /// A public release carries no feed key, so nothing in the folder could
    /// install there; following it only hid the real updates. The setting is
    /// ignored, GitHub is asked, and the report says why.
    func testABuildWithoutTheFeedsKeyStaysOnGitHub() throws {
        let feed = try folder()
        for key in [nil, "", "not a key"] as [String?] {
            let source = UpdateSource.resolve(rehearsal: nil, setting: feed.path, devKey: key)
            XCTAssertEqual(source, .github, key ?? "nil")
            XCTAssertEqual(UpdateSource.whyIgnored(setting: feed.path, source: source, devKey: key), .noKey)
        }
        XCTAssertEqual(
            UpdateSource.resolve(rehearsal: feed, setting: nil, devKey: nil), .rehearsal(feed),
            "a rehearsal is signed with the release key, which every build has"
        )
    }

    func testAFeedThatIsPassedOverSaysWhy() throws {
        let feed = try folder()
        let open = try folder(mode: 0o770)
        func ignored(_ setting: String?) -> UpdateSource.IgnoredFeed? {
            UpdateSource.whyIgnored(setting: setting, source: resolve(setting: setting), devKey: devKey)
        }
        XCTAssertNil(ignored(nil))
        XCTAssertNil(ignored(""))
        XCTAssertNil(ignored(feed.path), "followed")
        XCTAssertEqual(ignored(open.path), .unsafeFolder)
        XCTAssertNil(UpdateSource.whyIgnored(setting: feed.path, source: .rehearsal(feed), devKey: nil))
    }

    /// Copy Diagnostics names the source and never the folder, whose path
    /// carries the user's name.
    func testTheReportNamesTheSourceWithoutItsPath() throws {
        let feed = try folder()
        XCTAssertEqual(UpdateSource.github.reportName(ignored: nil), "GitHub")
        XCTAssertTrue(UpdateSource.github.reportName(ignored: .noKey).contains("no key"))
        XCTAssertNotEqual(UpdateSource.github.reportName(ignored: .unsafeFolder), "GitHub")
        XCTAssertTrue(UpdateSource.localFeed(feed).reportName(ignored: nil).contains("local feed"))
        for source in [UpdateSource.localFeed(feed), .rehearsal(feed)] {
            XCTAssertFalse(source.reportName(ignored: nil).contains(feed.lastPathComponent))
            XCTAssertFalse(source.reportName(ignored: nil).contains("/"))
        }
    }

    // MARK: What the setting may name

    func testASettingThatIsNotAnAbsoluteFolderIsIgnored() throws {
        let feed = try folder()
        let file = feed.appendingPathComponent("release.json")
        try Data("{}".utf8).write(to: file)
        XCTAssertEqual(resolve(setting: "relative/feed"), .github)
        XCTAssertEqual(resolve(setting: "~/feed"), .github, "no tilde expansion: a path is absolute or it is nothing")
        XCTAssertEqual(resolve(setting: feed.appendingPathComponent("missing").path), .github)
        XCTAssertEqual(resolve(setting: file.path), .github, "a file is not a folder")
    }

    /// A folder another account owns could be filled by that account; the
    /// signature would still refuse what it put there, but a feed nobody else
    /// can fill is the rule, not the hope.
    func testAFolderSomeoneElseOwnsIsIgnored() throws {
        let feed = try folder()
        XCTAssertEqual(resolve(setting: feed.path, owner: { _ in 0 }), .github, "root's folder")
        XCTAssertEqual(resolve(setting: feed.path, owner: { _ in getuid() + 1 }), .github, "another user's")
        XCTAssertEqual(resolve(setting: feed.path, owner: { _ in nil }), .github, "an owner that cannot be read")
    }

    func testAFolderOthersCanWriteIsIgnored() throws {
        XCTAssertEqual(resolve(setting: try folder(mode: 0o770).path), .github, "group-writable")
        XCTAssertEqual(resolve(setting: try folder(mode: 0o707).path), .github, "world-writable")
        XCTAssertEqual(resolve(setting: try folder(mode: 0o1777).path), .github, "sticky does not make it ours")
        let readable = try folder(mode: 0o755)
        XCTAssertEqual(resolve(setting: readable.path), .localFeed(readable), "others may read it; only writing is refused")
    }

    /// A folder of ours inside one others can write could be renamed away and
    /// replaced from beside it. Every folder above the feed is root's or the
    /// user's, and writable by others only when sticky — as /tmp is, where
    /// nobody may move what is not theirs.
    func testAFolderInsideOneOthersCanWriteIsIgnored() throws {
        let fm = FileManager.default
        for (mode, expected) in [(0o777, false), (0o770, false), (0o1777, true), (0o755, true)] {
            let parent = try folder(mode: 0o700)
            let feed = parent.appendingPathComponent("feed", isDirectory: true)
            try fm.createDirectory(at: feed, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            try fm.setAttributes([.posixPermissions: mode], ofItemAtPath: parent.path)
            let resolved = resolve(setting: feed.path)
            XCTAssertEqual(resolved == .localFeed(feed), expected, String(mode, radix: 8))
            try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: parent.path)
        }
    }

    /// An access-control entry can give another account what the mode bits
    /// do not: one allowing anyone else to add to or remove from the feed, or
    /// from a folder above it, opens it as a write bit would. A deny entry —
    /// a home folder carries "everyone deny delete" — and an entry for the
    /// user themselves open nothing.
    func testAFolderAnAccessEntryOpensToOthersIsIgnored() throws {
        let fm = FileManager.default
        func entry(_ text: String, on url: URL) throws {
            let (status, output) = UpdateTestSupport.run("/bin/chmod", ["+a", text, url.path])
            XCTAssertEqual(status, 0, output)
            // Before the folder's own teardown, which an entry may forbid.
            addTeardownBlock { UpdateTestSupport.run("/bin/chmod", ["-N", url.path]) }
        }
        let opened = try folder()
        XCTAssertEqual(resolve(setting: opened.path), .localFeed(opened))
        try entry("everyone allow add_file,add_subdirectory,delete_child", on: opened)
        XCTAssertEqual(resolve(setting: opened.path), .github, "anyone may add to it")

        let parent = try folder()
        let inner = parent.appendingPathComponent("feed", isDirectory: true)
        try fm.createDirectory(at: inner, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        try entry("everyone allow delete_child", on: parent)
        XCTAssertEqual(resolve(setting: inner.path), .github, "anyone may move it out of the folder above")

        let denied = try folder()
        try entry("everyone deny delete", on: denied)
        XCTAssertEqual(resolve(setting: denied.path), .localFeed(denied), "a deny entry opens nothing")

        let own = try folder()
        try entry("\(NSUserName()) allow add_file,delete_child", on: own)
        XCTAssertEqual(resolve(setting: own.path), .localFeed(own), "the user's own entry is theirs")
    }

    /// The folder is judged at launch, and again before every read: a feed
    /// that has since become writable by others, or been swapped for a link
    /// elsewhere, is read no more — not by the check and not by the download.
    func testTheFeedIsJudgedAgainBeforeEveryRead() async throws {
        let feed = try folder()
        try release(in: feed).write(to: feed.appendingPathComponent("release.json"))
        let image = feed.appendingPathComponent("Isla-0.3.0.1.dmg")
        try Data("image".utf8).write(to: image)
        let source = UpdateSource.localFeed(feed)
        XCTAssertTrue(source.stillHolds())
        let check = UpdateCheck(fetch: { _ in throw URLError(.notConnectedToInternet) }, currentVersion: { "0.3.0" }, source: source)
        let downloader = URLSessionUpdateDownloader(source: source)
        let scratch = try folder()

        try FileManager.default.setAttributes([.posixPermissions: 0o770], ofItemAtPath: feed.path)
        XCTAssertFalse(source.stillHolds())
        check.check()
        for _ in 0..<200 where check.state == .checking { try await Task.sleep(for: .milliseconds(10)) }
        guard case .failed = check.state else { return XCTFail("read a feed others can write: \(check.state)") }
        do {
            _ = try await downloader.download(from: image, into: scratch, as: "Isla.dmg", expectedBytes: 5) { _ in }
            XCTFail("copied from a feed others can write")
        } catch {
            XCTAssertEqual(error as? UpdateDownloadError, .badResponse)
        }

        // And the installer's own downloader asks the same question: Update
        // Now builds it from the environment, which carries the live answer.
        var environment = UpdateEnvironment.neverInstalls
        environment.rehearsal = feed
        environment.folderStillHolds = { source.stillHolds() }
        XCTAssertFalse(UpdateInstaller.defaultDownloader(for: environment).folderStillHolds())

        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: feed.path)
        XCTAssertTrue(source.stillHolds(), "put right, it is read again")
        XCTAssertTrue(UpdateInstaller.defaultDownloader(for: environment).folderStillHolds())
        XCTAssertTrue(UpdateEnvironment.live().folderStillHolds(), "a test run follows GitHub")
        XCTAssertTrue(UpdateSource.github.stillHolds())
        XCTAssertTrue(UpdateSource.rehearsal(feed).stillHolds(), "a rehearsal is by hand, for one launch")
    }

    // MARK: Read once, from one place

    /// A test run follows GitHub: no rehearsal variable, and the test host's
    /// defaults carry no feed. Read once, at first use, like the rehearsal.
    func testATestRunFollowsGitHub() {
        XCTAssertEqual(UpdateSource.current, .github)
    }

    /// The setting's key is spelled in one source file; everything else asks
    /// `UpdateSource`. (Comments may name it.)
    func testNoSourceButUpdateSourceReadsTheSetting() throws {
        let sources = VisualLab.repositoryRoot.appendingPathComponent("Sources")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        var readers: Set<String> = []
        for file in files {
            for line in try String(contentsOf: file, encoding: .utf8).components(separatedBy: .newlines) {
                let code = line.trimmingCharacters(in: .whitespaces)
                if !code.hasPrefix("//"), code.contains("updates.localFeed") { readers.insert(file.lastPathComponent) }
            }
        }
        XCTAssertEqual(readers, ["UpdateSource.swift"])
    }

    // MARK: The check follows the source

    private func release(in folder: URL, version: String = "0.3.0.1") -> Data {
        let object: [String: Any] = [
            "tag_name": "v\(version)",
            "html_url": "https://github.com/ctimothe/isla-mac/releases/tag/v\(version)",
            "body": "fix: the island stays at the notch while locked", "draft": false, "prerelease": false,
            "assets": [
                ["name": "Isla-\(version).dmg", "size": 1234, "browser_download_url": "file://\(folder.path)/Isla-\(version).dmg"],
                ["name": "Isla-\(version).dmg.sig", "size": 88, "browser_download_url": "file://\(folder.path)/Isla-\(version).dmg.sig"],
            ],
        ]
        return try! JSONSerialization.data(withJSONObject: object)
    }

    /// On the local feed the check reads the folder's `release.json` and asks
    /// nothing of the network, and a dev build's four-part version is newer
    /// than the release it was cut from.
    func testOnTheLocalFeedTheCheckReadsTheFolderAndNotTheNetwork() async throws {
        let feed = try folder()
        try release(in: feed).write(to: feed.appendingPathComponent("release.json"))
        let asked = Counter()
        let check = UpdateCheck(
            fetch: { _ in asked.bump(); throw URLError(.notConnectedToInternet) },
            currentVersion: { "0.3.0" }, source: .localFeed(feed)
        )
        XCTAssertTrue(check.isLocalFeed)
        XCTAssertFalse(check.isRehearsal)
        check.check()
        for _ in 0..<200 where check.state == .checking { try await Task.sleep(for: .milliseconds(10)) }
        guard case .available(let found) = check.state else { return XCTFail("found \(check.state)") }
        XCTAssertEqual(found.version, "0.3.0.1")
        XCTAssertTrue(found.isInstallable, "both files, confined to the feed")
        XCTAssertEqual(asked.value, 0)
    }

    /// The release `Scripts/publish-dev-update.sh` writes, through the very
    /// writer it calls, is one the check offers and the installer can install.
    /// The first version of the script named the commit's page as the
    /// release's, which the page rule refuses (G-027), so the feed never
    /// offered anything; the hand-built answer above did not catch it because
    /// it was not the script's.
    ///
    /// The feed may sit on a path with a space in it ("Macintosh HD"), or a
    /// `#`, which unencoded would start a fragment: the writer percent-encodes
    /// its file URLs rather than the script refusing the folder (Codex review,
    /// 2026-10-19).
    func testTheReleaseThePublishScriptWritesIsOffered() throws {
        let feed = try folder().appendingPathComponent("feed #1 with space", isDirectory: true)
        try FileManager.default.createDirectory(at: feed, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        let out = feed.appendingPathComponent("release.json")
        let writer = VisualLab.repositoryRoot.appendingPathComponent("Scripts/dev-feed-release.py")
        let (status, output) = UpdateTestSupport.run("/usr/bin/python3", [
            "-I", writer.path, out.path, feed.path, "0.3.0.4", "57", String(repeating: "a", count: 40), "5242880", "88",
            "- The island stays at the notch while locked\n- Lyrics follow the voice",
        ])
        XCTAssertEqual(status, 0, output)
        let data = try Data(contentsOf: out)
        guard case .available(let found) = UpdateCheck.state(forRelease: data, localVersion: "0.3.0.3", rehearsal: feed)
        else { return XCTFail("the check refused the script's release: \(UpdateCheck.state(forRelease: data, localVersion: "0.3.0.3", rehearsal: feed))") }
        XCTAssertEqual(found.version, "0.3.0.4")
        XCTAssertTrue(found.isInstallable, "both files, confined to the feed")
        XCTAssertEqual(found.dmg?.size, 5_242_880)
        XCTAssertEqual(UpdateOffer(release: found).summary, "The island stays at the notch while locked")
        // The fields only the script reads back are where it looks for them.
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["isla_build"] as? Int, 57)
        XCTAssertEqual(object["isla_commit"] as? String, String(repeating: "a", count: 40))
    }

    /// A dev build is offered over the build it replaces, and the next real
    /// release is offered over every dev build of the one before it.
    func testDevVersionsSortBetweenReleases() {
        XCTAssertTrue(UpdateCheck.isNewer("0.3.0.1", than: "0.3.0"))
        XCTAssertTrue(UpdateCheck.isNewer("0.3.0.12", than: "0.3.0.9"))
        XCTAssertTrue(UpdateCheck.isNewer("0.3.1", than: "0.3.0.40"))
        XCTAssertFalse(UpdateCheck.isNewer("0.3.0", than: "0.3.0.1"))
    }

    /// The installer and the downloader take the same folder the check does,
    /// so the three cannot follow different sources.
    func testTheInstallerAndTheDownloaderFollowTheSameFolder() throws {
        let feed = try folder()
        XCTAssertEqual(URLSessionUpdateDownloader(source: .localFeed(feed)).rehearsal, feed)
        XCTAssertNil(URLSessionUpdateDownloader(source: .github).rehearsal)
        XCTAssertNil(UpdateEnvironment.live().rehearsal, "a test run follows GitHub")
    }

    /// The local feed is signed with a key of its own (`IslaDevUpdatePublicKey`,
    /// the keychain's "Isla Dev Update Signing"), so a day of dev builds never
    /// reads the release key, and a dev build's signature installs nowhere but
    /// from the feed. GitHub and a rehearsal keep the release key; the feed
    /// never falls back to it, so a build without the dev key offers only its
    /// page there.
    func testTheLocalFeedTrustsTheDevKeyAndNothingElse() throws {
        let feed = try folder()
        func key(_ source: UpdateSource, dev: String? = "DEV") -> String? {
            UpdateSignature.trustedKey(for: source, release: "RELEASE", dev: dev)
        }
        XCTAssertEqual(key(.github), "RELEASE")
        XCTAssertEqual(key(.rehearsal(feed)), "RELEASE", "rehearse-update.sh signs with the release key")
        XCTAssertEqual(key(.localFeed(feed)), "DEV")
        XCTAssertNil(key(.localFeed(feed), dev: nil), "never the release key on the feed")
        XCTAssertNil(UpdateSignature.bundledDevPublicKey, "the test host carries no key")
    }

    /// The card says where its updates come from whenever it is not GitHub.
    func testTheCardSaysWhenUpdatesComeFromTheLocalFeed() {
        func note(rehearsal: Bool = false, localFeed: Bool = false) -> String? {
            UpdatePresentation.make(
                check: .idle, known: nil, phase: .idle, installerRelease: nil, manualReason: nil,
                runningVersion: "0.3.0", rehearsal: rehearsal, localFeed: localFeed
            ).sourceNote
        }
        XCTAssertNil(note())
        XCTAssertEqual(note(localFeed: true), "Updates come from a folder on this Mac.")
        XCTAssertEqual(note(rehearsal: true, localFeed: true), "Rehearsal: update from a local folder", "a rehearsal says it is one")
    }

    final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        func bump() { lock.withLock { count += 1 } }
        var value: Int { lock.withLock { count } }
    }
}
