import AppKit
import Darwin
import Foundation
import Security

// What stands behind a release that dies at launch.
//
// The old app used to be deleted the moment the new one took its place, and the
// first check for a later release is 20 s after launch: a version that crashed
// before that could never be fixed by the next one, on any Mac it had reached
// (review 2026-12-23). So the old app is kept until the new one has run for
// half a minute, and is put back if the new one keeps dying before that.
//
// Four parts, in the order they happen:
//
// 1. `UpdateRollback.prepare`, in the old version before the swap: a folder
//    beside the app for the old bundle, and a note of exactly which two copies
//    are being exchanged.
// 2. `UpdateHealth`, in the new version: "I began", then "I am healthy" after
//    30 s, or "I was quit".
// 3. `ShellRelauncher`, between the two: starts the new version and watches.
// 4. `UpdateRollback.putBack`, in the kept old version's own binary, run by the
//    shell: the shell only decides *that* a rollback is due; exchanging apps is
//    never a script's work. In here it is the installer's one atomic exchange,
//    behind the same signature check, by a process that is Isla.

/// The folder a kept app waits in, beside the installed app:
///
///     .Isla-previous-<UUID>/     owner-only, hidden, so Spotlight skips it
///         bundle/                the old Isla.app, without the suffix that
///                                would make it a second Isla to LaunchServices
///         update.json            `Manifest`
///         began, healthy, quit   the new version's marks
///
/// Not the installer's own staging prefix: a launch sweeps that away.
struct UpdateRollback: Sendable {
    static let folderPrefix = ".Isla-previous-"
    static let bundleName = "bundle"
    static let manifestName = "update.json"
    static let executablePath = "Contents/MacOS/Isla"

    enum Mark: String { case began, healthy, quit }

    /// What a healthy mark holds, and what an update's binary is searched for
    /// before the old app is kept at all: a version without this file never
    /// leaves a mark, and would look like a crash the first time it was quit.
    /// Longer than fifteen bytes, so the compiler stores it whole in the binary
    /// and not inside an instruction.
    static let markText = "isla-update-health-mark-v1"

    /// Which two copies were exchanged. The hashes are the code directories',
    /// which cover every file in the bundle.
    struct Manifest: Codable, Equatable {
        var fromVersion: String
        var toVersion: String
        var fromHash: String
        var toHash: String
    }

    enum Preparation: Equatable {
        /// The folder made for the old app, still without it.
        case ready(URL)
        /// The update goes on without a way back, for this reason.
        case unavailable(String)
    }

    var leavesMarks: @Sendable (URL) -> Bool = { UpdateRollback.binaryHoldsMarkText($0) }
    var codeHash: @Sendable (URL) -> String? = { UpdateRollback.codeHash(of: $0) }
    var isIntact: @Sendable (URL) -> Bool = { BundleUpdateValidator.codeSignatureIsIntact($0) }
    /// The installer's exchange, 0 or an errno.
    var exchange: @Sendable (_ kept: URL, _ installed: URL) -> Int32 = { FileManagerSwapper().swap($0, $1) }

    // MARK: Before the swap

