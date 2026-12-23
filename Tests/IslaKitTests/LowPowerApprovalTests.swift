import Foundation
import XCTest
@testable import IslaKit

/// Click Alert for Low Power Mode (spec §5.6, §13, §17). Every test stands a
/// recording shell in for the real one: nothing here runs `sudo`,
/// `osascript`, `visudo` or `pmset`, and nothing touches `/etc`.
@MainActor
final class LowPowerApprovalTests: XCTestCase {
    /// Answers as told and remembers what it was asked.
    final class RecordingShell: PrivilegedShell, @unchecked Sendable {
        private let lock = NSLock()
        private var _administrator: [(script: String, prompt: String)] = []
        private var _runs: [[String]] = []
        var answer: AdministratorOutcome = .done
        /// What the rule file's existence reads as; `done` on the install
        /// script creates it, on the remove script deletes it.
        var ruleInstalled = false
        /// What `sudo -n -ll` prints; nil when it fails or is stuck.
        var listing: String? = SudoListingTests.bothRules
        var pmsetStatus: Int32? = 0
        var pmsetOffStatus: Int32? = 0
        /// The battery's `lowpowermode` as `pmset -g custom` prints it; nil
        /// when the read fails.
        var batteryLowPowerMode: Int? = 0
        var onAdapter: Bool? = false

        var administrator: [(script: String, prompt: String)] { lock.withLock { _administrator } }
        var runs: [[String]] { lock.withLock { _runs } }

        func runAsAdministrator(_ script: String, prompt: String) -> AdministratorOutcome {
            lock.withLock {
                _administrator.append((script, prompt))
                if answer == .done { ruleInstalled = !script.hasPrefix("/bin/rm") }
                return answer
            }
        }

        func run(_ path: String, _ arguments: [String], timeout: TimeInterval) -> Int32? {
            lock.withLock {
                _runs.append([path] + arguments)
                let off = arguments.last == "0"
                return off ? pmsetOffStatus : pmsetStatus
            }
        }

        func output(_ path: String, _ arguments: [String], timeout: TimeInterval) -> String? {
            lock.withLock {
                if path == "/usr/bin/sudo", arguments == ["-n", "-ll"] {
                    _runs.append([path] + arguments)
                    return listing
                }
                guard path == "/usr/bin/pmset", arguments == ["-g", "custom"], let batteryLowPowerMode else { return nil }
                return "Battery Power:\n lowpowermode         \(batteryLowPowerMode)\n sleep                1\nAC Power:\n lowpowermode         0\n"
            }
        }

        /// Every `pmset` the shell ran through `sudo -n`, the checks left out.
        var pmsetRuns: [[String]] { runs.filter { !$0.contains("-ll") } }

        func fileExists(_ path: String) -> Bool {
            lock.withLock { path == LowPowerApproval.rulePath && ruleInstalled }
        }
    }

    private var suite: String!
    private var defaults: UserDefaults!
    private var shell: RecordingShell!

    override func setUp() {
        super.setUp()
        suite = "LowPowerApprovalTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        shell = RecordingShell()
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        UserDefaults.removeSuiteFile(named: suite)
        super.tearDown()
    }

    private func approval(user: String = "elshod") -> LowPowerApproval {
        let shell = self.shell!
        return LowPowerApproval(shell: shell, defaults: defaults, userName: user, isOnExternalPower: { shell.onAdapter })
    }

    // MARK: The row

    func testTheRowIsOffByDefaultAndSaysWhatSwitchingItOnAsks() {
        XCTAssertEqual(SettingsRowID.lowPowerFromAlert.defaultValue, .off, "a system-wide setting is off until chosen")
        XCTAssertEqual(SettingsRowID.lowPowerFromAlert.key, LowPowerApproval.key)
        XCTAssertFalse(approval().isOn)
        XCTAssertTrue(LowPowerApproval.footnote(isOn: false, note: nil).contains("administrator"))
        let general = SettingsTable.rows(for: .general)
        let low = try? XCTUnwrap(general.firstIndex(of: .lowBattery))
        XCTAssertEqual(general.firstIndex(of: .lowPowerFromAlert), low.map { $0 + 1 }, "under the alert it acts for")
        var noBattery = SettingsContext()
        noBattery.hasBattery = false
        XCTAssertFalse(SettingsTable.rows(for: .general, context: noBattery).contains(.lowPowerFromAlert))
    }

