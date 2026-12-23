# Isla verification runbook

Use this runbook from a clean checkout of the intended release commit.
[development/spec.md](development/spec.md) is the behaviour contract; this
document is the execution path. Hardware checks still owed for individual
features are in [development/open-checks.md](development/open-checks.md).

## 1. Prerequisites

- macOS 15 or later.
- Xcode Command Line Tools with Swift, Clang, `codesign`, `iconutil`, and
  `hdiutil`.
- Full Xcode 26 or later only to change the app icon: `Scripts/make-app-icon.sh`
  compiles `Resources/AppIcon.icon` with `actool`, which the Command Line Tools
  lack. A build never needs it, because the compiled icon is committed.
- Optional, once per build Mac: `bash Scripts/make-signing-identity.sh` adds the
  self-signed "Isla Code Signing" identity to the login keychain, and
  `Scripts/bundle.sh` signs with it whenever no Developer ID is given. Without
  it builds are ad-hoc, and macOS forgets Isla's Accessibility permission (the
  Volume and Brightness pop-up) after every rebuild or update while System
  Settings still shows Isla switched on. `ISLA_SIGN_ADHOC=1` forces ad-hoc.
  The script pins the certificate's SHA-1 in `Scripts/signing-identity.sha1`
  (commit it): `bundle.sh` refuses a same-named certificate with another hash,
  and `ISLA_ADHOC=1 Scripts/release.sh` refuses a bundle not signed with the
  pinned one. Keep the `.p12` backup it writes; on a new Mac, import that
  rather than making a new identity, or every user re-grants the permission.
- Once, on the Mac that publishes releases: `bash Scripts/make-update-key.sh`
  makes the Ed25519 key that in-app updates trust. The private half stays in
  the login keychain ("Isla Update Signing" / `ed25519`) and goes into a
  password manager; the public half is `Resources/update-public-key.txt`
  (commit it), which `bundle.sh` writes into Info.plist as
  `IslaUpdatePublicKey`. `Scripts/release.sh` refuses to run without both, and
  uploads `Isla-<version>.dmg.sig` beside the image. Losing the private key
  means every installed copy without a backup key (§8, "The backup update key")
  refuses the next update and users download it by hand once.
- A physical-notch MacBook for the hardware pass and a non-notch/external display
  for the synthetic pass.
- Cyclop 0.6.5 built from pinned commit
  `7ab60c8198681ea6c895fa55458448efb6e4c36e` for performance comparison.

Confirm the tree and toolchain:

```bash
git status --short
swift --version
xcode-select -p
```

## 2. Automated release-candidate gates

Run in this order:

```bash
swift test
bash Scripts/test-provenance.sh
bash Scripts/test-branding.sh
bash Scripts/test-localizations.sh
bash Scripts/bundle.sh release
bash Scripts/test-identity.sh
bash Scripts/test-helper.sh
bash Scripts/test-package.sh
bash Scripts/test-gatekeeper.sh
bash Scripts/test-lifecycle.sh
bash Scripts/dmg.sh
```

This is the order `Scripts/release.sh` runs. `./scripts/check` runs all of
them, plus `Scripts/test-next-release.sh`, and is exactly what
`.github/workflows/build.yml` runs; `./scripts/check test` runs the unit tests
alone for a quick pass.

Expected artifacts:

```text
build/app.noindex/Isla.app
build/Isla-<version>.dmg   # <version> from Scripts/version
```

The app is built inside a `.noindex` folder so Spotlight does not list it
beside the installed copy.

