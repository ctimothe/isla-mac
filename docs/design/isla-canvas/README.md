# Isla - OSS (design canvas): backup and generator

The main design canvas for Isla is the public Claude Design canvas "Isla - OSS",
https://claude.ai/artifact/6sJSMP9dVCT4VwE2dP4nrW. It is the source of truth for how every surface
looks; this folder is its backup, taken from version `1796898630-f15f` on 2026-12-10, and the
generator that drew it from the code at `27e2e39` (release 0.5.0).

- `project/canvas.json`: the index, 79 boards on 7 pages (Cover, Tokens, Components, Island, Panel,
  Lock screen, Before and after), their positions and titles. Before and after pairs each board the
  design target changed with release 0.5.0's, kept in `generator/before/`.
- `project/*.dc.html`: one file per board, the whole source.
- `generator/`: the Python that wrote every board. Each value is copied from `Sources/IslaKit`
  (`Theme*.swift`, `NotchMetrics`, `SurfaceLayout`, `PlayerLayout`, `ShelfLayout`,
  `ClipboardLayout`, `TranslateLayout`, `SettingsLayout`, `LockCardLayout`, `ExpandedAlertShape`,
  `HUDLayout`). `glyphs.py` parses `UI/Hugeicons.swift` and draws each `IslandGlyph` recipe the way
  islandcn does: solids under a mask of the cuts, then outlines, then inlays, at the weight
  `GlyphRecipe.stroke(atBox:)` gives.

## Keeping it current

When a change moves a token, a layout constant or a glyph recipe, change the matching value in
`generator/`, run the builders (`b_more.py` also rebuilds the screens from `b_screens.py`), and republish the boards that changed to the canvas:

```bash
cd docs/design/isla-canvas/generator
python3 b_tokens.py && python3 b_tokens2.py && python3 b_tokens3.py && python3 b_comp.py && python3 b_more.py && python3 b_compare.py && python3 b_play.py
```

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

- Expanded shapes follow a three-step scale: Small 306 x 108 at 18 / 36 (Headphones, Full Battery,
  Timer done), Medium 336 x 120 at 24 / 36 (controls, Battery Low), Large 336 x 158 at 24 / 36
  (Update ready). The app has 305.5 x 108, 370.3 x 95, 325.4 x 113, 335.4 x 120 and 335.4 x 158.
- Small text never goes under 0.50: labels at 0.40 and advice at 0.45 become 0.55 (Headphones'
  "Connected", the player's times, Timer done, the battery alerts).
- Battery Low's advice may run to three lines, which the Russian string needs.
- The two Play boards on page 4 (`b_play.py`) run the battery alerts in motion: Isla's box under
  the notch, the iPhone's motion, built from `../research/apple-island-battery-alert-motion.md`.
  Measured from iOS 26 footage: the pill (1.51 : 1, #2D0F0F, body #861F25, bar #FF4450), one ring
  every 2.0 s that is born as the bar's outline and is a circle by 1.18 s while the bar flashes to
  #FE979F, and the change to Low Power Mode (0.5 s to #FDBD38, the battery black, no more rings).
  Apple-published: the wording ("18% Battery", "Click to turn on Low Power Mode", after the
  iPhone's "Tap to…") and the springs, .snappy (0.5 s, bounce 0.15) to extend and .smooth to fold.
  Full Battery has no iPhone original; it borrows the pill in system green, with no ring.
  The app has a critically damped spring, "Battery Low" with a red percentage and a line of advice,
  a 70 x 40 indicator whose level blinks once a second, and no click. Not known from Apple: how
  its island grows, how long the alert stays, the words after the click. On a Mac the click cannot
  switch Low Power Mode silently (`pmset` needs root): it needs an administrator once, or it opens
  Battery settings. That choice is open.
- Update ready: Install is solid in the accent; the app tints it at 0.22 like Later.
- Welcome: three gestures at 13 pt and a 32 pt Get Started; shortcuts and the privacy line move to
  Settings.
- Empty Shelf and Clipboard share one pattern (glyph, title, line) in a panel 196 tall. "Nothing on
  the Shelf" is new copy.
- The lyrics editor is drawn on black with a hairline edge, and Save Copy is in the system accent.
- Settings has six sections on neutral tiles (General, Music, Lock Screen, Tools, Privacy, About);
  the app has ten on coloured tiles.
- The lock card has three styles; Tinted is gone. The Standard card shows the next lyric line under
  the sung one.
