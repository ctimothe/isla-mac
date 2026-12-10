from b_screens import *
ORANGE, BLUE, GREEN = '#FF9F0A', '#0A84FF', '#30D158'
ACCENT = '#0A84FF'  # the system accent at its default
FLOOR = .55         # Theme.secondary: the dimmest small text that carries information
TGT = ' Design target, ahead of release 0.5.0.'
ROUND = "ui-rounded, 'SF Pro Rounded', -apple-system, system-ui, sans-serif"
def rbtn(g, fill, label):
    return f'<button type="button" aria-label="{label}" style="width: 44px; height: 44px; border: 0; padding: 0; border-radius: 50%; background: {fill}40; display: flex; align-items: center; justify-content: center">{G(g, 16, fill)}</button>'
def hrow(ow, top, inner, gap=12):
    return ab(40, top, ow-80, 44, f'<div style="display: flex; align-items: center; gap: {gap}px; height: 44px">{inner}</div>')
def caption_board(fname, title, W_, H_, ow, oh, tr, br, inner, caption):
    return board(fname, title, W_, H_, ow, oh, tr, br, inner, caption)

# ---- compact live activities (notch + extension, wings inset 14) ----
def compact(fname, title, ext, left, right, cap):
    w = NOTCH + ext + 2*8.67
    inner = ab(8.67+14, 0, 60, 38, left, 'display: flex; align-items: center') + ab(w-8.67-14-90, 0, 90, 38, right, 'display: flex; align-items: center; justify-content: flex-end')
    board(fname, title, 640, 150, w, 38, 8.67, 12.67, inner, cap)
tt = lambda t, s=15: f'<span style="font-family: {ROUND}; font-size: {s}px; font-weight: 600; color: {ORANGE}; font-variant-numeric: tabular-nums">{t}</span>'
compact('LiveTimer.dc.html', 'Timer, compact', 100, G('timer', 17, ORANGE), tt('4:59'),
  'A timer runs: its glyph, 17, in timer orange (255 159 10) 14 in from the left wing, and the time, 15 semibold rounded, 14 in from the right. The notch plus 100, or 140 from an hour up. Paused, the time drops to 0.6.')
compact('LiveStopwatch.dc.html', 'Stopwatch, compact', 140, G('timer', 17, ORANGE), tt('12:08'),
  'A stopwatch: the same orange glyph and time. The notch plus 140, since a stopwatch has no end to size for and passes an hour unannounced.')
compact('LiveMicrophone.dc.html', 'Microphone in use', 75, G('microphone', 17, ORANGE), '<span style="width: 20px; height: 20px; border-radius: 5px; background: #3A3A3C; display: inline-block" aria-label="the app\'s icon"></span>',
  'An app records the microphone: the microphone in orange, and the app\'s own icon at 20 (shown here as a grey square). Muted, the glyph is the slashed microphone. The notch plus 75.')
compact('LiveCamera.dc.html', 'Camera in use', 75, G('video', 17, GREEN), f'<span style="width: 8px; height: 8px; border-radius: 50%; background: {GREEN}; display: inline-block"></span>',
  'The camera alone is on: a green camera and an 8 pt green dot, since a camera does not say whose it is. A click opens the panel.')
ring = f'<svg width="18" height="18" aria-hidden="true"><circle cx="9" cy="9" r="7.5" fill="none" stroke="{BLUE}" stroke-opacity="0.25" stroke-width="2.5"/><circle cx="9" cy="9" r="7.5" fill="none" stroke="{BLUE}" stroke-width="2.5" stroke-dasharray="47.1" stroke-dashoffset="18" stroke-linecap="round" transform="rotate(-90 9 9)"/></svg>'
compact('LiveDownloads.dc.html', 'Downloads', 75, G('download', 17, BLUE), ring,
  'A download in progress: the download glyph in blue (10 132 255) and a progress ring, 18, for the first item. The notch plus 75.')