The disk image opens into a laid-out window: the app on the left, the
Applications folder on the right, an arrow between them on a black field of
lines, no sidebar or toolbar. `Scripts/dmg.sh` gets that from
[dmgbuild](https://github.com/dmgbuild/dmgbuild), which writes the Finder
metadata without driving Finder; it installs itself into
`build/dmgbuild-venv` on first use, and a machine that cannot reach PyPI
falls back to a plain `hdiutil` image with a note. Its packages are pinned by
hash in `Scripts/dmgbuild-requirements.txt`, which says how to refresh them; a
hash that does not match also gives the plain image, with pip's error above
the note. The layout is
`Scripts/dmg-settings.py`; the background is `Resources/dmg/background.png`,
drawn by `swift Scripts/dmg-background.swift Resources/dmg/background.png`
(660 × 400 points at 2x). Check the result by opening the image: the
`.DS_Store` only takes effect in Finder. Install and open it:

```bash
bash Scripts/install.sh
```

This replaces `/Applications/Isla.app` and unregisters the built copy, so
macOS only knows one Isla. Opening the built app directly registers a second
copy that can intercept the Spotify sign-in callback.

The app has no Dock icon, no menu-bar item and no window. If the panel is not
visible, press ⌃⌥⌘I — that shortcut is the only route in that needs no pointer.

## 3. Every-surface smoke pass

| Surface | Action | Expected result |
| --- | --- | --- |
| Music | Play media, seek, pause, skip | Metadata and progress update; supported controls act on the active player; a skip swaps title, cover and tint together |
| Lyric stage | ⌃⌥⌘L on a song with an LRC; click a line | The sung line follows the voice; a click seeks to the line |
| Shelf | Drop files on the notch, multi-select, drag out, Quick Look, remove | Files remain references; Delete removes cards, never files |
| Clipboard | Copy 41 text values, a multi-file selection, and a concealed item | Latest 40 remain; the selection returns all of its files when pasted back; the concealed item is absent |
| Translate | Enter English and Cyrillic text; press ⌃⌥⌘T with text on the clipboard | Route reverses by script; the page takes the keyboard; covered when Cover Translate Text is on |
| Settings | Toggle screenshot saving, lyrics, capture hiding and launch at login; drag Panel Width | Values persist; the panel rebuilds at the new width; screenshot saving and lyrics start off |

Swipe through the four pages and click each dot. Reveal a covered Clipboard
row and Translate text, collapse the panel, reopen it, and confirm every reveal
reset.

## 3a. Nothing but the island

The app must show no surface other than the island and its panel.

1. Launch and confirm there is **no** Dock icon, **no** menu-bar item, and no
   window — before, during and after opening the panel.
2. Press ⌃⌥⌘I with the pointer nowhere near the notch. The panel opens.
3. Right-click the island: the menu lists Clipboard, Translate Clipboard,
   Shelf, Lyrics, Timer, Settings… and Quit Isla.
4. In Settings › About, confirm the version is the build's.
5. In Settings › Privacy, turn on Cover Clipboard Rows and confirm Clipboard's
   rows are covered and nothing else is.
6. Press Quit in Settings, confirm the second press is required, and confirm
   the app exits; Quit Isla in the right-click menu also quits.

## 3b. Panel width

1. Drag **Settings → Panel Width** to its minimum. The panel rebuilds narrower,
   the dots and the gear clear the content, and nothing is clipped.
2. Drag it to its maximum and confirm the panel is the full 620 pt again.
3. At every setting the outer window is unchanged: hover just outside the drawn
   panel and confirm the click goes to whatever is behind it, not to the island.

## 4. Display passes

### Physical notch

On a notched MacBook display:

1. Move the pointer into the camera-housing region. The island brightens
   under the pointer and does **not** open.
2. Click anywhere on it — artwork side, the cutout, equalizer side, and each
   outer shoulder — and confirm every one of them opens the panel without
   shifting the outer window. Nothing on the compact island is a control:
   confirm no click on it starts or stops playback.
3. Turn on **Settings → Open on Hover**, confirm the hover-delay slider appears
   and a hover opens the panel after the 50 ms delay, then turn it off again.
4. Open with a click, leave the panel, and confirm collapse after 320 ms.
5. Press ⌃⌥⌘I, move the pointer well away, and confirm the panel stays open
   until Escape, ⌃⌥⌘I again, or a click in another application closes it.
6. Set the panel width to its minimum and maximum in turn, and repeat step 2 at
   each: the clickable area is cut from the width, so a dead edge would only
   appear at one of them.

### Synthetic notch

Make a non-notch or external display primary, relaunch, and repeat the pass. The
drawn notch must be centred at the top of the display and every page must
remain available.

### Display changes and the lock screen

1. With the panel open on Translate and a phrase half-typed in it, plug in or
   unplug an external display. The panel is rebuilt on the notch display,
   keeps the page, and keeps the clipboard history and the half-typed
   translation.
2. Lock the Mac with the panel expanded. The lock card appears centered, its
   transport answers clicks, and the pill stays at the notch. Hover the pill:
   it brightens. Click it: it shakes and nothing opens, and the music keeps
   playing — the compact island has no transport over the shield either.
2a. Watch the card for a minute while a track plays. The scrubber advances and
   the lyric moves with it; a frozen clock here means media was deactivated by
   the lock path.
3. Let the display sleep while locked, then wake it. The card still works and
   the panel never opens under the shield.
4. Let a track change while locked. The card stays clickable and no phantom
   region elsewhere on the shield eats clicks.
5. Unlock. The panel returns to its notch frame, collapsed.
5a. Repeat the lock with the panel width set to its minimum. The card and the
   pill are placed the same way — the window never resized, so nothing about the
   lock path depends on the width.
6. With the lock-screen card switched off in Settings, repeat step 2: nothing
   is drawn over the shield and pointer movement over the notch opens nothing.

## 5. Permission and network passes on a clean account

Create a temporary macOS user for the test.

1. Launch and visit every page. No app permission prompt should appear at
   launch or while browsing: the one entitlement the app claims
   (`com.apple.security.automation.apple-events`) is first exercised when the
   panel opens on Music or Spotify.
2. Drag a file from Downloads to Shelf. Any protected-folder prompt must appear
   in the context of that Shelf action, never at launch.
3. Copy a screenshot with **Save clipboard screenshots** off (the default) and
   confirm nothing is written to `~/Pictures/Isla`.
4. Turn off Check for Updates Automatically, play a track with **Lyrics** off
   (the default) and confirm, with Little Snitch or `nettop`, that no request
   leaves the machine.
5. Turn Lyrics on, import an LRC file and add a folder, and confirm that
   still nothing leaves the machine while **Look Up Lyrics Online** is off.
6. Connect a Spotify account, confirm the browser round trip returns and the
   heart works, then Disconnect and confirm the keychain items are gone.

The app must not request Accessibility (except when Volume and Brightness is
turned on), Screen Recording, contacts, or permission to read Cyclop data, and
must not ask for the Downloads folder unless Downloads is turned on. Apple
Events consent is raised by macOS when the panel first opens on Music or
Spotify.

7. Force the fallback (remove the bundled helper) on a *signed* build and
   confirm the Apple Events prompt appears and transport works after Allow.
   This is the check that would have caught a hardened-runtime build shipping
   without that entitlement, where the fallback fails with -1743 and logs
   nothing a user would see.

## 6. Failure and persistence passes

- Drop several files on the Shelf, one of them from a protected folder; quit,
  relaunch, and confirm every card returns and still opens its file.
- Make the lyrics cache directory
  `~/Library/Application Support/Isla/lyrics` unreadable
  (`chmod 000`); play a track with Lyrics on, restore permissions, and confirm
  the track kept playing and the cached words are intact.
- On an unsigned local build with a Spotify account connected, confirm
  `spotify-credentials.json` is mode `0600`, then make it unreadable: the cost
  is the account showing as disconnected, never a failed launch.
- Temporarily remove the bundled media helper; confirm Music falls back after
  three failures without crashing the shell, and that the restart delay grows
  rather than repeating every two seconds.
- Suspend the helper process (`kill -STOP`) so it stays alive but silent;
  confirm the app notices within about fifteen seconds and falls back rather
  than showing an empty player indefinitely.
- Delete a referenced Shelf file; open Shelf and confirm only the missing card is
  removed. Denied access must keep the card.
- Pause a track before its first lyric line, then open the panel. The caption
  shows the opening line, unswept — never nothing.
- Play a track whose lyrics carry word timing, open the stage, and confirm the
  shut island's caption and the stage agree on the current line. Nudge one
  track's timing, replay another, and confirm the second is unmoved and the
  first keeps its nudge. Search Again clears the track nudge: the correction
  belonged to the deleted entry's timing.
- Turn on **Reduce Transparency** in System Settings → Accessibility → Display.
  Every translucent surface becomes an opaque panel while the panel is open,
  without relaunching. Turn on **Increase Contrast** and confirm the island's
  stroke and the secondary text strengthen. Turn both off again.
- Open the lock card's output list and choose a device: the trackpad taps once,
  the pane stays, and the Output button's glyph becomes that device's.
- Enable launch at login, log out/in, confirm a single instance launches, then
  disable the setting.
- Quit from the right-click menu and run `pgrep -fl libislamedia`; it must
  return no Isla helper.

## 7. Performance comparison

Build the pinned reference and product, then run:

```bash
bash Scripts/build-reference.sh
bash Scripts/measure-performance.sh \
  "build/reference/Cyclop.app" \
  "build/app.noindex/Isla.app" \
  "build/performance-report.md"
```

The report uses three 60-second runs per app. Closed CPU must stay within the
reference's; product application/helper RSS must be no higher than the
reference median; no helper may survive its parent. Record any unavoidable
original-icon bundle-size variance. The absolute budget at rest (CPU at or
below 0.1 %, RSS at or below 88 MB) is measured on the installed app with
`bash Scripts/measure-idle.sh closed-idle`.

## 7a. Rehearse an update

Update Now has only replaced an app in a test folder. Before merging it, run it
once on real hardware: `bash Scripts/rehearse-update.sh` builds the next patch
version of the *installed* Isla (`ISLA_VERSION_OVERRIDE` /
`ISLA_BUILD_OVERRIDE` in `Scripts/bundle.sh` and `Scripts/dmg.sh`, rehearsal
only; `Scripts/release.sh` refuses to run with them set), packs it with
`Scripts/dmg.sh` like a release image, signs it with the update key, and writes a `release.json` into a fresh `$TMPDIR/isla-rehearsal-<version>` folder.
It then prints the steps: start the installed Isla with
`open --env DI_UPDATE_REHEARSAL=<folder> /Applications/Isla.app`, press Check for
Updates and Update Now, and watch for the restart, any App Management message,
and whether Accessibility survives. It needs the update key in the login keychain
and an installed Isla built with the same `IslaUpdatePublicKey`; it never
launches, quits or installs anything, and it removes its fake-version build from
`build/` even when it fails. Go back to the real build with
`bash Scripts/bundle.sh release && bash Scripts/install.sh`.

**Following every change (the local feed, owner's Mac).** The owner's own
Isla takes each committed change through Update Now instead of a reinstall. `bash Scripts/publish-dev-update.sh` builds the committed checkout
as `VERSION.N` (newer than the installed build and the feed's last, older than
the next real release), signs it with the feed's own key and lands the image,
its signature and `release.json` in the feed — `$ISLA_DEV_FEED`, or
`.dev-updates` in the main checkout (git-ignored, 0700, marked
`.isla-dev-feed`). The feed's key is not the release key: its private half is
"Isla Dev Update Signing" in the login keychain, its public half
`Resources/update-dev-public-key.txt`, which every build carries as
`IslaDevUpdatePublicKey`; a copy following the feed trusts that key and only
that key. If it is lost, make a new pair with
`swift Scripts/update-signing.swift create-key --dev Resources/update-dev-public-key.txt`,
commit it, and reinstall once. Isla follows the feed while
`updates.localFeed` in its defaults names it (`--enable` writes it; read at
launch, so the first time takes one relaunch); it watches the folder and
offers each new build on the island, where Install runs the same download,
signature check, validator, swap and restart as a GitHub release.
`--dry-run` prints the version, build and notes without building. It refuses
a checkout that does not contain the feed's last published commit (another
worktree's branch would take those changes out of the running app); merge it
in, or pass `--replace` when that is the point. To leave:
`defaults delete com.ctimothe.isla updates.localFeed`, then `bundle.sh` and
`install.sh` — a dev build's build number may be above the next public
release's.

## 8. Releasing

### How a change reaches users

Isla is an open-source app that anyone can download, and it has exactly two
update channels:

| Channel | Who receives it | How |
|---|---|---|
| Local feed (§7a) | The owner's Mac only | `Scripts/publish-dev-update.sh`, after every change |
| GitHub Releases | Everyone else | `.github/workflows/release.yml`, on every merge to `main` that changes the app |

Every other copy of Isla asks
`api.github.com/repos/ctimothe/isla-mac/releases/latest` 20 s after launch and
then once an hour (**Check for Updates Automatically**, on by default — the
one named exception to "anything that leaves the machine defaults to off"),
and offers what it finds on the island. So a merge to
`main` that changes the app reaches every user's island within about the
release job's run time plus an hour.

What an installed copy can do with a new release depends on its version:

- **0.3.0 and earlier** have no installer. Check for Updates says that a new
  version is out and opens the download page. Each of these users installs the
  first release after 0.3.0 by hand, once.
- **Every release after 0.3.0** has Update Now. It downloads `Isla-<version>.dmg`, checks it against the
  `Isla-<version>.dmg.sig` that `release.sh` uploads (using the Ed25519 key in
  `IslaUpdatePublicKey`), checks that the new app satisfies the running app's
  designated requirement, swaps it in place and relaunches. An update
  downloaded this way carries no quarantine, so Gatekeeper never sees it.

What decides whether that keeps working, release after release:

1. **The same update key, until the backup replaces it.** The private half lives in the login
   keychain ("Isla Update Signing" / `ed25519`) on the Mac that releases, and
   in the owner's password manager. If it is lost, copies that carry a backup
   key accept a release signed with that one; every other copy refuses it and
   falls back to the download page.
2. **The same signing identity, forever.** A copy signed with the pinned
   "Isla Code Signing" certificate (`Scripts/signing-identity.sha1`) accepts
   updates signed with that certificate, and also a Developer ID Application
   build of `com.ctimothe.isla` (the bridge,
   `BundleUpdateValidator.developerIDRequirement`). So the move to a Developer
   ID is an ordinary Update Now. It still changes the identity macOS knows:
   - The old Accessibility entry can look switched on while it does nothing.
     Isla's permission repair asks again; if it doesn't, remove Isla from the
     list and add it back.
   - A Spotify token saved under the old identity may need Connect Spotify
     Account once more, because a Developer ID build keeps tokens in the
     data-protection keychain.

   Rehearse both before the first Developer ID release. Any other signer is
   `identityChanged`: the copy shows the download page.
   The bridge accepts any team, because these builds ship before the Team ID
   exists. That makes the update key the only secret between an attacker and
   every self-signed copy. **As soon as the Team ID is known, ship one
   self-signed release whose bridge adds
   `certificate leaf[subject.OU] = "<TEAM>"`, before the first Developer ID
   release.** Keep the backup at `~/Isla Code Signing.p12` in the password manager
   too. Copies built before the bridge (0.3.0 and the owner's dev builds
   before it) never had it.
3. **A Developer ID for first installs.** Without one (`ISLA_ADHOC=1`), a
   downloaded copy is unnotarized. The user has to run the `xattr` command in
   the README before the first launch; if they don't, macOS rejects the media
   helper (`libislamedia.dylib`) under quarantine, and its alert's default
   button moves it to the Trash. Homebrew does not accept unsigned casks. Updates are not affected; only the first install is. Removing
   this step takes Apple Developer Program membership ($99 a year), a
   Developer ID Application certificate and the four variables below.

### Cutting a release: CI does it

Nobody runs `release.sh` by hand for a normal release.

1. Merge to `main` through a pull request whose CI is green. That is the
   whole human step.
2. "Build and verify" passes on the push. `release.yml` then starts, in the
   `release` environment (secrets readable only from `main`), and acts only if
   that commit is still the tip of `main`.
3. `Scripts/next-release.sh` decides. If nothing the app is built from changed
   since the newest tag, there is no release. Otherwise the version is the
   next patch, or an untagged, higher VERSION that a pull request put in
   `Scripts/version` (this is how to pick 0.4.0). The build is above every
   tag's. A number people may already have is never used again, even if its tag
   is gone (`Scripts/withdrawn-versions` and the `chore: release` commits). Notes are `docs/releases/<version>.md` if a person wrote it, or are
   made from the `feat`/`fix`/`perf` subjects since the tag.
4. The job commits `chore: release <version>` to `main` as `ctimothe`, signs
   in a throwaway keychain, and runs `release.sh`. That script re-runs every
   gate, signs the image with the update key, and tags and uploads the image
   and its `.sig`. Without the Developer ID secrets it runs with
   `ISLA_ADHOC=1`: the pinned certificate, no notarization, and the `xattr`
   step in the notes. With them, it notarizes.
5. `Verify release` runs by itself after each release (macOS 15 and 26); a red
   run means withdraw it. Then check it from a copy of the previous release: the island offers it within
   the hour (or press Check for Updates), Install, and it relaunches as the new
   version with Accessibility kept.

**A failed release** is retried with **Actions → Release → Run workflow** on
`main`, which always releases main's tip. A re-run also works, because the tip
check accepts the run's own `chore: release` commit. Either keeps the version;
if an app change is merged first, the release takes the next number, and notes
written by hand for the failed one have to be renamed to it. **Run workflow with "dry
run" ticked** builds, gates and signs with the real secrets, and commits, tags
and uploads nothing. Run it once after setting the secrets, before relying on
the job.

**To set or replace the release secrets:** the owner runs
`bash Scripts/setup-release-secrets.sh`. It creates the environment, exports
"Isla Code Signing" from the login keychain under a random passphrase
(`Scripts/export-signing-identity.swift`), and pipes the update key, that
`.p12` and its passphrase into GitHub secrets without printing them. Nothing is
typed but the Mac's password, if macOS asks to allow the keychain reads; run it
again whenever a secret has to be replaced. **With a Developer ID:** export the Developer ID Application
identity as a `.p12`, then run
`DEVELOPER_ID_P12=<file> bash Scripts/setup-release-secrets.sh --developer-id`.
From the next merge on, releases are notarized and the `xattr` step is gone.

By hand, only when CI cannot: from a clean checkout of `main` with the keys in
the login keychain, run `ISLA_ADHOC=1 bash Scripts/next-release.sh --write`
(without `ISLA_ADHOC=1` once there is a Developer ID), commit and push
with the subject `chore: release <version>` (that subject is how a used number
is recognized; once `main` is protected this goes through a pull request),
then run `ISLA_ADHOC=1 bash Scripts/release.sh`, or `bash Scripts/release.sh`
with the variables below.

### Withdraw a bad release

An installed copy takes only a higher version and a higher build, so a fix
that reuses the bad release's number never reaches the people who have it.
**Keep the tag and keep the release.** For a bad 0.6.1:

1. Stop offering it. GitHub's `releases/latest`, the only thing Isla asks,
   skips pre-releases:

   ```bash
   gh release edit v0.6.1 --repo ctimothe/isla-mac --prerelease
   gh api repos/ctimothe/isla-mac/releases/latest --jq .tag_name   # must print the release before it
   ```

2. Only if it does harm: an island that already shows the offer can still
   install it until its next hourly check. Save the files, then remove them:

   ```bash
   gh release download v0.6.1 --repo ctimothe/isla-mac --dir ~/isla-0.6.1
   gh release delete-asset v0.6.1 Isla-0.6.1.dmg --repo ctimothe/isla-mac --yes
   gh release delete-asset v0.6.1 Isla-0.6.1.dmg.sig --repo ctimothe/isla-mac --yes
   ```

3. In a pull request, add `0.6.1 <build> <why>` to `Scripts/withdrawn-versions`
   (the build is `git show v0.6.1:Scripts/version`), with the fix or a revert
   of the change, and `docs/releases/0.6.2.md` saying what was wrong. If the
   fix will take time, merge the list line alone first; it releases nothing.
4. Merge it. The job releases 0.6.2 with a higher build, for people on 0.6.1
   and on 0.6.0 alike. Check with a copy of 0.6.1 that the island offers it.
5. A copy that crashes at launch cannot update itself. Say in 0.6.2's notes
   that those people download the image and replace the app by hand.

If the tag or the release was already deleted, start at step 3: the list and
the release commit still keep the number from coming back.

### A release that was cut off

A run killed between pushing its tag and publishing leaves a tag with no
release. The next run says so. It never needs the tag deleted: if the app has
changed since, that run releases it all under the next number. If nothing has
changed, the run fails, because it cannot tell this from a release that was
taken down.

1. Open that version's run under Actions → Release. If its log has
   `==> released:`, people may have it: follow "Withdraw a bad release".
2. If not, nobody has it. In a pull request set `VERSION` in `Scripts/version`
   to the next patch and copy the notes:
   `cp docs/releases/0.6.1.md docs/releases/0.6.2.md`, with the version in
   them changed and the last `<!-- written by … -->` line removed. Merging it
   publishes the same app as 0.6.2.
3. Delete the draft release, if the killed run left one on the Releases page.

### Protect main

Nothing on GitHub enforces "merge through a pull request whose CI is green":
on 2026-12-23 `main` had no protection, so any push to it that passes CI is
released to everyone. **Only the owner can change this**, in the repository's
settings; an agent must not. Do the steps in this order, or the release job
loses its own way onto `main`. They follow GitHub's documentation of 2026-12
and have not been tried on this repository.

1. Give the release job a key of its own. On a personal repository GitHub does
   not let a rule exempt the job's built-in token, but it does let one exempt
   deploy keys. The key goes into the `release` environment, which only `main`
   can use, and `release.yml` uses it as soon as it is there:

   ```bash
   KEY="$(mktemp -d)/key"
   ssh-keygen -q -t ed25519 -N "" -C "isla release job" -f "$KEY"
   cat "$KEY.pub"   # paste into Settings → Deploy keys → Add deploy key, with Allow write access
   gh secret set RELEASE_DEPLOY_KEY --repo ctimothe/isla-mac --env release < "$KEY"
   rm -rf "$(dirname "$KEY")"
   ```

   Paste it on the website rather than with `gh repo deploy-key add`: GitHub
   removes a key added by `gh` when that `gh` sign-in is revoked.
   The exemption covers every deploy key with write access, so add no other.
2. Settings → Rules → Rulesets → New ruleset → New branch ruleset. Name
   `main`, enforcement **Active**, target **Include default branch**.
   - Bypass list: **Deploy keys**, always allow, and nobody else. Adding
     Repository admin would exempt every tool signed in as you.
   - Restrict deletions, and Block force pushes.
   - Require a pull request before merging, required approvals **0** (you
     cannot approve your own), merge commits allowed.
   - Require status checks to pass: `release-candidate` and `macos-15`,
     source GitHub Actions. Those are the jobs in "Build and verify"; a check
     can be picked once it has run.
3. New ruleset → New tag ruleset. Name `release tags`, Active, target `v*`,
   bypass **Deploy keys**, and only **Restrict deletions**. The release job
   still takes back a tag whose publishing failed; nobody else can.
4. Settings → Environments → release. Choose one:
   - **Required reviewers**: yourself, with Prevent self-review off, since
     your own merge starts the run. Each release waits for your press.
   - **Wait timer**: 30 to 60 minutes. Releases go out unless you cancel the
     run.

   Releases run one at a time, so approve or reject a waiting one; if `main`
   has moved on meanwhile it stops by itself and the newer run releases both.
5. Check it: a direct push to `main` is refused, and the next merge that
   changes the app is released, `chore: release` commit included. If that run
   says it could not push the release commit, the key or the bypass is wrong
   and nothing was released.

After running `Scripts/setup-release-secrets.sh` again, look at step 4's
setting: the script writes the environment without naming reviewers or a timer.
A person or tool signed in as you can still approve a release or change these
rules; this stops mistakes, not a stolen account.

### The backup update key

A build can trust a second Ed25519 key, `UpdateSignature.backupPublicKey`. It
is empty until the owner makes one, and only copies built after that know it.

**Make it once**, on the Mac that releases:

1. `bash Scripts/make-update-key.sh --backup`. It stores the private half in
   the login keychain ("Isla Backup Update Signing" / `ed25519`) and prints the
   public half.
2. Copy the private half to a place that is neither this Mac nor where the
   release key is kept, check the copy, then delete it from the keychain with
   the command the script prints. Never give it to GitHub.
3. Paste the public half into `backupPublicKey` in
   `Sources/IslaKit/Services/UpdateSignature.swift`, run `swift test` and merge.

**When the release key is lost or leaked:**

1. If it leaked, first cut off whoever has it: secure the GitHub account and
   its tokens. Copies download updates only from this repository's releases,
   so the leaked key is of no use without a way to publish there.
2. Take the old key off the Mac, if it is there, and store the backup's private
   half in its place (the second command asks for it; paste it):

   ```bash
   security delete-generic-password -s "Isla Update Signing" -a ed25519
   security add-generic-password -s "Isla Update Signing" -a ed25519 -w
   swift Scripts/update-signing.swift public-key
   ```

   The last line must print the key that is in `backupPublicKey`.
3. Put that public key in `Resources/update-public-key.txt` and set
   `backupPublicKey` back to `""`. The tests fail while both hold the same key.
4. Make a new backup with the steps above, so the next loss is covered too.
5. Run `bash Scripts/setup-release-secrets.sh` to give CI the new key, then
   merge. Copies that know the backup install that release with Update Now and
   stop trusting the old key; a copy that has not updated yet still trusts it.
   Copies older than the first release with a backup need one install by hand.

The Developer ID bridge still accepts any team (item 2 above); a backup key
does not change that.

### Developer ID and notarized release

Local builds default to ad-hoc signing. Publishing requires these values and an
installed Developer ID Application certificate:

```bash
export DEVELOPER_ID_APPLICATION="Developer ID Application: Example Corp (TEAMID)"
export APPLE_ID="release@example.com"
export APPLE_TEAM_ID="TEAMID"
export APPLE_APP_SPECIFIC_PASSWORD="xxxx-xxxx-xxxx-xxxx"
```

Create `docs/releases/<version>.md` for the version in `Scripts/version`,
commit and push it, confirm the tree is clean,
then explicitly publish:

```bash
bash Scripts/release.sh
```

The script runs every gate in §2 — including `test-identity.sh` and
`test-lifecycle.sh` — then Developer ID-signs, notarizes and staples the app,
builds the disk image around that stapled app without rebuilding it, notarizes
and staples the image, and only then tags `v<version>` and uploads the
checksum-bearing GitHub release. A failure while publishing removes the tag it
pushed, so a retry is not blocked by it. It never publishes from an uncommitted
tree or without release notes and credentials.

## 9. Evidence

Record the date, Mac model, macOS version, display arrangement, test account,
artifact checksum, result, and any issue link beside each gate in
[release-checklist.md](release-checklist.md). A checkbox without evidence is not
a release pass.
