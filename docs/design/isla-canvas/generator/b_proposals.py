# Proposals page: each board draws one recommendation from the design critique (2026-12-10).
# These are proposals, not the shipped app; where a value is new it is named in the caption.
from b_more import *
import build as _b
DH = _b.header
P = 'Proposed. '
FLOOR = .55  # proposed contrast floor for small secondary text
ACCENT = '#0A84FF'

# ---- shape scale: three expanded shapes instead of four ----
def shape_cell(name, w, h, tr, br, today, uses):
    return f'''<div style="display: flex; flex-direction: column; gap: 10px; align-items: flex-start"><div style="height: 170px; display: flex; align-items: flex-start">{island(w, h, tr, br, True, name)}</div>
<div style="font-size: 15px; font-weight: 600">{name} · {w:g} × {h:g} · radii {tr:g} / {br:g}</div>
<div style="font-size: 12px; line-height: 17px; color: #AEAEB2; max-width: 340px">{uses}</div>
<div style="font-size: 11px; line-height: 16px; color: #8E8E93; max-width: 340px">Today: {today}</div></div>'''
body = f'''<div style="padding: 40px 48px">{DH('Proposal', 'Three expanded shapes', 'One step per amount of content, in whole points. The compact island, the volume pop-up, the drop surface and the panel keep their shapes.')}
<div style="display: flex; gap: 48px; margin-top: 28px">
{shape_cell('Small', 306, 108, 18, 36, '305.5 × 108 at 18 / 36 (Full Battery, Timer done) and 370.3 × 95 at 20 / 38 (Headphones).', 'One line of status: Full Battery, Timer done, Headphones connected.')}
{shape_cell('Medium', 336, 120, 24, 36, '335.4 × 120 at 24 / 36 (controls) and 325.4 × 113 at 22 / 40 (Battery Low).', 'Controls, or a title with up to three lines of advice: Timer, Microphone, Battery Low.')}
{shape_cell('Large', 336, 158, 24, 36, '335.4 × 158 at 24 / 36.', 'A message with two buttons: Update ready.')}
</div></div>'''
page('PropShapeScale.dc.html', 'Proposal · Shape scale', 1280, 500, body)

# ---- Update ready: a solid primary action ----
uw, uh = 336, 158
inner = ab(45.5, 56, 38, 38, G('download', 38, BLUE)) + T(105, 64, 14, 'Isla 0.5.1 is ready', 600) + T(105, 81.5, 11, 'Isla restarts when it is done.', 500, FLOOR)
inner += ab(35, 113, 128, 35, '<div style="height: 35px; border-radius: 17.5px; background: rgba(142,142,147,0.22); display: flex; align-items: center; justify-content: center; font-size: 14px; font-weight: 600">Later</div>')
inner += ab(uw-35-128, 113, 128, 35, f'<div style="height: 35px; border-radius: 17.5px; background: {ACCENT}; display: flex; align-items: center; justify-content: center; font-size: 14px; font-weight: 600; color: #fff">Install</div>')
board('PropUpdate.dc.html', 'Proposal · Update ready', 640, 230, uw, uh, 24, 36, inner,
  P + 'Install takes a solid fill in the accent with white type, so the primary action stands apart from Later (today both are tinted at 0.22). The Large shape, 336 × 158.')

# ---- Battery Low in Russian on the Medium shape ----
w, h = 336, 120
iw, ih = 70, 40; ix = w - 44.8 - iw; tx, ty = 45, 47.4; tw = ix - 12 - tx
inner = T(tx, ty+13, 14, f'Низкий заряд<span style="font-size: 13px; font-weight: 400; color: #FF453A; margin-left: 8px">18%</span>', 600, .86)
inner += ab(tx, ty+13+16-10.5, tw, 42, f'<div style="font-size: 11px; line-height: 13px; font-weight: 500; color: {W(FLOOR)}">Подключите зарядное устройство или включите режим энергосбережения.</div>')
ind = (ab(0, 0, iw, ih, '', 'border-radius: 20px; background: rgba(255,69,58,0.20)') + ab(9.6, 8.5, 40, 23, '', 'border-radius: 10px; background: rgba(255,69,58,0.45)') +
       ab(52.1, 16.25, 2.5, 7.5, '', 'border-radius: 1.5px; background: rgba(255,69,58,0.45)') + ab(15.8, 13, 8, 14, '', 'border-radius: 4px; background: linear-gradient(90deg, rgba(255,69,58,0.82), #FF453A)'))
