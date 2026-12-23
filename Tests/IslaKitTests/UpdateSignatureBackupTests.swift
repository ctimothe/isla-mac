import CryptoKit
import Foundation
import XCTest
@testable import IslaKit

/// The second key a build may trust (`UpdateSignature.backupPublicKey`), so a
/// lost or leaked release key can be replaced. Each test decides which keys are
/// trusted, then checks a real signature with them, the way the installer does.
/// Every key is made inside the test.
final class UpdateSignatureBackupTests: XCTestCase {
    private let image = Data("image".utf8)
    private let release = UpdateTestSupport.Key()
    private let backup = UpdateTestSupport.Key()
    private let dev = UpdateTestSupport.Key()

    /// Whether a build with these keys installs an image signed by `signer`.
    private func accepts(
        _ signer: UpdateTestSupport.Key, from source: UpdateSource = .github,
        release: String?, dev: String? = nil, backup: String
    ) throws -> Bool {
        let file = try UpdateTestSupport.folder(self).appendingPathComponent("Isla.dmg")
        try image.write(to: file)
        return UpdateSignature.isValid(
            signatureBase64: signer.sign(image),
            publicKeyBase64: UpdateSignature.trustedKey(for: source, release: release, dev: dev) ?? "",
            backupKeyBase64: UpdateSignature.trustedBackupKey(for: source, release: release, dev: dev, backup: backup),
            fileURL: file
        )
    }

    func testEitherKeyIsAcceptedOnceThereIsABackup() throws {
        XCTAssertTrue(try accepts(release, release: release.publicBase64, backup: backup.publicBase64))
        XCTAssertTrue(try accepts(backup, release: release.publicBase64, backup: backup.publicBase64))
        XCTAssertTrue(try accepts(backup, release: release.publicBase64, backup: backup.publicBase64 + "\n"))
        XCTAssertFalse(try accepts(UpdateTestSupport.Key(), release: release.publicBase64, backup: backup.publicBase64))
    }

    func testWithoutABackupOnlyTheReleaseKeyIsAccepted() throws {
        XCTAssertTrue(try accepts(release, release: release.publicBase64, backup: ""))
        XCTAssertFalse(try accepts(backup, release: release.publicBase64, backup: ""))
    }

    /// A slip in the pasted line must cost the backup and nothing else: it
    /// verifies nothing, and the release key keeps working.
    func testAMalformedBackupVerifiesNothing() throws {
        let entries: [(String, String)] = [
            ("spaces", "  \n"),
            ("not base64", "###"),
            ("cut short", String(backup.publicBase64.dropLast(4))),
            ("31 bytes", Data(repeating: 1, count: 31).base64EncodedString()),
            ("33 bytes", (backup.privateKey.publicKey.rawRepresentation + Data([1])).base64EncodedString()),
            ("two keys on one line", backup.publicBase64 + "," + dev.publicBase64),
            ("zeros", Data(repeating: 0, count: 32).base64EncodedString()),
            ("the point of order one", (Data([1]) + Data(repeating: 0, count: 31)).base64EncodedString()),
        ]
        for (label, entry) in entries {
            XCTAssertNil(UpdateSignature.trustedBackupKey(for: .github, release: release.publicBase64, dev: nil, backup: entry), label)
            XCTAssertFalse(try accepts(backup, release: release.publicBase64, backup: entry), label)
            XCTAssertTrue(try accepts(release, release: release.publicBase64, backup: entry), label)
        }
    }

    /// The check itself refuses a malformed second key too, whoever calls it.
    func testTheCheckIgnoresABackupThatIsNotAKey() throws {
        let file = try UpdateTestSupport.folder(self).appendingPathComponent("Isla.dmg")
        try image.write(to: file)
        for entry in ["", "###", Data(repeating: 1, count: 31).base64EncodedString()] {
            XCTAssertFalse(UpdateSignature.isValid(
                signatureBase64: backup.sign(image), publicKeyBase64: release.publicBase64, backupKeyBase64: entry, fileURL: file
            ), entry)
        }
    }

    func testTheReleaseKeyRepeatedIsNoBackup() {
        for entry in [release.publicBase64, release.publicBase64 + "\n"] {
            XCTAssertNil(UpdateSignature.trustedBackupKey(for: .github, release: release.publicBase64, dev: nil, backup: entry))
        }
    }

    /// A build made without a usable release key offers only the download page,
    /// and a backup does not change that.
    func testABackupNeverStandsInForAMissingReleaseKey() throws {
        XCTAssertFalse(try accepts(backup, release: nil, backup: backup.publicBase64))
        XCTAssertFalse(try accepts(backup, release: "###", backup: backup.publicBase64))
    }

    /// A public build carries no feed key, and the feed's signature installs
    /// nowhere but from the feed, with a backup or without.
    func testTheFeedsKeyIsNotAcceptedOutsideTheFeed() throws {
        for entry in ["", backup.publicBase64] {
            XCTAssertFalse(try accepts(dev, release: release.publicBase64, backup: entry), "a public build")
            XCTAssertFalse(try accepts(dev, release: release.publicBase64, dev: dev.publicBase64, backup: entry), "a local build on GitHub")
        }
        XCTAssertFalse(try accepts(dev, release: release.publicBase64, dev: dev.publicBase64, backup: dev.publicBase64),
                       "the feed's key pasted as the backup")
    }

    func testTheFeedNeverTrustsTheBackup() throws {
        let feed = UpdateSource.localFeed(try UpdateTestSupport.folder(self))
        XCTAssertTrue(try accepts(dev, from: feed, release: release.publicBase64, dev: dev.publicBase64, backup: backup.publicBase64))
        XCTAssertFalse(try accepts(backup, from: feed, release: release.publicBase64, dev: dev.publicBase64, backup: backup.publicBase64))
    }

    /// The gate on what is committed. A public build leaves the feed's key out
    /// of its Info.plist and so cannot recognise that key pasted into the
    /// backup's place; this can, and `release.sh` runs it before it builds. The
    /// backup is either empty or a key of its own.
    func testTheCommittedBackupIsEmptyOrAKeyOfItsOwn() throws {
        func committed(_ name: String) throws -> String {
            let root = URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            return try String(contentsOf: root.appendingPathComponent("Resources/\(name)"), encoding: .utf8)
        }
        let release = try committed("update-public-key.txt")
        let dev = try committed("update-dev-public-key.txt")
        XCTAssertTrue(UpdateSignature.isUsablePublicKey(release))
        XCTAssertTrue(UpdateSignature.isUsablePublicKey(dev))
        XCTAssertNil(UpdateSignature.trustedBackupKey(for: .github, release: release, dev: dev, backup: dev))
        guard !UpdateSignature.backupPublicKey.isEmpty else { return }
        XCTAssertNotNil(UpdateSignature.trustedBackupKey(for: .github, release: release, dev: dev),
                        "the pasted backup is malformed, or is the release key or the feed's")
    }
}
