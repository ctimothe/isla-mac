from comp import *
from glyphs import RECIPES
# ---------- Glyphs ----------
parts_note = 'line: an outline at the island weight · fill: solid · heavy: solid and outlined · cut: cut out of the solids · gap: an outline with a gap cut around it · inlay: solid, set in with a gap'
cells = ''.join(f'<div style="width: 112px; height: 86px; border-radius: 12px; background: #1C1C1E; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 8px">{G(k, 24)}<span style="font-family: {MONO}; font-size: 10px; color: #AEAEB2">{k}</span></div>' for k in RECIPES)
sizes = ''.join(f'<div style="display: flex; flex-direction: column; align-items: center; gap: 6px">{G("music", s)}<span style="font-family: {MONO}; font-size: 10px; color: #8E8E93">{s} · {round(2*(22/s)**0.35*100)/100}</span></div>' for s in (14, 18, 22, 28, 36))
body = f'''<div style="padding: 48px 56px; display: flex; flex-direction: column; gap: 28px">
{header("Components · Glyphs", "Glyphs", "Every glyph is a Hugeicons free drawing (4.4.0, MIT) on a 24 unit grid, drawn by islandcn's recipe for it: which elements are solid, outlined or cut. The outline weight follows the size, 2 units at the 22 pt compact glyph, a little heavier small and lighter large. Names are IslandGlyph cases. Drawn here by the same recipes, from UI/Hugeicons.swift and UI/IslandGlyph.swift.")}
<div style="display: flex; gap: 40px; align-items: flex-end"><div>{h2("Weight by size · box pt · grid units")}<div style="display: flex; gap: 28px; align-items: flex-end">{sizes}</div></div>
<div style="flex: 1; font-size: 12px; line-height: 18px; color: #8E8E93">{parts_note}</div></div>
<div style="display: flex; flex-wrap: wrap; gap: 10px">{cells}</div></div>'''
print('Glyphs', page('CompGlyphs.dc.html', 'Glyphs', 1440, 1180, body))

# ---------- Controls ----------
tr = ''
for g, h, op, off in transport():
    tr += ab(170 + off - 21, 0, 42, 42, G(g, h if g in ('pause','play') else (36 if 'Track' in g else 28), '#fff', op), 'display: flex; align-items: center; justify-content: center')
def card(title, inner, note, w=420):
    return f'<div style="width: {w}px; background: #000; border-radius: 16px; padding: 20px; box-sizing: border-box; display: flex; flex-direction: column; gap: 14px"><div style="font-size: 13px; font-weight: 600">{title}</div><div style="min-height: 44px; display: flex; align-items: center; gap: 14px; flex-wrap: wrap">{inner}</div><div style="font-size: 11px; line-height: 16px; color: #8E8E93">{note}</div></div>'
c = [
 card('Player transport', f'<div style="position: relative; width: 340px; height: 42px">{tr}</div>', 'Five 42 pt targets at −133, −69, 0, 69, 133 from the centre. Previous and next 35 × 22, play and pause 29 × 34 at white 0.90; favourite and output 28 × 27 at 0.50.'),
 card('Scrubber and times', f'<span style="font-size: 11px; color: {W(.4)}">1:12</span>{scrubber(231)}<span style="font-size: 11px; color: {W(.4)}">3:43</span>', 'Track white 0.15, played 0.50, 7 tall, radius 3.5. Times at white 0.40. The stage draws it 3 tall at radius 1.5.'),
 card('Header wells', f'{header_well("gear")}{header_well("gear", hover=True)}{header_well("close", on=True)}{header_well("gear", badge=True)}{header_well("history")}', '26 × 26, radius 8. White 0.08 at rest, 0.14 hovered, 0.18 on. Glyph 14 at secondary, white when on. A 5 pt accent dot says an update waits.'),
 card('Page titles', f'{header_title("trayFullFilled", "Shelf")}{header_title("clipboardListFilled", "Clipboard")}{header_title("translateBubbleFilled", "Translate")}{header_title(None, "Music")}', 'An 18 × 16 box from (20, 11): a filled glyph at 14 medium, or the playing app\'s squircle at 14; then the name, 13 semibold.'),
 card('Page dots', dots(4, 0) + dots(4, 2), 'Four pages: Music, Shelf, Clipboard, Translate. Dot 6, pitch 14, centre 10 above the bottom of a 16 pt band. Current white 0.90, others 0.30, hovered 0.45.'),
 card('Switch', f'{switch(True)}{switch(False)}', 'Track 36 × 16, knob 14 white with a 0.3 shadow. On: the system accent. Off: white 0.08, or black 0.50 with Increase Contrast.'),
 card('Equalizer and battery', f'{eq()}{battery(.8, bolt=True)}{battery(.18, "#FF453A", bolt=True)}{battery(.8, "#FFFFFF")}', 'Six bars 2.2 wide in an 18 pt box. Battery 28 × 16 at radius 6, cap 2 × 6; the track is the tint at 0.30. Charging: green 48 209 88, red 255 69 58 at 20% or below, and the bolt (white 10 on black 12). Holding or full: white, no bolt.'),
 card('Covers', f'{cover_well(22, 5, 13)}{cover_well(40, 8, 22)}{cover_well(60, 10)}', 'Compact 22 at radius 5 · stage 40 at 8 · player 60 at 10. With no artwork: a white 0.08 well and the note at 0.30. Paused covers darken to 0.55.'),
 card('Menus and pop-up buttons', f'{popup("Detect language")}{popup("English")}', 'White 0.12, 0.24 with Increase Contrast. Translate\'s language pair and Settings\' choices.'),
]
body = f'''<div style="padding: 48px 56px; display: flex; flex-direction: column; gap: 28px">
{header("Components · Controls", "Controls", "Drawn on the island's black at their real sizes. Sources: PlayerLayout, SurfaceHeader, PageDots, Theme+Colour, CompactIslandLayout.")}
<div style="display: flex; flex-wrap: wrap; gap: 20px">{"".join(c)}</div></div>'''
print('Controls', page('CompControls.dc.html', 'Controls', 1440, 800, body))

