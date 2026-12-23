import AppKit
import Foundation
import XCTest
@testable import IslaKit

/// Keeping the replaced app, the marks the new one leaves, and the exchange that
/// puts the old one back: on real folders of the test's own, through the
/// installer's own atomic exchange. Signatures are stood in for by a file, except
/// in the test that signs an app.
@MainActor
final class UpdateRollbackTests: XCTestCase {
    /// `hash` in the app is its code hash; `broken` in it is a broken seal.
    private nonisolated static func rollback() -> UpdateRollback {
        UpdateRollback(
            leavesMarks: { FileManager.default.fileExists(atPath: $0.appendingPathComponent("marks").path) },
            codeHash: { UpdateRollbackTests.name($0) },
            isIntact: { !FileManager.default.fileExists(atPath: $0.appendingPathComponent("broken").path) }
        )
    }

    private nonisolated static func name(_ app: URL) -> String? {
        try? String(contentsOf: app.appendingPathComponent("hash"), encoding: .utf8)
    }

    private struct Rig {
        let apps: URL
        let installed: URL
        let kept: URL
        var bundle: URL { kept.appendingPathComponent(UpdateRollback.bundleName) }
        var executable: URL { bundle.appendingPathComponent(UpdateRollback.executablePath) }
        var here: String? { UpdateRollbackTests.name(installed) }
    }

    private func makeApp(_ url: URL, _ name: String, marks: Bool = true) throws {
        let binary = url.appendingPathComponent(UpdateRollback.executablePath)
        try FileManager.default.createDirectory(at: binary.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("binary".utf8).write(to: binary)
        try Data(name.utf8).write(to: url.appendingPathComponent("hash"))
        if marks { try Data().write(to: url.appendingPathComponent("marks")) }
        let info = try PropertyListSerialization.data(
            fromPropertyList: ["CFBundleShortVersionString": name], format: .xml, options: 0
        )
        try info.write(to: url.appendingPathComponent("Contents/Info.plist"))
    }

    private struct NotPrepared: Error {}

    /// 1.0 replaced by 1.1 through the real preparation and the real swap.
    private func updated() throws -> Rig {
        let apps = try UpdateTestSupport.folder(self)
        let installed = apps.appendingPathComponent("Isla.app", isDirectory: true)
        let staged = apps.appendingPathComponent("staging/Isla.app", isDirectory: true)
        try makeApp(installed, "1.0")
        try makeApp(staged, "1.1")
        guard case .ready(let kept) = Self.rollback().prepare(installed: installed, staged: staged) else { throw NotPrepared() }
        let rig = Rig(apps: apps, installed: installed, kept: kept)
        XCTAssertTrue(try FileManagerSwapper().replace(installed: installed, with: staged, keeping: rig.bundle))
        XCTAssertEqual(rig.here, "1.1")
        XCTAssertEqual(Self.name(rig.bundle), "1.0")
        return rig
    }

    private func makeDefaults() -> UserDefaults {
        let name = "isla-rollback-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: name)?.removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }

    private func putBack(_ rig: Rig, executable: URL? = nil, defaults: UserDefaults? = nil) -> UpdateRollback.Outcome {
        Self.rollback().putBack(
            kept: rig.kept, installed: rig.installed, executable: executable ?? rig.executable,
            defaults: defaults ?? makeDefaults()
        )
    }

    // MARK: Keeping it

    func testTheReplacedAppWaitsWhereNothingTakesItForASecondIsla() throws {
        let rig = try updated()
        XCTAssertEqual(rig.bundle.pathExtension, "", "without its suffix")
        XCTAssertTrue(rig.kept.lastPathComponent.hasPrefix("."), "hidden")
        let mode = try FileManager.default.attributesOfItem(atPath: rig.kept.path)[.posixPermissions] as? NSNumber
        XCTAssertEqual(mode?.intValue, 0o700)
        XCTAssertEqual(rig.kept.deletingLastPathComponent().path, rig.apps.path, "the same volume")
        XCTAssertFalse(UpdateInstaller.isStagingFolderName(rig.kept.lastPathComponent), "a launch sweeps those")
        XCTAssertEqual(UpdateRollback.keptFolders(beside: rig.installed).map(\.lastPathComponent), [rig.kept.lastPathComponent])
    }

    func testNothingIsKeptForAVersionThatLeavesNoMarks() throws {
        let apps = try UpdateTestSupport.folder(self)
        let installed = apps.appendingPathComponent("Isla.app"), staged = apps.appendingPathComponent("staged")
        try makeApp(installed, "1.0")
        try makeApp(staged, "1.1", marks: false)
        guard case .unavailable = Self.rollback().prepare(installed: installed, staged: staged) else { return XCTFail("kept") }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: apps.path).sorted(), ["Isla.app", "staged"])
    }