    /// The one privileged script writes exactly one line, checks it with
    /// visudo and installs it root:wheel 0440, nothing else.
    func testTheRuleAllowsOneUserTwoCommandsWithTheirArgumentsOnly() {
        XCTAssertEqual(LowPowerApproval.rule(for: "elshod"), "elshod ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1, /usr/bin/pmset -b lowpowermode 0")
        XCTAssertEqual(
            LowPowerApproval.installScript(rule: "elshod ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1, /usr/bin/pmset -b lowpowermode 0"),
            "tmp=$(/usr/bin/mktemp /tmp/isla-lowpowermode.XXXXXX)"
                + " && /usr/bin/printf '%s\\n' 'elshod ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1, /usr/bin/pmset -b lowpowermode 0' > \"$tmp\""
                + " && /usr/sbin/visudo -cf \"$tmp\""
                + " && /usr/bin/install -m 0440 -o root -g wheel \"$tmp\" /etc/sudoers.d/isla-lowpowermode"
                + "; status=$?; /bin/rm -f \"$tmp\"; exit $status"
        )
        XCTAssertEqual(LowPowerApproval.removeScript, "/bin/rm -f /etc/sudoers.d/isla-lowpowermode")
    }

    /// A name that is not a plain account name never reaches a root-owned file.
    func testANameThatIsNotAPlainAccountNameIsRefused() async {
        for bad in ["", "a b", "x'; rm -rf /", "root\nALL", "-n", "a\"b", "ünï", "ALL", "elshod\n", "Els\\hod", "%admin",
                    "El,ALL", "El=(ALL)", "#501", "+Net", "!Elshod", "El:shod", "$(id)", "Ünï"] {
            XCTAssertNil(LowPowerApproval.rule(for: bad), bad)
        }
        let approval = approval(user: "x' ALL=(ALL) ALL #")
        await approval.set(true)
        XCTAssertFalse(approval.isOn)
        XCTAssertEqual(approval.note, .unsupportedName, "not 'switch it on to ask again', which could never succeed")
        XCTAssertTrue(shell.administrator.isEmpty, "nothing was asked, nothing ran")
    }

    /// Bare, sudoers reads capitals as an alias or a keyword; in quotes they
    /// are only a name. The rest of the rule is the same two commands.
    func testANameWithCapitalsIsQuotedAndNothingElseChanges() async throws {
        let commands = " ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1, /usr/bin/pmset -b lowpowermode 0"
        for name in ["Elshod", "ADMIN", "Defaults", "El.Sh-od_1"] {
            XCTAssertEqual(LowPowerApproval.rule(for: name), "\"\(name)\"" + commands)
        }
        let approval = approval(user: "Elshod")
        await approval.set(true)
        XCTAssertEqual(approval.note, .approved)
        let script = try XCTUnwrap(shell.administrator.first?.script)
        XCTAssertTrue(script.contains("'\"Elshod\"" + commands + "'"), "inside the shell's single quotes")
        XCTAssertTrue(script.contains("/usr/sbin/visudo -cf"))
    }

    func testApprovedTheRowStaysOnAndTheRuleIsChecked() async {
        let approval = approval()
        await approval.set(true)
        XCTAssertTrue(approval.isOn)
        XCTAssertEqual(approval.note, .approved)
        XCTAssertTrue(defaults.bool(forKey: LowPowerApproval.key))
        XCTAssertEqual(shell.administrator.map(\.script),
                       [LowPowerApproval.installScript(rule: "elshod ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1, /usr/bin/pmset -b lowpowermode 0")])
        XCTAssertEqual(shell.runs, [["/usr/bin/sudo", "-n", "-ll"]],
                       "both commands confirmed with one sudo -n -ll, which cannot prompt")
    }

