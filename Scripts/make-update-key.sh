#!/bin/bash
# Creates the Ed25519 key pair that Isla's in-app update trusts. Run it once,
# by hand, on the Mac that publishes releases. It is never run by a build or a
# gate.
#
# What each half does:
#   - The private key goes into the login keychain as a generic password
#     (service "Isla Update Signing", account "ed25519"). Scripts/release.sh
#     reads it there to sign each release's disk image. Nobody else ever needs it.
#   - The public key goes to Resources/update-public-key.txt, which is committed.
#     Scripts/bundle.sh puts it into Info.plist, and Update Now installs only a
#     disk image whose signature it accepts.
#
# Why a key of Isla's own, and not Apple's: without a Developer ID there is no
# Apple identity to check a download against. This is the scheme Sparkle uses
# (EdDSA over the archive), with CryptoKit in place of a framework. A release
# signed with a different key is refused by every installed copy, so losing the
# private key means users update by hand once, unless their copy also trusts a
# backup key. Keep it in a password manager.
#
#   bash Scripts/make-update-key.sh --backup
#
# makes that backup, once: a second pair, the private half in the login keychain
# as "Isla Backup Update Signing" until it has been copied somewhere offline,
# the public half printed to paste into UpdateSignature.backupPublicKey. Every
# release built after that accepts an update signed with either key, so a lost
# or leaked release key can be replaced (docs/runbook.md §8). It touches neither
# the release key nor the local feed's.
#
# The private key is never printed, written to a file or passed on a command
# line: Scripts/update-signing.swift generates it and stores it in one process.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SERVICE="Isla Update Signing"
ACCOUNT="ed25519"
PUBLIC="$ROOT/Resources/update-public-key.txt"

fail() { echo "make-update-key: $*" >&2; exit 1; }

if [ "${1:-}" = "--backup" ]; then
    BACKUP_SERVICE="Isla Backup Update Signing"
    SOURCE="$ROOT/Sources/IslaKit/Services/UpdateSignature.swift"
    [ -s "$PUBLIC" ] || fail "there is no release key yet; run this without --backup first"
    if security find-generic-password -s "$BACKUP_SERVICE" -a "$ACCOUNT" >/dev/null 2>&1; then
        echo "The backup update key is already in the login keychain."
    else
        # The private half is meant to leave this keychain, so its absence says
        # nothing. A second key made over a committed one would match no
        # installed copy.
        grep -q 'let backupPublicKey = ""$' "$SOURCE" \
            || fail "UpdateSignature.backupPublicKey is already filled in; its private half is in your offline copy. If that key has become the release key, empty the line first"
        swift "$ROOT/Scripts/update-signing.swift" --backup create-key >/dev/null \
            || fail "could not create the backup key"
        echo "==> private key: login keychain, \"$BACKUP_SERVICE\" / $ACCOUNT"
    fi
    BACKUP_PUBLIC="$(swift "$ROOT/Scripts/update-signing.swift" --backup public-key | sed -n 's/^public //p')"
    [ -n "$BACKUP_PUBLIC" ] || fail "could not read the backup key back"
    cat <<EOF
==> public key: $BACKUP_PUBLIC

1. Copy the private half somewhere that is not this Mac and not where the
   release key is kept (a printed sheet, an encrypted USB stick):
     security find-generic-password -s "$BACKUP_SERVICE" -a "$ACCOUNT" -w | pbcopy
   then clear the clipboard. It is one line of 44 characters.
2. Check the copy, then take the key off this Mac:
     security delete-generic-password -s "$BACKUP_SERVICE" -a "$ACCOUNT"
   Never give it to GitHub: a secret that leaks with the release key replaces
   nothing.
3. Paste the public half into Sources/IslaKit/Services/UpdateSignature.swift:
     nonisolated static let backupPublicKey = "$BACKUP_PUBLIC"
   and commit it. Copies built before that release never learn this key.
EOF
    exit 0
fi
[ $# -eq 0 ] || fail "usage: make-update-key.sh [--backup]"

if security find-generic-password -s "$SERVICE" -a "$ACCOUNT" >/dev/null 2>&1; then
    echo "The update signing key is already in the login keychain."
    [ -s "$PUBLIC" ] && echo "Its public half: $(cat "$PUBLIC")"
    exit 0
fi
[ -e "$PUBLIC" ] && fail "$PUBLIC exists but the keychain has no private key; restore the key from your backup rather than making a new one"

# The tool stores the private half in the keychain itself, so the key never
# crosses this shell or a command line.
swift "$ROOT/Scripts/update-signing.swift" create-key "$PUBLIC" >/dev/null \
    || fail "could not create the key"
echo "==> private key: login keychain, \"$SERVICE\" / $ACCOUNT"
echo "==> public key:  $PUBLIC ($(cat "$PUBLIC"))"
cat <<EOF

Back up the private key now. Copy it into a password manager with:
  security find-generic-password -s "$SERVICE" -a "$ACCOUNT" -w | pbcopy
then clear the clipboard. To restore it on another Mac:
  security add-generic-password -s "$SERVICE" -a "$ACCOUNT" -w
  (it asks for the key; paste it)

Commit Resources/update-public-key.txt. Every build after that offers Update Now.
EOF
