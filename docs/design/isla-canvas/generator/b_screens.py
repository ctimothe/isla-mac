from comp import *
def T(x, base, size, text, weight=500, op=1.0, extra=''):
    top = base - 0.86*size
    return f'<div style="position: absolute; left: {x:.2f}px; top: {top:.2f}px; font-size: {size}px; line-height: 1; font-weight: {weight}; letter-spacing: {trk(size)}px; color: rgba(255,255,255,{op}); white-space: nowrap; {extra}">{text}</div>'
def trk(s): return 0.07 if s < 12 else 0 if s < 15 else -0.2 if s < 18 else -0.35 if s < 23 else -0.5
def desk(W_, H_, ow, oh, tr, br, inner, label, menu=True):
    x = (W_ - ow)/2
    mb = '<div style="position: absolute; left: 0; right: 0; top: 0; height: 38px; background: rgba(0,0,0,0.22)"></div>' if menu else ''
    return f'''<div style="position: relative; width: {W_}px; height: {H_}px; {wallpaper()}; overflow: hidden">{mb}
<div style="position: absolute; left: {x:.2f}px; top: 0; width: {ow:.2f}px; height: {oh:.2f}px; filter: drop-shadow(0 6px 14px rgba(0,0,0,{0.22 if oh>=68 else 0}))">{island(ow, oh, tr, br, stroke=False, label=label)}
<div style="position: absolute; inset: 0">{inner}</div></div></div>'''
def board(fname, title, W_, H_, ow, oh, tr, br, inner, caption):
    body = desk(W_, H_, ow, oh, tr, br, inner, title) + f'<div style="padding: 14px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">{caption}</div>'
    lines = max(2, -(-len(caption) // int((W_ - 40) / 5.55)))  # the caption wraps at about 5.55 px a character
    return page(fname, title, W_, H_ + 36 + 17*lines, body)
NOTCH = 185
# ---------------- Island page ----------------
c = []
c.append(board('IslandResting.dc.html', 'Resting in the notch', 640, 150, NOTCH, 38, 0, 12.67, '',
  'Nothing playing, nothing held: the island is the notch. Its bottom corners are 12.67, larger than the hardware\'s, so the curve stays inside the cutout.'))
cw = NOTCH + 70 + 2*8.67
inner = ab(8.67+17.3, 8, 22, 22, cover_well(22, 5, 13)) + ab(cw-8.67-19.3-18, 10, 18, 18, eq())
c.append(board('IslandMusic.dc.html', 'Music, compact', 640, 150, cw, 38, 8.67, 12.67, inner,
  'A track plays: the cover (22 at radius 5) in the left wing, the equalizer in the right. The notch plus 70, split between the wings.'))
sw = NOTCH + 75 + 2*8.67
inner = ab(8.67+17.3, 9, 26, 20, G('trayFullFilled', 20), 'display: flex; align-items: center; justify-content: center') + T(sw-8.67-18.3-10, 25, 16, '3', 600)
c.append(board('IslandShelf.dc.html', 'Shelf, compact', 640, 150, sw, 38, 8.67, 12.67, inner,
  'The Shelf holds files and nothing plays: the tray in the left wing, the count, 16, in the right. The notch plus 75.'))
chw = NOTCH + 180 + 2*8.67
inner = T(8.67+18.5, 24, 14, 'Charging', 500, .88) + ab(chw-8.67-19.3-31.5, 11, 31.5, 16, battery(.8)) + T(chw-8.67-19.3-31.5-6-34, 24, 14, '80%', 500, .88)
c.append(board('IslandCharging.dc.html', 'Charger connected', 640, 150, chw, 38, 8.67, 12.67, inner,
  '"Charging" in the left wing at 14, 0.88; the level and a drawn battery in the right. The notch plus 180.'))
vw, vh = 245.4, 103
inner = T(34, 58, 15, 'Volume', 500, .90) + ab(35.5, 72.5, 22, 16, G('audioOutput', 18), 'display: flex; align-items: center; justify-content: center') + \
  ab(69.5, 76.5, 107, 8, '', f'border-radius: 4px; background: {W(.18)}; overflow: hidden') + ab(69.5, 76.5, 107*.62, 8, '', f'border-radius: 4px; background: {W(.92)}') + \
  T(vw-34.5-18, 86, 14, '62', 500, .80)
c.append(board('IslandVolume.dc.html', 'Volume pop-up', 640, 190, vw, vh, 18.67, 22.67, inner,
  'A volume or brightness key: the pop-up grows out of the notch on a 0.3 critically damped spring and stays 1.5 s after the last press. Bar 8 tall, track 0.18, level 0.92; it steps with the key, no curve.'))
hw, hh = 306, 108  # Small, the first step of the expanded scale
inner = ab(40.6, 45.25, 43, 34, G('headphones', 40, '#fff', .85), 'display: flex; align-items: center; justify-content: center') + T(102.4, 60.5, 13, 'Connected', 500, .55) + T(102.4, 81.5, 15, 'Headphones', 500, .82)
c.append(board('IslandHeadphones.dc.html', 'Headphones connected', 640, 193, hw, hh, 18, 36, inner,
  'Headphones connect: the device glyph at 0.85, "Connected" 13 at 0.55 and the name 15 at 0.82, on the Small shape, 306 × 108 at 18 / 36. Design target, ahead of release 0.5.0. The app draws 370.3 × 95 at 20 / 38 with the label at 0.40.'))
# bubble: music island plus a second live activity waiting
bw_ = 58
inner = ab(8.67+17.3, 8, 22, 22, cover_well(22, 5, 13)) + ab(cw-8.67-19.3-18, 10, 18, 18, eq())
x0 = (640 - cw)/2
bub = f'''<div style="position: absolute; left: {x0+cw+16-8.67:.2f}px; top: 0">{island(bw_+2*8.67, 38, 8.67, 14, label="bubble")}<div style="position: absolute; left: 8.67px; top: 0; width: {bw_}px; height: 38px; display: flex; align-items: center; justify-content: center; gap: 5px">{G("timer", 16)}<span style="font-size: 13px; font-weight: 600">4</span></div></div>'''
d = desk(640, 150, cw, 38, 8.67, 12.67, inner, 'Music with a bubble'); body = d[:-6] + bub + '</div>'
body += '<div style="padding: 14px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">A second live activity waits as the bubble, 16 to the right: its glyph (18 × 14) and a count, 13. 58 wide for one digit, 8 more for each digit after.</div>'
page('IslandBubble.dc.html', 'Music with a bubble', 640, 220, body)
print('island ok')

# ---------------- Panel page ----------------
def header(bw, sh, title_glyph, title, right=None):
    left = ab(sh+20, 11, 160, 16, header_title(title_glyph, title))
    r = right if right is not None else ab(sh+bw-46, 6, 26, 26, header_well('gear'))
    return left + r
DOTS = lambda ow, oh, cur: ab(ow/2 - 24, oh - 13, 48, 6, dots(4, cur))
# Music player: board coordinates of the reference (425.4 × 198 + 16 dots)
ow, oh = 425.4, 214
sh = 34
inner = header(357.4, sh, None, 'Music')
inner += ab(54, 43, 60, 60, cover_well(60, 10))
inner += T(129.2, 70, 16, 'Song title', 600, .80) + T(129.2, 89.5, 14, 'Artist', 500, .50)
inner += ab(ow-54.2-23, 54, 23, 18, eq((5,11,15,8,13,6), 23, 2.6))
inner += T(53.5, 122, 11, '1:12', 500, .55) + ab(96.7, 117.4, ow-97.4-96.7, 7, scrubber(ow-97.4-96.7)) + T(ow-54.2-22, 122, 11, '3:43', 500, .55)
for g, hgt, op, off in transport():
    gs = hgt if g in ('pause', 'play') else (36 if 'Track' in g else 28)
    inner += ab(ow/2 + off - 21, 164.6 - 21, 42, 42, G(g, gs, '#fff', op), 'display: flex; align-items: center; justify-content: center')
inner += DOTS(ow, oh, 0)
board('PanelMusic.dc.html', 'Music', 760, 270, ow, oh, 34, 44, inner,
  'The player, page 1: cover 60 at (54, 43), title 16 and artist 14, the scrubber, and the transport on a 42 pt grid. Shoulders 34, bottom corners 44. A cover with no artwork shows the note well.')
# Shelf
bw = 560; ow = bw + 68; oh = 300 + 16
inner = header(bw, sh, 'trayFullFilled', 'Shelf  <span style="font-weight: 500; color: rgba(255,255,255,0.55)">5</span>')
inner += ab(sh+bw-54-90, 11, 90, 16, f'<span style="display: flex; align-items: center; gap: 4px; justify-content: flex-end; font-size: 13px; font-weight: 500; color: {W(.55)}">{G("trash", 14, "#fff", .55)}Remove All</span>')
names = [('Report.pdf','2.4 MB','documentText',False),('Scree…07.png','Yesterday','photo',True),('Projects','12 items','folder',False),('Invoice 112.pdf','310 KB','documentText',False),('isla-mac.zip','8.1 MB','documentText',False)]
for i, (n, inf, g, s) in enumerate(names):
    inner += ab(sh + 15 + (i % 6)*90, 47.5 + (i//6)*104, 80, 94, tile(n, inf, g, s))
inner += DOTS(ow, oh, 1)
board('PanelShelf.dc.html', 'Shelf', 760, 372, ow, oh, 34, 44, inner,
  'Page 2: files dropped on the island wait here. Six columns at 560, tiles on a 90 pitch from (15, 47.5), centred. Drag a tile out to use it; Remove All clears the page.')
# Clipboard
inner = header(bw, sh, 'clipboardListFilled', 'Clipboard')
inner += ab(sh+16, 46, 270, 28, f'<div style="width: 270px; height: 28px; border-radius: 8px; background: {W(.10)}; display: flex; align-items: center; gap: 6px; padding: 0 8px; box-sizing: border-box">{G("search", 14, "#fff", .5)}<span style="font-size: 13px; color: {W(.5)}">Search</span></div>')
inner += ab(sh+298, 46, bw-16-298, 28, f'<div style="height: 28px; border-radius: 8px; background: {W(.08)}; display: flex; align-items: center; padding: 2px; box-sizing: border-box; gap: 2px">' + ''.join(f'<span style="flex: 1; height: 24px; border-radius: 6px; display: flex; align-items: center; justify-content: center; font-size: 12px; font-weight: 500; {"background: " + W(.26) + ";" if i==0 else "color: " + W(.6)}">{t}</span>' for i, t in enumerate(['All','Text','Links','Images'])) + '</div>')
clips = [('documentText','npm run build','Terminal','1h',False,True),('link','github.com/ctimothe/isla-mac','Safari','2m',False,False),('documentText','Meeting notes for Thursday','48 characters','5m',True,False),('photo','Image','1280 × 800','12m',False,False),('code','#FF453A','Colour','20m',False,False),('documentText','Где ближайшая станция?','Notes','1h',False,False)]
for i, (g, t, d, a, hv, pn) in enumerate(clips):
    inner += ab(sh+16, 84 + i*34, bw-32, 30, clip_row(bw-32, g, t, d, a, hover=hv, pinned=pn))
inner += DOTS(ow, oh, 2)
board('PanelClipboard.dc.html', 'Clipboard', 760, 372, ow, oh, 34, 44, inner,
  'Page 3: what was copied, newest first, pinned entries on top. Search and the kind filter share the row under the header. Takes the keyboard while open, so typing searches.')
# Translate
half = bw/2
inner = header(bw, sh, 'translateBubbleFilled', 'Translate', ab(sh+bw-76, 6, 26, 26, header_well('history')) + ab(sh+bw-46, 6, 26, 26, header_well('gear')))
inner += ab(sh+16, 46, half-24-16, 26, f'<div style="display: flex; height: 26px; align-items: center">{popup("Detect language · English")}</div>')
inner += ab(sh+half-14, 46, 28, 26, G('swap', 16, '#fff', .55), 'display: flex; align-items: center; justify-content: center')
inner += ab(sh+half+30, 46, bw-16-half-30, 26, f'<div style="display: flex; height: 26px; align-items: center">{popup("Russian")}</div>')
ch = 300 - 38 - 46 - 24
inner += ab(sh+16, 84, half-24, ch, f'<div style="width: 100%; height: 100%; border-radius: 14px; background: {W(.07)}; box-shadow: inset 0 0 0 0.5px {W(.08)}; box-sizing: border-box; padding: 12px 14px; font-size: 15px; line-height: 1.35; position: relative">Where is the nearest station?<div style="position: absolute; left: 14px; bottom: 10px; font-size: 11px; color: {W(.5)}">28 / 5000</div></div>')
inner += ab(sh+half+10, 84, bw-16-half-10, ch, f'<div style="width: 100%; height: 100%; box-sizing: border-box; padding: 12px 4px; font-size: 15px; line-height: 1.35; position: relative">Где ближайшая станция?<div style="position: absolute; left: 4px; bottom: 6px; display: flex; gap: 4px">' + ''.join(f'<button type="button" aria-label="{n}" style="width: 26px; height: 24px; border: 0; border-radius: 6px; background: {W(.08)}; display: flex; align-items: center; justify-content: center">{G(g, 14, "#fff", .7)}</button>' for n, g in (("Speak","audioOutput"),("Copy","copy"))) + '</div></div>')
inner += DOTS(ow, oh, 3)
board('PanelTranslate.dc.html', 'Translate', 760, 372, ow, oh, 34, 44, inner,
  'Page 4: source card on the left, the translation on the right, language pair above. History sits beside the gear while Keep History is on. Example text shows the en → ru pair.')
# Settings (no dots, 400 tall)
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
g3 = settings_group([('Charger Connected', switch(True)), ('Headphones Connecting', switch(True)), ('New Tracks', switch(False))], fw)
g4 = settings_group([('Shortcuts', popup('4 set'))], fw)
inner += ab(sh+150, 46, fw, oh-46-14, f'<div style="display: flex; flex-direction: column; gap: 14px">{g1}{g2}{g3}{g4}</div>', 'overflow: hidden')
board('PanelSettings.dc.html', 'Settings', 760, 456, ow, oh, 34, 44, inner,
  'Settings opens from the gear, which becomes its close button. Six sections in the sidebar on neutral tiles, so the only colour is the selected row in the system accent; the form from x 150. General takes Shortcuts, Music takes Lyrics and Connections, Tools holds Clipboard, Translate and Screenshots. Design target, ahead of release 0.5.0. The app has ten sections on coloured tiles. Control values are examples.')
# Lyrics stage (400, no dots)
inner = header(bw, sh, None, 'Lyrics')
lines = [(-2, 'A line already sung'), (-1, 'The line before this one'), (0, 'The line being sung now'), (1, 'The next line to come'), (2, 'And the one after it'), (3, 'Further down the verse')]
ops = {-2: .20, -1: .20, 0: 1, 1: .45, 2: .30, 3: .30}
for off, t in lines:
    y = 38 + 114 + off*38 - 14
    inner += ab(sh+24, y, bw-48, 28, f'<div style="font-size: 22px; line-height: 28px; font-weight: 700; letter-spacing: -0.35px; color: rgba(255,255,255,{ops[off]}); white-space: nowrap">{t}</div>')
inner += ab(sh+20, 314, bw-40, 0.5, '', 'background: rgba(255,255,255,0.12)')
inner += ab(sh+24, 330, 40, 40, cover_well(40, 8, 22))
inner += T(sh+76, 344, 13, 'Song title', 600, .9) + T(sh+76, 362, 12, 'Artist', 500, .55)
tw = 32+34+32+12; tx = sh + (bw - tw)/2
for i, (g, w_) in enumerate((('previousTrack', 32), ('pause', 34), ('nextTrack', 32))):
    inner += ab(tx + sum((32,34,32)[:i]) + 6*i, 334, w_, 30, G(g, 22 if g != 'pause' else 20), 'display: flex; align-items: center; justify-content: center')
for i, g in enumerate(('lyricsFilled', 'audioOutput', 'airPlay', 'more')):
    inner += ab(sh + bw - 26 - 28 - i*(28+6), 336, 28, 28, G(g, 16, '#fff', .55), 'display: flex; align-items: center; justify-content: center')
inner += ab(sh+24, 384, bw-48, 3, scrubber(bw-48, .4, 3, 1.5, .18, .9))
board('PanelLyrics.dc.html', 'Lyrics stage', 760, 456, ow, oh, 34, 44, inner,
  'The lyric stage, opened from the player: lines 22 bold on a 38 pt pitch, the sung line at full white and its neighbours fading (0.20 behind, 0.45 and 0.30 ahead). The page turns on lyricScroll, 0.42 / 0.86. Sample lines.')
print('panel ok')

# ---------------- Lock page ----------------
def lockbg(W_, H_, inner):
    return f'<div style="position: relative; width: {W_}px; height: {H_}px; {wallpaper()}; overflow: hidden"><div style="position: absolute; inset: 0; background: rgba(0,0,0,0.25)"></div>{inner}</div>'
bx = (640-360)/2
banner = ab(bx, 40, 360, 64, ab(12, 12, 40, 40, cover_well(40, 10, 22)) + ab(64, 14, 240, 16, '<div style="font-size: 13px; font-weight: 600">Song title</div>') + ab(64, 32, 240, 14, f'<div style="font-size: 11px; color: {W(.75)}">Artist</div>') +
  ab(314, 15, 34, 34, f'<svg width="34" height="34" aria-hidden="true"><circle cx="17" cy="17" r="16" fill="none" stroke="{W(.22)}" stroke-width="2"/><circle cx="17" cy="17" r="16" fill="none" stroke="#fff" stroke-width="2" stroke-dasharray="100.5" stroke-dashoffset="62" transform="rotate(-90 17 17)" stroke-linecap="round"/></svg>' + ab(9, 9, 16, 16, G('pause', 14), 'display: flex; align-items: center; justify-content: center')),
  'border-radius: 22px; background: #1C1C1E')
page('LockBanner.dc.html', 'Lock screen banner', 640, 214, lockbg(640, 144, banner) + '<div style="padding: 14px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">Locked with music playing: the banner, 360 × 64 at radius 22, cover 40 inset 12, and a progress ring with play and pause. A click grows it into the card in place.</div>')
cx = (640-460)/2
card = ab(20, 20, 64, 64, cover_well(64, 10, 36)) + ab(98, 28, 276, 20, '<div style="font-size: 16px; font-weight: 600; letter-spacing: -0.2px">Song title</div>') + ab(98, 50, 276, 18, f'<div style="font-size: 13px; color: {W(.75)}">Artist</div>')
card += ab(384, 18, 28, 28, G('star', 18, '#fff', .62), 'display: flex; align-items: center; justify-content: center') + ab(420, 20, 24, 24, G('chevronRight', 16, '#fff', .62), 'display: flex; align-items: center; justify-content: center')
card += ab(20, 104, 420, 24, '<div style="font-size: 17px; font-weight: 600; letter-spacing: -0.2px">The line being sung now</div>')
card += ab(20, 129, 420, 22, f'<div style="font-size: 17px; font-weight: 600; letter-spacing: -0.2px; color: {W(.62)}">The next line to come</div>')
card += ab(20, 158, 420, 12, f'<div style="display: flex; align-items: center; gap: 8px; height: 12px"><span style="font-size: 11px; color: {W(.62)}">1:12</span>{scrubber(340, .34, 5, 2.5, .22, .9)}<span style="font-size: 11px; color: {W(.62)}">3:43</span></div>')
card += ab(150, 190, 160, 36, ''.join(ab(i*62, 0, 36, 36, G(g, 24 if g=='pause' else 26), 'display: flex; align-items: center; justify-content: center') for i, g in enumerate(('previousTrack','pause','nextTrack'))))
card += ab(20, 252, 420, 28, f'<div style="display: flex; justify-content: space-between">' + ''.join(f'<button type="button" aria-label="{n}" style="width: 28px; height: 28px; border: 0; border-radius: 50%; background: {W(.16)}; display: flex; align-items: center; justify-content: center">{G(g, 15, "#fff", .85)}</button>' for n, g in (("Lyrics","lyricsFilled"),("Output","airPlay"))) + '</div>')
page('LockCard.dc.html', 'Lock screen card', 640, 456, lockbg(640, 370, ab(cx, 40, 460, 300, card, 'border-radius: 30px; background: #1C1C1E')) + '<div style="padding: 14px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">The card, 460 × 300 at radius 30 (compact 420 × 236 at 28), Solid style. Cover 64, the sung line and the next one at 0.62, progress, transport and the footer\'s Lyrics and Output. Design target, ahead of release 0.5.0. The app shows the sung line alone.</div>')
print('lock ok')