    func testCancellingTheDialogPutsTheRowBackOff() async {
        shell.answer = .cancelled
        let approval = approval()
        await approval.set(true)
        XCTAssertFalse(approval.isOn)
        XCTAssertEqual(approval.note, .refused)
        XCTAssertFalse(defaults.bool(forKey: LowPowerApproval.key))
        XCTAssertTrue(LowPowerApproval.footnote(isOn: false, note: .refused).contains("Battery settings"))
    }

    /// Installed, yet `sudo` still wants a password (a later rule wins): the
    /// row stays on so it can remove the file, and the click opens Battery
    /// settings.
    func testARuleSudoDoesNotTakeKeepsTheRowOnSoItCanBeRemoved() async {
        shell.listing = SudoListingTests.overridden
        let approval = approval()
        await approval.set(true)
        XCTAssertTrue(approval.isOn)
        XCTAssertEqual(approval.note, .notWorking)
        XCTAssertFalse(approval.clickTurnsItOn)
        let turnedOn = await approval.turnOnLowPowerMode()
        XCTAssertFalse(turnedOn)
        XCTAssertFalse(shell.runs.contains { $0.contains("/usr/bin/pmset") && !$0.contains("-ll") }, "no pmset tried")
        shell.answer = .done
        await approval.set(false)
        XCTAssertFalse(shell.ruleInstalled, "switching it off removed the file")
    }

    func testAClickThatSudoRefusesMarksTheRowNotWorking() async {
        let approval = approval()
        await approval.set(true)
        shell.pmsetStatus = 1
        shell.listing = SudoListingTests.overridden
        let turnedOn = await approval.turnOnLowPowerMode()
        XCTAssertFalse(turnedOn)
        XCTAssertEqual(approval.note, .notWorking)
        XCTAssertTrue(approval.isOn)
    }

    func testAClickWhoseRuleWasRemovedByHandPutsTheRowBackOff() async {
        let approval = approval()
        await approval.set(true)
        // `sudo rm /etc/sudoers.d/isla-lowpowermode` while Isla runs.
        shell.ruleInstalled = false
        shell.pmsetStatus = 1
        shell.listing = SudoListingTests.overridden
        let turnedOn = await approval.turnOnLowPowerMode()
        XCTAssertFalse(turnedOn)
        XCTAssertFalse(approval.isOn, "no rule, so the row is off, as at launch")
        XCTAssertNil(approval.note, "not 'macOS still asks for a password' of a rule that is gone")
        XCTAssertFalse(defaults.bool(forKey: LowPowerApproval.key))
    }

    func testAtLaunchAnInstalledRuleSudoRefusesStaysOnAndSaysSo() async {
        defaults.set(true, forKey: LowPowerApproval.key)
        shell.ruleInstalled = true
        shell.listing = nil
        let approval = approval()
        await approval.reconcile()
        XCTAssertTrue(approval.isOn, "a slow or refusing sudo is not a missing file")
        XCTAssertEqual(approval.note, .notWorking)
    }

    func testSwitchingItOffRemovesTheRuleAndACancelKeepsItOn() async {
        let approval = approval()
        await approval.set(true)
        shell.answer = .cancelled
        await approval.set(false)
        XCTAssertTrue(approval.isOn, "the rule is still installed, and the row says so")
        XCTAssertEqual(approval.note, .stillInstalled)
        shell.answer = .done
        await approval.set(false)
        XCTAssertFalse(approval.isOn)
        XCTAssertNil(approval.note)
        XCTAssertFalse(shell.ruleInstalled)
        XCTAssertEqual(shell.administrator.last?.script, LowPowerApproval.removeScript)
    }

    func testAtLaunchARuleThatIsGoneTurnsTheRowOffQuietly() async {
        defaults.set(true, forKey: LowPowerApproval.key)
        shell.ruleInstalled = false
        let approval = approval()
        XCTAssertTrue(approval.isOn)
        await approval.reconcile()
        XCTAssertFalse(approval.isOn)
        XCTAssertNil(approval.note, "quietly")
        XCTAssertTrue(shell.administrator.isEmpty, "nothing asks unprompted")
    }