    /// Makes the folder and its manifest. Everything that could stop a rollback
    /// later is asked now, because an app that cannot be put back is not worth
    /// keeping, and none of it stops the update.
    func prepare(installed: URL, staged: URL) -> Preparation {
        guard leavesMarks(staged) else { return .unavailable("the new version leaves no health mark") }
        guard isIntact(installed), let fromHash = codeHash(installed) else { return .unavailable("the previous app is not intact") }
        guard let toHash = codeHash(staged), toHash != fromHash else { return .unavailable("the new app has no hash of its own") }
        let manifest = Manifest(
            fromVersion: Self.version(of: installed), toVersion: Self.version(of: staged),
            fromHash: fromHash, toHash: toHash
        )
        let folder = installed.deletingLastPathComponent()
            .appendingPathComponent("\(Self.folderPrefix)\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(
                at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700]
            )
            try JSONEncoder().encode(manifest).write(to: folder.appendingPathComponent(Self.manifestName), options: .atomic)
            return .ready(folder)
        } catch {
            Self.remove(folder)
            return .unavailable("no folder for the previous app")
        }
    }

    // MARK: Putting the old app back

    enum Outcome: Equatable {
        case putBack
        /// Nothing was touched, and nothing should have been.
        case notDue(String)
        /// It was due and could not be done; the new app is still in place.
        case failed(String)
    }

    /// Exchanges the kept app and the installed one, if every fact still holds:
    /// the folder is ours, the new version left no mark, the installed app is
    /// the very copy that update put there (never over a newer one, or one
    /// installed by hand since), and the kept one is the very copy it replaced,
    /// with its signature intact. `executable` is the running binary, which
    /// must be the kept app's own.
    func putBack(kept folder: URL, installed: URL, executable: URL?, defaults: UserDefaults, now: Date = Date()) -> Outcome {
        let bundle = folder.appendingPathComponent(Self.bundleName, isDirectory: true)
        guard Self.isKeptFolder(folder), installed.pathExtension == "app",
              Self.realPath(folder.deletingLastPathComponent()) == Self.realPath(installed.deletingLastPathComponent())
        else { return .notDue("not a folder of ours beside the app") }
        guard let executable, Self.realPath(executable) == Self.realPath(bundle.appendingPathComponent(Self.executablePath))
        else { return .notDue("not run from the kept app") }
        guard !Self.has(.healthy, in: folder), !Self.has(.quit, in: folder) else { return .notDue("the new version is healthy") }
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(Self.manifestName)),
              let manifest = try? JSONDecoder().decode(Manifest.self, from: data)
        else { return .notDue("no manifest") }
        guard codeHash(installed) == manifest.toHash else { return .notDue("the installed app is not the one this update put there") }

        func finish(_ outcome: String, _ detail: String) {
            UpdateHistory.record(UpdateRecord(
                date: now, fromVersion: manifest.fromVersion, toVersion: manifest.toVersion, outcome: outcome, detail: detail
            ), in: defaults)
        }
        guard codeHash(bundle) == manifest.fromHash, isIntact(bundle) else {
            finish(UpdateHistory.rollbackFailed, "the kept app is not the one that was replaced")
            return .failed("the kept app is not the one that was replaced")
        }
        // Only the exchange, with no second way: anything that is not atomic
        // could leave no Isla at all, which is worse than one that crashes.
        let code = exchange(bundle, installed)
        guard code == 0 else {
            finish(UpdateHistory.rollbackFailed, "the exchange failed, errno \(code)")
            return .failed("errno \(code)")
        }
        finish(UpdateHistory.rolledBack, "the new version ended before it had run for \(Int(UpdateHealth.provenAfter)) s, twice")
        // The island does not offer that version again by itself; the next one
        // it does, and Settings still lists it for a person who asks.
        let offers = UpdateOfferMemory(defaults: defaults)
        if offers.isUnanswered(manifest.toVersion) { offers.remember(manifest.toVersion) }
        // The folder now holds the version that crashes.
        Self.remove(folder)
        return .putBack
    }

    /// The argument the shell runs the kept binary with.
    static let putBackArgument = "--put-previous-version-back"

    /// `Isla --put-previous-version-back <folder> <installed app>`: does it and
    /// returns the exit status, or nil for every ordinary launch. Asked before
    /// there is an `NSApplication`, so this process never registers as an app:
    /// no second Isla for `LaunchGuard`, no island, no Dock.
    static func exitStatus(forArguments arguments: [String]) -> Int32? {
        guard arguments.count > 1, arguments[1] == putBackArgument else { return nil }
        guard arguments.count == 4 else { return 64 }
        // A bundle without its suffix is still this bundle by its place on
        // disk; the suite is for a system that reads it otherwise.
        let own = Bundle.main.bundleIdentifier == ProductIdentity.bundleIdentifier
        guard let defaults = own ? UserDefaults.standard : UserDefaults(suiteName: ProductIdentity.bundleIdentifier) else { return 70 }
        let outcome = UpdateRollback().putBack(
            kept: URL(fileURLWithPath: arguments[2], isDirectory: true),
            installed: URL(fileURLWithPath: arguments[3], isDirectory: true),
            executable: Bundle.main.executableURL, defaults: defaults
        )
        // This process is about to end, and the record with it.
        defaults.synchronize()
        Log.updates.notice("update rollback: \(String(describing: outcome), privacy: .public)")
        return outcome == .putBack ? 0 : 1
    }

    // MARK: The folder

    /// The kept folders beside `installed` that are this user's.
    static func keptFolders(beside installed: URL) -> [URL] {
        let parent = installed.deletingLastPathComponent()
        let names = (try? FileManager.default.contentsOfDirectory(atPath: parent.path)) ?? []
        return names.filter { $0.hasPrefix(folderPrefix) }
            .map { parent.appendingPathComponent($0, isDirectory: true) }
            .filter { isKeptFolder($0) }
    }

    /// Named exactly like one, a real directory and not a link, this user's, and
    /// closed to everybody else: /Applications is writable by every admin, and a
    /// folder one of them planted must not decide which Isla runs.
    static func isKeptFolder(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        guard name.hasPrefix(folderPrefix) else { return false }
        let rest = String(name.dropFirst(folderPrefix.count))
        guard rest.utf8.count == 36, UUID(uuidString: rest) != nil else { return false }
        var info = stat()
        guard lstat(url.path, &info) == 0 else { return false }
        return (info.st_mode & S_IFMT) == S_IFDIR && info.st_uid == getuid() && (info.st_mode & 0o077) == 0
    }

    static func has(_ mark: Mark, in folder: URL) -> Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent(mark.rawValue).path)
    }

    static func write(_ mark: Mark, _ text: String, in folder: URL) -> Bool {
        // Atomic, so the shell never reads half a process id.
        (try? Data("\(text)\n".utf8).write(to: folder.appendingPathComponent(mark.rawValue), options: .atomic)) != nil
    }

    /// The app first and the marks after it, so whoever looks half way through
    /// finds either no app to put back or the mark that says not to.
    static func remove(_ folder: URL) {
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(bundleName))
        try? FileManager.default.removeItem(at: folder)
    }

    // MARK: Reading an app

    static func version(of app: URL) -> String {
        let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")) as? [String: Any]
        return info?["CFBundleShortVersionString"] as? String ?? "unknown"
    }

    static func binaryHoldsMarkText(_ app: URL) -> Bool {
        holdsMarkText(app.appendingPathComponent(executablePath))
    }

    static func holdsMarkText(_ binary: URL) -> Bool {
        guard let data = try? Data(contentsOf: binary, options: .mappedIfSafe) else { return false }
        return data.range(of: Data(markText.utf8)) != nil
    }

    /// The code directory hash of an app's signature, as hex; nil for one that
    /// is not signed. Not a check: `isIntact` says whether the files match it.
    static func codeHash(of app: URL) -> String? {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, [], &info) == errSecSuccess,
              let hash = (info as? [String: Any])?[kSecCodeInfoUnique as String] as? Data, !hash.isEmpty
        else { return nil }
        return hash.map { String(format: "%02x", $0) }.joined()
    }

    private static func realPath(_ url: URL) -> String { url.resolvingSymlinksInPath().standardizedFileURL.path }
}

