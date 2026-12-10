import Foundation

/// What Low Power Mode from the Alert runs outside Isla. Tests stand in for
/// it, so no test ever runs `sudo`, `osascript`, `visudo` or `pmset`, or
/// touches `/etc` (`LowPowerApprovalTests`).
protocol PrivilegedShell: Sendable {
    /// Runs `script` as root through macOS's own administrator dialog. Isla
    /// never sees the password.
    func runAsAdministrator(_ script: String, prompt: String) -> AdministratorOutcome
    /// Runs a program that cannot prompt. The exit status, or nil when it did
    /// not end within `timeout` (it is then terminated).
    func run(_ path: String, _ arguments: [String], timeout: TimeInterval) -> Int32?
    func fileExists(_ path: String) -> Bool
}

enum AdministratorOutcome: Equatable, Sendable {
    case done
    /// The person pressed Cancel in the dialog.
    case cancelled
    case failed
}

/// Low Power Mode from the Alert (spec §5.6, §13, §17; boards
/// `SettingsLowPowerApproval`, `AlertBatteryLow`, `PlayBatteryLow`).
///
/// macOS lets only root switch Low Power Mode, and an alert that is up for
/// five seconds is no place for a password. So the approval is asked once,
/// from the row in Settings › General, and kept as a one-line sudoers rule
/// that allows the signed-in user exactly one command, with exactly these
/// arguments and nothing else:
///
///     <user> ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1
///
/// in `/etc/sudoers.d/isla-lowpowermode` (root:wheel, 0440), checked by
/// `visudo` before it is installed. The click then runs
/// `sudo -n /usr/bin/pmset -b lowpowermode 1`, which can never prompt: `-n`
/// fails instead. It can only turn the mode on; turning it off stays in
/// System Settings. Removing Isla does not remove the rule; switching the row
/// off does, or `sudo rm /etc/sudoers.d/isla-lowpowermode`.
///
/// Off by default: it changes a system-wide setting (AGENTS.md, what leaves
/// the Mac). The row is on while the rule is installed: a refused dialog or a
/// failed install puts it back off, and a rule that is gone turns it off at
/// launch. A rule that is installed but that `sudo` will not take keeps the
/// row on, so switching it off can still remove the file, and the click
/// falls back to Battery settings (`Note.notWorking`).
@MainActor
final class LowPowerApproval: ObservableObject {
    nonisolated static let key = "island.lowPowerFromAlert"
    nonisolated static let rulePath = "/etc/sudoers.d/isla-lowpowermode"
    nonisolated static let pmset = "/usr/bin/pmset"
    /// `-b`, the battery's profile, and not `-a`: Low Power Mode then ends by
    /// itself on the charger, as the iPhone's does, instead of staying on for
    /// good with nothing in Isla to turn it off (the review of 2026-12-11).
    /// On battery it takes effect at once.
    nonisolated static let pmsetArguments = ["-b", "lowpowermode", "1"]
    nonisolated static let sudo = "/usr/bin/sudo"
    /// `pmset` answers at once; a wait past this is something wrong, and the
    /// click falls back to Battery settings rather than hang on it.
    nonisolated static let timeout: TimeInterval = 5

    /// The line under the row, once something has happened to it.
    enum Note: Equatable, Sendable {
        case approved
        case refused
        /// Switching it off was cancelled, so the rule is still installed.
        case stillInstalled
        /// The rule is installed but `sudo` will not take it without a
        /// password (another rule after it, say): the click opens Battery
        /// settings, and switching the row off removes the file.
        case notWorking
    }

    @Published private(set) var isOn: Bool
    @Published private(set) var note: Note?
    /// The dialog is up: the switch waits in the on position at half strength.
    @Published private(set) var isAsking = false

    private let shell: PrivilegedShell
    private let defaults: UserDefaults
    private let userName: String

    /// Whether a click turns the mode on, rather than opening Battery settings.
    var clickTurnsItOn: Bool { isOn && note != .notWorking }

    /// For the test that holds a test process's stores to a shell that runs
    /// nothing.
    var runsNothingForTests: Bool { shell is RefusingShell }