# ---- expanded live controls, 335.4 × 120, radii 24 / 36 ----
cw_, ch_ = 336, 120  # Medium
inner = hrow(cw_, 44, G('timer', 22, ORANGE) + f'<div style="flex: 1; display: flex; flex-direction: column; gap: 2px"><span style="font-size: 13px; font-weight: 500; color: {W(.55)}">Timer</span>{tt("4:59", 28)}</div>' + rbtn('pause', ORANGE, 'Pause') + rbtn('close', '#FFFFFF', 'Cancel Timer'))
board('LiveTimerControls.dc.html', 'Timer controls', 640, 200, cw_, ch_, 24, 36, inner,
  'A click on a running timer opens its controls: glyph 22, "Timer" 13 at 0.55 over the time at 28, and two 44 pt round buttons filled at 0.25 of their colour. A stopwatch swaps Cancel for Reset.')
inner = hrow(cw_, 44, '<span style="width: 34px; height: 34px; border-radius: 8px; background: #3A3A3C; display: inline-block" aria-label="the app\'s icon"></span>' + f'<div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px"><span style="font-size: 13px; font-weight: 500; color: {W(.55)}">Microphone</span><span style="font-size: 15px; font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis">FaceTime</span></div>' + rbtn('microphoneMuted', ORANGE, 'Mute Microphone') + rbtn('power', '#FFFFFF', 'Quit FaceTime…'))
board('LiveMicrophoneControls.dc.html', 'Microphone controls', 640, 200, cw_, ch_, 24, 36, inner,
  'A click on the microphone activity: the app\'s icon at 34 (a click brings it forward), "Microphone" over its name, then Mute and Quit. Muted, the label turns orange and reads "Microphone Muted".')
dw, dh = 306, 108  # Small
inner = ab(40, 42, dw-80, 50, f'<div style="display: flex; align-items: center; gap: 12px">{G("timer", 26, ORANGE)}<div style="flex: 1; display: flex; flex-direction: column; gap: 2px"><span style="font-size: 14px; font-weight: 600; color: {W(.86)}">Timer</span><span style="font-size: 11px; font-weight: 500; color: {W(FLOOR)}">Done</span></div>{tt("5:00", 22)}</div>')
board('LiveTimerDone.dc.html', 'Timer done', 640, 190, dw, dh, 18, 36, inner,
  'A timer ends: the Small shape (306 × 108, radii 18 / 36), the glyph at 26, "Timer" over "Done", and the length it ran, 22 rounded.')

# ---- alerts ----
uw, uh = 336, 158  # Large
inner = ab(45.5, 56, 38, 38, G('download', 38, BLUE)) + T(105, 64, 14, 'Isla 0.5.1 is ready', 600) + T(105, 81.5, 11, 'Isla restarts when it is done.', 500, .55)
inner += ab(35, 113, 128, 35, '<div style="height: 35px; border-radius: 17.5px; background: rgba(142,142,147,0.22); display: flex; align-items: center; justify-content: center; font-size: 14px; font-weight: 600">Later</div>')
inner += ab(uw-35-128, 113, 128, 35, f'<div style="height: 35px; border-radius: 17.5px; background: {ACCENT}; display: flex; align-items: center; justify-content: center; font-size: 14px; font-weight: 600; color: #fff">Install</div>')
board('AlertUpdate.dc.html', 'Update ready', 640, 230, uw, uh, 24, 36, inner,
  'A new version is ready: the hourly check found it on GitHub. Glyph 38 at (45.5, 56), title 14, the line under it 11 at 0.55, and Later and Install, 35 tall. Install is solid in the accent with white type, so the primary action stands apart; Later is filled at 0.22. Install shows progress in place, then Isla restarts.' + TGT + ' The app tints both at 0.22.')
vw, vh = 245.4, 103
inner = T(34, 58, 15, 'Song title', 500, .90) + ab(34, 70.5, 20, 20, cover_well(20, 5, 12)) + T(64, 85, 13, 'Artist', 500, .55) + ab(vw-34.5-18, 80.5-9, 18, 18, eq())
board('AlertNewTrack.dc.html', 'New track', 640, 190, vw, vh, 18.67, 22.67, inner,
  'A new song starts while the island is closed: the peek, on the volume pop-up\'s shape, for 2.2 s. Title 15 at 0.90, cover 20, artist 13 at 0.55, the equalizer at the right. A click opens the player.')
