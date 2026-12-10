# Isla - OSS (design canvas): backup and generator

The main design canvas for Isla is the private Claude Design canvas "Isla - OSS",
https://claude.ai/artifact/6sJSMP9dVCT4VwE2dP4nrW. It is the source of truth for how every surface
looks; this folder is its backup, taken from version `1796888650-3be0` on 2026-12-07, and the
generator that drew it from the code at `27e2e39` (release 0.5.0).

- `project/canvas.json`: the index, 61 boards on 7 pages (Cover, Tokens, Components, Island, Panel,
  Lock screen, Proposals), their positions and titles. Proposals holds designs that are suggested,
  not shipped; a board leaves it when its change ships or is turned down.
- `project/*.dc.html`: one file per board, the whole source.
- `generator/`: the Python that wrote every board. Each value is copied from `Sources/IslaKit`
  (`Theme*.swift`, `NotchMetrics`, `SurfaceLayout`, `PlayerLayout`, `ShelfLayout`,
  `ClipboardLayout`, `TranslateLayout`, `SettingsLayout`, `LockCardLayout`, `ExpandedAlertShape`,
  `HUDLayout`). `glyphs.py` parses `UI/Hugeicons.swift` and draws each `IslandGlyph` recipe the way
  islandcn does: solids under a mask of the cuts, then outlines, then inlays, at the weight
  `GlyphRecipe.stroke(atBox:)` gives.

## Keeping it current

When a change moves a token, a layout constant or a glyph recipe, change the matching value in
`generator/`, run the builders (`b_proposals.py` also rebuilds the screens through `b_more.py` and `b_screens.py`), and republish the boards that changed to the canvas:

```bash
cd docs/design/isla-canvas/generator
python3 b_tokens.py && python3 b_tokens2.py && python3 b_comp.py && python3 b_proposals.py
```

Sample text on the screen boards (song titles, file names, clipboard entries) is illustrative.
Sizes, positions, fills and opacities are the code's. What only a notched MacBook shows (the real
notch width, wallpaper behind glass, motion) is checked on hardware, not here.

## Restoring

If the canvas is ever lost: create a new canvas from the Design artifact type and publish
`project/canvas.json` with every board file. The boards load nothing but the canvas runtime.