    func testAnAppThatIsNotIntactIsNotKept() throws {
        let apps = try UpdateTestSupport.folder(self)
        let installed = apps.appendingPathComponent("Isla.app"), staged = apps.appendingPathComponent("staged")
        try makeApp(installed, "1.0")
        try makeApp(staged, "1.1")
        try Data().write(to: installed.appendingPathComponent("broken"))
        guard case .unavailable = Self.rollback().prepare(installed: installed, staged: staged) else { return XCTFail("kept") }
    }

    /// The update is not lost with the way back.
    func testAMoveThatFailsStillUpdatesAndKeepsNothing() throws {
        let apps = try UpdateTestSupport.folder(self)
        let installed = apps.appendingPathComponent("Isla.app"), staged = apps.appendingPathComponent("staged")
        try makeApp(installed, "1.0")
        try makeApp(staged, "1.1")
        var swapper = FileManagerSwapper()
        swapper.move = { _, _ in throw CocoaError(.fileWriteNoPermission) }
        XCTAssertFalse(try swapper.replace(installed: installed, with: staged, keeping: apps.appendingPathComponent("kept")))
        XCTAssertEqual(Self.name(installed), "1.1")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: apps.path), ["Isla.app"])
    }

    #if canImport(ObjectiveC)
    /// The question the installer asks of an update's binary, asked of a real
    /// one that has the updater in it.
    func testABinaryWithThisCodeInItIsRecognised() throws {
        let binary = try XCTUnwrap(Bundle(for: UpdateRollbackTests.self).executableURL)
        XCTAssertTrue(UpdateRollback.holdsMarkText(binary))
        XCTAssertFalse(UpdateRollback.holdsMarkText(URL(fileURLWithPath: "/usr/bin/true")))
    }

    /// The seal of a signed app survives the move to a folder without a suffix,
    /// and its hash is the app's own.
    func testASignedAppIsTheSameAppWhereItWaits() throws {
        let folder = try UpdateTestSupport.folder(self)
        let old = try UpdateTestSupport.tinyApp(in: folder, version: "1.0", build: "1", marker: "old")
        let other = try UpdateTestSupport.tinyApp(in: folder, name: "Other.app", version: "1.1", build: "2", marker: "new")
        let hash = try XCTUnwrap(UpdateRollback.codeHash(of: old))
        XCTAssertNotEqual(hash, UpdateRollback.codeHash(of: other))
        let kept = folder.appendingPathComponent(UpdateRollback.bundleName)
        try FileManager.default.moveItem(at: old, to: kept)
        XCTAssertEqual(UpdateRollback.codeHash(of: kept), hash)
        XCTAssertTrue(BundleUpdateValidator.codeSignatureIsIntact(kept))
        try Data("changed".utf8).write(to: kept.appendingPathComponent("Contents/Resources/marker.txt"))
        XCTAssertFalse(BundleUpdateValidator.codeSignatureIsIntact(kept))
    }
    #endif

    // MARK: Putting it back

    func testTheOldAppGoesBackAndTheVersionIsNotOfferedAgain() throws {
        let rig = try updated()
        let defaults = makeDefaults()
        XCTAssertEqual(putBack(rig, defaults: defaults), .putBack)
        XCTAssertEqual(rig.here, "1.0")
        XCTAssertFalse(FileManager.default.fileExists(atPath: rig.kept.path), "the version that crashes is gone")
        let record = try XCTUnwrap(UpdateHistory.last(in: defaults))
        XCTAssertEqual(record.outcome, UpdateHistory.rolledBack)
        XCTAssertEqual([record.fromVersion, record.toVersion], ["1.0", "1.1"])
        let offers = UpdateOfferMemory(defaults: defaults)
        XCTAssertFalse(offers.isUnanswered("1.1"))
        XCTAssertTrue(offers.isUnanswered("1.2"), "the fix is offered")
    }

    func testAHealthyOrQuitVersionIsNeverReplaced() throws {
        for mark in [UpdateRollback.Mark.healthy, .quit] {
            let rig = try updated()
            let defaults = makeDefaults()
            XCTAssertTrue(UpdateRollback.write(mark, "x", in: rig.kept))
            guard case .notDue = putBack(rig, defaults: defaults) else { return XCTFail("\(mark)") }
            XCTAssertEqual(rig.here, "1.1")
            XCTAssertNil(UpdateHistory.last(in: defaults), "nothing happened, and nothing is said to have")
        }
    }

    /// A later update, or an app dragged in by hand while the shell watched.
    func testAnythingElseInstalledSinceIsLeftAlone() throws {
        let rig = try updated()
        try FileManager.default.removeItem(at: rig.installed)
        try makeApp(rig.installed, "1.2")
        guard case .notDue = putBack(rig) else { return XCTFail("over a newer app") }
        XCTAssertEqual(rig.here, "1.2")
        try FileManager.default.removeItem(at: rig.installed)
        guard case .notDue = putBack(rig) else { return XCTFail("over nothing") }
        XCTAssertNil(rig.here, "an app that was thrown away stays away")
    }

    func testAKeptAppThatChangedIsNotPutBack() throws {
        for change in ["broken", "hash"] {
            let rig = try updated()
            let defaults = makeDefaults()
            try Data("other".utf8).write(to: rig.bundle.appendingPathComponent(change))
            guard case .failed = putBack(rig, defaults: defaults) else { return XCTFail(change) }
            XCTAssertEqual(rig.here, "1.1")
            XCTAssertEqual(UpdateHistory.last(in: defaults)?.outcome, UpdateHistory.rollbackFailed)
        }
    }

    func testOnlyTheKeptAppItselfMayAskAndOnlyFromAFolderOfOurs() throws {
        let rig = try updated()
        guard case .notDue = putBack(rig, executable: rig.installed.appendingPathComponent(UpdateRollback.executablePath))
        else { return XCTFail("asked by another binary") }
        try FileManager.default.setAttributes([.posixPermissions: 0o777], ofItemAtPath: rig.kept.path)
        guard case .notDue = putBack(rig) else { return XCTFail("a folder others can write") }
        XCTAssertEqual(rig.here, "1.1")
    }

    func testAnExchangeThatFailsLeavesTheNewVersionInPlace() throws {
        let rig = try updated()
        let defaults = makeDefaults()
        var rollback = Self.rollback()
        rollback.exchange = { _, _ in EPERM }
        let outcome = rollback.putBack(kept: rig.kept, installed: rig.installed, executable: rig.executable, defaults: defaults)
        XCTAssertEqual(outcome, .failed("errno \(EPERM)"))
        XCTAssertEqual(rig.here, "1.1")
        XCTAssertEqual(Self.name(rig.bundle), "1.0")
        XCTAssertEqual(UpdateHistory.last(in: defaults)?.outcome, UpdateHistory.rollbackFailed)
    }

    func testAnOrdinaryLaunchIsNotTakenForOne() {
        XCTAssertNil(UpdateRollback.exitStatus(forArguments: ["Isla"]))
        XCTAssertNil(UpdateRollback.exitStatus(forArguments: ["Isla", "-psn_0_1", UpdateRollback.putBackArgument]))
        XCTAssertEqual(UpdateRollback.exitStatus(forArguments: ["Isla", UpdateRollback.putBackArgument]), 64)
        XCTAssertTrue(ShellRelauncher.script.contains(UpdateRollback.putBackArgument), "what the shell passes")
    }

    // MARK: The new version's marks

    private func health(_ rig: Rig, defaults: UserDefaults? = nil) -> UpdateHealth? {
        UpdateHealth(installed: rig.installed, processID: 4242, version: "1.1", defaults: defaults ?? makeDefaults())
    }

    private func isGone(_ url: URL) async -> Bool {
        for _ in 0..<500 where FileManager.default.fileExists(atPath: url.path) { try? await Task.sleep(for: .milliseconds(10)) }
        return !FileManager.default.fileExists(atPath: url.path)
    }

    func testALaunchWithNothingKeptHasNothingToSay() throws {
        let apps = try UpdateTestSupport.folder(self)
        let defaults = makeDefaults()
        XCTAssertNil(UpdateHealth(installed: apps.appendingPathComponent("Isla.app"), processID: 1, version: "1", defaults: defaults))
        XCTAssertNil(UpdateHealth(installed: apps.appendingPathComponent("debug"), processID: 1, version: "1", defaults: defaults))
    }

    func testAVersionThatRunsLongEnoughIsProvenAndTheOldAppGoes() async throws {
        let rig = try updated()
        let defaults = makeDefaults()
        UpdateHistory.record(UpdateRecord(
            date: Date(), fromVersion: "1.0", toVersion: "1.1", outcome: UpdateHistory.installed, detail: "kept"
        ), in: defaults)
        let health = try XCTUnwrap(health(rig, defaults: defaults))
        XCTAssertEqual(try String(contentsOf: rig.kept.appendingPathComponent("began"), encoding: .utf8), "4242\n")
        health.watch(after: 0.05, app: NotificationCenter(), workspace: NotificationCenter())
        let gone = await isGone(rig.kept)
        XCTAssertTrue(gone)
        XCTAssertEqual(rig.here, "1.1")
        XCTAssertEqual(UpdateHistory.last(in: defaults)?.outcome, UpdateHistory.healthy)
    }

    /// Quit, or the Mac shutting down, inside the 30 s.
    func testAQuitOrAShutdownIsMarkedAndTheNextLaunchClears() async throws {
        for shutdown in [false, true] {
            let rig = try updated()
            let app = NotificationCenter(), workspace = NotificationCenter()
            let first = try XCTUnwrap(health(rig))
            first.watch(after: 600, app: app, workspace: workspace)
            if shutdown {
                workspace.post(name: NSWorkspace.willPowerOffNotification, object: nil)
            } else {
                app.post(name: NSApplication.willTerminateNotification, object: nil)
            }
            XCTAssertTrue(UpdateRollback.has(.quit, in: rig.kept))
            XCTAssertFalse(UpdateRollback.has(.healthy, in: rig.kept))
            let next = try XCTUnwrap(health(rig))
            next.proven()
            let gone = await isGone(rig.kept)
            XCTAssertTrue(gone)
        }
    }

    /// The version under watch installs the next one and quits for it: that quit
    /// must not settle the next version's watch before it begins.
    func testAQuitForTheNextUpdateDoesNotAnswerForIt() throws {
        let rig = try updated()
        let health = try XCTUnwrap(health(rig))
        let staged = rig.apps.appendingPathComponent("staged")
        try makeApp(staged, "1.2")
        guard case .ready(let next) = Self.rollback().prepare(installed: rig.installed, staged: staged) else { throw NotPrepared() }
        health.quit()
        XCTAssertTrue(UpdateRollback.has(.quit, in: rig.kept))
        XCTAssertFalse(UpdateRollback.has(.quit, in: next))
    }

    func testFoldersThatAreNotOursAreNeverTouched() throws {
        let apps = try UpdateTestSupport.folder(self)
        let fm = FileManager.default
        func folder(_ name: String, _ mode: Int = 0o700) throws -> URL {
            let url = apps.appendingPathComponent(name)
            try fm.createDirectory(at: url, withIntermediateDirectories: false, attributes: [.posixPermissions: mode])
            return url
        }
        let prefix = UpdateRollback.folderPrefix
        _ = try folder("\(prefix)notes")
        _ = try folder("\(prefix)\(UUID().uuidString)\n")
        _ = try folder("\(prefix)\(UUID().uuidString)", 0o755)
        try fm.createSymbolicLink(
            at: apps.appendingPathComponent("\(prefix)\(UUID().uuidString)"), withDestinationURL: try folder("real")
        )
        XCTAssertEqual(UpdateRollback.keptFolders(beside: apps.appendingPathComponent("Isla.app")), [])
    }

    // MARK: The installer

    private func installerRig(keeps: Bool) throws -> (rig: InstallerRig, defaults: UserDefaults) {
        let rig = try InstallerRig(self)
        let defaults = makeDefaults()
        rig.defaults = defaults
        rig.rollback = UpdateRollback(
            leavesMarks: { _ in keeps },
            codeHash: { try? String(contentsOf: $0.appendingPathComponent("marker.txt"), encoding: .utf8) },
            isIntact: { _ in true }
        )
        return (rig, defaults)
    }

    func testAnInstallKeepsTheOldAppAndHandsItToTheRelaunch() async throws {
        let (rig, defaults) = try installerRig(keeps: true)
        rig.build()
        rig.installer.install(rig.release())
        await rig.finish()
        let previous = try XCTUnwrap(rig.relauncher.calls.first).previous
        let kept = try XCTUnwrap(previous)
        let old = kept.appendingPathComponent(UpdateRollback.bundleName).appendingPathComponent("marker.txt")
        XCTAssertEqual(try String(contentsOf: old, encoding: .utf8), "old")
        XCTAssertEqual(rig.leftovers(), [])
        let record = UpdateHistory.last(in: defaults)
        XCTAssertEqual(record?.outcome, UpdateHistory.installed)
        XCTAssertEqual(record?.toVersion, "0.3.1")
    }

    func testASwapThatFailsLeavesNoFolderBehind() async throws {
        let (rig, defaults) = try installerRig(keeps: true)
        rig.swapper.swapper.swap = { _, _ in EACCES }
        rig.build()
        rig.installer.install(rig.release())
        await rig.finish()
        XCTAssertEqual(rig.installer.phase, .failed(.cannotReplace))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: rig.apps.path), ["Isla.app"])
        XCTAssertEqual(UpdateHistory.last(in: defaults)?.detail, "cannotReplace: \(NSPOSIXErrorDomain) \(EACCES)")
    }

    // MARK: The exact reason

    /// The first two both read "invalidUpdate" once.
    func testTheExactReasonIsKept() async throws {
        let cases: [(error: UpdateValidationError, detail: String)] = [
            (.buildNotNewer, "invalidUpdate: buildNotNewer"),
            (.signatureInvalid, "invalidUpdate: signatureInvalid"),
            (.identityChanged, "identityChanged"),
        ]
        for one in cases {
            let (rig, defaults) = try installerRig(keeps: false)
            rig.validator.error = one.error
            rig.build()
            rig.installer.install(rig.release())
            await rig.finish()
            let record = UpdateHistory.last(in: defaults)
            XCTAssertEqual(record?.outcome, UpdateHistory.failed)
            XCTAssertEqual(record?.detail, one.detail)
        }
    }

    func testAnErrorIsNamedByItsDomainAndNeverByItsPath() {
        let error = NSError(domain: NSCocoaErrorDomain, code: 513, userInfo: [NSFilePathErrorKey: "/Users/someone/Applications"])
        XCTAssertEqual(UpdateInstaller.reason(for: error), "\(NSCocoaErrorDomain) 513")
    }

    func testACancelIsNotAResult() async throws {
        let (rig, defaults) = try installerRig(keeps: false)
        rig.downloader.holdImage = true
        rig.build()
        rig.installer.install(rig.release())
        await rig.until("the download") {
            if case .downloading(let received, _) = rig.installer.phase { return received > 0 }
            return false
        }
        rig.installer.cancel()
        await rig.finish()
        XCTAssertNil(UpdateHistory.last(in: defaults))
    }

    func testTheHistoryKeepsOneShortRecordAndReadsNothingFromNonsense() {
        let defaults = makeDefaults()
        XCTAssertNil(UpdateHistory.last(in: defaults))
        defaults.set(Data("nonsense".utf8), forKey: UpdateHistory.key)
        XCTAssertNil(UpdateHistory.last(in: defaults))
        UpdateHistory.record(UpdateRecord(
            date: Date(timeIntervalSince1970: 1), fromVersion: "1", toVersion: "2", outcome: "later",
            detail: String(repeating: "x", count: 999)
        ), in: defaults)
        XCTAssertEqual(UpdateHistory.last(in: defaults)?.detail.count, UpdateHistory.maxDetailLength)
        XCTAssertEqual(UpdateHistory.last(in: defaults)?.outcome, "later")
    }
}