inner += ab(ix, 50.4, iw, ih, ind)
board('PropBatteryLowRu.dc.html', 'Proposal · Battery Low, Russian', 640, 200, w, h, 24, 36, inner,
  P + 'The Russian advice needs three lines, so Battery Low moves to the Medium shape (336 × 120) and the line may run to three. Advice at 0.55 (today 0.45). The title here is an example translation.')

# ---- Headphones: contrast floor ----
hw, hh = 370.3, 95
inner = ab(40.6, 38.75, 43, 34, G('headphones', 40, '#fff', .85), 'display: flex; align-items: center; justify-content: center') + T(102.4, 54, 13, 'Connected', 500, FLOOR) + T(102.4, 75, 15, 'Headphones', 500, .82)
board('PropHeadphones.dc.html', 'Proposal · Headphones', 640, 180, hw, hh, 20, 38, inner,
  P + '"Connected" at 0.55, about 6.4 : 1 on black (today 0.40, about 3.7 : 1). Shown on today\'s shape; on the scale it would take Small.')

# ---- contrast floor ----
def crow(op, ratio, verdict, col):
    return f'<div style="display: flex; align-items: center; gap: 24px; padding: 14px 20px; background: #000; border-radius: 12px"><span style="flex: 0 0 290px; white-space: nowrap; font-size: 11px; font-weight: 500; color: {W(op)}">Connect a charger soon, or turn on Low Power Mode.</span><span style="flex: 0 0 80px; font-size: 13px; color: {W(op)}">Connected</span><span style="flex: 0 0 60px; font-family: {MONO}; font-size: 12px">{op:.2f}</span><span style="flex: 0 0 60px; font-family: {MONO}; font-size: 12px">{ratio} : 1</span><span style="font-size: 12px; font-weight: 600; color: {col}">{verdict}</span></div>'
body = f'''<div style="padding: 40px 48px">{DH('Proposal', 'A contrast floor of 0.55', 'White on black at 11 and 13 pt. Small text needs 4.5 : 1. Dimmer values stay for sung lyric lines only, which are decoration.')}
<div style="display: flex; flex-direction: column; gap: 10px; margin-top: 24px">
{crow(.40, '3.7', 'Under. Used today for labels.', '#FF453A')}{crow(.45, '4.4', 'Under. Used today for advice lines.', '#FF9F0A')}{crow(.55, '6.4', 'Proposed floor.', '#30D158')}{crow(.75, '11.3', 'Secondary text on the lock card today.', '#AEAEB2')}
</div></div>'''
page('PropContrast.dc.html', 'Proposal · Contrast floor', 860, 460, body)
print('island proposals ok')

# ---- panel ----
sh = 34; bw = 560; ow = bw + 68
# Welcome: three gestures and a full-size button
oh = 208
rows_ = ''.join(f'<div style="display: flex; gap: 12px; align-items: center; height: 30px"><span style="width: 28px; height: 28px; border-radius: 8px; background: {W(.10)}; display: flex; align-items: center; justify-content: center">{G(g, 16, "#fff", .9)}</span><span style="font-size: 13px; font-weight: 500; color: {W(.85)}">{t}</span></div>' for g, t in (
  ('pointerClick', 'Click the island to open it.'), ('swap', 'Swipe sideways to turn the page.'), ('download', 'Drag files to the notch to keep them.')))
