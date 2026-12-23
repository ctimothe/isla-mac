import XCTest
@testable import IslaKit

/// `SudoListing` against what `sudo -n -ll` really prints. The listings were
/// captured on Linux from sudo 1.9.13p2, the version macOS has shipped, and
/// 1.9.15p5, which adds the file's path to the heading; beside each one, the
/// two commands were run with `sudo -n` and did what the test expects.
final class SudoListingTests: XCTestCase {
    private static let on = "/usr/bin/pmset -b lowpowermode 1"
    private static let off = "/usr/bin/pmset -b lowpowermode 0"

    private static func entry(_ options: String?, _ commands: [String], users: String = "root", heading: String = "Sudoers entry:") -> String {
        "\n\(heading)\n    RunAsUsers: \(users)\n" + (options.map { "    Options: \($0)\n" } ?? "")
            + "    Commands:\n" + commands.map { "\t\($0)\n" }.joined()
    }

    private static let header = "User elshod may run the following commands on mac:\n"
    /// An administrator's own rule: everything, with his password.
    private static let admin = entry(nil, ["ALL"], users: "ALL")

    static let bothRules = header + admin + entry("!authenticate", [on, off])
    /// The rule from 0.5.0.6.
    static let onOnly = header + admin + entry("!authenticate", [on])
    /// The administrator's rule comes after Isla's, and wins.
    static let overridden = header + entry("!authenticate", [on, off]) + admin

    private func assert(_ listing: String?, on: Bool, off: Bool, _ message: String = "", line: UInt = #line) {
        XCTAssertEqual(SudoListing.runsWithoutPassword(Self.on, listing: listing), on, "on: \(message)", line: line)
        XCTAssertEqual(SudoListing.runsWithoutPassword(Self.off, listing: listing), off, "off: \(message)", line: line)
    }

    func testAPasswordRuleIsNotApproval() {
        assert(Self.header + Self.admin, on: false, off: false, "permitted, but with a password")
        assert(Self.overridden, on: false, off: false, "the last rule wins")
        assert(Self.header + Self.entry("!authenticate", [Self.on, Self.off]) + Self.entry("authenticate", ["ALL"], users: "ALL"),
               on: false, off: false, "PASSWD: said outright")
    }

    func testANoPasswordRuleIsApproval() {
        assert(Self.bothRules, on: true, off: true)
        assert(Self.header + Self.entry("!authenticate", ["ALL"], users: "ALL"), on: true, off: true, "an administrator with no password at all")
        assert(Self.header + Self.entry("setenv, !authenticate", ["/usr/bin/pmset"]), on: true, off: true, "pmset with any arguments")
    }

    func testTheOldRuleAllowsOnOnly() {
        assert(Self.onOnly, on: true, off: false, "the check that passed here before was the bug")
        assert(Self.header + Self.entry("!authenticate", [Self.on]) + Self.entry("authenticate", [Self.off]), on: true, off: false)
        assert(Self.header + Self.entry("!authenticate", [Self.on, Self.off, "!" + Self.off]), on: true, off: false, "taken back by a later one")
    }

    /// 1.9.15's heading, after a list of Defaults whose lines wrap.
    func testANewerSudosHeadingAndDefaultsAreRead() {
        let defaults = "Matching Defaults entries for elshod on mac:\n    env_reset, mail_badpass,\n    use_pty, env_keep+=\"LANG LC_ALL\n    HOME\"\n\n"
        let heading = "Sudoers entry: /private/etc/sudoers.d/isla-lowpowermode"
        assert(defaults + Self.header + Self.admin + Self.entry("!authenticate", [Self.on, Self.off], heading: heading), on: true, off: true)
        assert("Matching Defaults entries for elshod on mac:\n    !authenticate\n\n" + Self.header + Self.admin, on: false, off: false)
    }

    /// Another tool's rule after Isla's says nothing about these commands.
    func testAPlainRuleForAnotherCommandChangesNothing() {
        assert(Self.bothRules + Self.entry(nil, ["/usr/bin/true", "/bin/ls -l", "!/bin/sh", "/usr/bin/pmset sleepnow"]), on: true, off: true)
    }

    func testAnythingUnrecognisedIsNotApproval() {
        assert(nil, on: false, off: false, "sudo failed or was stuck")
        for garbage in ["", "\n\n", "Sudoers entry:", "sudo: a password is required", Self.on, "    Options: !authenticate\n\t\(Self.on)\n",
                        "Eintrag:\n    Optionen: !authenticate\n    Befehle:\n\t\(Self.on)\n", "\t!authenticate\t\(Self.off)"] {
            assert(garbage, on: false, off: false, garbage)
        }
        let rule = Self.header + Self.entry("!authenticate", [Self.on, Self.off])
        for later in ["/usr/bin/", "/usr/bin/*", "/usr/bin/pmset *", "^/usr/bin/pm.*$", "sha224:abc /usr/bin/pmset", "list", "/opt/tools/pmset"] {
            assert(rule + Self.entry(nil, [later]), on: false, off: false, "a later rule that may match: \(later)")
        }
        assert(rule + "\nLDAP Role: admins\n    RunAsUsers: ALL\n    Commands:\n\tALL\n", on: false, off: false, "a rule from somewhere else")
        assert(rule + "        wrapped\n", on: false, off: false, "a line of commands it cannot place")
        assert(Self.header + Self.entry("!authenticate", [Self.on, Self.off], users: "www"), on: false, off: false, "not as root")
        assert(Self.header + Self.entry("!authenticate", [Self.on, Self.off], users: "ALL, !root"), on: false, off: false)
        assert(Self.header + Self.entry("!authenticate\n    NotAfter: 20270101000000Z", [Self.on, Self.off]), on: false, off: false, "a condition it does not weigh")
    }
}
