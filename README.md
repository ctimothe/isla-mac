# Isla

A Dynamic Island–style panel for the Mac notch: what's playing, synced lyrics,
a file shelf, clipboard history and translation. Click the notch to open it.

Requires macOS 15 or later, on Apple silicon or Intel. On a display without a
notch, Isla draws one.

"Dynamic Island" is Apple's term and is used here only to describe the idea.
Isla is an independent project and is not affiliated with Apple.

## Install

1. Download `Isla-<version>.dmg` from the
   [latest release](https://github.com/ctimothe/isla-mac/releases/latest).
2. Open it and drag **Isla** to **Applications**.
3. The build is not notarized, so macOS will not open it until you remove the
   download quarantine, once:

   ```bash
   xattr -dr com.apple.quarantine /Applications/Isla.app
   ```

   **Open Anyway** in System Settings is not always enough: macOS can still
   block the part of Isla that reads Now Playing, and then only Music and
   Spotify are seen.

4. Open Isla from Applications.

Isla has no Dock icon, menu bar item or window: it lives in the notch. Click the
notch to open it on the player; swipe sideways, or click the dots at the foot,
for the Shelf, Clipboard and Translate. The gear opens **Settings**, which has
Launch at Login, About and Quit.

Isla checks for a new release once an hour and shows it on the island; press
**Install** and it replaces itself and relaunches, with no download or `xattr` step. Every
change merged to `main` is released this way. **Settings → About → Check for Updates** asks at
once, and **Check for Updates Automatically** turns the hourly check off. Isla 0.3.0 and
earlier can only open the download page: repeat the steps above once, and the island takes it
from there.

## Features

- **Music.** The current track from any Now Playing source, with controls,
  artwork and a scrubber. Music and Spotify also get shuffle, repeat and, with
  a connected Spotify account, Liked Songs.
- **Lyrics.** Time-synced lyrics from LRC files you import or keep in a folder,
  and optionally from [LRCLIB](https://lrclib.net). Click a line to jump to it.
  The island's one-line lyric can turn to the next line a beat early, so you
  can read it before you sing it, and Lyric Delay lines the words up with
  speakers or headphones that run late. See
  [Your own lyrics files](docs/local-lyrics.md).
- **Lock screen.** While the Mac is locked, a player card with lyrics, volume
  and audio output.
- **Shelf.** Drop files onto the notch to keep them at hand and drag them out
  again, Quick Look them, or AirDrop them. In Finder, right-click a file and
  choose **Services → Add to Isla Shelf**. Screenshots and screen recordings
  appear here too.
- **The island.** One thing at a time, like the iPhone's: what's playing, a
  timer or stopwatch (right-click the island, or use Shortcuts), a charger
  (MagSafe or USB-C, with its watts), low and full battery, headphones
  connecting, an agent or build you report to it, and, if you turn them on, the
  app using the microphone or camera and downloads in progress. A second
  activity waits as a bubble beside the first.
- **Agents and scripts.** A coding agent, a build or a Shortcut can say on the
  island what it is doing, and ask for you when it needs an answer. Nothing
  shows until you set one up: see [Agent hooks](docs/agent-hooks.md).
- **Volume and brightness.** Optionally, the island replaces the Mac's own
  volume and brightness pop-up (needs Accessibility, off by default).
- **Clipboard.** The last 40 items copied while Isla runs. Click one to copy
  it again. It can be turned off in Settings.
- **Translate.** Sixteen languages, translated on the Mac by Apple's
  Translation framework or Apple Intelligence (macOS 26 or later). Drag
  selected text onto the notch to translate it. Languages
  your Mac can't translate itself, such as Uzbek and Kazakh, need Translate Online.
- **Shortcuts.** ⌃⌥⌘I opens Isla, ⌃⌥⌘L opens the lyrics, ⌃⌥⌘V opens the
  Clipboard, ⌃⌥⌘T translates the clipboard. Each can be changed or cleared in Settings. Shortcuts, Spotlight and
  Siri can read the current track and lyric, and start a timer or stopwatch. Escape closes a panel opened
  from the keyboard.

## Privacy

Only the update check leaves the Mac on its own: once an hour it asks GitHub
whether a newer Isla is out, so fixes reach you (turn it off in Settings →
About). Nothing else about you leaves the Mac unless you turn it on in
Settings; each row below is off by default, except the cover row, which has
no setting:

| Setting | What is sent | Where |
| --- | --- | --- |
| Look Up Lyrics Online | Track title, artist, album and length | [LRCLIB](https://lrclib.net) |
| Translate Online | The text and its two languages, and lyrics with Translate Lyrics on, only for languages the Mac cannot translate itself | [MyMemory](https://mymemory.translated.net) |
| Connect Spotify Account | Spotify sign-in, to read and change Liked Songs | Spotify |
| Check for Updates Automatically (on) | Once an hour, a request for the latest version, naming Isla's version | [GitHub](https://github.com) |
| Spotify covers (no setting) | The cover's address, only when Spotify is playing and Now Playing cannot describe it | Spotify's image server |

Isla keeps no web cache and no cookies from any of these requests.

Microphone and Camera and Downloads (both off by default) only look at what
other apps do on this Mac; nothing from them leaves it.

Agents and Scripts (Settings → General, on by default) lets any app, script or
link on this Mac put an activity on the island through `isla://agent`. What it
says stays on the Mac. Turn the row off and Isla ignores them all.

Click Alert for Low Power Mode (Settings → General, off by default) changes a
system-wide setting: after you approve it once as an administrator, Isla
installs a one-line sudoers rule, `/etc/sudoers.d/isla-lowpowermode`, that
lets your account run `/usr/bin/pmset -b lowpowermode 1` and
`/usr/bin/pmset -b lowpowermode 0` and nothing else, so a click on the Low
Battery alert can turn Low Power Mode on, and Isla turns it off again when
you plug in, like the iPhone. Isla turns off only a mode it turned on; one
you set yourself is left alone. macOS's dialog names osascript, the helper
that asks for you. Switching the
row off asks once more and removes the rule. Deleting Isla does not; to remove it by hand:
`sudo rm /etc/sudoers.d/isla-lowpowermode`.

Spotify tokens are stored in a file readable only by your user account in
`~/Library/Application Support/Isla`. Signed builds use the Keychain instead.
macOS asks before Isla controls Music or Spotify. Isla uses this for shuffle,
repeat, favorites, volume and exact timing, and for everything when Now
Playing is unavailable.

## When something is wrong

- **The player says only Music and Spotify can be seen.** macOS refused Isla's
  Now Playing reader, usually because the download quarantine is still on the
  app. Run the `xattr` command from Install, then **Settings → Music → Try Again**.
- **A shortcut does nothing.** Another app may use the same one, which Isla
  cannot see. Pick another in Settings → General; it says so there when macOS
  itself refuses a shortcut.
- **Isla will not install or open.** Say where it stopped in the
  [install form](https://github.com/ctimothe/isla-mac/issues/new?template=install.yml).
  It needs no diagnostics.
- **Anything else.** **Settings → About → Copy Diagnostics**, then **Report a Problem…**
  and paste it into the form. The report lists versions, settings and Isla's own
  log, and nothing you played, copied or translated.

## Build from source

Needs Xcode 26 or later.

```bash
git clone https://github.com/ctimothe/isla-mac.git
cd isla-mac
bash Scripts/bundle.sh release   # builds and ad-hoc signs the app
bash Scripts/install.sh          # installs it to /Applications and opens it
```

`./scripts/check` runs the unit tests and every release check, the same way CI
does. There is no Xcode project: SwiftPM builds the binary and
`Scripts/bundle.sh` assembles the app. [docs/runbook.md](docs/runbook.md)
covers signing, releases and troubleshooting.

Isla reads Now Playing through a small helper library loaded into
`/usr/bin/perl`, because macOS 15.4 closed the MediaRemote read path to
ordinary apps. The App Store does not allow this, so Isla is distributed here.

## Uninstall

Quit Isla from Settings, then delete `/Applications/Isla.app` and
`~/Library/Application Support/Isla`. If you turned on screenshot saving, also
delete `~/Pictures/Isla`.

## Contributing

Bug reports, ideas and pull requests are welcome. See
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT, see [LICENSE](LICENSE). Isla began from
[Cyclop](https://github.com/akalikbergenov/cyclop) 0.6.5, also MIT; its notice is
in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