def batt_alert(fname, title, w, h, tr, br, tx, ty, state, t1, det, caption):
    px = w - tx - PILL_W
    inner = T(tx, ty+13, 14, t1, 600, .86)
    inner += ab(tx, ty+13+16-10.5, px - 12 - tx, 42, f'<div style="font-size: 11px; line-height: 13px; font-weight: 500; color: {W(FLOOR)}">{det}</div>')
    inner += ab(px, ty + 3, PILL_W, PILL_H, battery_pill(state))
    board(fname, title, 640, h+90, w, h, tr, br, inner, caption)
PILLCAP = ' The pill is the iPhone\'s, measured from iOS 26 footage: 1.51 : 1, the battery 51 % of its width, the level bar 8.7 %.'
batt_alert('AlertBatteryLow.dc.html', 'Battery low', 336, 120, 24, 36, 45, 47.4, 'low',
  '18% Battery', 'Click to turn on Low Power Mode.',
  'The battery runs low: the level leads the title, 14 at 0.86; one line says what a click does, 11 at 0.55; the battery sits in a dark red pill (#2D0F0F, body #861F25, bar #FF4450) and one ring leaves the bar every 2 s (see Play · Battery low). A click turns Low Power Mode on, the way the iPhone\'s alert does, once an administrator has approved it in Settings › General (decided 2026-12-10).' + PILLCAP + ' The Medium shape, 336 × 120 at 24 / 36.' + TGT + ' The app says "Battery Low" with a red percentage and a line of advice, draws a 70 × 40 indicator whose level blinks once a second, and takes no click.')
batt_alert('AlertBatteryLowOpen.dc.html', 'Battery low, before approval', 336, 120, 24, 36, 45, 47.4, 'low',
  '18% Battery', 'Click to open Battery settings.',
  'The same alert while Isla may not switch Low Power Mode: the switch in Settings › General is off (its default, since it changes a system setting) or the approval was refused. The click opens System Settings › Battery instead, and the alert still turns yellow if the mode goes on while it is up.' + TGT)
batt_alert('AlertBatteryLowPower.dc.html', 'Battery low, Low Power Mode on', 336, 120, 24, 36, 45, 47.4, 'lpm',
  '18% Battery', 'Low Power Mode is on.',
  'After the click, or when the mode was already on as the alert arrived (AmbientActivity.batteryLow carries lowPowerMode): the pill turns yellow (#FDBD38) in 0.5 s, the battery goes black, the ring stops, and the line under the title is replaced with a blur. Isla reads the mode back from the system, so the colour follows what the Mac is really doing. Nothing left to click.' + TGT + ' The app shows the same red alert with shorter advice.')
batt_alert('AlertBatteryFull.dc.html', 'Fully charged', 306, 108, 18, 36, 40, 43.6, 'full',
  '100% Battery', 'You can unplug the charger.',
  'Charging reaches full: the same pattern on the Small shape, 306 × 108 at 18 / 36, in system green (48 209 88), the level full, no ring. The iPhone has no alert for a full battery, so the pill is the low alert\'s, recoloured at the same ratios.' + TGT + ' The app says "Full Battery" with a green percentage.')
batt_alert('AlertBatteryLowRu.dc.html', 'Battery low, Russian', 336, 120, 24, 36, 45, 47.4, 'low',
  '18% заряда', 'Нажмите, чтобы включить режим энергосбережения.',
  'The longest string the island carries: the Russian line wraps to three lines beside the pill, which is why Battery Low takes the Medium shape. "Режим энергосбережения" is macOS\'s own name for Low Power Mode. Every tight layout is checked in Russian. Both strings here are new copy and need a Russian review.' + TGT)
print('island extras ok')

# ---- panel extras ----
sh = 34; bw = 560; ow = bw + 68
# Drop surface: 176 tall, radii 24 / 34
oh = 176
def well(x, title, sub, glyph, lit):
    ww = (bw - 48)/2
    bg = 'rgba(10,132,255,0.18)' if lit else W(.07)
    ring_ = 'box-shadow: inset 0 0 0 2px #0A84FF;' if lit else ''
    return ab(sh+x, 46, ww, 114, f'<div style="width: 100%; height: 100%; border-radius: 14px; background: {bg}; {ring_} display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 6px">{G(glyph, 22, "#fff", .9)}<span style="font-size: 13px; font-weight: 600">{title}</span><span style="font-size: 11px; color: {W(.75 if lit else .55)}">{sub}</span></div>')
