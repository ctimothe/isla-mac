import AppKit
import CryptoKit
import OSLog
import ServiceManagement

/// What someone can paste into a bug report without knowing what matters.
///
/// Before this there was no way for anyone but the owner to see why the app
/// misbehaved. There was no crash reporter and no log subsystem, and the
/// `DI_*` hooks only work for someone launching the binary from a terminal.
/// A report from a stranger said "the island is empty", and nothing in it
/// could be reproduced.
///
/// It holds the state that has decided every past bug: version, macOS, model,
/// displays and notches, how Now Playing is being read and why not, whether
/// the download quarantine or the signature could be refusing the helper, the
/// settings that change behaviour, the shortcuts, where updates come from and
/// how the last one ended, whether the run before this one quit, and this run's
/// own log for the last half hour. It holds nothing the user played, copied or translated.
/// Settings reads no content, and the log redacts every value not marked
/// public (see `Log`).
enum Diagnostics {
    struct Display: Equatable {
        var name: String
        var points: CGSize
        var scale: CGFloat
        var hasNotch: Bool
    }

    struct Snapshot {
        var version: String
        var build: String
        var macOS: String
        var model: String
        var architecture: String
        var displays: [Display]
        var nowPlaying: String
        var helperPresent: Bool
        var appQuarantined: Bool
        var helperQuarantined: Bool
        var signature: String
        /// Whether the bundle's seal, the helper dylib included, verifies.
        /// Report-only (G-028): a mismatch here is evidence for an issue, not
        /// a reason the helper was refused.
        var helperSignature: String = "not checked"
        var lockScreenSPI: Bool
        /// Privacy & Security > Paste from Other Apps, as the system answers
        /// it for Isla. Under Don't Allow the clipboard poll stops itself and
        /// history goes quiet; "my clipboard history is empty" was a report
        /// nothing in here could explain (J-001).
        var pasteFromOtherApps: ClipboardAccess = .unknown
        /// Where updates come from, and why not the local feed when it is set
        /// (`UpdateSource.reportName`).
        var updateSource: String = "GitHub"
        /// How the last Update Now ended. The process that ran it has quit, so
        /// its log is out of reach.
        var lastUpdate: UpdateRecord?
        /// How the run before this one ended, for the same reason.
        var previousRun: RunMark.Ended?
        var lastUncleanRun: RunMark.Ended?
        var settings: [(String, String)]
        var shortcuts: [(String, String)]
        var log: [String]
    }

    /// The report as text. Pure, so a test can hold its shape.
    static func render(_ snapshot: Snapshot) -> String {
        var lines: [String] = []
        lines.append("Isla \(snapshot.version) (\(snapshot.build))")
        lines.append("macOS \(snapshot.macOS), \(snapshot.model), \(snapshot.architecture)")
        lines.append("")
        lines.append("Displays")
        if snapshot.displays.isEmpty { lines.append("  none") }
        for display in snapshot.displays {
            let size = "\(Int(display.points.width))×\(Int(display.points.height)) pt @\(Int(display.scale))x"
            lines.append("  \(display.name): \(size), \(display.hasNotch ? "notch" : "no notch")")
        }
        lines.append("")
        lines.append("Runs and updates")
        lines.append("  previous run: \(snapshot.previousRun.map(describe) ?? "not recorded")")
        // Named only when it says something the line above does not.
        if let unclean = snapshot.lastUncleanRun, unclean != snapshot.previousRun {
            lines.append("  last run that did not quit: \(describe(unclean))")
        }
        lines.append("  last update: \(snapshot.lastUpdate.map(describe) ?? "none recorded")")
        lines.append("  updates from: \(snapshot.updateSource)")
        lines.append("")
        lines.append("Now Playing")
        lines.append("  route: \(snapshot.nowPlaying)")
        lines.append("  helper in bundle: \(yesNo(snapshot.helperPresent))")
        lines.append("  app quarantined: \(yesNo(snapshot.appQuarantined))")
        lines.append("  helper quarantined: \(yesNo(snapshot.helperQuarantined))")
        lines.append("  signature: \(snapshot.signature)")
        lines.append("  helper signature: \(snapshot.helperSignature)")
        lines.append("  lock-screen SPI: \(snapshot.lockScreenSPI ? "available" : "missing")")
        lines.append("")
        lines.append("Settings")
        for (name, value) in snapshot.settings { lines.append("  \(name): \(value)") }
        lines.append("  Paste from Other Apps: \(describe(snapshot.pasteFromOtherApps))")
        lines.append("")
        lines.append("Shortcuts")
        for (name, value) in snapshot.shortcuts { lines.append("  \(name): \(value)") }
        lines.append("")
        lines.append("Log (this run, last 30 minutes)")
        if snapshot.log.isEmpty { lines.append("  nothing logged") }
        lines.append(contentsOf: snapshot.log.map { "  " + $0 })
        return lines.joined(separator: "\n") + "\n"
    }

