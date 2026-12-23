import Foundation

/// What Click Alert for Low Power Mode runs outside Isla. Tests stand in for
/// it, so no test ever runs `sudo`, `osascript`, `visudo` or `pmset`, or
/// touches `/etc` (`LowPowerApprovalTests`).
protocol PrivilegedShell: Sendable {
    /// Runs `script` as root through macOS's own administrator dialog. Isla
    /// never sees the password.
    func runAsAdministrator(_ script: String, prompt: String) -> AdministratorOutcome
    /// Runs a program that cannot prompt. The exit status, or nil when it did
    /// not end within `timeout` (it is then terminated).
    func run(_ path: String, _ arguments: [String], timeout: TimeInterval) -> Int32?
    /// Runs a program that cannot prompt and returns what it printed, or nil
    /// when it failed or did not end within `timeout`.
    func output(_ path: String, _ arguments: [String], timeout: TimeInterval) -> String?
    func fileExists(_ path: String) -> Bool
}

enum AdministratorOutcome: Equatable, Sendable {
    case done
    /// The person pressed Cancel in the dialog.
    case cancelled
    case failed
}

/// Click Alert for Low Power Mode (spec §5.6, §13, §17; boards
/// `SettingsLowPowerApproval`, `AlertBatteryLow`, `PlayBatteryLow`).
///
/// macOS lets only root switch Low Power Mode, and an alert that is up for
/// five seconds is no place for a password. So the approval is asked once,
/// from the row in Settings › General, and kept as a one-line sudoers rule
/// that allows the signed-in user exactly two commands, with exactly these
/// arguments and nothing else:
///
///     <user> ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1, /usr/bin/pmset -b lowpowermode 0
///
/// in `/etc/sudoers.d/isla-lowpowermode` (root:wheel, 0440), checked by
/// `visudo` before it is installed. The click runs
/// `sudo -n /usr/bin/pmset -b lowpowermode 1`, which can never prompt: `-n`
/// fails instead. Like the iPhone's, a mode the alert turned on is not a
/// lasting change: Isla remembers that it turned it on (`turnedOnKey`) and
/// turns it off with `lowpowermode 0` when the charger is connected. A mode
/// the owner set himself is never touched. Removing Isla does not remove the
/// rule; switching the row off does, or `sudo rm /etc/sudoers.d/isla-lowpowermode`.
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
    /// The battery's profile (`-b`), not every profile (`-a`): on battery it
    /// takes effect at once, and the adapter's own setting is never changed.
    /// The battery's setting outlasts the plug-in, so Isla switches it back
    /// with `pmsetOff` on the charger, and only when it was Isla that turned
    /// it on (spec §5.6).
    nonisolated static let pmsetOn = ["-b", "lowpowermode", "1"]
    nonisolated static let pmsetOff = ["-b", "lowpowermode", "0"]
    /// Set when the click turned on a mode that was off, cleared once Isla
    /// has turned it off again. In Isla's own defaults, so it survives a
    /// restart between the click and the charger.
    nonisolated static let turnedOnKey = "island.lowPowerTurnedOnByIsla"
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
        /// A rule from 0.5.0.6, which allows turning the mode on only: the
        /// click still works, but Isla cannot turn it off on the charger
        /// until the row is switched off and on again.
        case needsUpdate
        /// Isla could not turn off a mode it turned on (on the charger, or
        /// as the row was switched off), so only the owner can.
        case turnOffFailed
        /// The account's name is one Isla does not write into a root-owned
        /// file, so asking again can never succeed.
        case unsupportedName
    }

    @Published private(set) var isOn: Bool
    @Published private(set) var note: Note?
    /// The dialog is up: the switch waits in the on position at half strength.
    @Published private(set) var isAsking = false

    /// The rule is installed and `sudo` does not take it. Apart from `note`,
    /// which later says something else while this still stands.
    private var sudoRefuses = false

    private let shell: PrivilegedShell
    private let defaults: UserDefaults
    private let userName: String
    /// Whether the Mac is on the power adapter now; nil on a Mac without a
    /// battery.
    private let isOnExternalPower: @Sendable () -> Bool?

    /// Whether a click turns the mode on, rather than opening Battery settings.
    var clickTurnsItOn: Bool { isOn && !sudoRefuses }

    /// For the test that holds a test process's stores to a shell that runs
    /// nothing.
    var runsNothingForTests: Bool { shell is RefusingShell }

    /// Whether the mode now on was turned on by Isla, which then turns it off
    /// on the charger.
    var turnedOnByIsla: Bool { defaults.bool(forKey: Self.turnedOnKey) }

    init(
        shell: PrivilegedShell,
        defaults: UserDefaults,
        userName: String = NSUserName(),
        isOnExternalPower: @escaping @Sendable () -> Bool? = { AmbientWatch.readPower()?.onExternalPower }
    ) {
        self.shell = shell
        self.defaults = defaults
        self.userName = userName
        self.isOnExternalPower = isOnExternalPower
        isOn = defaults.bool(forKey: Self.key)
    }

    // MARK: The rule and the scripts

    /// The rule for `user`, or nil when the name is not a plain account name:
    /// it goes into a root-owned file, so anything else is refused rather
    /// than escaped.
    ///
    /// A capital letter is allowed only inside double quotes. Bare, sudoers
    /// reads a word in capitals as an alias, `ALL` as every account on the
    /// Mac and `Defaults` as a keyword; quoted, each is only a name (checked
    /// with sudo 1.9.13p2 and 1.9.15p5). `ALL` is refused all the same: it is
    /// the one name whose misreading would hand the rule to everybody. `\z`,
    /// not `$`, which also matches before a final newline.
    nonisolated static func rule(for user: String) -> String? {
        guard user != "ALL",
              user.range(of: #"\A[A-Za-z_][A-Za-z0-9_.-]*\z"#, options: .regularExpression) != nil
        else { return nil }
        let name = user == user.lowercased() ? user : "\"\(user)\""
        let commands = [pmsetOn, pmsetOff].map { "\(pmset) \($0.joined(separator: " "))" }
        return "\(name) ALL=(root) NOPASSWD: \(commands.joined(separator: ", "))"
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
        localized("Isla: allow your account to switch Low Power Mode without a password.")
    }

    nonisolated static var removePrompt: String {
        localized("Isla: stop the Low Battery alert from turning on Low Power Mode.")
    }

    /// What the rule in `/etc` allows now.
    struct RuleState: Equatable, Sendable {
        var exists: Bool
        var allowsOn: Bool
        var allowsOff: Bool

        /// The note a rule in this state shows under a row that is on.
        var note: Note? {
            if !allowsOn { return .notWorking }
            return allowsOff ? nil : .needsUpdate
        }
    }

    nonisolated static func ruleState(_ shell: PrivilegedShell) -> RuleState {
        guard shell.fileExists(rulePath) else { return RuleState(exists: false, allowsOn: false, allowsOff: false) }
        // `-n`, so the listing itself can never ask for a password.
        let listing = shell.output(sudo, ["-n", "-ll"], timeout: timeout)
        func allows(_ arguments: [String]) -> Bool {
            SudoListing.runsWithoutPassword(([pmset] + arguments).joined(separator: " "), listing: listing)
        }
        let on = allows(pmsetOn)
        return RuleState(exists: true, allowsOn: on, allowsOff: on && allows(pmsetOff))
    }

    /// Turns the battery's mode off through the rule. True once it is off: a
    /// `pmset` that failed on a mode the owner has already turned off himself
    /// leaves nothing to do and nothing to say.
    nonisolated static func turnOff(_ shell: PrivilegedShell) -> Bool {
        shell.run(sudo, ["-n", pmset] + pmsetOff, timeout: timeout) == 0
            || batteryLowPowerMode(inCustom: shell.output(pmset, ["-g", "custom"], timeout: timeout)) == false
    }

    /// The battery profile's `lowpowermode` in `pmset -g custom`, which needs
    /// no privilege; nil when the section or the line is missing.
    nonisolated static func batteryLowPowerMode(inCustom text: String?) -> Bool? {
        guard let text else { return nil }
        var inBattery = false
        for line in text.split(whereSeparator: \.isNewline) {
            if !line.hasPrefix(" "), !line.hasPrefix("\t") {
                inBattery = line.hasPrefix("Battery Power")
                continue
            }
            let words = line.split(whereSeparator: \.isWhitespace)
            if inBattery, words.count == 2, words[0] == "lowpowermode" {
                return words[1] == "1"
            }
        }
        return nil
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
        case .needsUpdate?: return localized("Approved for turning it on only. Switch this off and on again to update the permission, so Isla can turn Low Power Mode off on the charger.")
        case .turnOffFailed?: return localized("Isla couldn’t turn Low Power Mode off, so it stays on for battery. Turn it off in Battery settings.")
        case .unsupportedName?: return localized("Isla can’t set this up for your account name, so the alert opens Battery settings instead.")
        case nil:
            return isOn
                ? localized("Approved. A click on the Low Battery alert now turns Low Power Mode on.")
                : localized("Asks for an administrator’s approval, then lets your account switch Low Power Mode without a password. The permission stays, even if you delete Isla, until you switch this off. Until you approve, the alert opens Battery settings.")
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
            settle(on: false, note: .unsupportedName)
            return
        }
        let shell = self.shell
        let state = await Task.detached {
            _ = shell.runAsAdministrator(Self.installScript(rule: rule), prompt: Self.installPrompt)
            // The file, not the dialog's answer, says whether a rule is now
            // in /etc: one that is there keeps the row on, so the row can
            // always remove it.
            return Self.ruleState(shell)
        }.value
        sudoRefuses = state.exists && !state.allowsOn
        if !state.exists {
            settle(on: false, note: .refused)
        } else {
            settle(on: true, note: state.note ?? .approved)
        }
    }

    /// Turning the mode off comes first, while the rule still allows it: a
    /// mode Isla turned on and can no longer turn off would stay on, on
    /// battery, with nothing in Isla to say so. On the adapter too, because
    /// the battery's setting would come back at the next unplug. Then the
    /// rule goes; the flag goes once the mode is off or the rule is gone. A
    /// mode that would not go off then has nothing left to turn it off, so the
    /// footnote says so.
    private func withdraw() async {
        let shell = self.shell
        let flagged = turnedOnByIsla
        let (switchedOff, removed) = await Task.detached {
            let switchedOff = flagged && Self.turnOff(shell)
            _ = shell.runAsAdministrator(Self.removeScript, prompt: Self.removePrompt)
            return (switchedOff, !shell.fileExists(Self.rulePath))
        }.value
        if switchedOff || removed { defaults.removeObject(forKey: Self.turnedOnKey) }
        settle(on: !removed, note: !removed ? .stillInstalled : flagged && !switchedOff ? .turnOffFailed : nil)
    }

    private func settle(on: Bool, note: Note?) {
        isOn = on
        self.note = note
        defaults.set(on, forKey: Self.key)
    }

    /// At launch: a row left on whose rule has gone (removed by hand, or a
    /// new Mac) goes back off without a word, and forgets that Isla turned
    /// the mode on, so a later approval never turns off a mode set since. A
    /// rule still there that `sudo` will not take keeps the row on, saying so,
    /// so it can be removed; a slow `sudo` is never taken for a missing file.
    /// A rule from 0.5.0.6 says to switch the row off and on. A Mac that
    /// launches on the charger with the flag set has the mode turned off, as
    /// at a plug-in. Nothing runs while the row is off.
    func reconcile() async {
        guard isOn else { return }
        let shell = self.shell
        let state = await Task.detached { Self.ruleState(shell) }.value
        guard state.exists else {
            defaults.removeObject(forKey: Self.turnedOnKey)
            settle(on: false, note: nil)
            return
        }
        sudoRefuses = !state.allowsOn
        if let note = state.note { self.note = note }
        let isOnExternalPower = self.isOnExternalPower
        if await Task.detached(operation: { isOnExternalPower() }).value == true {
            await chargerConnected()
        }
    }

    /// The power adapter was connected: a mode Isla turned on goes off, as
    /// the iPhone's does once charged. A failure keeps the flag for the next
    /// plug-in and says under the row that the mode is still on: it used to
    /// stay on in silence (review of 2026-12-23). Nothing prompts. A rule
    /// whose file is gone puts the row off, as `reconcile()` does, with the
    /// same words. A mode the owner set himself has no flag, and nothing runs.
    func chargerConnected() async {
        guard isOn, turnedOnByIsla else { return }
        let shell = self.shell
        let (switchedOff, state) = await Task.detached { () -> (Bool, RuleState?) in
            Self.turnOff(shell) ? (true, nil) : (false, Self.ruleState(shell))
        }.value
        guard let state, !switchedOff else {
            defaults.removeObject(forKey: Self.turnedOnKey)
            if note == .turnOffFailed { note = sudoRefuses ? .notWorking : nil }
            return
        }
        // The row was switched off meanwhile, and `withdraw()` said its part.
        guard isOn, !isAsking else { return }
        guard state.exists else {
            defaults.removeObject(forKey: Self.turnedOnKey)
            settle(on: false, note: .turnOffFailed)
            return
        }
        sudoRefuses = !state.allowsOn
        note = .turnOffFailed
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
    ///
    /// The battery's setting is read first, without privilege: only a mode
    /// that was off and is now on was Isla's doing, and only that one is
    /// remembered for the charger to turn off. An unreadable setting is
    /// treated as the owner's.
    func turnOnLowPowerMode() async -> Bool {
        guard clickTurnsItOn else { return false }
        let shell = self.shell
        let (wasOn, turnedOn, state) = await Task.detached {
            let wasOn = Self.batteryLowPowerMode(
                inCustom: shell.output(Self.pmset, ["-g", "custom"], timeout: Self.timeout)
            )
            if shell.run(Self.sudo, ["-n", Self.pmset] + Self.pmsetOn, timeout: Self.timeout) == 0 {
                return (wasOn, true, RuleState(exists: true, allowsOn: true, allowsOff: true))
            }
            return (wasOn, false, Self.ruleState(shell))
        }.value
        if turnedOn {
            if wasOn == false { defaults.set(true, forKey: Self.turnedOnKey) }
            return true
        }
        guard isOn else { return false }
        if !state.exists {
            settle(on: false, note: nil)
        } else if !state.allowsOn {
            sudoRefuses = true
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

    func output(_ path: String, _ arguments: [String], timeout: TimeInterval) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        // `sudo` translates its listing's labels; `SudoListing` reads English.
        process.environment = ProcessInfo.processInfo.environment.merging(["LC_ALL": "C"]) { _, new in new }
        let printed = Pipe()
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = printed
        process.standardError = FileHandle.nullDevice
        let ended = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in ended.signal() }
        do { try process.run() } catch { return nil }
        // Waits for the end before reading, so a program that hangs is
        // stopped at `timeout`. What is read here (`pmset -g custom` and
        // `sudo -ll`, about 2 KB each) fits in the pipe's buffer, so the wait
        // never stalls it.
        guard ended.wait(timeout: .now() + timeout) == .success else {
            process.terminate()
            return nil
        }
        guard process.terminationStatus == 0 else { return nil }
        return String(data: printed.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)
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
    func output(_ path: String, _ arguments: [String], timeout: TimeInterval) -> String? { nil }
    func fileExists(_ path: String) -> Bool { false }
}