    init(shell: PrivilegedShell, defaults: UserDefaults, userName: String = NSUserName()) {
        self.shell = shell
        self.defaults = defaults
        self.userName = userName
        isOn = defaults.bool(forKey: Self.key)
    }

    // MARK: The rule and the scripts

    /// The rule for `user`, or nil when the name is not a plain account name:
    /// it goes into a root-owned file, so anything else is refused rather
    /// than escaped.
    nonisolated static func rule(for user: String) -> String? {
        guard user.range(of: #"^[a-z_][a-z0-9_.-]*$"#, options: .regularExpression) != nil else { return nil }
        return "\(user) ALL=(root) NOPASSWD: \(pmset) \(pmsetArguments.joined(separator: " "))"
    }

    /// Writes the rule to a fresh temporary file, checks it with `visudo` and
    /// installs it root:wheel 0440; nothing else. The temporary file goes
    /// whatever happens, and a rule `visudo` refuses is never installed.
    nonisolated static func installScript(rule: String) -> String {
        "tmp=$(/usr/bin/mktemp /tmp/isla-lowpowermode.XXXXXX)"
            + " && /usr/bin/printf '%s\\n' '\(rule)' > \"$tmp\""
            + " && /usr/sbin/visudo -cf \"$tmp\""
            + " && /usr/bin/install -m 0440 -o root -g wheel \"$tmp\" \(rulePath)"
            + "; status=$?; /bin/rm -f \"$tmp\"; exit $status"
    }

    nonisolated static let removeScript = "/bin/rm -f \(rulePath)"

    /// The prompt in macOS's dialog. The dialog's own first line names
    /// `osascript`, the process that asks, so the prompt names Isla itself.
    nonisolated static var installPrompt: String {
        localized("Isla: allow the Low Battery alert to turn on Low Power Mode.")
    }

    nonisolated static var removePrompt: String {
        localized("Isla: stop the Low Battery alert from turning on Low Power Mode.")
    }

    /// Whether the rule is installed and `sudo` takes it without a password.
    nonisolated static func ruleIsLive(_ shell: PrivilegedShell) -> Bool {
        guard shell.fileExists(rulePath) else { return false }
        return shell.run(sudo, ["-n", "-l", pmset] + pmsetArguments, timeout: timeout) == 0
    }

    // MARK: The row

    /// The footnote under the row (board `SettingsLowPowerApproval`): what
    /// switching it on will ask, then what the answer was.
    nonisolated static func footnote(isOn: Bool, note: Note?) -> String {
        switch note {
        case .approved?: return localized("Approved. A click on the Low Battery alert now turns Low Power Mode on.")
        case .refused?: return localized("Not approved, so the alert opens Battery settings instead. Switch it on to ask again.")
        case .stillInstalled?: return localized("Still approved: the permission was not removed. Switch it off to try again.")
        case .notWorking?: return localized("Approved, but macOS still asks for a password, so the alert opens Battery settings. Switch it off to remove the permission.")
        case nil:
            return isOn
                ? localized("Approved. A click on the Low Battery alert now turns Low Power Mode on.")
                : localized("Turning on Low Power Mode from the alert asks for an administrator’s approval once. Until then the alert opens Battery settings.")
        }
    }

    /// The switch flipped. Asks macOS once, off the main actor, and settles
    /// where the answer leaves it.
    func set(_ wants: Bool) async {
        guard wants != isOn, !isAsking else { return }
        isAsking = true
        defer { isAsking = false }
        if wants { await approve() } else { await withdraw() }
    }

    private func approve() async {
        guard let rule = Self.rule(for: userName) else {
            settle(on: false, note: .refused)
            return
        }
        let shell = self.shell
        let (installed, live) = await Task.detached {
            _ = shell.runAsAdministrator(Self.installScript(rule: rule), prompt: Self.installPrompt)
            // The file, not the dialog's answer, says whether a rule is now
            // in /etc: one that is there keeps the row on, so the row can
            // always remove it.
            guard shell.fileExists(Self.rulePath) else { return (false, false) }
            return (true, Self.ruleIsLive(shell))
        }.value
        if !installed {
            settle(on: false, note: .refused)
        } else {
            settle(on: true, note: live ? .approved : .notWorking)
        }
    }

    private func withdraw() async {
        let shell = self.shell
        let removed = await Task.detached {
            _ = shell.runAsAdministrator(Self.removeScript, prompt: Self.removePrompt)
            return !shell.fileExists(Self.rulePath)
        }.value
        settle(on: !removed, note: removed ? nil : .stillInstalled)
    }

    private func settle(on: Bool, note: Note?) {
        isOn = on
        self.note = note
        defaults.set(on, forKey: Self.key)
    }

    /// At launch: a row left on whose rule has gone (removed by hand, or a
    /// new Mac) goes back off without a word. A rule still there that `sudo`
    /// will not take keeps the row on, saying so, so it can be removed; a
    /// slow `sudo` is never taken for a missing file. Nothing runs while the
    /// row is off.
    func reconcile() async {
        guard isOn else { return }
        let shell = self.shell
        let (exists, live) = await Task.detached {
            shell.fileExists(Self.rulePath) ? (true, Self.ruleIsLive(shell)) : (false, false)
        }.value
        if !exists {
            settle(on: false, note: nil)
        } else if !live {
            note = .notWorking
        }
    }

    // MARK: The click

    /// Battery Low was clicked: turns Low Power Mode on through the rule, if
    /// the row is on. False when it is off or `pmset` did not succeed, and
    /// the click opens Battery settings instead.
    ///
    /// A failure whose rule `sudo` no longer takes marks the row
    /// `notWorking`, so the next alert says it opens Battery settings. A
    /// failure whose rule file is gone (removed by hand while Isla ran) puts
    /// the row back off, as `reconcile()` does at launch: `notWorking` would
    /// have said "Approved, but macOS still asks for a password" of a rule
    /// that no longer exists (review of 2026-12-10).
    func turnOnLowPowerMode() async -> Bool {
        guard clickTurnsItOn else { return false }
        let shell = self.shell
        let (turnedOn, exists, live) = await Task.detached {
            if shell.run(Self.sudo, ["-n", Self.pmset] + Self.pmsetArguments, timeout: Self.timeout) == 0 {
                return (true, true, true)
            }
            guard shell.fileExists(Self.rulePath) else { return (false, false, false) }
            return (false, true, Self.ruleIsLive(shell))
        }.value
        guard !turnedOn, isOn else { return turnedOn }
        if !exists {
            settle(on: false, note: nil)
        } else if !live {
            note = .notWorking
        }
        return false
    }
}

/// The real shell: `osascript` for the administrator dialog, `Process` for
/// the rest. Both block, so callers run them off the main actor.
struct SystemShell: PrivilegedShell {
    func runAsAdministrator(_ script: String, prompt: String) -> AdministratorOutcome {
        let source = Self.appleScriptSource(script: script, prompt: prompt)
        let errors = Pipe()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", source]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errors
        do { try process.run() } catch { return .failed }
        process.waitUntilExit()
        if process.terminationStatus == 0 { return .done }
        let message = String(data: errors.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        // AppleScript's "User canceled." is error -128.
        return message.contains("-128") ? .cancelled : .failed
    }

    func run(_ path: String, _ arguments: [String], timeout: TimeInterval) -> Int32? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let ended = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in ended.signal() }
        do { try process.run() } catch { return nil }
        guard ended.wait(timeout: .now() + timeout) == .success else {
            process.terminate()
            return nil
        }
        return process.terminationStatus
    }

    func fileExists(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: path)
    }

    /// The one AppleScript statement `osascript` runs.
    static func appleScriptSource(script: String, prompt: String) -> String {
        "do shell script \"\(appleScriptEscaped(script))\""
            + " with prompt \"\(appleScriptEscaped(prompt))\" with administrator privileges"
    }

    /// An AppleScript string literal's two special characters.
    static func appleScriptEscaped(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }
}

/// A test process's shell: refuses everything and runs nothing, so a test
/// that forgets to hand in its own can never reach `sudo` on the owner's Mac.
struct RefusingShell: PrivilegedShell {
    func runAsAdministrator(_ script: String, prompt: String) -> AdministratorOutcome { .failed }
    func run(_ path: String, _ arguments: [String], timeout: TimeInterval) -> Int32? { nil }
    func fileExists(_ path: String) -> Bool { false }
}
