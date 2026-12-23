import AppKit
import Foundation

/// Starts the replaced app after this one has quit, and stands by it until it
/// has proven itself.
///
/// A shell waits until this process id is gone and then `open`s the installed
/// path. With an old app kept (`UpdateRollback`) it stays: the new version
/// writes `healthy` after 30 s, or `quit` when it is quit sooner, and either
/// ends the watch. A new version that is *gone* without either is started once
/// more, and only when that one is gone the same way is the old app put back,
/// by the old app's own binary.
///
/// Every doubt ends in leaving the new version alone, because putting an old
/// app over a good new one is the worse mistake:
///
/// - No mark is not enough. The process has to be gone: its id (`began`) or, for
///   a crash before it could write one, the end of `open -W` and no process
///   with the app's path.
/// - One death is not enough. A force quit, a `kill` or a stumble in
///   LaunchServices happens once; a crash at launch happens again.
/// - After each death it waits (`settle`) and looks again. A Mac that is logging
///   out has ended this shell by then.
/// - It watches a hung version for ten minutes and then goes, so nobody's force
///   quit much later is taken for a crash at launch.
/// - A restart or a logout ends the shell, and nothing takes its place. The next
///   launch clears the old app once it has run its 30 s.
/// - The old app is opened with nothing watching it, so there is no loop.
///
/// Paths and ids are *arguments* to the script, never interpolated into it, so
/// no character in a path can change what runs. The shell has nothing on its
/// stdin, stdout or stderr and nothing waits for it; then the app quits the way
/// Quit does: `terminate`, which stops the media helper by closing its stdin and
/// does not wait on anything of ours.
///
/// If the shell cannot be started Isla does **not** quit and says so (`false`):
/// quitting would leave nothing running to open the new copy, and a person who
/// pressed Update Now would find Isla gone. The panel then asks them to quit and
/// open it again.
@MainActor
struct ShellRelauncher: UpdateRelaunching {
    /// `$1` the process to wait for, `$2` the installed app, `$3` the kept
    /// folder or nothing, `$4` `open`, `$5` `ps`, `$6` seconds between looks,
    /// `$7` seconds to wait after a death, `$8` looks before it gives up on a
    /// version that neither dies nor reports.
    nonisolated static let script = #"""
    old=$1 app=$2 kept=$3 open=$4 ps=$5 tick=$6 settle=$7 looks=$8
    while kill -0 "$old" 2>/dev/null; do sleep 0.2; done
    previous=$kept/bundle/Contents/MacOS/Isla
    if [ -z "$kept" ] || [ ! -x "$previous" ]; then exec "$open" "$app"; fi

    opener=
    leave() { [ -z "$opener" ] || kill "$opener" 2>/dev/null; exit 0; }
    trap leave HUP INT TERM

    settled() { [ -e "$kept/healthy" ] || [ -e "$kept/quit" ] || [ ! -x "$previous" ]; }

    listed() {
        list=$("$ps" -axww -o comm= 2>/dev/null) || return 0
        case $list in
            '') return 0 ;;
            *"$app/Contents/MacOS/Isla"*) return 0 ;;
        esac
        return 1
    }

    alive() {
        # Forgotten the moment it ends: its number may become somebody else's.
        jobs >/dev/null 2>&1
        kill -0 "$opener" 2>/dev/null || opener=
        pid=
        if [ -r "$kept/began" ]; then read -r pid < "$kept/began"; fi
        if [ -n "$pid" ]; then
            kill -0 "$pid" 2>/dev/null && return 0
        elif [ -n "$opener" ]; then
            return 0
        fi
        listed
    }

    seen=0
    for try in 1 2; do
        /bin/rm -f "$kept/began"
        "$open" -W "$app" &
        opener=$!
        while :; do
            sleep "$tick"
            settled && leave
            if alive; then
                seen=$((seen + 1))
                [ "$seen" -lt "$looks" ] || leave
                continue
            fi
            sleep "$settle"
            settled && leave
            alive || break
        done
        [ -z "$opener" ] || kill "$opener" 2>/dev/null
        opener=
    done

    trap - HUP INT TERM
    "$previous" --put-previous-version-back "$kept" "$app" && exec "$open" "$app"
    """#

    var terminate: @MainActor () -> Void = { NSApp.terminate(nil) }
    /// The shell. A seam only so a test can start something that ignores its
    /// arguments instead of the real one, which would run `open`.
    var shell = "/bin/sh"

    nonisolated static func arguments(
        processID: Int32, installed: URL, previous: URL?,
        open: String = "/usr/bin/open", ps: String = "/bin/ps",
        tick: String = "1", settle: String = "5", looks: String = "600"
    ) -> [String] {
        ["-c", script, "sh", String(processID), installed.path, previous?.path ?? "", open, ps, tick, settle, looks]
    }

    @discardableResult
    func relaunch(installed: URL, processID: Int32, previous: URL?) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: shell)
        process.arguments = Self.arguments(processID: processID, installed: installed, previous: previous)
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch {
            Log.updates.error("update: could not start the relaunch")
            return false
        }
        terminate()
        return true
    }
}