    func testAtLaunchNothingRunsWhileTheRowIsOff() async {
        await approval().reconcile()
        XCTAssertTrue(shell.runs.isEmpty)
    }

    // MARK: Off on the charger

    private let turnOff = ["/usr/bin/sudo", "-n", "/usr/bin/pmset", "-b", "lowpowermode", "0"]

    func testTheBatterySettingIsReadFromPmsetCustom() {
        let custom = "Battery Power:\n lowpowermode         1\n sleep 1\nAC Power:\n lowpowermode         0\n"
        XCTAssertEqual(LowPowerApproval.batteryLowPowerMode(inCustom: custom), true)
        XCTAssertEqual(LowPowerApproval.batteryLowPowerMode(inCustom: "AC Power:\n lowpowermode 1\n"), nil, "the adapter's is not the battery's")
        XCTAssertNil(LowPowerApproval.batteryLowPowerMode(inCustom: nil))
    }

    func testAClickRemembersOnlyAModeThatWasOff() async {
        let approval = approval()
        await approval.set(true)
        shell.batteryLowPowerMode = 0
        _ = await approval.turnOnLowPowerMode()
        XCTAssertTrue(approval.turnedOnByIsla)
        XCTAssertTrue(defaults.bool(forKey: LowPowerApproval.turnedOnKey), "kept across a restart")

        defaults.removeObject(forKey: LowPowerApproval.turnedOnKey)
        shell.batteryLowPowerMode = 1
        _ = await approval.turnOnLowPowerMode()
        XCTAssertFalse(approval.turnedOnByIsla, "the owner set it himself")
        shell.batteryLowPowerMode = nil
        _ = await approval.turnOnLowPowerMode()
        XCTAssertFalse(approval.turnedOnByIsla, "an unreadable setting is the owner's")
        shell.batteryLowPowerMode = 0
        shell.pmsetStatus = 1
        _ = await approval.turnOnLowPowerMode()
        XCTAssertFalse(approval.turnedOnByIsla, "a click that failed turned nothing on")
    }

    func testThePlugInTurnsOffAModeIslaTurnedOn() async {
        let approval = approval()
        await approval.set(true)
        _ = await approval.turnOnLowPowerMode()
        await approval.chargerConnected()
        XCTAssertEqual(shell.pmsetRuns.last, turnOff)
        XCTAssertFalse(approval.turnedOnByIsla)
        let before = shell.runs.count
        await approval.chargerConnected()
        XCTAssertEqual(shell.runs.count, before, "once off, the next plug-in runs nothing")
    }

    func testThePlugInLeavesAModeTheOwnerSetAlone() async {
        let approval = approval()
        await approval.set(true)
        shell.batteryLowPowerMode = 1
        _ = await approval.turnOnLowPowerMode()
        await approval.chargerConnected()
        XCTAssertFalse(shell.pmsetRuns.contains(turnOff))
    }

    func testAFailedTurnOffKeepsTheFlagForTheNextPlugIn() async {
        let approval = approval()
        await approval.set(true)
        _ = await approval.turnOnLowPowerMode()
        shell.batteryLowPowerMode = 1
        shell.pmsetOffStatus = nil
        await approval.chargerConnected()
        XCTAssertTrue(approval.turnedOnByIsla)
        XCTAssertEqual(approval.note, .turnOffFailed, "the mode is still on, and the row says so")
        XCTAssertTrue(approval.isOn)
        XCTAssertTrue(approval.clickTurnsItOn, "the rule still stands")
        XCTAssertTrue(shell.administrator.count == 1, "nothing prompts")
        shell.pmsetOffStatus = 0
        await approval.chargerConnected()
        XCTAssertFalse(approval.turnedOnByIsla)
        XCTAssertNil(approval.note, "off at last, so there is nothing to say")
    }

