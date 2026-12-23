#!/bin/bash
# Checks a published release from the outside: the two disk images users have,
# never a local build.
#
#   bash Scripts/verify-release.sh <new version> <previous version>
#
# Every gate in release.sh looks at the app before it is uploaded, on the one
# macOS it was built on. Nothing afterwards asked whether what GitHub serves can
# replace the copy people are running, or whether it starts on macOS 15, so a
# broken release would have been noticed first by its users (review, 2026-12-23).
# .github/workflows/verify-release.yml runs this after each release, on both.
#
# It asks what the installed copy asks before it swaps (UpdateInstaller and
# BundleUpdateValidator), with what the *previous* release carries: its update
# key and its signing requirement. The key in this checkout would answer a
# different question, and would pass a release that no installed copy accepts.
#
# Then, on a CI runner only, it runs the previous release, quits it, and runs the
# new one for ISLA_VERIFY_SECONDS (default 40) over the settings and caches the
# old one left. Each runs from the folder it was unpacked to: macOS can refuse to
# let one program replace another's bundle (App Management). It does not press
# Install: the download, the swap and the relaunch that the app does itself are
# UPDATE-REHEARSAL in docs/development/open-checks.md.
#
# Off CI it never starts Isla, so it is safe to run on a Mac in use.
# Needs gh (GH_TOKEN with read access is enough) and swift.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO="${ISLA_RELEASE_REPO:-ctimothe/isla-mac}"
SECONDS_ALIVE="${ISLA_VERIFY_SECONDS:-40}"

fail() { echo "!!! $1" >&2; exit 1; }
ok() { echo "  ✓ $1"; }

[ $# = 2 ] || fail "usage: verify-release.sh <new version> <previous version>"
NEW="$1"
OLD="$2"
for version in "$NEW" "$OLD"; do
    case "$version" in
        ''|*[!0-9.]*|.*|*.|*..*) fail "'$version' is not a version number" ;;
    esac
done

WORK="$(mktemp -d)"
MOUNTED=""
APP_PID=""
cleanup() {
    if [ -n "$APP_PID" ]; then kill -9 "$APP_PID" 2>/dev/null || true; fi
    if [ -n "$MOUNTED" ]; then hdiutil detach -force -quiet "$MOUNTED" || true; fi
    rm -rf "$WORK" || true
}
trap cleanup EXIT

plist() { /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist" 2>/dev/null || true; }

# Copies Isla.app out of a disk image and lets the image go, as the installer does.
unpack() { # image, folder to put Isla.app in
    local mount="$WORK/mount"
    mkdir -p "$mount" "$2"
    hdiutil attach -nobrowse -readonly -noautoopen -quiet -mountpoint "$mount" "$1" \
        || fail "$(basename "$1") does not mount"
    MOUNTED="$mount"
    [ -d "$mount/Isla.app" ] || fail "$(basename "$1") holds no Isla.app"
    ditto "$mount/Isla.app" "$2/Isla.app"
    # A fresh volume is often held for a moment by Spotlight.
    hdiutil detach -quiet "$mount" || { sleep 3; hdiutil detach -force -quiet "$mount"; }
    MOUNTED=""
}

echo "==> download $OLD and $NEW from $REPO"
gh release download "v$OLD" --repo "$REPO" --dir "$WORK" --pattern "Isla-$OLD.dmg"
gh release download "v$NEW" --repo "$REPO" --dir "$WORK" \
    --pattern "Isla-$NEW.dmg" --pattern "Isla-$NEW.dmg.sig"
for file in "Isla-$OLD.dmg" "Isla-$NEW.dmg" "Isla-$NEW.dmg.sig"; do
    [ -s "$WORK/$file" ] || fail "the release has no $file"
done

unpack "$WORK/Isla-$OLD.dmg" "$WORK/old"
OLD_APP="$WORK/old/Isla.app"

echo "==> would $OLD install $NEW"
# The signature before the mount, in the installer's order.
plist "$OLD_APP" IslaUpdatePublicKey > "$WORK/key.txt"
[ -s "$WORK/key.txt" ] || fail "$OLD carries no update key, so no copy of it can update itself"
swift "$ROOT/Scripts/update-signing.swift" verify \
    "$WORK/key.txt" "$WORK/Isla-$NEW.dmg" "$WORK/Isla-$NEW.dmg.sig" >/dev/null \
    || fail "the key in $OLD does not accept the signature of $NEW: every installed copy would refuse it"
ok "the signature matches the key in $OLD"

unpack "$WORK/Isla-$NEW.dmg" "$WORK/new"
NEW_APP="$WORK/new/Isla.app"

HAVE="$(plist "$NEW_APP" CFBundleIdentifier)"
[ "$HAVE" = com.ctimothe.isla ] || fail "the bundle id is '$HAVE'"
HAVE="$(plist "$NEW_APP" CFBundleShortVersionString)"
[ "$HAVE" = "$NEW" ] || fail "Isla-$NEW.dmg holds version '$HAVE'"
OLD_BUILD="$(plist "$OLD_APP" CFBundleVersion)"
NEW_BUILD="$(plist "$NEW_APP" CFBundleVersion)"
for build in "$OLD_BUILD" "$NEW_BUILD"; do
    case "$build" in ''|*[!0-9]*) fail "build '$build' is not a whole number" ;; esac
