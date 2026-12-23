import Foundation
import XCTest
@testable import IslaKit

/// The shell that starts a new version and watches it, run for real by /bin/sh,
/// with stand-ins for the three things it runs: `open`, `ps` and the two apps.
/// Nothing is opened, and no real process but the test's own is looked at.
///
/// The stand-in for `open -W` runs the app it is given and waits, which is what
/// `open -W` does. Each app is a script that plays one way a new version goes.
final class UpdateRelauncherTests: XCTestCase {
    private final class Rig {
        let folder: URL
        let app: URL
        let kept: URL
        var log: URL { folder.appendingPathComponent("log") }
        let process = Process()
        var looks = "600"

        init(_ test: XCTestCase, newVersion: String, keepsPrevious: Bool = true) throws {
            // A space, quotes and a dollar: nothing here may be read as shell.
            folder = try UpdateTestSupport.folder(test).appendingPathComponent("My $HOME's \"Apps\"", isDirectory: true)
            app = folder.appendingPathComponent("Isla.app", isDirectory: true)
            kept = folder.appendingPathComponent("\(UpdateRollback.folderPrefix)\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: kept, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            try executable("note", "#!/bin/sh\necho \"$1\" >> \"${0%/note}/log\"\n", in: folder)
            // $KEPT, $NOTE and $TIMES (launches so far) are what the play uses.
            let play = """
            #!/bin/sh
            HERE=${0%/Isla.app/Contents/MacOS/Isla}
            for KEPT in "$HERE"/.Isla-previous-*; do :; done
            NOTE=$HERE/note
            "$NOTE" "new ran"
            TIMES=$(grep -c "new ran" "$HERE/log")
            \(newVersion)
            """
            try executable("Contents/MacOS/Isla", play, in: app)
            if keepsPrevious {
                // Says what it was asked. What the real one does then is
                // `UpdateRollbackTests`'.
                try executable("Contents/MacOS/Isla", """
                #!/bin/sh
                HERE=${2%/.Isla-previous-*}
                [ "$3" = "$HERE/Isla.app" ] || exit 9
                "$HERE/note" "put back $1"
                [ ! -e "$HERE/refuse" ]
                """, in: kept.appendingPathComponent(UpdateRollback.bundleName))
            }
            try executable("open", """
            #!/bin/sh
            HERE=${0%/open}
            if [ "$1" = -W ]; then
                "$HERE/note" "open and wait"
                [ ! -e "$HERE/no-launch" ] || exit 1
                "$2/Contents/MacOS/Isla"
            else
                "$HERE/note" "open"
            fi
            """, in: folder)
            // Other people's processes, and the app when a test says it is seen.
            try executable("ps", """
            #!/bin/sh
            HERE=${0%/ps}
            [ ! -e "$HERE/ps-fails" ] || exit 1
            echo /sbin/launchd
            [ ! -e "$HERE/seen" ] || echo "$HERE/Isla.app/Contents/MacOS/Isla"
            echo /usr/sbin/cfprefsd
            """, in: folder)
        }

        private func executable(_ name: String, _ text: String, in folder: URL) throws {
            let url = folder.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        }

        func flag(_ name: String) throws { try Data().write(to: folder.appendingPathComponent(name)) }

        /// `old` is an id no process has, unless a test gives one.
        func start(old: Int32 = 2_000_000_000, previous: Bool = true) throws {
            process.executableURL = URL(fileURLWithPath: "/bin/sh")
            process.arguments = ShellRelauncher.arguments(
                processID: old, installed: app, previous: previous ? kept : nil,
                open: folder.appendingPathComponent("open").path, ps: folder.appendingPathComponent("ps").path,
                tick: "0.1", settle: "0.4", looks: looks
            )
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try process.run()
        }

        var notes: [String] {
            ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
        }

        func finishes(within seconds: TimeInterval = 20, file: StaticString = #filePath, line: UInt = #line) {
            let end = Date().addingTimeInterval(seconds)
            while process.isRunning, Date() < end { usleep(20_000) }
            XCTAssertFalse(process.isRunning, "the shell is still there", file: file, line: line)
            if process.isRunning { process.terminate() }
        }

        func waits(for note: String, file: StaticString = #filePath, line: UInt = #line) {
            let end = Date().addingTimeInterval(10)
            while !notes.contains(note), Date() < end { usleep(20_000) }
            XCTAssertTrue(notes.contains(note), "never saw \(note)", file: file, line: line)
        }
    }

    private let began = #"echo $$ > "$KEPT/began""#
    private let putBack = "put back \(UpdateRollback.putBackArgument)"

    // MARK: Leaving the new version alone

    func testAHealthyVersionEndsTheWatchAndStaysOpen() throws {
        let rig = try Rig(self, newVersion: """
        \(began); sleep 0.3; "$NOTE" "said healthy"; echo ok > "$KEPT/healthy"; sleep 1.5; "$NOTE" "still running"
        """)
        try rig.start()
        rig.finishes()
        rig.waits(for: "still running")
        XCTAssertEqual(rig.notes, ["open and wait", "new ran", "said healthy", "still running"],
                       "the end of the watch ended nothing else")
    }

    func testAQuitInTheFirstSecondsIsNotACrash() throws {
        let rig = try Rig(self, newVersion: "\(began); echo ok > \"$KEPT/quit\"; exit 0")
        try rig.start()
        rig.finishes()
        XCTAssertEqual(rig.notes, ["open and wait", "new ran"])
    }

    /// What a new version that can write no mark does instead.
    func testAKeptAppThatIsGoneEndsTheWatch() throws {
        let rig = try Rig(self, newVersion: "\(began); mv \"$KEPT/bundle\" \"$KEPT/gone\"; exit 1")
        try rig.start()
        rig.finishes()
        XCTAssertEqual(rig.notes, ["open and wait", "new ran"])
    }