    private static func describe(_ run: RunMark.Ended) -> String {
        let start = "Isla \(run.version), started \(timestamp(run.started))"
        guard let quit = run.quit else {
            return "did not quit (a crash, a force quit or lost power): \(start)"
        }
        return "quit normally at \(timestamp(quit)): \(start)"
    }

    private static func describe(_ update: UpdateRecord) -> String {
        var text = "\(update.fromVersion) to \(update.toVersion), \(update.outcome)"
        if !update.detail.isEmpty { text += " (\(update.detail))" }
        return text + ", \(timestamp(update.date))"
    }

    /// With its offset: the reader of a report is rarely in the reporter's
    /// time zone.
    private static func timestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm Z"
        return formatter.string(from: date)
    }

    private static func yesNo(_ value: Bool) -> String { value ? "yes" : "no" }

    /// `unknown` is the system's `.default`, which AppKit reports until Isla
    /// has raised its first pasteboard alert (it is not listed in System
    /// Settings until then), or a macOS before 15.4 that has no such switch.
    /// `ClipboardStore` reads both as allowed.
    private static func describe(_ access: ClipboardAccess) -> String {
        switch access {
        case .unknown: return "default"
        case .ask: return "ask"
        case .allowed: return "allowed"
        case .denied: return "denied"
        }
    }

    // MARK: - Reading the live app

    /// - Parameter clipboardAccess: what the system answers now, not what
    ///   the clipboard store last acted on. A seam, because a test cannot
    ///   set the switch, and reading the access behaviour reads no content.
    ///   Asked of the settled pasteboard, which is why the default is nil
    ///   rather than an argument: a default is evaluated off the main actor.
    /// - Parameter defaults: where the run mark and the last update are kept.
    @MainActor
    static func current(
        media: MediaController, hotKeys: HotKeyCenter? = nil,
        clipboardAccess: ClipboardAccess? = nil,
        defaults: UserDefaults = .standard,
        includeLog: Bool = true
    ) -> Snapshot {
        let hotKeys = hotKeys ?? .shared
        let info = Bundle.main.infoDictionary ?? [:]
        let helper = Bundle.main.path(forResource: ProductIdentity.helperResourceName, ofType: "dylib")
        let nowPlaying = media.fallbackReason.map { "Music and Spotify only (\($0.rawValue))" } ?? "Now Playing"
        let settings: [(String, String)] = [
            ("Show Lyrics", onOff(NotchViewModel.showLyricsEnabled)),
            ("Look Up Lyrics Online", onOff(NotchViewModel.onlineLyricsEnabled)),
            ("Translate Online", onOff(NotchViewModel.onlineTranslationEnabled)),
            ("Music Only", onOff(NotchViewModel.musicOnlyEnabled)),
            ("Open on Hover", onOff(NotchViewModel.opensOnHoverEnabled)),
            ("Show on Lock Screen", onOff(NotchViewModel.showOnLockScreenEnabled)),
            ("Hide from Screen Recording", onOff(NotchViewModel.hideFromCaptureEnabled)),
            ("Clipboard History", onOff(NotchViewModel.clipboardHistoryEnabled)),
            ("Charging", onOff(NotchViewModel.chargingEnabled)),
            ("Headphones Connecting", onOff(NotchViewModel.headphonesEnabled)),
            ("New Tracks", onOff(NotchViewModel.newTracksEnabled)),
            ("Check for Updates Automatically", onOff(UpdateCheck.automaticEnabled)),
            ("Launch at Login", SMAppService.mainApp.status == .enabled ? "on" : "off"),
            ("Panel Width", "\(Int(NotchViewModel.bodyWidth)) pt"),
            ("Drawn Glass", onOff(defaults.bool(forKey: "drawnGlass"))),
        ]
        let shortcuts = HotKeyAction.allCases.map { action -> (String, String) in
            var value = hotKeys.bindings[action]?.displayString ?? "none"
            if hotKeys.refused.contains(action) { value += " (refused)" }
            return (action.rawValue, value)
        }
        return Snapshot(
            version: (info["CFBundleShortVersionString"] as? String) ?? "dev",
            build: (info["CFBundleVersion"] as? String) ?? "dev",
            macOS: ProcessInfo.processInfo.operatingSystemVersionString,
            model: sysctlString("hw.model") ?? "unknown",
            architecture: architecture,
            // By kind, not by name. An AirPlay or Sidecar display is named
            // after its device, which is usually named after its owner.
            displays: NSScreen.screens.map { screen in
                let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
                return Display(
                    name: id.map { CGDisplayIsBuiltin($0) != 0 } == true ? "built-in" : "external",
                    points: screen.frame.size,
                    scale: screen.backingScaleFactor,
                    hasNotch: screen.safeAreaInsets.top > 0
                )
            },
            nowPlaying: nowPlaying,
            helperPresent: helper != nil,
            appQuarantined: isQuarantined(Bundle.main.bundlePath),
            helperQuarantined: helper.map(isQuarantined) ?? false,
            signature: signature(of: Bundle.main.bundleURL),
            helperSignature: NowPlayingFeed.helperSignature,
            lockScreenSPI: SkyLight.shared != nil,
            pasteFromOtherApps: clipboardAccess ?? ClipboardStore.systemAccess(of: PasteboardRead.general),
            updateSource: UpdateSource.current.reportName(ignored: UpdateSource.ignoredFeed),
            lastUpdate: UpdateHistory.last(in: defaults),
            previousRun: RunMark.previous(in: defaults),
            lastUncleanRun: RunMark.lastUnclean(in: defaults),
            settings: settings,
            shortcuts: shortcuts,
            log: includeLog ? recentLog() : []
        )
    }

    /// Copies the report, marked transient so Isla's own clipboard history and
    /// other clipboard managers leave it out. It is a few hundred lines meant
    /// for one paste, not something to keep.
    ///
    /// The log is read off the main thread. Opening the process's log store
    /// and scanning half an hour of it measured several seconds, and on the
    /// main thread that froze the panel the button sits in. Everything else is
    /// read on the main actor, where it lives, before the hop.
    @MainActor
    static func copyToPasteboard(media: MediaController) async {
        var snapshot = current(media: media, includeLog: false)
        snapshot.log = await Task.detached(priority: .userInitiated) { recentLog() }.value
        let pasteboard = PasteboardRead.general
        pasteboard.clearContents()
        pasteboard.setString(render(snapshot), forType: .string)
        pasteboard.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
    }

    /// The bug form on GitHub, which asks for this report.
    static let reportURL = URL(string: "\(ProductIdentity.homepage)/issues/new?template=bug_report.yml")!

    private static func onOff(_ value: Bool) -> String { value ? "on" : "off" }

    private static var architecture: String {
        #if arch(arm64)
        return "arm64"
        #else
        return sysctlInt("sysctl.proc_translated") == 1 ? "x86_64 (Rosetta)" : "x86_64"
        #endif
    }

    private static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        return String(cString: buffer)
    }

    private static func sysctlInt(_ name: String) -> Int32? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return value
    }

    /// Whether macOS still holds the download quarantine on `path`. A
    /// quarantined helper dylib is the usual reason the reader is refused.
    static func isQuarantined(_ path: String) -> Bool {
        getxattr(path, "com.apple.quarantine", nil, 0, 0, 0) >= 0
    }

    /// The certificate Isla's releases are signed with, as
    /// `Scripts/signing-identity.sha1` holds it for the release scripts; a test
    /// holds the two together. Used to name the signer and for nothing else:
    /// what an update must satisfy is the running copy's own requirement
    /// (`BundleUpdateValidator`).
    static let releaseCertificateSHA1 = "ADCCA2E30377AFFC9F7796CED0EF7F2AFD56EB22"

    /// Who signed the bundle, as far as its signing information says.
    private static func signature(of url: URL) -> String {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code else {
            return "unsigned"
        }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let dictionary = info as? [String: Any]
        else { return "unreadable" }
        // Leaf first.
        let certificates = dictionary[kSecCodeInfoCertificates as String] as? [SecCertificate]
        return signerName(
            adHoc: BundleUpdateValidator.isAdHoc(code),
            team: dictionary[kSecCodeInfoTeamIdentifier as String] as? String,
            leafSHA1: certificates?.first.map { sha1(SecCertificateCopyData($0) as Data) }
        )
    }

    private static func sha1(_ data: Data) -> String {
        Insecure.SHA1.hash(data: data).map { String(format: "%02X", $0) }.joined()
    }

    /// The signer's name. Ad-hoc is what the signature's own flag says, not
    /// what is left when there is no team: Isla's release certificate is
    /// self-signed and has none, so every correct release called itself ad-hoc
    /// (system design review, 2026-12-23).
    ///
    /// - Parameter adHoc: nil when the flags cannot be read. Unsigned code reads,
    ///   and is not ad-hoc (`UpdateValidatorTests`).
    static func signerName(adHoc: Bool?, team: String?, leafSHA1: String?) -> String {
        if adHoc == true { return "ad-hoc" }
        if let leafSHA1, leafSHA1.caseInsensitiveCompare(releaseCertificateSHA1) == .orderedSame {
            return "Isla Code Signing (the release certificate)"
        }
        if let team { return "Developer ID (\(team))" }
        if let leafSHA1 { return "another certificate (SHA-1 \(leafSHA1))" }
        return adHoc == nil ? "unreadable" : "unsigned"
    }

    /// Isla's own entries for the last half hour, newest last, at most 300.
    /// Reading the current process's log needs no entitlement. The runs before
    /// it are out of reach on purpose: `.system` asks for an administrator and
    /// `com.apple.logging.local-store`, and would hand Isla every app's lines.
    /// What is worth knowing of an earlier run is in `RunMark` and
    /// `UpdateHistory` instead.
    nonisolated static func recentLog(minutes: Double = 30, limit: Int = 300) -> [String] {
        guard let store = try? OSLogStore(scope: .currentProcessIdentifier) else { return [] }
        let start = store.position(date: Date().addingTimeInterval(-minutes * 60))
        let predicate = NSPredicate(format: "subsystem == %@", Log.subsystem)
        guard let entries = try? store.getEntries(at: start, matching: predicate) else { return [] }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm:ss.SSS"
        var lines: [String] = []
        for case let entry as OSLogEntryLog in entries {
            lines.append("\(formatter.string(from: entry.date)) [\(entry.category)] \(entry.composedMessage)")
        }
        return Array(lines.suffix(limit))
    }
}
