#!/bin/bash
# Decides whether the checked-out commit is a release, and what it is called.
# The release workflow runs it on every merge to main (.github/workflows/release.yml,
# plan 2026-10-20-updates-for-everyone); a person can run it to see the answer.
#
#   bash Scripts/next-release.sh           # prints release=, version=, build=, reason=
#   bash Scripts/next-release.sh --write   # also rewrites Scripts/version and writes
#                                          # docs/releases/<version>.md when it is missing
#   bash Scripts/next-release.sh --check   # release.sh's gate: fails unless Scripts/version
#                                          # is above every number already spent
#
# Why it exists: the owner asked on 2026-10-20 that whatever is merged to main
# reaches every user's island. Nobody should have to remember to bump
# Scripts/version or write notes for that to happen, and nobody can be trusted
# to always remember, so this works out both from the tags.
#
# The rules:
#   - Nothing to release when no file the app is built from changed since the
#     newest tag (APP_PATHS). A docs-only merge is not a release.
#   - VERSION is the next patch after the newest tag, unless Scripts/version
#     already names a higher one that no tag has yet. That is how a person
#     picks 0.4.0: set VERSION=0.4.0 in a pull request and the next release
#     takes it.
#   - BUILD only goes up: the greater of Scripts/version's BUILD and every tag's
#     build plus one.
#   - A number is spent for good once people may have it, tag or no tag. An
#     installed copy only takes a higher version and a higher build, so a fix
#     released as 0.6.1 again is never offered to anyone on the bad 0.6.1; this
#     script did exactly that when a release was withdrawn with its tag
#     (system review, 2026-12-23). Spent means any of:
#       a tag names it;
#       Scripts/withdrawn-versions lists it (docs/runbook.md, "Withdraw a bad
#       release");
#       main has its "chore: release" commit and the app changed after it. That
#       holds with the tag gone and the list forgotten. It also skips a number
#       after a release that failed, which costs nothing.
#     A retry with no app change since the release commit keeps its number.
#   - ISLA_TAG_WITHOUT_RELEASE=<tag>, set by the workflow when GitHub has no
#     release for the newest tag: with nothing changed since it, this fails
#     rather than answer "nothing to release" and go green. Raising VERSION
#     past that tag publishes the same app under the next number.
#   - Notes: docs/releases/<version>.md if a person wrote one. Otherwise they
#     are made from the feat/fix/perf subjects since the newest tag. "What's
#     new" comes first because the island's offer reads its one line from the
#     first prose line (UpdateOffer.summary). The made file ends with a marker,
#     so a retry after a failed release writes it again, for the signing that
#     run has, rather than shipping the failed one's.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

WRITE=0
CHECK=0
case "${1:-}" in
    --write) WRITE=1 ;;
    --check) CHECK=1 ;;
esac

# What the shipped bundle is made of; bundle.sh also copies the two licence files in.
APP_PATHS=(Sources Resources Package.swift Package.resolved Scripts/bundle.sh Scripts/dmg.sh LICENSE THIRD_PARTY_NOTICES.md)
MARKER="<!-- written by Scripts/next-release.sh; replace it with your own notes if you like -->"