    /// The case the old check missed: a rule another one overrides.
    func testARuleOverriddenSinceSaysSoOnTheChargerAndStopsTheClick() async {
        let approval = approval()
        await approval.set(true)
        _ = await approval.turnOnLowPowerMode()
        shell.batteryLowPowerMode = 1
        shell.listing = SudoListingTests.overridden
        shell.pmsetOffStatus = 1
        await approval.chargerConnected()
        XCTAssertEqual(approval.note, .turnOffFailed)
        XCTAssertFalse(approval.clickTurnsItOn, "sudo asks for a password, so the click opens Battery settings")
        XCTAssertEqual(shell.administrator.count, 1, "nothing prompts")
        // The owner turns the mode off himself: nothing is left to do.
        shell.batteryLowPowerMode = 0
        await approval.chargerConnected()
        XCTAssertFalse(approval.turnedOnByIsla)
        XCTAssertEqual(approval.note, .notWorking)
    }

    func testARuleGoneAtThePlugInPutsTheRowOffAndSaysTheModeStaysOn() async {
        let approval = approval()
        await approval.set(true)
        _ = await approval.turnOnLowPowerMode()
        shell.batteryLowPowerMode = 1
        shell.ruleInstalled = false
        shell.pmsetOffStatus = 1
        await approval.chargerConnected()
        XCTAssertFalse(approval.isOn)
        XCTAssertEqual(approval.note, .turnOffFailed)
        XCTAssertFalse(approval.turnedOnByIsla, "a later approval never turns off a mode set since")
    }

    func testSwitchingTheRowOffSaysSoWhenTheModeWouldNotGoOff() async {
        let approval = approval()
        await approval.set(true)
        _ = await approval.turnOnLowPowerMode()
        shell.batteryLowPowerMode = 1
        shell.pmsetOffStatus = 1
        await approval.set(false)
        XCTAssertFalse(approval.isOn)
        XCTAssertFalse(shell.ruleInstalled)
        XCTAssertEqual(approval.note, .turnOffFailed)
        XCTAssertTrue(LowPowerApproval.footnote(isOn: false, note: .turnOffFailed).contains("Battery settings"))
    }

    func testLaunchingOnTheChargerWithTheFlagTurnsItOff() async {
        defaults.set(true, forKey: LowPowerApproval.key)
        defaults.set(true, forKey: LowPowerApproval.turnedOnKey)
        shell.ruleInstalled = true
        shell.onAdapter = true
        await approval().reconcile()
        XCTAssertEqual(shell.pmsetRuns, [turnOff])
        XCTAssertFalse(defaults.bool(forKey: LowPowerApproval.turnedOnKey))
    }

    func testLaunchingOnBatteryWithTheFlagWaitsForTheCharger() async {
        defaults.set(true, forKey: LowPowerApproval.key)
        defaults.set(true, forKey: LowPowerApproval.turnedOnKey)
        shell.ruleInstalled = true
        await approval().reconcile()
        XCTAssertTrue(shell.pmsetRuns.isEmpty)
        XCTAssertTrue(defaults.bool(forKey: LowPowerApproval.turnedOnKey))
    }

    /// The mode goes off while the rule still allows it, then the rule goes,
    /// then the flag.
    func testSwitchingTheRowOffTurnsTheModeOffBeforeRemovingTheRule() async {
        let approval = approval()
        await approval.set(true)
        _ = await approval.turnOnLowPowerMode()
        let ranBefore = shell.runs.count
        await approval.set(false)
        XCTAssertEqual(Array(shell.runs.dropFirst(ranBefore)), [turnOff])
        XCTAssertEqual(shell.administrator.last?.script, LowPowerApproval.removeScript)
        XCTAssertFalse(shell.ruleInstalled)
        XCTAssertFalse(approval.turnedOnByIsla)
        XCTAssertFalse(approval.isOn)
    }

    func testSwitchingTheRowOffWithoutTheFlagRunsNoPmset() async {
        let approval = approval()
        await approval.set(true)
        await approval.set(false)
        XCTAssertTrue(shell.pmsetRuns.isEmpty)
    }