inner = well(16, 'Keep on Shelf', 'Release to add to the Shelf', 'trayFullFilled', True) + well(16 + (bw-48)/2 + 16, 'AirDrop', 'Send to a nearby device', 'airDrop', False)
board('PanelDrop.dc.html', 'Drop surface', 760, 232, ow - 20, oh, 24, 34, inner.replace(f'left: {sh+16:.2f}px', f'left: {sh+16-10:.2f}px'),
  'Files dragged to the notch open the drop surface: two wells, (bw − 48) / 2 × 114 at radius 14, 16 apart. The well under the pointer lights in Shelf blue at 0.18 with a 2 pt ring; its caption brightens to 0.75.')
# Welcome: three gestures and a full-size button, standard body 208, radii 34 / 44
oh = 208
rows_ = ''.join(f'<div style="display: flex; gap: 12px; align-items: center; height: 30px"><span style="width: 28px; height: 28px; border-radius: 8px; background: {W(.10)}; display: flex; align-items: center; justify-content: center">{G(g, 16, "#fff", .9)}</span><span style="font-size: 13px; font-weight: 500; color: {W(.85)}">{t}</span></div>' for g, t in (
  ('pointerClick', 'Click the island to open it.'), ('swap', 'Swipe sideways to turn the page.'), ('download', 'Drag files to the notch to keep them.')))
inner = header(bw, sh, None, 'Welcome').replace('<span style="width: 14px; height: 14px; border-radius: 3.5px; background: linear-gradient(180deg,#FF5E6E,#F9304A); display: inline-block"></span>', '')
inner += ab(sh+24, 50, 300, 110, f'<div style="display: flex; flex-direction: column; gap: 10px">{rows_}</div>')
inner += ab(sh+340, 50, bw-340-24, 140, f'''<div style="display: flex; flex-direction: column; gap: 8px; align-items: stretch"><span style="font-size: 16px; font-weight: 600">Isla is running.</span>
<span style="font-size: 12px; line-height: 16px; color: {W(FLOOR)}">No Dock or menu-bar icon. Click the notch to come back.</span>
<a href="#" style="margin-top: 10px; height: 32px; border-radius: 16px; background: {ACCENT}; color: #fff; display: flex; align-items: center; justify-content: center; font-size: 13px; font-weight: 600; text-decoration: none">Get Started</a></div>''')
board('PanelWelcome.dc.html', 'Welcome', 760, 264, ow, oh, 34, 44, inner,
  'The first launch: three gestures, one line each at 13 with its glyph, what Isla is and how to come back, and a 32 pt Get Started in the accent that dismisses it for good. Shortcuts and the privacy line live in Settings.' + TGT + ' The app shows a four-line legend at 11 and a small button.')
# Player empty
ow2, oh2 = 425.4, 214
inner = header(357.4, sh, None, 'Music').replace('<span style="width: 14px; height: 14px; border-radius: 3.5px; background: linear-gradient(180deg,#FF5E6E,#F9304A); display: inline-block"></span>', '')
inner += ab(54, 43, 60, 60, cover_well(60, 10))
inner += ab(129.2, 43, 242, 92, f'<div style="display: flex; flex-direction: column; gap: 4px"><span style="font-size: 16px; font-weight: 600; color: {W(.8)}">Nothing is playing.</span><span style="font-size: 12.5px; line-height: 17px; color: {W(.5)}">Start a song in Music or Spotify, or open one here.</span></div>')
btn = lambda n, c: f'<a href="#" style="height: 22px; padding: 0 10px; border-radius: 11px; background: {W(.16)}; display: inline-flex; align-items: center; gap: 6px; color: #fff; font-size: 11px; font-weight: 500"><span style="width: 16px; height: 16px; border-radius: 4px; background: {c}; display: inline-block"></span>{n}</a>'
inner += ab(53.5, 164.6 - 11 - 8, 317.7, 22, f'<div style="display: flex; gap: 8px">{btn("Music", "#FA2D48")}{btn("Spotify", "#1DB954")}</div>')
inner += DOTS(ow2, oh2, 0)
board('PanelMusicEmpty.dc.html', 'Music, nothing playing', 760, 270, ow2, oh2, 34, 44, inner,
  'Nothing plays: the empty well, the status and a line of why in the title\'s column, and up to three Open buttons (22 tall) for the players on this Mac, in the transport\'s row. Squares stand in for the apps\' own icons.')
