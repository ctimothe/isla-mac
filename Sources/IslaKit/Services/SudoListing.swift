import Foundation

/// Reads `sudo -n -ll`, the listing of every rule for this account, for
/// `LowPowerApproval`: does `sudo` run one exact command as root without a
/// password?
///
/// `sudo -n -l <command>` cannot say. It answers 0 for a command that is
/// *permitted*, and an administrator is permitted everything, with his
/// password: the check passed for a rule that allowed turning Low Power Mode
/// on only, and for a rule another one overrides (review of 2026-12-23).
/// `sudo -ll <command>` prints the matching rule only from sudo 1.9.15 on,
/// and macOS has shipped 1.9.13p2, which prints the command and no more. The
/// whole listing has the same shape in both (checked with both on Linux):
///
///     Sudoers entry:
///         RunAsUsers: root
///         Options: !authenticate
///         Commands:
///     	/usr/bin/pmset -b lowpowermode 1
///
/// `sudo` takes the last rule that matches, so this does too. It leans one
/// way: a line, a rule or a pattern it does not know, wherever it might match
/// the command, counts as "asks for a password". The row then says so and the
/// alert opens Battery settings, which is safe; the opposite mistake was the
/// bug.
enum SudoListing {
    /// `command` is the full path and its arguments, one space between.
    static func runsWithoutPassword(_ command: String, listing: String?) -> Bool {
        guard let listing else { return false }
        var verdict = false
        var entry: Entry?
        for line in listing.split(whereSeparator: \.isNewline).map(String.init) {
            let text = line.trimmingCharacters(in: .whitespaces)
            if text.isEmpty { continue }
            if !line.hasPrefix(" "), !line.hasPrefix("\t") {
                if text.hasPrefix("Sudoers entry:") {
                    entry = Entry()
                } else if entry != nil {
                    // A rule from somewhere else (LDAP, say), after ours.
                    return false
                }
                continue
            }
            // Before the first rule: the Defaults, which are not read.
            guard var current = entry else { continue }
            if current.inCommands {
                // One command a line, after a tab; anything else is a wrapped
                // or unknown line.
                if !line.hasPrefix("\t") {
                    verdict = false
                } else if mightMatch(text, command) {
                    verdict = current.runsAsRootWithoutPassword && certainlyMatches(text, command)
                }
            } else {
                current.read(text)
                entry = current
            }
        }
        return verdict
    }

    /// One rule's heading lines, up to its commands.
    private struct Entry {
        var users: [String] = []
        var options: [String] = []
        var isKnown = true
        var inCommands = false

        var runsAsRootWithoutPassword: Bool {
            isKnown
                && (users.contains("root") || users.contains("ALL"))
                && !users.contains { $0.hasPrefix("!") }
                && options.contains("!authenticate")
                && !options.contains("authenticate")
        }

        mutating func read(_ text: String) {
            func items(after label: String) -> [String]? {
                guard text.hasPrefix(label) else { return nil }
                return text.dropFirst(label.count).split(separator: ",")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
            }
            if text == "Commands:" {
                inCommands = true
            } else if let users = items(after: "RunAsUsers:") {
                self.users = users
            } else if let options = items(after: "Options:") {
                self.options = options
            } else if !text.hasPrefix("RunAsGroups:") {
                // A time limit, a role, a directory: a condition this does
                // not weigh.
                isKnown = false
            }
        }
    }

    /// The command itself, its program with any arguments, or everything.
    private static func certainlyMatches(_ listed: String, _ command: String) -> Bool {
        listed == command || listed == "ALL" || listed == program(of: command)
    }

    /// False only for a plain command that is plainly another one: another
    /// program, or this one with other arguments.
    private static func mightMatch(_ listed: String, _ command: String) -> Bool {
        let plain = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "/._- "))
        let positive = listed.drop { $0 == "!" }
        let path = program(of: String(positive))
        guard path.hasPrefix("/"), !path.hasSuffix("/"),
              positive.unicodeScalars.allSatisfy(plain.contains) else { return true }
        // `sudo` compares the file, not the spelling of its folder, so the
        // same name under another path may still be this program.
        guard path.split(separator: "/").last == program(of: command).split(separator: "/").last else { return false }
        return path == positive || positive.dropFirst(path.count) == command.dropFirst(program(of: command).count)
    }

    private static func program(of command: String) -> String {
        String(command.prefix { $0 != " " })
    }
}