    /// A rule from 0.5.0.6 allows turning the mode on only.
    func testARuleThatCannotTurnItOffKeepsTheClickAndAsksForAnUpdate() async {
        defaults.set(true, forKey: LowPowerApproval.key)
        shell.ruleInstalled = true
        shell.listing = SudoListingTests.onOnly
        let approval = approval()
        await approval.reconcile()
        XCTAssertTrue(approval.isOn)
        XCTAssertEqual(approval.note, .needsUpdate)
        XCTAssertTrue(approval.clickTurnsItOn, "the click still works")
        XCTAssertTrue(LowPowerApproval.footnote(isOn: true, note: .needsUpdate).contains("off and on again"))
        let turnedOn = await approval.turnOnLowPowerMode()
        XCTAssertTrue(turnedOn)
    }

    // MARK: The click

    func testTheClickRunsPmsetThroughSudoThatCannotPrompt() async {
        let approval = approval()
        await approval.set(true)
        let turnedOn = await approval.turnOnLowPowerMode()
        XCTAssertTrue(turnedOn)
        XCTAssertEqual(shell.runs.last, ["/usr/bin/sudo", "-n", "/usr/bin/pmset", "-b", "lowpowermode", "1"])
    }

    func testWithTheRowOffTheClickRunsNothingAndOpensBatterySettings() async {
        let turnedOn = await approval().turnOnLowPowerMode()
        XCTAssertFalse(turnedOn)
        XCTAssertTrue(shell.runs.isEmpty)
        XCTAssertEqual(AmbientActivity.batteryLow(level: 15, lowPowerMode: false).clickOpens(lowPowerModeNow: false),
                       AmbientActivity.batterySettingsURL)
    }

    func testAFailedOrStuckPmsetFallsBack() async {
        let approval = approval()
        await approval.set(true)
        shell.pmsetStatus = 1
        let failed = await approval.turnOnLowPowerMode()
        XCTAssertFalse(failed)
        shell.pmsetStatus = nil
        let timedOut = await approval.turnOnLowPowerMode()
        XCTAssertFalse(timedOut)
    }

    func testTheAlertSaysWhatItsClickDoes() {
        let low = AmbientActivity.batteryLow(level: 15, lowPowerMode: false)
        XCTAssertEqual(BatteryAlertView.detail(for: low, lowPowerMode: false, clickTurnsItOn: true), "Click to turn on Low Power Mode.")
        XCTAssertEqual(BatteryAlertView.detail(for: low, lowPowerMode: false, clickTurnsItOn: false), "Click to open Battery settings.")
        XCTAssertEqual(BatteryAlertView.detail(for: low, lowPowerMode: true, clickTurnsItOn: true), "Low Power Mode is on.")
    }

    /// A test process's stores can never reach the real shell.
    func testATestProcessGetsAShellThatRunsNothing() {
        let stores = NotchStores()
        XCTAssertTrue(stores.lowPower.runsNothingForTests)
        XCTAssertNil(RefusingShell().run("/usr/bin/true", [], timeout: 1))
        XCTAssertEqual(RefusingShell().runAsAdministrator("true", prompt: ""), .failed)
    }

    func testTheAppleScriptStringIsEscaped() {
        XCTAssertEqual(SystemShell.appleScriptEscaped(#"a "b" \c"#), #"a \"b\" \\c"#)
        XCTAssertEqual(
            SystemShell.appleScriptSource(script: LowPowerApproval.removeScript, prompt: "Isla: «x»"),
            #"do shell script "/bin/rm -f /etc/sudoers.d/isla-lowpowermode" with prompt "Isla: «x»" with administrator privileges"#
        )
        // The install script's own quotes and the printf's backslash survive
        // into AppleScript escaped, so the shell receives them as written.
        let install = LowPowerApproval.installScript(rule: "elshod ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1, /usr/bin/pmset -b lowpowermode 0")
        XCTAssertTrue(SystemShell.appleScriptSource(script: install, prompt: "p")
            .contains(#"/usr/bin/printf '%s\\n' 'elshod ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1, /usr/bin/pmset -b lowpowermode 0' > \"$tmp\""#))
        LabLocalization.use("ru")
        defer { LabLocalization.use("en") }
        XCTAssertFalse(LowPowerApproval.installPrompt.contains("\""), "the Russian prompt needs no escaping")
        XCTAssertTrue(LowPowerApproval.installPrompt.hasPrefix("Isla"), "the dialog's own first line names osascript")
    }
}
