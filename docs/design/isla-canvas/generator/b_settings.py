# Settings, every section: the panel as it opens (400 tall, the form clipped where it scrolls) and,
# beside it, the whole form at its real width. Rows, headers and footnotes are SettingsTable.swift's,
# regrouped into the six sections of the design target. Sizes are SettingsLayout.swift's: sidebar
# 122 wide from x 16, rows 28 on a 32 pitch, form from x 150, group radius 10, rows 38 (41 with a
# segmented control, 48 for a connection), hairlines inset 10.
from b_more import *
import b_screens as S
import build as _b
DH = _b.header
FW = bw - 150 - 16   # 394
SECS = [('General', 'gearFilled'), ('Music', 'music'), ('Lock Screen', 'lock'), ('Tools', 'translate'), ('Privacy', 'eyeSlash'), ('About', 'info')]
SECS_RU = ['Общее', 'Музыка', 'Блокировка', 'Утилиты', 'Приватность', 'Об Isla']

# ---- controls
def slider(frac, value, vw=44):
    return (f'<span style="display: inline-flex; align-items: center; gap: 8px"><span style="position: relative; width: 110px; height: 14px; display: inline-block">'
            f'<span style="position: absolute; left: 0; right: 0; top: 5px; height: 4px; border-radius: 2px; background: {W(.14)}"></span>'
            f'<span style="position: absolute; left: 0; top: 5px; width: {frac*100:.0f}%; height: 4px; border-radius: 2px; background: {ACCENT}"></span>'
            f'<span style="position: absolute; left: calc({frac*100:.0f}% - 7px); top: 0; width: 14px; height: 14px; border-radius: 50%; background: #fff; box-shadow: 0 1px 2px rgba(0,0,0,0.3)"></span></span>'
            f'<span style="width: {vw}px; text-align: right; font-size: 12px; font-variant-numeric: tabular-nums; color: {W(FLOOR)}">{value}</span></span>')
def seg(options, cur):
    return f'<span style="display: inline-flex; height: 22px; border-radius: 6px; background: {W(.08)}; padding: 1px">' + ''.join(
        f'<span style="padding: 0 10px; height: 20px; line-height: 20px; border-radius: 5px; font-size: 12px; font-weight: 500; color: {W(.95 if i == cur else .7)}; {"background: " + W(.22) + ";" if i == cur else ""}">{o}</span>' for i, o in enumerate(options)) + '</span>'
def value(t): return f'<span style="font-size: 12px; color: {W(FLOOR)}">{t}</span>'
def keys(t): return f'<span style="height: 22px; padding: 0 9px; border-radius: 6px; background: {W(.10)}; box-shadow: inset 0 0 0 0.5px {W(.16)}; font-size: 12px; line-height: 22px; font-weight: 500; letter-spacing: 1px">{t}</span>'
def push(t, primary=False, danger=False):
    bg = ACCENT if primary else W(.12)
    col = '#FF6961' if danger else '#fff'
    return f'<span style="height: 22px; padding: 0 10px; border-radius: 6px; background: {bg}; font-size: 12px; line-height: 22px; font-weight: 500; color: {col}; white-space: nowrap">{t}</span>'
def app_sq(c, side=20, r=4.5): return f'<span style="width: {side}px; height: {side}px; border-radius: {r}px; background: {c}; display: inline-block; flex: none" aria-label="the app\'s own icon"></span>'
NEW = f'<span style="margin-left: 6px; padding: 0 5px; height: 14px; line-height: 14px; border-radius: 4px; background: rgba(10,132,255,0.22); color: #6CB4FF; font-size: 10px; font-weight: 600; vertical-align: 1px">NEW</span>'

