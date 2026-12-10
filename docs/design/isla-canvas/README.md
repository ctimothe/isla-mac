# Isla - OSS (design canvas): backup and generator

The main design canvas for Isla is the public Claude Design canvas "Isla - OSS",
https://claude.ai/artifact/6sJSMP9dVCT4VwE2dP4nrW. It is the source of truth for how every surface
looks; this folder is its backup, taken from version `1796931877-b45c` on 2026-12-10, and the
generator that drew it from the code at `27e2e39` (release 0.5.0).

- `project/canvas.json`: the index, 110 boards on 8 pages (Cover, Tokens, Components, Island, Panel,
  Lock screen, Before and after, Motion), their positions and titles. Island and Panel hold every
  state of every surface, one row per page of the panel, then the six Settings sections with their
  whole forms. Before and after pairs each board the design target changed with release 0.5.0's,
  kept in `generator/before/`. Motion holds the motion sheet and the boards that play
  (`"is_interactive": true`: press Play on the board).
- `project/*.dc.html`: one file per board, the whole source.
- `generator/`: the Python that wrote every board. Each value is copied from `Sources/IslaKit`
  (`Theme*.swift`, `NotchMetrics`, `SurfaceLayout`, `PlayerLayout`, `ShelfLayout`,
  `ClipboardLayout`, `TranslateLayout`, `SettingsLayout`, `LockCardLayout`, `ExpandedAlertShape`,
  `HUDLayout`). `glyphs.py` parses `UI/Hugeicons.swift` and draws each `IslandGlyph` recipe the way
  islandcn does: solids under a mask of the cuts, then outlines, then inlays, at the weight
  `GlyphRecipe.stroke(atBox:)` gives.

## Keeping it current

When a change moves a token, a layout constant or a glyph recipe, change the matching value in
`generator/`, run the builders in this order, and republish the boards that changed to the canvas:

```bash
cd docs/design/isla-canvas/generator
python3 b_tokens.py && python3 b_tokens2.py && python3 b_tokens3.py && python3 b_comp.py \
  && python3 b_play.py && python3 b_motion.py && python3 b_states.py \
  && python3 b_layout.py && python3 b_compare.py
```

`b_states.py` pulls in `b_settings.py`, `b_more.py` and `b_screens.py`, so the screens, the extra
states and Settings are rebuilt by it. `b_layout.py` fits each board named in `heights.json` to the
height its content measured in the real viewer, places every board on its page and refuses
overlaps; add a new board to its rows there. `b_compare.py` runs last because it copies the fitted
boards. A new board whose caption is long needs its measured height added to `heights.json`.

Sample text on the screen boards (song titles, file names, clipboard entries) is illustrative.
Sizes, positions, fills and opacities are the code's. What only a notched MacBook shows (the real
notch width, wallpaper behind glass, motion) is checked on hardware, not here.

## Restoring

If the canvas is ever lost: create a new canvas from the Design artifact type and publish
`project/canvas.json` with every board file. The boards load nothing but the canvas runtime.

## Where the canvas is ahead of the app

Since 2026-12-10 the canvas shows the design target, and these boards differ from release 0.5.0.
Each one says so in its caption ("Design target, ahead of release 0.5.0"). Delete a line here when
its change ships.

- Charger connected follows Apple's own Charging island, measured from a full-size iPhone screenshot
  (`../research/apple-island-battery-alert-motion.md`, "The Charging island"): "Charging" 15 medium in
  white (the app: 14 regular at 0.88); the level 15 semibold in 85 255 171 (14 regular in 48 209 88);
  a battery 33 x 17.33 at radius 6.33 with a 2 x 6.33 cap 1.67 away, the level 95 254 150 to
  99 254 64 and the rest 61 106 77 (28 x 16 at radius 6, cap 2 x 6 at 1.5, the tint and the tint at
  0.30); the bolt as tall as the body with a 1.73 pt cut, as the status bar draws it (white at 10 on
  black at 12). Apple's island draws no bolt, and the bolt's drawing stays Hugeicons' flash. The
  wings grow from 90 to 100 (`compactChargingExtension` 180 to 200), because "100%" at these sizes
  needs 94 pt of the right wing; that number is derived here and wants a look on hardware. The
  levels for red at 20% or below and for the white, holding battery are not measured from Apple.
- Expanded shapes follow a three-step scale: Small 306 x 108 at 18 / 36 (Headphones, Full Battery,
  Timer done), Medium 336 x 120 at 24 / 36 (controls, Battery Low), Large 336 x 158 at 24 / 36
  (Update ready). The app has 305.5 x 108, 370.3 x 95, 325.4 x 113, 335.4 x 120 and 335.4 x 158.