    /// A force quit, or a `kill`: it comes back, and that is all.
    func testOneDeathStartsItAgainAndIsForgivenOnceItIsHealthy() throws {
        let rig = try Rig(self, newVersion: """
        \(began); [ "$TIMES" -gt 1 ] || exit 1; sleep 0.3; echo ok > "$KEPT/healthy"; sleep 0.3
        """)
        try rig.start()
        rig.finishes()
        XCTAssertEqual(rig.notes, ["open and wait", "new ran", "open and wait", "new ran"])
    }

    /// Alive and silent, for as long as it likes: no mark is not a death.
    func testAVersionThatNeverReportsIsLeftAloneAndLetGoOf() throws {
        let rig = try Rig(self, newVersion: "\(began); sleep 4")
        rig.looks = "10"
        try rig.start()
        rig.finishes()
        XCTAssertEqual(rig.notes, ["open and wait", "new ran"])
    }

    /// `open` ending says nothing while the process it started is there. The
    /// stand-in for it is the test's own.
    func testAnOpenThatEndsEarlyIsNotADeath() throws {
        let rig = try Rig(self, newVersion: """
        echo \(ProcessInfo.processInfo.processIdentifier) > "$KEPT/began"
        (sleep 1.5; "$NOTE" "said healthy"; echo ok > "$KEPT/healthy") &
        exit 0
        """)
        try rig.start()
        rig.finishes()
        XCTAssertEqual(rig.notes, ["open and wait", "new ran", "said healthy"])
    }

    /// One with the app's path is enough to leave it alone.
    func testAProcessWithTheAppsPathIsAlive() throws {
        let rig = try Rig(self, newVersion: "exit 1")
        try rig.flag("seen")
        rig.looks = "10"
        try rig.start()
        rig.finishes()
        XCTAssertEqual(rig.notes, ["open and wait", "new ran"])
    }

    func testAPsThatFailsProvesNoDeath() throws {
        let rig = try Rig(self, newVersion: "\(began); exit 1")
        try rig.flag("ps-fails")
        rig.looks = "10"
        try rig.start()
        rig.finishes()
        XCTAssertEqual(rig.notes, ["open and wait", "new ran"])
    }

    /// A mark that lands while the shell is deciding still counts.
    func testAMarkWrittenAfterTheDeathWasSeenStopsIt() throws {
        let rig = try Rig(self, newVersion: """
        \(began); (sleep 0.25; echo ok > "$KEPT/quit") & exit 1
        """)
        try rig.start()
        rig.finishes()
        XCTAssertEqual(rig.notes, ["open and wait", "new ran"])
    }

    /// Logging out or restarting ends the shell, with SIGTERM first: it goes, and
    /// does nothing on the way.
    func testALogoutEndsTheWatchWithNothingPutBack() throws {
        let rig = try Rig(self, newVersion: "\(began); sleep 2")
        try rig.start()
        rig.waits(for: "new ran")
        rig.process.terminate()
        rig.finishes()
        usleep(500_000)
        XCTAssertEqual(rig.notes, ["open and wait", "new ran"])
    }

    // MARK: Putting the old one back

    func testAVersionThatCrashesTwiceIsReplacedByTheOldOneOnce() throws {
        let rig = try Rig(self, newVersion: "\(began); exit 1")
        try rig.start()
        rig.finishes()
        XCTAssertEqual(rig.notes, ["open and wait", "new ran", "open and wait", "new ran", putBack, "open"],
                       "the last open is not watched, so nothing can go round")
    }

    /// A missing framework or symbol: it dies before a line of Isla's runs.
    func testAVersionThatDiesBeforeItCanSayAnythingIsReplaced() throws {
        let rig = try Rig(self, newVersion: "exit 1")
        try rig.start()
        rig.finishes()
        XCTAssertEqual(rig.notes, ["open and wait", "new ran", "open and wait", "new ran", putBack, "open"])
    }

    func testAVersionThatCannotBeOpenedAtAllIsReplaced() throws {
        let rig = try Rig(self, newVersion: "exit 1")
        try rig.flag("no-launch")
        try rig.start()
        rig.finishes()
        XCTAssertEqual(rig.notes, ["open and wait", "open and wait", putBack, "open"])
    }

    /// The old app looked and said no: nothing is opened, and nothing tried again.
    func testARefusedRollbackOpensNothing() throws {
        let rig = try Rig(self, newVersion: "\(began); exit 1")
        try rig.flag("refuse")
        try rig.start()
        rig.finishes()
        XCTAssertEqual(rig.notes, ["open and wait", "new ran", "open and wait", "new ran", putBack])
    }

    // MARK: The plain relaunch

    func testWithNothingKeptItOpensTheNewVersionAndGoes() throws {
        let given = try Rig(self, newVersion: "exit 1")
        try given.start(previous: false)
        given.finishes()
        XCTAssertEqual(given.notes, ["open"])

        let missing = try Rig(self, newVersion: "exit 1", keepsPrevious: false)
        try missing.start()
        missing.finishes()
        XCTAssertEqual(missing.notes, ["open"], "a kept folder with no app in it is nothing kept")
    }

    func testItWaitsForTheOldProcessToGo() throws {
        let rig = try Rig(self, newVersion: "exit 1")
        let old = Process()
        old.executableURL = URL(fileURLWithPath: "/bin/sleep")
        old.arguments = ["1"]
        try old.run()
        try rig.start(old: old.processIdentifier, previous: false)
        usleep(400_000)
        XCTAssertEqual(rig.notes, [], "the old Isla is still there")
        old.waitUntilExit()
        rig.finishes()
        XCTAssertEqual(rig.notes, ["open"])
    }
}