fail() { echo "next-release: $*" >&2; exit 1; }
is_three() { [[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; }
# Whether $1 is a later version than $2, both three dotted numbers.
greater() {
    local -a a b
    IFS=. read -ra a <<<"$1"
    IFS=. read -ra b <<<"$2"
    for i in 0 1 2; do
        [ "$((10#${a[$i]}))" -gt "$((10#${b[$i]}))" ] && return 0
        [ "$((10#${a[$i]}))" -lt "$((10#${b[$i]}))" ] && return 1
    done
    return 1
}

FILE_VERSION="$(sed -n 's/^VERSION=//p' Scripts/version)"
FILE_BUILD="$(sed -n 's/^BUILD=//p' Scripts/version)"
is_three "$FILE_VERSION" || fail "Scripts/version's VERSION=$FILE_VERSION is not three dotted numbers"
[[ "$FILE_BUILD" =~ ^[0-9]+$ ]] || fail "Scripts/version's BUILD=$FILE_BUILD is not a whole number"

# The newest release tag by version, and the greatest build any tag carries.
# Every tag, not only HEAD's ancestors: after the 2026-09-22 history rewrite the
# v0.1.0 and v0.2.0 tags are not ancestors of main. A tag from before BUILD=
# existed counts as its place in the list, the number it would have had (0.1.0
# is 1, 0.2.0 is 2).
LAST_TAG=""
MAX_BUILD=0
ORDINAL=0
for TAG in $(git tag -l 'v[0-9]*' --sort=v:refname); do
    is_three "${TAG#v}" || continue
    ORDINAL=$((ORDINAL + 1))
    LAST_TAG="$TAG"
    TAG_BUILD="$(git show "$TAG:Scripts/version" 2>/dev/null | sed -n 's/^BUILD=//p')"
    TAG_BUILD="${TAG_BUILD:-$ORDINAL}"
    [ "$TAG_BUILD" -gt "$MAX_BUILD" ] && MAX_BUILD="$TAG_BUILD"
done

say() { printf '%s\n' "$@"; }
app_unchanged_since() { git diff --quiet "$1" HEAD -- "${APP_PATHS[@]}"; }

# SPENT is the greatest version nobody may be given again; empty when there is none.
SPENT="${LAST_TAG#v}"
spend() { # version, build
    if [ -z "$SPENT" ] || greater "$1" "$SPENT"; then SPENT="$1"; fi
    if [ "$2" -gt "$MAX_BUILD" ]; then MAX_BUILD="$2"; fi
}

# The newest release commit on this history, by version: what is left of a
# release whose tag was deleted.
COMMITTED=""
COMMITTED_AT=""
while read -r SHA SUBJECT; do
    CANDIDATE="${SUBJECT#chore: release }"
    is_three "$CANDIDATE" || continue
    if [ -z "$COMMITTED" ] || greater "$CANDIDATE" "$COMMITTED"; then
        COMMITTED="$CANDIDATE"
        COMMITTED_AT="$SHA"
    fi
done < <(git log --format='%H %s' | grep -E '^[0-9a-f]+ chore: release [0-9.]+$' || true)

WITHDRAWN=" "
WITHDRAWN_FILE="Scripts/withdrawn-versions"
if [ -f "$WITHDRAWN_FILE" ]; then
    while read -r BAD_VERSION BAD_BUILD _ || [ -n "$BAD_VERSION" ]; do
        case "$BAD_VERSION" in ''|'#'*) continue ;; esac
        # A mistyped line would silently protect nothing.
        if ! is_three "$BAD_VERSION" || ! [[ "$BAD_BUILD" =~ ^[0-9]+$ ]]; then
            fail "$WITHDRAWN_FILE: \"$BAD_VERSION $BAD_BUILD\" is not \"<version> <build> <why>\""
        fi
        WITHDRAWN="$WITHDRAWN$BAD_VERSION "
        spend "$BAD_VERSION" "$BAD_BUILD"
    done < "$WITHDRAWN_FILE"
fi
is_withdrawn() { case "$WITHDRAWN" in *" $1 "*) return 0 ;; esac; return 1; }

# Whether main already has a release commit that no tag answers for.
UNTAGGED=0
if [ -n "$COMMITTED" ]; then
    if [ -z "$LAST_TAG" ] || greater "$COMMITTED" "${LAST_TAG#v}"; then UNTAGGED=1; fi
fi
if [ "$UNTAGGED" = 1 ] && ! app_unchanged_since "$COMMITTED_AT"; then
    COMMITTED_BUILD="$(git show "$COMMITTED_AT:Scripts/version" | sed -n 's/^BUILD=//p')"
    spend "$COMMITTED" "${COMMITTED_BUILD:-0}"
fi

if [ "$CHECK" = 1 ]; then
    if [ -n "$SPENT" ] && ! greater "$FILE_VERSION" "$SPENT"; then
        fail "VERSION=$FILE_VERSION must be above $SPENT, which people may already have; run Scripts/next-release.sh --write"
    fi
    [ "$FILE_BUILD" -gt "$MAX_BUILD" ] \
        || fail "BUILD=$FILE_BUILD must be above $MAX_BUILD, the greatest already used; run Scripts/next-release.sh --write"
    exit 0