done
[ "$NEW_BUILD" -gt "$OLD_BUILD" ] || fail "build $NEW_BUILD is not above $OLD's $OLD_BUILD"
ok "version $OLD ($OLD_BUILD) to $NEW ($NEW_BUILD)"

codesign --verify --deep --strict --all-architectures "$NEW_APP" || fail "the code signature of $NEW is broken"
# The previous copy's own requirement, or Developer ID for a copy that is not
# yet anchored at Apple (BundleUpdateValidator.acceptedRequirements).
if grep -q '^Signature=adhoc' <<<"$(codesign -dv "$OLD_APP" 2>&1)"; then
    echo "  ~ $OLD is signed ad-hoc and accepts any valid signature"
else
    REQUIREMENT="$(codesign -d -r- "$OLD_APP" 2>&1 | sed -n 's/^.*designated => //p')"
    [ -n "$REQUIREMENT" ] || fail "cannot read the signing requirement of $OLD"
    DEVELOPER_ID='identifier "com.ctimothe.isla" and anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] and certificate leaf[field.1.2.840.113635.100.6.1.13]'
    if codesign --verify -R="$REQUIREMENT" "$NEW_APP" 2>/dev/null; then
        ok "signed as the app $OLD is, so permissions carry over"
    elif [[ "$REQUIREMENT" != *"anchor apple"* ]] && codesign --verify -R="$DEVELOPER_ID" "$NEW_APP" 2>/dev/null; then
        ok "signed with a Developer ID, which $OLD accepts"
    else
        fail "$NEW is not signed as $OLD requires ($REQUIREMENT): it could only be installed by hand"
    fi
fi

# What the *next* update needs from this one.
[ -n "$(plist "$NEW_APP" IslaUpdatePublicKey)" ] || fail "$NEW carries no update key, so nobody could update from it"
[ -z "$(plist "$NEW_APP" IslaDevUpdatePublicKey)" ] || fail "$NEW trusts the local feed's key"

if [ "${CI:-}" != true ]; then
    echo "==> not on CI: Isla was not started"
    exit 0
fi

# Runs a copy for some seconds, then ends it. Answers 1 if it was gone before
# its time or would not go.
run_for() { # app, seconds, name
    local status=0 left
    "$1/Contents/MacOS/Isla" > "$WORK/run.log" 2>&1 &
    APP_PID=$!
    for ((left = $2; left > 0; left--)); do
        sleep 1
        kill -0 "$APP_PID" 2>/dev/null || break
    done
    if ! kill -0 "$APP_PID" 2>/dev/null; then
        wait "$APP_PID" || status=$?
        APP_PID=""
        echo "!!! $3 ended by itself with $left s to go (exit $status; above 128 is a signal)" >&2
        tail -n 40 "$WORK/run.log" >&2
        return 1
    fi
    ok "$3 was still running after $2 s"
    kill -TERM "$APP_PID"
    for ((left = 10; left > 0; left--)); do
        if ! kill -0 "$APP_PID" 2>/dev/null; then
            wait "$APP_PID" 2>/dev/null || true
            APP_PID=""
            return 0
        fi
        sleep 1
    done
    echo "!!! $3 did not quit within 10 s" >&2
    return 1
}

echo "==> run on macOS $(sw_vers -productVersion) ($(uname -m))"
# A warning only: the previous release failing here says nothing against this one.
run_for "$OLD_APP" 15 "$OLD" || {
    echo "::warning::the previous release, $OLD, does not run here"
    if [ -n "$APP_PID" ]; then kill -9 "$APP_PID" 2>/dev/null || true; APP_PID=""; fi
}
# LaunchGuard makes a new copy leave while an older one is still listed.
sleep 2
if ! run_for "$NEW_APP" "$SECONDS_ALIVE" "$NEW"; then
    # macOS writes the crash report a few seconds after the process is gone.
    sleep 10
    for report in "$HOME"/Library/Logs/DiagnosticReports/Isla*.ips; do
        [ -f "$report" ] || continue
        echo "--- $report"
        head -c 12000 "$report"
        echo
    done
    fail "$NEW does not run on macOS $(sw_vers -productVersion)"
fi
echo "==> $NEW is good to update to from $OLD"