# Empty pages: one pattern (glyph, title, line) in a panel 196 tall
def empty(fname, title, glyph, name, head, line, page_i, cap):
    oh_ = 196
    inner = header(bw, sh, glyph, name)
    inner += ab(sh, 62, bw, 100, f'<div style="display: flex; flex-direction: column; align-items: center; gap: 6px">{G(glyph, 30, "#fff", .35)}<span style="margin-top: 4px; font-size: 13px; font-weight: 600; color: {W(.85)}">{head}</span><span style="font-size: 12px; color: {W(FLOOR)}">{line}</span></div>')
    inner += DOTS(ow, oh_, page_i)
    board(fname, title, 760, 252, ow, oh_, 34, 44, inner, cap)
empty('PanelShelfEmpty.dc.html', 'Shelf, empty', 'trayFullFilled', 'Shelf', 'Nothing on the Shelf', 'Drop files here to keep them handy.', 1,
  'An empty page: its glyph at 30 and 0.35, a title 13 semibold, a line 12 at 0.55, in a panel 196 tall. No count or Remove All in the header.' + TGT + ' The app shows the line alone in a panel 316 tall; the title is new copy.')
oh = 316
# Clipboard confirm
inner = header(bw, sh, 'clipboardListFilled', 'Clipboard')
for i, (g, t, d, a) in enumerate([('link','github.com/ctimothe/isla-mac','Safari','2m'),('documentText','Meeting notes for Thursday','48 characters','5m'),('photo','Image','1280 × 800','12m'),('documentText','Где ближайшая станция?','Notes','1h')]):
    inner += ab(sh+16, 84 + i*34, bw-32, 30, clip_row(bw-32, g, t, d, a))
cy = 38 + 262 - 8 - 34
inner += ab(sh+16, cy, bw-32, 34, f'<div style="height: 34px; border-radius: 9px; background: {W(.12)}; display: flex; align-items: center; justify-content: space-between; padding: 0 6px 0 12px; box-sizing: border-box"><span style="font-size: 13px; font-weight: 500">Clear 14 entries? Pinned items stay.</span><span style="display: flex; gap: 6px"><a href="#" style="height: 24px; padding: 0 10px; border-radius: 6px; background: {W(.16)}; color: #fff; display: flex; align-items: center; font-size: 12px; font-weight: 500">Cancel</a><a href="#" style="height: 24px; padding: 0 10px; border-radius: 6px; background: rgba(255,115,102,0.22); color: #FF7366; display: flex; align-items: center; font-size: 12px; font-weight: 600">Clear History</a></span></div>')
inner += DOTS(ow, oh, 2)
board('PanelClipboardConfirm.dc.html', 'Clipboard, clear history', 760, 372, ow, oh, 34, 44, inner,
  'Clear Everything asks first, in a 34 pt bar 8 above the foot rather than a dialog. Pinned items stay. Escape or a click elsewhere cancels.')
# Clipboard empty
empty('PanelClipboardEmpty.dc.html', 'Clipboard, empty', 'clipboardListFilled', 'Clipboard', 'Clipboard History', 'Copied text and images will appear here.', 2,
  'Nothing copied yet: the same pattern and height as the empty Shelf. When history is off, the same place says so and offers Turn On; when macOS blocks reading, it says that and offers Open Privacy Settings.' + TGT + ' The app uses a panel 316 tall.')
# Translate history
inner = header(bw, sh, 'translateBubbleFilled', 'Translate', ab(sh+bw-76, 6, 26, 26, header_well('history', on=True)) + ab(sh+bw-46, 6, 26, 26, header_well('gear')))
inner += T(sh+16, 38+6+11, 11, 'RECENT', 600, .5, 'letter-spacing: 0.4px')
for i, (a, b) in enumerate([('Where is the nearest station?', 'Где ближайшая станция?'), ('Thank you very much', 'Большое спасибо'), ('See you tomorrow', 'Увидимся завтра')]):
    inner += ab(sh+16, 38+26+i*40, bw-32, 40, f'<div style="height: 40px; border-radius: 8px; padding: 0 8px; display: flex; flex-direction: column; justify-content: center; gap: 2px; {"background: " + W(.08) + ";" if i == 0 else ""}"><span style="font-size: 13px; font-weight: 500">{a}</span><span style="font-size: 12px; color: {W(.55)}">{b}</span></div>')