fi

# A withdrawn release's own app, unchanged, is never a release: under the next
# number it would hand the same fault to everyone again.
if [ "$UNTAGGED" = 1 ] && is_withdrawn "$COMMITTED" && app_unchanged_since "$COMMITTED_AT"; then
    say "release=no" "reason=nothing the app is built from changed since $COMMITTED, which was withdrawn"
    exit 0
fi

REASON="app changed since ${LAST_TAG:-the start}"
if [ -n "$LAST_TAG" ] && [ "$UNTAGGED" = 0 ] && app_unchanged_since "$LAST_TAG"; then
    if [ "${ISLA_TAG_WITHOUT_RELEASE:-}" != "$LAST_TAG" ] || is_withdrawn "${LAST_TAG#v}"; then
        say "release=no" "reason=nothing the app is built from changed since $LAST_TAG"
        exit 0
    fi
    greater "$FILE_VERSION" "$SPENT" \
        || fail "tag $LAST_TAG has no GitHub release and the app has not changed since it. Keep the tag. If its run was cut off before publishing, follow \"A release that was cut off\" in docs/runbook.md; if the release was taken down on purpose, follow \"Withdraw a bad release\" there"
    REASON="$LAST_TAG was tagged but never published"
fi

if [ -z "$SPENT" ] || greater "$FILE_VERSION" "$SPENT"; then
    VERSION="$FILE_VERSION"
else
    IFS=. read -r MAJOR MINOR PATCH <<<"$SPENT"
    VERSION="$MAJOR.$MINOR.$((10#$PATCH + 1))"
fi
BUILD=$(( FILE_BUILD > MAX_BUILD ? FILE_BUILD : MAX_BUILD + 1 ))

say "release=yes" "version=$VERSION" "build=$BUILD" "reason=$REASON"
[ "$WRITE" = 1 ] || exit 0

sed -i '' -e "s/^VERSION=.*/VERSION=$VERSION/" -e "s/^BUILD=.*/BUILD=$BUILD/" Scripts/version 2>/dev/null \
    || sed -i -e "s/^VERSION=.*/VERSION=$VERSION/" -e "s/^BUILD=.*/BUILD=$BUILD/" Scripts/version

NOTES="docs/releases/$VERSION.md"
if [ -s "$NOTES" ] && ! grep -qF "$MARKER" "$NOTES"; then
    exit 0   # a person's notes
fi
mkdir -p docs/releases
RANGE="${LAST_TAG:+$LAST_TAG..}HEAD"
CHANGES="$(git log --no-merges --format=%s "$RANGE" -- "${APP_PATHS[@]}" \
    | sed -nE 's/^(feat|fix|perf)(\([^)]*\))?!?: +//p' \
    | awk 'NF && !seen[$0]++ { print "- " toupper(substr($0, 1, 1)) substr($0, 2) }')"
[ -n "$CHANGES" ] || CHANGES="- Smaller fixes and improvements."

{
    say "## What's new" "" "$CHANGES" "" "## Install" ""
    say "Already running a release after 0.3.0? Isla offers this one on the island by itself: press **Install**." ""
    say "New to Isla, or on 0.3.0 or earlier:" ""
    say "1. Download \`Isla-$VERSION.dmg\` below, open it and drag **Isla** to **Applications**."
    if [ "${ISLA_ADHOC:-0}" = 1 ]; then
        say "2. This build is not notarized yet, so remove the download quarantine once:" ""
        say "   \`\`\`bash" "   xattr -dr com.apple.quarantine /Applications/Isla.app" "   \`\`\`" ""
        say "3. Open Isla from Applications."
    else
        say "2. Open Isla from Applications."
    fi
    # Last, not first: the island's one line is the notes' first prose line,
    # and an HTML comment there would be it.
    say "" "$MARKER"
} > "$NOTES"