inner = header(bw, sh, None, 'Welcome').replace('<span style="width: 14px; height: 14px; border-radius: 3.5px; background: linear-gradient(180deg,#FF5E6E,#F9304A); display: inline-block"></span>', '')
inner += ab(sh+24, 50, 300, 110, f'<div style="display: flex; flex-direction: column; gap: 10px">{rows_}</div>')
inner += ab(sh+340, 50, bw-340-24, 140, f'''<div style="display: flex; flex-direction: column; gap: 8px; align-items: stretch"><span style="font-size: 16px; font-weight: 600">Isla is running.</span>
<span style="font-size: 12px; line-height: 16px; color: {W(FLOOR)}">No Dock or menu-bar icon. Click the notch to come back.</span>
<a href="#" style="margin-top: 10px; height: 32px; border-radius: 16px; background: {ACCENT}; color: #fff; display: flex; align-items: center; justify-content: center; font-size: 13px; font-weight: 600; text-decoration: none">Get Started</a></div>''')
board('PropWelcome.dc.html', 'Proposal · Welcome', 760, 264, ow, oh, 34, 44, inner,
  P + 'Three gestures, one line each at 13 with its glyph, and a 32 pt Get Started in the accent. About 25 words (today about 60 at 11). Shortcuts and the privacy line move to Settings.')

# Empty states: one pattern and a shorter panel
def empty(fname, title, glyph, name, head, line, page_i, cap):
    oh_ = 196
    inner = header(bw, sh, glyph, name)
    inner += ab(sh, 62, bw, 100, f'<div style="display: flex; flex-direction: column; align-items: center; gap: 6px">{G(glyph, 30, "#fff", .35)}<span style="margin-top: 4px; font-size: 13px; font-weight: 600; color: {W(.85)}">{head}</span><span style="font-size: 12px; color: {W(FLOOR)}">{line}</span></div>')
    inner += DOTS(ow, oh_, page_i)
    board(fname, title, 760, 252, ow, oh_, 34, 44, inner, cap)
empty('PropShelfEmpty.dc.html', 'Proposal · Shelf, empty', 'trayFullFilled', 'Shelf', 'Nothing on the Shelf', 'Drop files here to keep them handy.', 1,
  P + 'One empty-state pattern for every page: the page\'s glyph at 30 and 0.35, a title 13 semibold, a line 12 at 0.55. The panel shrinks to 196 (today 316), so the empty page is not a field of black. The title is new copy.')
empty('PropClipboardEmpty.dc.html', 'Proposal · Clipboard, empty', 'clipboardListFilled', 'Clipboard', 'Clipboard History', 'Copied text and images will appear here.', 2,
  P + 'The same pattern and height as the empty Shelf. The copy is today\'s.')

# Lyrics editor on the panel's black, neutral Save
sheet2 = sheet.replace('background: #2A2A2C;', 'background: #000; box-shadow: inset 0 0 0 0.5px rgba(255,255,255,0.16);').replace('#FF453A', ACCENT)
page('PropLyricsEditor.dc.html', 'Proposal · Lyrics editor', 760, 470, f'<div style="height: 400px; display: flex; align-items: center; justify-content: center; {wallpaper()}">{sheet2}</div><div style="padding: 14px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">{P}The sheet is drawn on the panel\'s black with a hairline edge (today #2A2A2C), and Save Copy takes the accent (today red, which reads as destructive beside Cancel). Layout unchanged.</div>')

# Settings: six sections, neutral tiles
oh = 400
inner = header(bw, sh, 'gearFilled', 'Settings', ab(sh+bw-46, 6, 26, 26, header_well('close', on=True)))
secs = [('General','gearFilled'),('Music','music'),('Lock Screen','lock'),('Tools','translate'),('Privacy','lock'),('About','info')]
def srow(label, glyph, sel):
    bg = 'background: #0A64D8;' if sel else ''
    return f'<div style="height: 28px; border-radius: 6px; {bg} display: flex; align-items: center; gap: 8px; padding-left: 6px; box-sizing: border-box"><span style="width: 20px; height: 20px; border-radius: 4.5px; background: {W(.22) if sel else W(.12)}; display: flex; align-items: center; justify-content: center">{G(glyph, 13)}</span><span style="font-size: 13px; font-weight: 500">{label}</span></div>'
