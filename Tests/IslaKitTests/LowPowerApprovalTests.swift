import Foundation
import XCTest
@testable import IslaKit

/// Low Power Mode from the Alert (spec §5.6, §13, §17). Every test stands a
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
        var sudoListStatus: Int32? = 0
        var pmsetStatus: Int32? = 0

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
                return arguments.contains("-l") ? sudoListStatus : pmsetStatus
            }
        }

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
        LowPowerApproval(shell: shell, defaults: defaults, userName: user)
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
    func testTheRuleAllowsOneUserOneCommandWithItsArgumentsOnly() {
        XCTAssertEqual(LowPowerApproval.rule(for: "elshod"), "elshod ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1")
        XCTAssertEqual(
            LowPowerApproval.installScript(rule: "elshod ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1"),
            "tmp=$(/usr/bin/mktemp /tmp/isla-lowpowermode.XXXXXX)"
                + " && /usr/bin/printf '%s\\n' 'elshod ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1' > \"$tmp\""
                + " && /usr/sbin/visudo -cf \"$tmp\""
                + " && /usr/bin/install -m 0440 -o root -g wheel \"$tmp\" /etc/sudoers.d/isla-lowpowermode"
                + "; status=$?; /bin/rm -f \"$tmp\"; exit $status"
        )
        XCTAssertEqual(LowPowerApproval.removeScript, "/bin/rm -f /etc/sudoers.d/isla-lowpowermode")
    }

    /// A name that is not a plain account name never reaches a root-owned file.
    func testANameThatIsNotAPlainAccountNameIsRefused() async {
        for bad in ["", "Elshod", "a b", "x'; rm -rf /", "root\nALL", "-n", "a\"b", "ünï"] {
            XCTAssertNil(LowPowerApproval.rule(for: bad), bad)
        }
        let approval = approval(user: "x' ALL=(ALL) ALL #")
        await approval.set(true)
        XCTAssertFalse(approval.isOn)
        XCTAssertEqual(approval.note, .refused)
        XCTAssertTrue(shell.administrator.isEmpty, "nothing was asked, nothing ran")
    }

    func testApprovedTheRowStaysOnAndTheRuleIsChecked() async {
        let approval = approval()
        await approval.set(true)
        XCTAssertTrue(approval.isOn)
        XCTAssertEqual(approval.note, .approved)
        XCTAssertTrue(defaults.bool(forKey: LowPowerApproval.key))
        XCTAssertEqual(shell.administrator.map(\.script),
                       [LowPowerApproval.installScript(rule: "elshod ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1")])
        XCTAssertEqual(shell.runs, [["/usr/bin/sudo", "-n", "-l", "/usr/bin/pmset", "-b", "lowpowermode", "1"]],
                       "confirmed with sudo -n -l, which cannot prompt")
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
        shell.sudoListStatus = 1
        let approval = approval()
        await approval.set(true)
        XCTAssertTrue(approval.isOn)
        XCTAssertEqual(approval.note, .notWorking)
        XCTAssertFalse(approval.clickTurnsItOn)
        let turnedOn = await approval.turnOnLowPowerMode()
        XCTAssertFalse(turnedOn)
        XCTAssertFalse(shell.runs.contains { $0.contains("/usr/bin/pmset") && !$0.contains("-l") }, "no pmset tried")
        shell.answer = .done
        await approval.set(false)
        XCTAssertFalse(shell.ruleInstalled, "switching it off removed the file")
    }

    func testAClickThatSudoRefusesMarksTheRowNotWorking() async {
        let approval = approval()
        await approval.set(true)
        shell.pmsetStatus = 1
        shell.sudoListStatus = 1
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
        shell.sudoListStatus = 1
        let turnedOn = await approval.turnOnLowPowerMode()
        XCTAssertFalse(turnedOn)
        XCTAssertFalse(approval.isOn, "no rule, so the row is off, as at launch")
        XCTAssertNil(approval.note, "not 'macOS still asks for a password' of a rule that is gone")
        XCTAssertFalse(defaults.bool(forKey: LowPowerApproval.key))
    }

    func testAtLaunchAnInstalledRuleSudoRefusesStaysOnAndSaysSo() async {
        defaults.set(true, forKey: LowPowerApproval.key)
        shell.ruleInstalled = true
        shell.sudoListStatus = nil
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
        let install = LowPowerApproval.installScript(rule: "elshod ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1")
        XCTAssertTrue(SystemShell.appleScriptSource(script: install, prompt: "p")
            .contains(#"/usr/bin/printf '%s\\n' 'elshod ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1' > \"$tmp\""#))
        LabLocalization.use("ru")
        defer { LabLocalization.use("en") }
        XCTAssertFalse(LowPowerApproval.installPrompt.contains("\""), "the Russian prompt needs no escaping")
        XCTAssertTrue(LowPowerApproval.installPrompt.hasPrefix("Isla"), "the dialog's own first line names osascript")
    }
}