inner += DOTS(ow, oh, 3)
board('PanelTranslateHistory.dc.html', 'Translate, history', 760, 372, ow, oh, 34, 44, inner,
  'History, from the clock beside the gear while Keep History is on: rows 40 tall, source over translation. A click puts an entry back in the cards. Example text.')
# Lyrics editor sheet, 420 × 352 on the panel's black
fld = lambda w, v='', mono=False: f'<span style="width: {w}px; height: 22px; border-radius: 6px; background: {W(.06)}; box-shadow: inset 0 0 0 0.5px {W(.16)}; display: inline-flex; align-items: center; padding: 0 6px; box-sizing: border-box; font-size: 12px; {"font-family: " + MONO + ";" if mono else ""}">{v}</span>'
meta = lambda l, v: f'<span style="display: inline-flex; gap: 6px; align-items: center"><span style="width: 56px; text-align: right; font-size: 12.5px; color: {W(.55)}">{l}</span>{fld(124, v)}</span>'
rows = ''.join(f'<div style="display: flex; gap: 6px; align-items: center">{fld(74, t, True)}{fld(236, l)}<span style="flex: 1"></span>{G("plusCircle" if False else "plus", 14, "#fff", .55)}{G("close", 12, "#fff", .55)}</div>' for t, l in (('12.40','The line being sung now'),('16.85','The next line to come'),('21.10','And the one after it'),('25.60','Further down the verse')))
sheet = f'''<div style="width: 420px; height: 352px; background: #000; box-shadow: inset 0 0 0 0.5px rgba(255,255,255,0.16); border-radius: 14px; padding: 0 20px; box-sizing: border-box; display: flex; flex-direction: column; position: relative">
<div style="padding-top: 16px; font-size: 16px; font-weight: 600">Edit Lyrics</div>
<div style="padding-top: 14px; font-size: 11px; font-weight: 600; color: {W(.55)}">Lyrics Metadata</div>
<div style="padding-top: 6px; display: flex; flex-direction: column; gap: 6px"><div style="display: flex; gap: 14px">{meta("Title","Song title")}{meta("Artist","Artist")}</div><div style="display: flex; gap: 14px">{meta("Album","")}{meta("Duration","223.00")}</div></div>
<div style="padding-top: 14px; font-size: 11px; font-weight: 600; color: {W(.55)}">Local Lyrics</div>
<div style="padding-top: 6px; height: 116px; display: flex; flex-direction: column; gap: 8px; overflow: hidden">{rows}</div>
<div style="padding-top: 6px"><a href="#" style="height: 22px; padding: 0 10px; border-radius: 11px; background: {W(.16)}; color: #fff; display: inline-flex; align-items: center; gap: 6px; font-size: 11px; font-weight: 500">{G("plus", 11)}Add Lyric Line</a></div>
<div style="position: absolute; left: 0; right: 0; bottom: 49px; height: 0.5px; background: {W(.10)}"></div>
<div style="position: absolute; left: 20px; right: 20px; bottom: 12px; display: flex; gap: 8px">{''.join(f'<a href="#" style="height: 24px; padding: 0 10px; border-radius: 12px; background: {c}; color: #fff; display: inline-flex; align-items: center; font-size: 11px; font-weight: 500">{n}</a>' + ('<span style="flex: 1"></span>' if n == 'Export LRC' else '') for n, c in (("Export LRC", W(.16)), ("Cancel", W(.16)), ("Save Copy", ACCENT)))}</div></div>'''
page('PanelLyricsEditor.dc.html', 'Lyrics editor', 760, 483, f'<div style="height: 400px; display: flex; align-items: center; justify-content: center; {wallpaper()}">{sheet}</div><div style="padding: 14px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">Edit Lyrics… on the stage opens a sheet, 420 × 352 on the panel\'s black with a hairline edge, to fix a local LRC: metadata, timed lines 74 + 236 wide, and Export LRC, Cancel and Save Copy in the system accent. A bad file shows its error in danger red beside Add Lyric Line.{TGT} The app draws it on #2A2A2C with Save Copy in red.</div>')
print('panel extras ok')