for i, (n, g) in enumerate(secs):
    inner += ab(sh+16, 46 + i*32, 122, 28, srow(n, g, i == 0))
inner += ab(sh+16+122+5, 46, 0.5, oh-46-14, '', 'background: rgba(255,255,255,0.12)')
fw = bw - 150 - 16
g1 = settings_group([('Launch at Login', switch(True))], fw)
g2 = settings_group([('Open on Hover', switch(True)), ('Hover Delay', popup('Short')), ('Swipe to Open and Close', switch(True)), ('Panel Width', popup('Default'))], fw)
g3 = settings_group([('Shortcuts', popup('4 set'))], fw)
inner += ab(sh+150, 46, fw, oh-46-14, f'<div style="display: flex; flex-direction: column; gap: 14px">{g1}{g2}{g3}</div>', 'overflow: hidden')
board('PropSettings.dc.html', 'Proposal · Settings', 760, 482, ow, oh, 34, 44, inner,
  P + 'Six sections (today ten): General takes Shortcuts, Music takes Lyrics and Connections, Tools holds Clipboard, Translate and Screenshots. Tiles are one neutral tone, so the only colour in the sidebar is the selected row in the system accent. The grouping is a suggestion to argue with.')
print('panel proposals ok')

# ---- lock ----
# Standard card with a second lyric line in the dead band
card, cw2, chh = lock_card('automatic', 'standard', 'player')
card = card[:-6] + ab(20, 129, 420, 22, f'<div style="font-size: 17px; font-weight: 600; color: {W(.62)}">The next line to come</div>') + '</div>'
H = chh + 80
page('PropLockStandard.dc.html', 'Proposal · Card, Standard', 640, H + 72, f'<div style="position: relative; width: 640px; height: {H}px; {wallpaper()}; overflow: hidden"><div style="position: absolute; inset: 0; background: rgba(0,0,0,0.25)"></div>{ab((640-cw2)/2, 40, cw2, chh, card)}</div><div style="padding: 14px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">{P}Standard shows two lyric lines, the sung one and the next at 0.62, so its extra 64 pt over Compact carries something. The other way to settle it is to keep Compact as the only size.</div>')
# Three styles
cards = ''
for i, (st, name, note) in enumerate((('automatic', 'Automatic', 'Lit by the cover, 0.84 to 0.92 by the wallpaper.'), ('clear', 'Clear', 'A black wash from 0.30; the wallpaper shows.'), ('solid', 'Solid', '#1C1C1E, opaque. Also what Reduce Transparency draws.'))):
    cd, cw3, ch3 = lock_card(st, 'compact', 'player')
    x = 40 + i*(420+40)
    cards += ab(x, 40, cw3, ch3, cd) + ab(x, 40+ch3+14, 420, 40, f'<div style="font-size: 14px; font-weight: 600; text-shadow: 0 1px 3px rgba(0,0,0,0.5)">{name}</div><div style="font-size: 12px; color: {W(.85)}; text-shadow: 0 1px 3px rgba(0,0,0,0.5)">{note}</div>')
Wd = 40 + 3*460; H = 236 + 80 + 56
page('PropLockStyles.dc.html', 'Proposal · Three card styles', Wd, H + 72, f'<div style="position: relative; width: {Wd}px; height: {H}px; {wallpaper()}; overflow: hidden"><div style="position: absolute; inset: 0; background: rgba(0,0,0,0.25)"></div>{cards}</div><div style="padding: 14px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">{P}Three styles in the picker. Tinted goes: it is the same cover light at a fixed 0.88, inside Automatic\'s 0.84 to 0.92, and the two cannot be told apart on most wallpapers. Anyone on Tinted moves to Automatic.</div>')
print('lock proposals ok')
