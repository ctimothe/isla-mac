#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/build/app.noindex/Isla.app"
PLIST="$APP/Contents/Info.plist"

test -x "$APP/Contents/MacOS/Isla"
test -f "$APP/Contents/Resources/libislamedia.dylib"
test -f "$APP/Contents/Resources/AppIcon.icns"
# The layered icon and the key that points at it. Without CFBundleIconName
# macOS falls back to the flattened .icns, which has no dark, clear or tinted
# appearance; without the catalog the name points at nothing. Either way the
# app still launches, so only this check would notice.
test -f "$APP/Contents/Resources/Assets.car"
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIconName' "$PLIST")" = "AppIcon"
# The icon stack, not just the name: a catalog holding only a flat AppIcon
# image would satisfy a plain name match and still draw no appearances.
grep -aq 'AppIcon.iconstack' "$APP/Contents/Resources/Assets.car"
test -f "$APP/Contents/Resources/en.lproj/Localizable.strings"
test -f "$APP/Contents/Resources/ru.lproj/Localizable.strings"
test -f "$APP/Contents/Resources/en.lproj/ServicesMenu.strings"
test -f "$APP/Contents/Resources/ru.lproj/ServicesMenu.strings"
test -f "$APP/Contents/Resources/en.lproj/AppShortcuts.strings"
test -f "$APP/Contents/Resources/ru.lproj/AppShortcuts.strings"
test -f "$APP/Contents/Resources/Licenses/LICENSE"
test -f "$APP/Contents/Resources/Licenses/THIRD_PARTY_NOTICES.md"
grep -q 'Copyright (c) 2026 akalikbergenov' \
    "$APP/Contents/Resources/Licenses/THIRD_PARTY_NOTICES.md"
grep -q 'Copyright (c) 2025 Hugeicons' \
    "$APP/Contents/Resources/Licenses/THIRD_PARTY_NOTICES.md"
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$PLIST")" = "com.ctimothe.isla"
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$PLIST")" = "Isla"
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleDisplayName' "$PLIST")" = "Isla"
test "$(/usr/libexec/PlistBuddy -c 'Print LSMinimumSystemVersion' "$PLIST")" = "15.0"
codesign --verify --deep --strict "$APP"
# The calendar entitlement must stay gone: Calendar was removed from the
# product, and a binary that still claims the permission asks users for
# something it cannot use.
#
# Written out rather than as `! codesign … | grep -q`: bash's `set -e`
# deliberately ignores a command whose status is inverted with `!`, so that
# form could never fail the script — the one regression this check exists to
# catch passed it, and so did codesign erroring out entirely.
ENTITLEMENTS="$(codesign -d --entitlements :- "$APP" 2>/dev/null)" || {
    echo "cannot read entitlements from $APP" >&2
    exit 1
}
if grep -q 'com.apple.security.personal-information.calendars' <<<"$ENTITLEMENTS"; then
    echo "calendar entitlement is back in the bundle" >&2
    exit 1
fi
# And the one entitlement that must be present. The app is signed with the
# hardened runtime, which denies in-process Apple Events without it — so losing
# this key silently kills the scripting fallback in every signed build, with
# nothing but a -1743 in the log to say so.
if ! grep -q 'com.apple.security.automation.apple-events' <<<"$ENTITLEMENTS"; then
    echo "apple-events entitlement is missing; the scripting fallback cannot work" >&2
    exit 1
fi

# App Intents metadata. Without it the app still runs and still works, and is
# invisible to Shortcuts, Spotlight and Siri — a whole surface gone with no
# symptom anywhere in the app itself. `Scripts/bundle.sh` generates it and only
# warns when the tool is missing, deliberately; a release is where that stops
# being acceptable.
INTENTS="$APP/Contents/Resources/Metadata.appintents"
if [ ! -s "$INTENTS/extract.actionsdata" ]; then
    echo "App Intents metadata is missing; Shortcuts cannot see Isla" >&2
    echo "  (bundle.sh skips it when only the Command Line Tools are installed)" >&2
    exit 1
fi
# And that it describes this app's verbs rather than an empty shell: the
# processor exits 0 on a source list that matched nothing at all.
for INTENT in ShowLyricsIntent CurrentLyricIntent SetLyricDelayIntent \
    StartTimerIntent CancelTimerIntent StartStopwatchIntent ResetStopwatchIntent; do
    if ! grep -q "$INTENT" "$INTENTS/extract.actionsdata"; then
        echo "App Intents metadata does not list $INTENT" >&2
        exit 1
    fi
done
if ! grep -q 'autoShortcuts' "$INTENTS/extract.actionsdata"; then
    echo "App Intents metadata carries no App Shortcuts; Spotlight has no phrases" >&2
    exit 1
fi

# The local update feed's key: a local build carries the committed one, so the
# owner's bootstrap install can follow the feed; a release (release.sh sets
# ISLA_OMIT_DEV_UPDATE_KEY=1) carries none, so no downloaded copy trusts it.
DEV_KEY_FILE="$ROOT/Resources/update-dev-public-key.txt"
HAVE_DEV_KEY="$(/usr/libexec/PlistBuddy -c 'Print :IslaDevUpdatePublicKey' "$PLIST" 2>/dev/null || true)"
if [ "${ISLA_OMIT_DEV_UPDATE_KEY:-0}" = 1 ]; then
    [ -z "$HAVE_DEV_KEY" ] || { echo "a release bundle carries IslaDevUpdatePublicKey" >&2; exit 1; }
    # Not only in Info.plist: the backup key is a constant in the binary, and
    # the feed's key pasted there would be trusted by every download.
    if [ -s "$DEV_KEY_FILE" ] && grep -rqaF "$(tr -d '[:space:]' < "$DEV_KEY_FILE")" "$APP"; then
        echo "a release bundle carries the local feed's key" >&2; exit 1
    fi
elif [ -s "$DEV_KEY_FILE" ]; then
    [ "$HAVE_DEV_KEY" = "$(tr -d '[:space:]' < "$DEV_KEY_FILE")" ] \
        || { echo "IslaDevUpdatePublicKey is not Resources/update-dev-public-key.txt" >&2; exit 1; }
fi

echo "  ✓ Isla bundle contract is complete"

# Both architectures, in the app and in the helper perl loads. An Intel Mac
# runs perl as x86_64 and can only load an x86_64 helper.
for binary in "$APP/Contents/MacOS/Isla" "$APP/Contents/Resources/libislamedia.dylib"; do
    archs="$(lipo -archs "$binary")"
    case " $archs " in *" arm64 "*) ;; *) echo "$binary lacks arm64 ($archs)" >&2; exit 1 ;; esac
    case " $archs " in *" x86_64 "*) ;; *) echo "$binary lacks x86_64 ($archs)" >&2; exit 1 ;; esac
done