# ---- blocks: each returns (html, height)
def H(t): return ('h', t)
def Grp(*rows): return ('g', rows)          # (label, control[, row height[, second line]])
def F(t): return ('f', t)
def B(*btns): return ('b', btns)
def Free(html, h): return ('x', html, h)
def lines(t, per=60): return max(1, -(-len(t)//per))
def form(blocks, w=None):
    out, y = '', 0
    for i, b in enumerate(blocks):
        k = b[0]
        if k == 'h':
            top = 0 if i == 0 else 18
            out += f'<div style="margin-top: {top}px; padding: 0 10px 6px; font-size: 13px; line-height: 16px; font-weight: 600; color: {W(.9)}">{b[1]}</div>'; y += top + 22
        elif k == 'g':
            top = 0 if (i == 0 or blocks[i-1][0] == 'h') else 12
            g = f'<div style="margin-top: {top}px; border-radius: 10px; background: {W(.065)}">'; y += top
            for j, r in enumerate(b[1]):
                label, ctl = r[0], r[1]; rh = r[2] if len(r) > 2 else 38; sub = r[3] if len(r) > 3 else None; ico = r[4] if len(r) > 4 else ''
                hair = f'<div style="position: absolute; left: 10px; right: 10px; top: 0; height: 0.5px; background: {W(.12)}"></div>' if j else ''
                lab = f'<span style="font-size: 13px; font-weight: 500; color: {W(.85)}">{label}</span>'
                if sub: lab = f'<span style="display: flex; flex-direction: column; gap: 2px">{lab}<span style="font-size: 11px; color: {W(FLOOR)}">{sub}</span></span>'
                g += f'<div style="position: relative; height: {rh}px; display: flex; align-items: center; justify-content: space-between; gap: 10px; padding: 0 10px">{hair}<span style="display: flex; align-items: center; gap: 10px; min-width: 0">{ico}{lab}</span>{ctl}</div>'; y += rh
            out += g + '</div>'
        elif k == 'f':
            n = lines(b[1]); out += f'<div style="padding: 6px 10px 0; font-size: 12px; line-height: 16px; color: {W(FLOOR)}">{b[1]}</div>'; y += 6 + 16*n
        elif k == 'b':
            out += f'<div style="margin-top: 10px; display: flex; justify-content: flex-end; flex-wrap: wrap; gap: 8px">{"".join(b[1])}</div>'; y += 32
        elif k == 'x':
            out += f'<div style="margin-top: 12px">{b[1]}</div>'; y += 12 + b[2]
    return out, y
def srow(label, glyph, sel):
    bg = 'background: #0A64D8;' if sel else ''
    return f'<div style="height: 28px; border-radius: 6px; {bg} display: flex; align-items: center; gap: 8px; padding-left: 6px; box-sizing: border-box"><span style="width: 20px; height: 20px; border-radius: 4.5px; background: {W(.22) if sel else W(.12)}; display: flex; align-items: center; justify-content: center; flex: none">{G(glyph, 13)}</span><span style="font-size: 13px; font-weight: 500; white-space: nowrap; overflow: hidden; text-overflow: ellipsis">{label}</span></div>'
def settings_board(fname, title, cur, blocks, caption, names=None, head='Settings', side='The whole section, as it scrolls'):
    oh_ = 400
    fhtml, fh = form(blocks)
    inner = header(bw, sh, 'gearFilled', head, ab(sh+bw-46, 6, 26, 26, header_well('close', on=True)))
    for i, (n, g) in enumerate(SECS):
        inner += ab(sh+16, 46 + i*32, 122, 28, srow((names or [s[0] for s in SECS])[i], g, i == cur))
    inner += ab(sh+16+122+5, 46, 0.5, oh_-46-14, '', f'background: {W(.12)}')
    inner += ab(sh+150, 46, FW, oh_-46-14, fhtml, 'overflow: hidden')
    if fh > oh_-46-14:   # the scroll edge: content fades where it meets the panel's bottom inset
        inner += ab(sh+150, oh_-14-28, FW, 28, '', 'background: linear-gradient(180deg, rgba(0,0,0,0), #000)')
    left = desk(760, oh_+56, ow, oh_, 34, 44, inner, title)
    right = f'<div style="flex: none; width: {FW+40}px; box-sizing: border-box; padding: 16px 20px 20px; border-radius: 16px; background: #000; box-shadow: inset 0 0 0 0.5px {W(.12)}"><div style="font-size: 11px; font-weight: 600; letter-spacing: 0.4px; text-transform: uppercase; color: #8E8E93; margin-bottom: 12px">{side}</div>{fhtml}</div>'
    Wd = 760 + 24 + FW + 40 + 24
    cap_ = f'<div style="padding: 14px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">{caption}</div>'
    body = f'<div style="display: flex; gap: 24px; align-items: flex-start"><div style="flex: none; width: 760px">{left}{cap_}</div><div style="padding: 20px 0 20px">{right}</div></div>'
    Hd = max(oh_ + 56 + 32 + 17*(-(-len(caption)//125)), fh + 20 + 16 + 26 + 20 + 20)
    page(fname, title, Wd, int(Hd), body)

# ---------------------------------------------------------------- 1 · General
LPM = 'Low Power Mode from the Alert'
def general(lpm_on=False, lpm_note=None, names=False):
    shows = [('Charger Connected', switch(True)), ('Low Battery Warning', switch(True)), (LPM + NEW, switch(lpm_on)), ('Fully Charged', switch(True)),
             ('Headphones Connecting', switch(True)), ('New Tracks', switch(True)), ('Microphone and Camera', switch(False)), ('Downloads', switch(False)), ('Volume and Brightness', switch(False))]
    return [H('General'),
      Grp(('Launch at Login', switch(False)), ('Open on Hover', switch(True)), ('Hover Delay', slider(.02, '0.05s')), ('Swipe to Open and Close', switch(True)), ('Panel Width', slider(.57, '560 pt', 52))),
      F('Click the notch to open the panel. Open on Hover also opens it when the pointer rests there.'),
      H('The island shows'), Grp(*shows),
      F(lpm_note or 'Turning on Low Power Mode from the alert asks for an administrator\'s approval once. Until then the alert opens Battery settings.'),
      F('Volume and Brightness replaces the Mac’s own pop-up and needs Accessibility permission.'),
      H('Keyboard Shortcuts'),
      Grp(('Open the panel', keys('⌃⌥⌘I')), ('Show the clipboard', keys('⌃⌥⌘V')), ('Show the lyrics', keys('⌃⌥⌘L')), ('Translate the clipboard', keys('⌃⌥⌘T'))),
      F('Records a new shortcut. Press Delete to clear it, Escape to cancel.'),
      B(push('Restore Default Shortcuts'))]
settings_board('PanelSettings.dc.html', 'Settings · General', 0, general(),
  'Settings opens from the gear, which becomes its close button. Six sections on neutral tiles, so the only colour is the selected row in the system accent; the form from x 150, 394 wide, scrolling under a fade at the panel\'s bottom inset (Apple: a scroll edge effect, not a hard divider). General holds the panel\'s behaviour, what the island shows, and the shortcuts (their own section in the app). Hover Delay shows only while Open on Hover is on; the battery rows only on a Mac with a battery. Switch positions are the defaults in SettingsTable.swift. One row is new: "' + LPM + '", off by default because it changes a system setting.' + TGT + ' The app has ten sections on coloured tiles.')

# ---------------------------------------------------------------- 2 · Music
players = f'<span style="display: inline-flex; gap: 6px">{app_sq("#FA2D48")}{app_sq("#1DB954")}{app_sq("#2AABEE")}</span>'
music = [H('Music'), Grp(('Music Only', switch(True))), F('Videos and films stay off the island.'),
  H('Players on This Mac'), Grp((players, value('3'))), F('These players always show, except Telegram, which shows songs but not videos. Any other app shows when it says it is playing audio.'),
  H('In the player'), Grp(('Output Button', switch(True)), ('Lyric Band', switch(True))), F('Output Button puts the sound output menu in the player. Lyric Band is the sung line and the next one, under the title.'),
  H('Lyrics'), Grp(('Show Lyrics', switch(False)), ('Word Karaoke', switch(False)), ('Show next line early', seg(('Off', 'Auto', '0.3', '0.5'), 1), 41)),
  F('The island\'s one-line lyric turns to the next line a little before it is sung; Auto gives longer lines more time. Highlight timing does not change.'),
  Grp(('Lyric Delay', slider(.5, '0.00s'))), F('Negative shows lyrics earlier; positive, later.'),
  H('Translation'), Grp(('Translate Lyrics', switch(False)), ('Translate To', popup('Automatic'))), F('Translations stay on this Mac.'),
  H('Online'), Grp(('Look Up Lyrics Online', switch(False))), F('Lyrics stay on this Mac.'),
  H('Local Lyrics Library'), B(push('Open Lyrics Folder'), push('Add Lyrics Folder…'), push('Import LRC…')), B(push('Rescan Local Lyrics')),
  B(push('Clear Imported Lyrics', danger=True)), B(push('Clear Bindings and Timing Corrections', danger=True)),
  H('Connections'), Grp(('Music', '', 48, 'Favorites, no sign-in', app_sq('#FA2D48', 26, 6)), ('Spotify', push('Connect…'), 48, 'Sign in for Liked Songs', app_sq('#1DB954', 26, 6)))]
settings_board('PanelSettingsMusic.dc.html', 'Settings · Music', 1, music,
  'Music takes the app\'s Music, Lyrics and Connections sections in one scroll: what counts as music, the players found on this Mac (their own icons; squares stand in), the player\'s two options, lyrics and their timing, translation, the online lookup (off until chosen: it leaves the Mac), the local library\'s buttons, and one row per service, 48 tall with what is true on its second line. While the reader is down or a player refuses Automation, one group appears above everything and is the only place Settings says a failure. The two Clear buttons ask again in place before deleting.' + TGT)

# ---------------------------------------------------------------- 3 · Lock Screen
def preview(name, bg, sel):
    ring = f'box-shadow: 0 0 0 2px {ACCENT};' if sel else f'box-shadow: inset 0 0 0 0.5px {W(.16)};'
    return f'<span style="display: flex; flex-direction: column; align-items: center; gap: 6px"><span style="width: 80px; height: 52px; border-radius: 7px; {bg}; {ring} position: relative; display: block"><span style="position: absolute; left: 8px; top: 8px; width: 14px; height: 14px; border-radius: 3px; background: {W(.35)}"></span><span style="position: absolute; left: 28px; top: 10px; width: 36px; height: 3px; border-radius: 1.5px; background: {W(.8)}"></span><span style="position: absolute; left: 28px; top: 17px; width: 24px; height: 3px; border-radius: 1.5px; background: {W(.45)}"></span><span style="position: absolute; left: 8px; right: 8px; top: 34px; height: 3px; border-radius: 1.5px; background: {W(.3)}"></span></span><span style="font-size: 12px; font-weight: {600 if sel else 500}; color: {W(.95 if sel else .7)}">{name}</span></span>'
styles = f'<div style="display: flex; justify-content: space-around; padding: 4px">{preview("Automatic", "background: linear-gradient(135deg,#7A3E33,#3B2A4A)", False)}{preview("Clear", "background: linear-gradient(135deg,rgba(255,255,255,0.20),rgba(255,255,255,0.06))", True)}{preview("Solid", "background: #1C1C1E", False)}</div>'
lock = [H('Lock Screen'), Grp(('Show on Lock Screen', switch(True))),
  H('Card Style'), Free(styles, 82), F('Automatic tints the card with the cover and reads the wallpaper behind it. With Reduce Transparency it is Solid.'),
  Grp(('Rest as Banner', switch(True)), ('Card Size', seg(('Compact', 'Standard'), 0), 41)), F('The card waits as a slim banner under the clock; click it to open.')]
settings_board('PanelSettingsLock.dc.html', 'Settings · Lock Screen', 2, lock,
  'One switch, then what the card looks like: three styles as 80 × 52 previews (the selected one ringed in the accent, 2 pt), Rest as Banner and the size. Everything under the first switch is there only while it is on. Defaults: on, Clear, banner on, Compact.' + TGT + ' The app offers a fourth style, Tinted.')
settings_board('PanelSettingsLockOff.dc.html', 'Settings · Lock Screen, off', 2, [H('Lock Screen'), Grp(('Show on Lock Screen', switch(False)))],
  'Show on Lock Screen off: the section is the one switch. Nothing is offered for a card that will not appear.')

# ---------------------------------------------------------------- 4 · Tools
tools = [H('Clipboard'), Grp(('Clipboard History', switch(True)), ('Include Images', switch(True)), ('Keep Pinned Items', switch(False))),
  F('History is kept in memory and empties when Isla quits. Keep Pinned Items saves only your pins, on this Mac.'),
  H('Translate'), Grp(('Translate Online', switch(False))), F('Translations stay on this Mac.'),
  Grp(('Keep History', switch(False)), ('Speak Button', switch(True))), F('History keeps your last 20 translations in memory. Speak reads a translation aloud with the system voice.'),
  B(push('Translation Languages…')),
  H('Screenshots'), Grp(('Save Clipboard Screenshots', switch(False)), ('Show Screen Captures', switch(True))), B(push('Show Screenshots Folder'), push('Clear Screenshots Folder', danger=True))]
settings_board('PanelSettingsTools.dc.html', 'Settings · Tools', 3, tools,
  'Tools holds the three pages that are not music: Clipboard (in the app, under Privacy), Translate and Screenshots (each its own section in the app). With Clipboard History off, a line says copies are not read or kept. Translate Online is off until chosen and its footnote then names which languages go online.' + TGT)

# ---------------------------------------------------------------- 5 · Privacy
privacy = [H('Cover'), Grp(('Cover Clipboard Rows', switch(False)), ('Cover Translate Text', switch(False))),
  F('Covered text shows as moving dots until you click it, and is covered again when the panel closes.'),
  Grp(('Hide from Screen Recording', switch(True))),
  F('Asks macOS to leave Isla out of screenshots, recordings and screen sharing. Some sharing apps may still show it, so cover Clipboard and Translate before you share.')]
settings_board('PanelSettingsPrivacy.dc.html', 'Settings · Privacy', 4, privacy,
  'Privacy keeps what hides Isla\'s contents from other eyes: the two covers and Hide from Screen Recording (on by default). What can leave the Mac (the update check, the lyrics lookup, Translate Online, a Spotify account) is switched in its own section and each says so in its footnote.' + TGT + ' The app\'s Privacy section also holds Clipboard, which moves to Tools.')

# ---------------------------------------------------------------- 6 · About
icon = '<span style="width: 48px; height: 48px; border-radius: 11px; background: linear-gradient(180deg,#2C2C2E,#000); box-shadow: inset 0 0 0 0.5px rgba(255,255,255,0.2); display: flex; align-items: flex-start; justify-content: center; flex: none" aria-label="Isla\'s icon"><span style="width: 22px; height: 7px; border-radius: 0 0 4px 4px; background: #fff; opacity: .9"></span></span>'
head = f'<div style="display: flex; align-items: center; gap: 12px; padding: 0 4px">{icon}<span style="display: flex; flex-direction: column; gap: 2px"><span style="font-size: 16px; font-weight: 600; letter-spacing: -0.2px">Isla</span>{value("Version 0.5.0")}<span style="font-size: 11px; color: {W(FLOOR)}">Nothing but update checks leaves your Mac unasked.</span></span></div>'
def update_card(title, sub, right='', bar=None):
    b = f'<div style="margin-top: 8px; height: 4px; border-radius: 2px; background: {W(.14)}; overflow: hidden"><div style="width: {bar*100:.0f}%; height: 100%; background: {ACCENT}"></div></div>' if bar is not None else ''
    return f'<div style="border-radius: 10px; background: {W(.065)}; padding: 10px"><div style="display: flex; align-items: center; justify-content: space-between; gap: 10px"><span style="display: flex; flex-direction: column; gap: 2px"><span style="font-size: 13px; font-weight: 600">{title}</span>{value(sub)}</span>{right}</div>{b}</div>'
def about(card, btns, foot=None):
    out = [Free(head, 54), Free(card[0], card[1])]
    if btns: out.append(B(*btns))
    if foot: out.append(F(foot))
    out += [Grp(('Check for Updates Automatically', switch(True))), F('Asks GitHub once an hour for the latest version. It sends nothing about you.'),
            Grp(('Copy Diagnostics', G('copy', 14, '#fff', .55)), ('Report a Problem…', G('chevronRight', 12, '#fff', .4)), ('Acknowledgements…', G('chevronRight', 12, '#fff', .4))),
            B(push('Quit Isla'))]
    return out
settings_board('PanelSettingsAbout.dc.html', 'Settings · About', 5, about((update_card('Isla is up to date', 'Isla 0.5.0', G('checkCircle', 18, GREEN)), 56), [push('Check for Updates')]),
  'About: the icon, name and version, the Software Update card with the buttons that fit its state under it at the trailing edge (the way System Settings places Software Update\'s), the automatic check with the one line that says how often GitHub is asked, then diagnostics, a problem report, the licences and Quit. The icon here is a stand-in for the app\'s.' + TGT)
settings_board('PanelSettingsAboutUpdate.dc.html', 'Settings · About, update states', 5,
  [H('Update available'), Free(update_card('Isla 0.5.1', 'Update available · 6.2 MB'), 56), B(push('More Info…'), push('Update Now', primary=True)),
   H('Downloading'), Free(update_card('Downloading Isla 0.5.1…', '3.1 MB of 6.2 MB', bar=.5), 68), B(push('Cancel')),
   H('Installing'), Free(update_card('Installing…', 'Isla 0.5.1', bar=1), 68),
   H('Could not check'), Free(update_card('Isla 0.5.0', 'Could not reach GitHub. Try again later.', G('warning', 16, ORANGE)), 56), B(push('Try Again')),
   H('Could not install'), Free(update_card('The update couldn\'t be installed.', 'The download didn\'t match Isla\'s signature, so it was deleted.', G('warning', 16, ORANGE)), 56), B(push('Try Again'))],
  'The Software Update card in each state it can be in, top to bottom (the panel shows the first). Titles and lines are UpdatePresentation.swift\'s. Update Now is the one solid button; progress is a 4 pt bar in the accent inside the card; a failure says what happened in the card\'s own second line and offers Try Again. Verifying… and Restarting Isla… look like Installing with their own title.' + TGT, side='Every state of the update card')

# ---------------------------------------------------------------- the approval step for Low Power Mode
def dialog():
    return f'''<div style="width: 260px; box-sizing: border-box; padding: 20px 16px 16px; border-radius: 14px; background: #2A2A2C; box-shadow: 0 18px 50px rgba(0,0,0,0.5), inset 0 0 0 0.5px {W(.14)}; display: flex; flex-direction: column; align-items: center; gap: 8px; text-align: center">
<span style="width: 44px; height: 44px; border-radius: 10px; background: {W(.12)}; display: flex; align-items: center; justify-content: center">{G('lock', 22, '#fff', .8)}</span>
<span style="font-size: 13px; font-weight: 700">macOS asks here</span>
<span style="font-size: 11px; line-height: 14px; color: {W(.7)}">The system\'s own dialog for an administrator\'s name and password. Isla does not draw it and never sees the password.</span></div>'''
two = lambda on, dim=False: Grp(('Low Battery Warning', switch(True)), (LPM, f'<span style="opacity: {0.5 if dim else 1}">{switch(on)}</span>'))
NW = 310   # SettingsLayout.narrowFormWidth
steps = [
  ('1 · Off, the default', form([two(False), F('Turning on Low Power Mode from the alert asks for an administrator\'s approval once. Until then the alert opens Battery settings.')])[0], NW, 'The row sits under Low Battery Warning in "The island shows". Its footnote says what switching it on will ask.'),
  ('2 · macOS asks, once', form([two(True, True)])[0] + '<div style="margin-top: 12px; display: flex; justify-content: center">' + dialog() + '</div>', NW, 'Switching it on brings the system\'s own administrator dialog. The switch waits in the on position at half strength until the answer.'),
  ('3 · Approved', form([two(True), F('Approved. A click on the Low Battery alert now turns Low Power Mode on.')])[0], NW, 'The approval is kept, so it is never asked again. Switching the row off removes it.'),
  ('3 · Refused or cancelled', form([two(False), F('Not approved, so the alert opens Battery settings instead. Switch it on to ask again.')])[0], NW, 'The switch returns to off and the line under it says why. Nothing else changes, and nothing asks again unprompted.'),
]
cells = ''
for t, inner, w_, note in steps:
    cells += f'<div style="flex: none; width: {w_}px"><div style="font-size: 13px; font-weight: 600; margin-bottom: 10px">{t}</div><div style="min-height: 132px">{inner}</div><div style="margin-top: 10px; font-size: 12px; line-height: 17px; color: #AEAEB2">{note}</div></div>'
SUB = "A click on the Low Battery alert turns Low Power Mode on, as on the iPhone (decided 2026-12-10: administrator approval once). macOS lets an app change that setting only with an administrator's approval, so Isla asks for it one time, from this row, and never from the alert itself: an alert that is up for five seconds is no place for a password."
BUILD = "To build (owner's choice, 2026-12-10): a one-line sudoers rule, <span style=\"font-family: " + MONO + "\">&lt;user&gt; ALL=(root) NOPASSWD: /usr/bin/pmset -b lowpowermode 1, /usr/bin/pmset -b lowpowermode 0</span>, checked with visudo and installed as /etc/sudoers.d/isla-lowpowermode (root:wheel, 0440) by that one approval; switching the row off removes it the same way. The click runs <span style=\"font-family: " + MONO + "\">sudo -n</span>, which never prompts; when Isla turned the mode on, it turns it off again once the charger is connected (owner's choice, 2026-12-10), and it never touches a mode the owner set himself. The row is listed in spec §17 and the README's Privacy table as a system-wide setting that defaults to off; Isla reads the mode back from the system before it turns the alert yellow. If the rule is missing or fails, the alert falls back to opening Battery settings." + TGT
body = f'''<div style="padding: 40px 48px 36px">{DH('Settings · General', 'Approving Low Power Mode, once', SUB)}
<div style="display: flex; gap: 32px 34px; margin-top: 28px; align-items: flex-start">{cells}</div>
<div style="margin-top: 24px; font-size: 12px; line-height: 17px; color: #AEAEB2; max-width: 1100px">{BUILD}</div></div>'''
page('SettingsLowPowerApproval.dc.html', 'Approving Low Power Mode, once', 1440, 520, body)
print('settings ok')