// MARK: - The new version's side

/// The marks a freshly updated Isla leaves for the shell that started it, and
/// the end of the app it replaced.
///
/// Made at every launch and idle at nearly all of them: with no kept folder
/// beside the app there is nothing to say. The folders are listed once, at the
/// start: the one this copy makes later, when it installs an update itself, is
/// the next version's to mark, and this copy's own quit must not settle it.
@MainActor
final class UpdateHealth {
    /// Past the first check for updates (20 s), so a version that lives this
    /// long can be fixed by the next one.
    nonisolated static let provenAfter: TimeInterval = 30

    let folders: [URL]
    private let version: String
    private let defaults: UserDefaults
    private var settled = false
    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []

    /// Nil when no update is waiting to be judged.
    init?(installed: URL, processID: Int32, version: String, defaults: UserDefaults) {
        guard installed.pathExtension == "app" else { return nil }
        folders = UpdateRollback.keptFolders(beside: installed)
        guard !folders.isEmpty else { return nil }
        self.version = version
        self.defaults = defaults
        // The first thing the new version does, before AppKit: from here the
        // shell knows which process to watch.
        for folder in folders { _ = UpdateRollback.write(.began, String(processID), in: folder) }
    }

    /// Watches for the two good ends: 30 s on a main thread that still turns,
    /// or a quit. The clock stops while the Mac sleeps. Shutting down counts as
    /// a quit from its first notice, because an app too slow to leave is killed.
    func watch(
        after delay: TimeInterval = UpdateHealth.provenAfter,
        app: NotificationCenter = .default, workspace: NotificationCenter? = nil
    ) {
        let workspace = workspace ?? NSWorkspace.shared.notificationCenter
        for (center, name) in [(app, NSApplication.willTerminateNotification), (workspace, NSWorkspace.willPowerOffNotification)] {
            let token = center.addObserver(forName: name, object: nil, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated { self?.quit() }
            }
            observers.append((center, token))
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            MainActor.assumeIsolated { self?.proven() }
        }
    }

    /// Healthy: the app this one replaced is no longer needed. Also what clears
    /// a folder an earlier launch left, after a quit or a power cut.
    func proven() {
        guard !settled else { return }
        settle(.healthy)
        if var record = UpdateHistory.last(in: defaults), record.outcome == UpdateHistory.installed, record.toVersion == version {
            record.outcome = UpdateHistory.healthy
            UpdateHistory.record(record, in: defaults)
        }
        let folders = folders
        DispatchQueue.global(qos: .utility).async { folders.forEach(UpdateRollback.remove) }
    }

    /// Quit before the 30 s: not a crash. The kept app stays for the next launch
    /// to clear, because this one has proven nothing.
    func quit() {
        guard !settled else { return }
        settle(.quit)
    }

    private func settle(_ mark: UpdateRollback.Mark) {
        settled = true
        for observer in observers { observer.center.removeObserver(observer.token) }
        observers.removeAll()
        for folder in folders where !UpdateRollback.write(mark, UpdateRollback.markText, in: folder) {
            // A full disk takes no mark, and silence is what the shell reads as
            // a crash. With no app to put back it can do nothing.
            UpdateRollback.remove(folder)
        }
    }
}