# ---- lock card styles ----
COVERLIGHT = '#7A3E33'  # Theme.settingsPreviewCoverLight
def card_bg(style):
    if style == 'solid': return 'background: #1C1C1E', 0
    if style == 'clear': return 'background: rgba(0,0,0,0.30)', .5
    a = .84 if style == 'automatic' else .88
    return f'background: linear-gradient(180deg, rgba(122,62,51,{a}) 0%, rgba(78,40,33,{a}) 100%)', .35
def lock_card(style, size='compact', pane='player'):
    cw2, chh, rad = (460, 300, 30) if size == 'standard' else (420, 236, 28)
    bg, sh_ = card_bg(style)
    ts = f'text-shadow: 0 1px 3px rgba(0,0,0,{sh_});' if sh_ else ''
    chev = 420 if size == 'standard' else 376
    c = ''
    if pane == 'player':
        c += ab(20, 20, 64, 64, cover_well(64, 10, 36))
        c += ab(98, 28, 276 - (40 if size == 'compact' else 0), 20, '<div style="font-size: 16px; font-weight: 600; letter-spacing: -0.2px">Song title</div>') + ab(98, 50, 260, 18, f'<div style="font-size: 13px; color: {W(.75)}">Artist</div>')
        c += ab(chev-36, 18, 28, 28, G('star', 18, '#fff', .62), 'display: flex; align-items: center; justify-content: center') + ab(chev, 20, 24, 24, G('chevronRight', 16, '#fff', .62), 'display: flex; align-items: center; justify-content: center')
        if size == 'standard': c += ab(20, 104, 420, 24, '<div style="font-size: 17px; font-weight: 600">The line being sung now</div>')
        py, ty, fy = (158, 190, 252) if size == 'standard' else (110, 132, 188)
        c += ab(20, py, cw2-40, 12, f'<div style="display: flex; align-items: center; gap: 8px; height: 12px"><span style="font-size: 10px; color: {W(.62)}">1:12</span>{scrubber(cw2-40-72, .34, 5, 2.5, .22, .9)}<span style="font-size: 10px; color: {W(.62)}">3:43</span></div>')
        c += ab((cw2-160)/2, ty, 160, 36, ''.join(ab(i*62, 0, 36, 36, G(g, 24 if g=='pause' else 26), 'display: flex; align-items: center; justify-content: center') for i, g in enumerate(('previousTrack','pause','nextTrack'))))
        c += ab(20, fy, cw2-40, 28, '<div style="display: flex; justify-content: space-between">' + ''.join(f'<button type="button" aria-label="{n}" style="width: 28px; height: 28px; border: 0; border-radius: 50%; background: {W(.16)}; display: flex; align-items: center; justify-content: center">{G(g, 15, "#fff", .85)}</button>' for n, g in (("Lyrics","lyricsFilled"),("Output","airPlay"))) + '</div>')
    elif pane == 'lyrics':
        c += ab(20, 20, 34, 34, cover_well(34, 8, 20)) + ab(64, 21, 300, 16, '<div style="font-size: 13px; font-weight: 600">Song title</div>') + ab(64, 38, 300, 14, f'<div style="font-size: 11px; color: {W(.75)}">Artist</div>')
        c += ab(chev, 20, 24, 24, G('chevronLeft', 16, '#fff', .62), 'display: flex; align-items: center; justify-content: center')
        fy = 252 if size == 'standard' else 188
        n = 5 if size == 'standard' else 3
        area_h = fy - 8 - 68; stack = n*26 - 7; top = 68 + (area_h - stack)/2
        lines = ['The line before this one', 'A line already sung', 'The line being sung now', 'The next line to come', 'And the one after it'][(5-n)//2:(5-n)//2+n]
        for i, l in enumerate(lines):
            sung = i == (n-1)//2
            c += ab(20, top + i*26, cw2-40, 19, f'<div style="font-size: 16px; line-height: 19px; font-weight: 600; color: {"#fff" if sung else W(.62)}">{l}</div>')
        c += ab(20, fy, 28, 28, f'<button type="button" aria-label="Back to Player" style="width: 28px; height: 28px; border: 0; border-radius: 50%; background: {W(.16)}; display: flex; align-items: center; justify-content: center">{G("lyricsFilled", 15)}</button>')
        c += ab(64, fy+8, cw2-160, 12, scrubber(cw2-160, .34, 5, 2.5, .22, .9))
        c += ab(cw2-86, fy, 76, 28, ''.join(ab(i*26, 2, 24, 24, G(g, 14 if g=='pause' else 16), 'display: flex; align-items: center; justify-content: center') for i, g in enumerate(('previousTrack','pause','nextTrack'))))
    else:
        c += ab(20, 20, 300, 20, '<div style="font-size: 16px; font-weight: 600">Sound</div>') + ab(chev, 18, 24, 24, G('chevronLeft', 16, '#fff', .62), 'display: flex; align-items: center; justify-content: center')
        c += ab(20, 52, cw2-40, 16, f'<div style="display: flex; align-items: center; gap: 8px">{G("speakerQuiet", 13, "#fff", .62)}{scrubber(cw2-40-46, .55, 6, 3, .22, .9)}{G("audioOutput", 13, "#fff", .62)}</div>')
        c += ab(20, 80, 300, 14, f'<div style="font-size: 11px; font-weight: 600; color: {W(.62)}">Output</div>')
        for i, (g, n, on) in enumerate((('laptop', 'MacBook Pro Speakers', False), ('airPods', 'AirPods Pro', True), ('speakerHome', 'Living Room', False), ('airPlay', 'Apple TV', False))[: 5 if size == 'standard' else 3]):
            c += ab(20, 93 + i*36, cw2-40, 36, f'<div style="height: 36px; display: flex; align-items: center; gap: 10px"><span style="width: 26px; height: 26px; border-radius: 50%; background: {"#0A84FF" if on else W(.16)}; display: flex; align-items: center; justify-content: center">{G(g, 14)}</span><span style="flex: 1; font-size: 13px; font-weight: 500">{n}</span>{G("check", 12) if on else ""}</div>')
    return ab(0, 0, cw2, chh, c, f'border-radius: {rad}px; {bg}; {ts} overflow: hidden'), cw2, chh
def lock_board(fname, title, style, size, pane, caption):
    card, cw2, chh = lock_card(style, size, pane)
    H = chh + 80
    inner = ab((640-cw2)/2, 40, cw2, chh, card)
    lines = -(-len(caption) // 104)
    page(fname, title, 640, H + 32 + 17*lines, f'<div style="position: relative; width: 640px; height: {H}px; {wallpaper()}; overflow: hidden"><div style="position: absolute; inset: 0; background: rgba(0,0,0,0.25)"></div>{inner}</div><div style="padding: 14px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">{caption}</div>')
    return H + 32 + 17*lines
hs = {}
hs['LockCardAutomatic'] = lock_board('LockCardAutomatic.dc.html', 'Card · Automatic', 'automatic', 'compact', 'player', 'Automatic, the default: the card is lit by its own cover (blurred 44, saturated 1.3, washed and shaded to 0.22 at the foot), from 0.84 to 0.92 opaque by how bright the wallpaper behind it is. One of three styles, with Clear and Solid. The warm brown is the sample cover light Settings previews with. Compact, 420 × 236, is the default size.' + TGT + ' The app has a fourth style, Tinted, the same light at a fixed 0.88.')
hs['LockCardClear'] = lock_board('LockCardClear.dc.html', 'Card · Clear', 'clear', 'compact', 'player', 'Clear: a black wash from 0.30, darkened only as far as the wallpaper needs for the card\'s tertiary text to keep 4.5 : 1. Type carries a 0.5 shadow. With Increase Contrast it draws as Solid.')
hs['LockCardSolid'] = lock_board('LockCardSolid.dc.html', 'Card · Solid', 'solid', 'compact', 'player', 'Solid: #1C1C1E, opaque, no shadow on the type. Reduce Transparency turns every style into this one.')
hs['LockCardLyrics'] = lock_board('LockCardLyrics.dc.html', 'Card · Lyrics pane', 'automatic', 'standard', 'lyrics', 'The Lyrics pane (Standard size): a small header, five lines 16 on a 26 pitch with the sung one white (four with translations, three on Compact), and a footer with progress and a small transport.')
hs['LockCardOutput'] = lock_board('LockCardOutput.dc.html', 'Card · Output pane', 'automatic', 'standard', 'output', 'The Output pane, the macOS Sound module on the lock screen: volume, then each device as a 26 pt circle on a 36 pitch, the one playing in blue with a check. Device names are examples.')
print(hs)