- Small text never goes under 0.50: labels at 0.40 and advice at 0.45 become 0.55 (Headphones'
  "Connected", the player's times, Timer done, the battery alerts).
- Battery Low's advice may run to three lines, which the Russian string needs.
- Battery alerts (`b_more.py`, `b_play.py`, built from
  `../research/apple-island-battery-alert-motion.md`): Isla's box under the notch, the iPhone's
  indicator and motion. Measured from iOS 26 footage: the pill (1.51 : 1, #2D0F0F, body #861F25,
  bar #FF4450), one ring every 2.0 s that is born as the bar's outline and is a circle by 1.18 s
  while the bar flashes to #FE979F, and the change to Low Power Mode (0.5 s to #FDBD38, the battery
  black, no more rings). The title is "18% Battery"; the line under it says what a click does.
  Full Battery has no iPhone original; it borrows the pill in system green, with no ring. The app
  says "Battery Low" with a red percentage and a line of advice, draws a 70 x 40 indicator whose
  level blinks once a second, and takes no click. The alert arrives and leaves on the outline's own
  spring, `Theme.islandSpring` (0.5 / 0.75), as in the app; Apple publishes no spring for its
  island.
- A click on Battery Low turns Low Power Mode on (owner's decision, 2026-12-10: administrator
  approval once). New: the row "Low Power Mode from the Alert" in Settings › General, off by
  default; switching it on asks macOS for an administrator once, which installs a one-line sudoers
  rule for `/usr/bin/pmset -b lowpowermode 1` and `... 0` (owner's choice, 2026-12-10, over a
  privileged helper); when the alert turned the mode on, Isla turns it off again once the charger
  is connected, as the iPhone does, and never touches a mode the owner set himself; switching the
  row off removes the rule; until it is approved, and whenever the rule fails,
  the click opens System Settings › Battery. Boards: Battery low, Battery low before approval,
  Battery low with Low Power Mode on, Approving Low Power Mode. It is a system-wide setting, so it
  belongs in spec §17 and the README's Privacy table when built.
- `Theme.lowBatteryRed` is #FF453A, the system red before June 2025. The alert's bar is the
  measured #FF4450; macOS 26's system red on dark is 255 66 69.
- Update: after Install the alert stays, its buttons replaced in place by a 6 pt progress bar
  ("Downloading Isla 0.5.1…", then "Installing…"). The app closes the alert and shows progress in
  Settings › About only. In Russian the alert's text block flows (title up to two lines, the line
  up to two) instead of sitting on one line each.
- Motion (page 8): content inside the outline is replaced with a blur (6 pt, 0.16 s late) instead
  of a cross-fade, Apple's default for Live Activities; the Low Battery pulse replaces the blink.
  Every spring on the sheet is the app's own token.
- Update ready: Install is solid in the accent; the app tints it at 0.22 like Later.
- Welcome: three gestures at 13 pt and a 32 pt Get Started; shortcuts and the privacy line move to
  Settings.
- Empty Shelf and Clipboard share one pattern (glyph, title, line) in a panel 196 tall. "Nothing on
  the Shelf" is new copy.
- The lyrics editor is drawn on black with a hairline edge, and Save Copy is in the system accent.
- Settings has six sections on neutral tiles (General, Music, Lock Screen, Tools, Privacy, About);
  the app has ten on coloured tiles. General takes Shortcuts; Music takes Lyrics and Connections;
  Tools takes Clipboard (from Privacy), Translate and Screenshots. Every row, header and footnote
  is `SettingsTable.swift`'s; the form scrolls under a fade at the panel's bottom inset. In
  Russian, Tools is "Утилиты" ("Инструменты" does not fit the sidebar): new copy, needs a review.
- Clipboard with history off, and the empty states, use a panel 196 to 212 tall; the app uses 316.
- Welcome in Russian: each of the three lines may wrap to two.
- The lock card has three styles; Tinted is gone. The Standard card shows the next lyric line under
  the sung one.

## Corrected on 2026-12-10

The compact boards (Music, Shelf, Charging, the bubble, the cover's hero, the two Play boards that
start compact) drew the wings' contents 8.67 pt too far in: `CompactIslandLayout` measures from the
shape's edge, shoulders included, and the generator had added the shoulder a second time. The cover
now sits 17.3 from the shape's edge, 8.63 from the island's visible edge, as the app draws it.

## Not drawn yet

- The compact island in Russian (Charging, Connected) and the lock card in Russian.
- Charging beyond the one board: MagSafe's ring with its bolt (`MagSafeRing`), the left wing's
  other words ("61 W", "On Hold", "Charged", "Not Charging"), and a charge at 20% or below in red.
- Settings › Music while the reader is down or a player refuses Automation (the failure group at
  the top), the Accessibility group under Volume and Brightness, and a shortcut being recorded.
- Translate's history when empty ("No translations yet"), and the Translation Languages sheet.
- The Shelf while a file is dragged out of it, and AirDrop in progress.
- The lock card and the island under Increase Contrast and Reduce Transparency (the token boards
  show the colours; no screen is drawn in them).
- Motion that is specified but not playable: the volume pop-up, the lyric page turn, the hover
  nudge, a track change in the open player.