# ---------- Rows and cards ----------
rows_clip = ''.join([clip_row(400, 'link', 'github.com/ctimothe/isla-mac', 'Safari', '2m'), clip_row(400, 'documentText', 'Meeting notes for Thursday', '48 characters', '5m', hover=True), clip_row(400, 'documentText', 'npm run build', 'Terminal', '1h', pinned=True)])
srows = settings_group([('Launch at Login', switch(True)), ('Open on Hover', switch(True)), ('Panel Width', popup('Default')), ('Swipe to Open and Close', switch(False))], 380)
side = ''.join([sidebar_row('General', '#8E8E93', 'gearFilled', True), sidebar_row('Privacy', '#0A84FF', 'lock'), sidebar_row('Music', '#FF375F', 'music'), sidebar_row('Lyrics', '#FF9F0A', 'lyricsFilled')])
tiles = tile('Report.pdf', '2.4 MB') + tile('Screenshot 2026-12-07.png', 'Yesterday', 'photo', True) + tile('Projects', '12 items', 'folder')
tcard = f'''<div style="width: 256px; height: 150px; border-radius: 14px; background: {W(.07)}; box-shadow: inset 0 0 0 0.5px {W(.08)}; box-sizing: border-box; padding: 12px 14px; font-size: 15px; line-height: 20px; position: relative">Where is the nearest station?<div style="position: absolute; left: 14px; bottom: 10px; font-size: 11px; color: {W(.5)}">28 / 5000</div></div>'''
search = f'<div style="display: flex; gap: 12px; align-items: center"><div style="width: 270px; height: 28px; border-radius: 8px; background: {W(.10)}; display: flex; align-items: center; gap: 6px; padding: 0 8px; box-sizing: border-box">{G("search", 14, "#fff", .5)}<span style="font-size: 13px; color: {W(.5)}">Search</span></div><div style="height: 28px; border-radius: 8px; background: {W(.08)}; display: flex; align-items: center; padding: 2px; box-sizing: border-box; gap: 2px">' + ''.join(f'<span style="height: 24px; padding: 0 10px; border-radius: 6px; display: flex; align-items: center; font-size: 12px; font-weight: 500; {"background: " + W(.26) + ";" if i==0 else "color: " + W(.6)}">{t}</span>' for i, t in enumerate(['All','Text','Links','Images'])) + '</div></div>'
def sect(title, inner, note, w=640):
    return f'<div style="width: {w}px; display: flex; flex-direction: column; gap: 12px"><div style="font-size: 15px; font-weight: 600">{title}</div><div style="background: #000; border-radius: 16px; padding: 20px; display: flex; gap: 16px; align-items: flex-start; flex-wrap: wrap">{inner}</div><div style="font-size: 11px; line-height: 16px; color: #8E8E93">{note}</div></div>'
s = [
 sect('Clipboard rows', f'<div style="display: flex; flex-direction: column; gap: 4px">{rows_clip}</div>', 'Row 30 tall, pitch 34, radius 7, mark 20 at inset 8. Hovered or selected: the clipboard well, white 0.08. Actions are 22 pt buttons 2 apart. Pinned entries come first, a hairline after the last.'),
 sect('Search and kind filter', search, 'Search 270 × 28 at radius 8, white 0.10, ring 1.5 at 0.70 when focused. Filter from x 298 to the edge: All, Text, Links, Images; it turns to symbols when the words do not fit.'),
 sect('Settings group and rows', srows, 'Group radius 10 at white 0.065 (0.14). Rows 38 tall, inset 10, hairline 0.5 inset 10. Labels 13 medium.'),
 sect('Settings sidebar', f'<div style="width: 122px; display: flex; flex-direction: column; gap: 4px">{side}</div>', 'Width 122 from x 16. Rows 28 on a pitch of 32, selection radius 6 in the system selection colour. Icons 20 at radius 4.5: System Settings\' own where a pane exists, else a white glyph on a system tint.'),
 sect('Shelf tiles', tiles, 'Tile 80 × 94 on a 90 pitch, radius 16; selected well white 0.15. Icon 42 at (19, 7). Name 12 on 14, two lines at most, middle-truncated; info 11 on 13.'),
 sect('Translate card', tcard, 'Radius 14, white 0.07 with a 0.5 edge at 0.08 (0.16 and 0.35). Inset 12 by 14; text 15 at line height 1.35. The source card is half the body less 24.'),
]
body = f'''<div style="padding: 48px 56px; display: flex; flex-direction: column; gap: 28px">
{header("Components · Rows and cards", "Rows and cards", "The repeated pieces of the tool pages and Settings. Sample text is illustrative; sizes and fills are from ClipboardLayout, SettingsLayout, ShelfLayout and TranslateLayout.")}
<div style="display: flex; flex-wrap: wrap; gap: 32px 40px">{"".join(s)}</div></div>'''
print('Rows', page('CompRows.dc.html', 'Rows and cards', 1440, 1000, body))
