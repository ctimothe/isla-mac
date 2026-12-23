#!/bin/bash
# Packs the built app into a disk image — the form a Mac app is handed over in.
# Собирает приложение, если его еще нет, и кладет рядом ярлык /Applications,
# чтобы установка была одним перетаскиванием.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/build/app.noindex/Isla.app"

# The window the image opens into is laid out by dmgbuild (icon positions,
# background, no sidebar or toolbar), which writes the .DS_Store itself and
# needs no Finder. It lives in a virtualenv under build/, made on first use and
# made again when its pins change; a machine that cannot reach PyPI still gets
# a plain image from hdiutil, with a note, so the release gate never fails on
# cosmetics.
#
# Every package is pinned by hash and installed from its wheel: the release job
# packs the image beside the unlocked signing keys, and it used to take whatever
# PyPI served that day (system review, 2026-12-23). A wheel runs nothing while
# it installs. The release job also runs `Scripts/dmg.sh --install-dmgbuild`
# before any key exists, then sets ISLA_DMGBUILD_INSTALL=0 so that nothing is
# fetched once the keychain is open.
VENV="$ROOT/build/dmgbuild-venv"
PINS="$ROOT/Scripts/dmgbuild-requirements.txt"
dmgbuild_ready() { [ -x "$VENV/bin/dmgbuild" ] && cmp -s "$PINS" "$VENV/isla-pins.txt"; }
install_dmgbuild() {
    dmgbuild_ready && return 0
    [ "${ISLA_DMGBUILD_INSTALL:-1}" = "1" ] || return 1
    rm -rf "$VENV"
    # pip's own words stay visible: a hash that does not match must not look
    # like a machine without a network.
    if python3 -m venv "$VENV" >/dev/null 2>&1 \
        && "$VENV/bin/pip" install --quiet --disable-pip-version-check \
            --require-hashes --only-binary :all: -r "$PINS" >&2; then
        cp "$PINS" "$VENV/isla-pins.txt"
        return 0
    fi
    rm -rf "$VENV"
    return 1
}
if [ "${1:-}" = "--install-dmgbuild" ]; then
    install_dmgbuild || { echo "    dmgbuild was not installed; the image will be a plain one" >&2; exit 1; }
    exit 0
fi

VERSION="$(sed -n 's/^VERSION=//p' "$ROOT/Scripts/version" 2>/dev/null || true)"
# Пустая версия проходила все проверки ниже: sed на файле без строки VERSION=
# завершается успешно и печатает пустоту, так что запасной вариант не срабатывал
# и наружу выходил Isla-.dmg без версии внутри.
if [ -z "$VERSION" ]; then
    echo "!!! в Scripts/version нет строки VERSION=" >&2
    exit 1
fi
# ISLA_VERSION_OVERRIDE is Scripts/rehearse-update.sh's and
# Scripts/publish-dev-update.sh's, as in bundle.sh: their image is packed here,
# exactly as a release image is, but named for their version. Nothing else
# sets it.
if [ -n "${ISLA_VERSION_OVERRIDE:-}" ]; then
    case "$ISLA_VERSION_OVERRIDE" in
        *[!0-9.]*|.*|*.|*..*) echo "!!! ISLA_VERSION_OVERRIDE must be dotted numbers" >&2; exit 1 ;;
    esac
    VERSION="$ISLA_VERSION_OVERRIDE"
fi
DMG="$ROOT/build/Isla-$VERSION.dmg"

# Всегда, а не только когда приложения нет. Иначе образ уносит то, что лежало в
# build с прошлого раза: номер на образе новый, приложение внутри старое, и
# заметить это можно лишь запустив его.
#
# SKIP_BUNDLE=1 — для release.sh, который уже собрал бандл и прогнал по нему все
# проверки: пересборка здесь давала образ со второй, непроверенной сборкой.
if [ "${SKIP_BUNDLE:-0}" != "1" ]; then
    "$ROOT/Scripts/bundle.sh" release
elif [ ! -d "$APP" ]; then
    echo "!!! SKIP_BUNDLE=1, но собранного приложения нет: $APP" >&2
    exit 1
fi

# Verify before producing the image, so a version mismatch cannot leave behind
# a DMG whose filename advertises content it does not contain.
INSIDE="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' \
    "$APP/Contents/Info.plist" 2>/dev/null || echo "?")"
if [ "$INSIDE" != "$VERSION" ]; then
    echo "!!! в образе лежит версия $INSIDE, а имя обещает $VERSION" >&2
    exit 1
fi

echo "==> раскладка образа"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp -R "$APP" "$STAGE/Isla.app"
ln -s /Applications "$STAGE/Applications"

echo "==> сборка $DMG"
rm -f "$DMG"
# The volume's size is given, never left to -srcfolder. On 2026-10-30
# (macOS 27.2) hdiutil sized the volume for 0.4.0.24 itself and wrote an
# image it could not read back ("corrupt image"), UDRW as well as UDZO; the
# installed 0.4.0.23 plus 32 KB of filler did the same, so it was the size,
# not the content. The island refused it as "isn't a valid Isla update".
# A quarter over the content plus 8 MB; UDZO compresses the free space, so
# the room costs a few kilobytes of download. Both paths below take it.
CONTENT_KB="$(du -sk "$STAGE" | cut -f1)"
SIZE_MB=$(( (CONTENT_KB * 5 / 4) / 1024 + 8 ))

if install_dmgbuild; then
    "$VENV/bin/dmgbuild" \
        -s "$ROOT/Scripts/dmg-settings.py" \
        -D app="$STAGE/Isla.app" \
        -D background="$ROOT/Resources/dmg/background.png" \
        -D version="$VERSION" \
        -D size="${SIZE_MB}M" \
        "Isla $VERSION" "$DMG" >/dev/null
    echo "==> окно образа оформлено (dmgbuild)"
else
    echo "    dmgbuild недоступен (нет PyPI?), образ без оформления окна" >&2
    hdiutil create \
        -volname "Isla $VERSION" \
        -srcfolder "$STAGE" \
        -fs HFS+ \
        -format UDZO \
        -size "${SIZE_MB}m" \
        -quiet \
        "$DMG"
fi

# Read back before it is called done: the image above passed every step of
# the gate and was published, and only the island found it would not mount.
if ! hdiutil verify -quiet "$DMG"; then
    echo "!!! hdiutil не может прочитать только что собранный образ: $DMG" >&2
    rm -f "$DMG"
    exit 1
fi

SIZE="$(du -h "$DMG" | cut -f1 | tr -d ' ')"
echo "==> готово: $DMG ($SIZE)"

echo "==> версия внутри совпадает: $INSIDE"

# Сказано здесь, потому что узнать это иначе можно только от человека, у
# которого приложение не открылось.
if ! spctl -a "$APP" >/dev/null 2>&1; then
    cat <<'NOTE'

    Внимание: сборка подписана без Developer ID (ad-hoc или локальным
    сертификатом "Isla Code Signing") и не нотаризована.
    На твоей машине она запускается, на любой другой Gatekeeper ее не пустит.
    Тому, кому отдаешь образ, придется один раз зайти в Системные настройки →
    Конфиденциальность и безопасность → "Все равно открыть". В macOS 15
    открытие через Control-клик для такого случая больше не работает.

    Чтобы этого не требовалось, нужен Apple Developer ID и нотаризация.
NOTE
fi
