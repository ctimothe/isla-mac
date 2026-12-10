from build import *

# ---------------- Main (cover) ----------------
pages = [
 ('1', 'Cover', 'What Isla is, how this canvas is kept, the page map.'),
 ('2', 'Tokens', 'Colour (Standard and Increase Contrast), type roles, shape and size, motion. Every value from Theme*.swift and the layout enums.'),
 ('3', 'Components', 'Glyphs drawn by islandcn recipes from Hugeicons, the island outline, controls, rows and cards.'),
 ('4', 'Island', 'The closed island: resting in the notch, compact activities, pop-ups, the bubble, and every alert in each of its states.'),
 ('5', 'Panel', 'The open panel, a row per page: Music and Lyrics, Shelf, Clipboard, Translate with their empty, working and failed states, then all six Settings sections with their whole forms.'),
 ('6', 'Lock screen', 'The banner and the card over the lock screen.'),
 ('7', 'Before and after', 'Each board the design target changed, beside release 0.5.0\'s.'),
 ('8', 'Motion', 'How everything moves: every spring beside Apple\'s presets, and boards that play. Press Play on a board.'),
]
rows = ''.join(f'''<div style="display: flex; gap: 16px; padding: 14px 0; border-top: 1px solid rgba(255,255,255,0.1)">
<div style="width: 28px; font-size: 15px; font-weight: 600; color: #8E8E93">{n}</div>
<div style="width: 150px; font-size: 15px; font-weight: 600">{t}</div>
<div style="flex: 1; font-size: 14px; line-height: 20px; color: #AEAEB2">{d}</div></div>''' for n, t, d in pages)
rules = [
 ('Code is the truth', 'Every number, colour and string on a board comes from Sources/IslaKit at the commit named below. Nothing is typed from memory.'),
 ('One board, one thing', 'Each screen, state or component is its own artboard with its own source file, so it can be opened, played and edited alone.'),
 ('Two modes', 'Colour tokens show Standard and Increase Contrast side by side, the way SystemAppearance switches them live.'),
 ('Docs move with code', 'A change to Theme or a layout updates its board in the same change. A backup of this canvas lives in the repo at docs/design/isla-canvas/.'),
]
rl = ''.join(f'<div style="flex: 1 1 280px; min-width: 0; background: #1C1C1E; border-radius: 14px; padding: 18px"><div style="font-size: 15px; font-weight: 600">{a}</div><div style="margin-top: 6px; font-size: 13px; line-height: 19px; color: #AEAEB2">{b}</div></div>' for a, b in rl) if False else ''
rl = ''.join(f'<div style="flex: 1 1 280px; min-width: 0; background: #1C1C1E; border-radius: 14px; padding: 18px"><div style="font-size: 15px; font-weight: 600">{a}</div><div style="margin-top: 6px; font-size: 13px; line-height: 19px; color: #AEAEB2">{b}</div></div>' for a, b in rules)
# compact music island over the wallpaper as the cover's picture
cw = 185 + 70 + 2*8.67
hero = f'''<div style="position: relative; height: 170px; border-radius: 18px; overflow: hidden; {wallpaper()}">
<div style="position: absolute; left: 0; right: 0; top: 0; height: 38px; background: rgba(0,0,0,0.18)"></div>
<div style="position: absolute; left: calc(50% - {cw/2:.2f}px); top: 0">{island(cw, 38, 8.67, 12.67, label="Isla, compact music island")}
<div style="position: absolute; left: {8.67+17.3:.2f}px; top: 8px; width: 22px; height: 22px; border-radius: 5px; background: rgba(255,255,255,0.14); display: flex; align-items: center; justify-content: center">{G("music", 14, op=0.3)}</div>
<div style="position: absolute; right: {8.67+19.3:.2f}px; top: 10px; width: 18px; height: 18px; display: flex; align-items: center; justify-content: space-between">{''.join(f'<div style="width: 2.2px; height: {h}px; border-radius: 1.1px; background: #fff"></div>' for h in (6,12,16,9,14,7))}</div>
</div></div>'''
body = f'''<div style="padding: 56px 64px; display: flex; flex-direction: column; gap: 32px">
<div style="display: flex; gap: 48px; align-items: flex-start">
<div style="flex: 1">
<div style="font-size: 13px; font-weight: 600; letter-spacing: 0.6px; text-transform: uppercase; color: #8E8E93">Main design canvas</div>
<h1 style="margin: 8px 0 0; font-size: 64px; line-height: 70px; font-weight: 700; letter-spacing: -1.5px">Isla</h1>
<p style="margin: 12px 0 0; font-size: 18px; line-height: 26px; color: #D1D1D6; max-width: 560px">The MacBook notch as an island: one activity at a time, and a click opens a panel with the player, synced lyrics, a file Shelf, clipboard history, translation and Settings.</p>
<p style="margin: 14px 0 0; font-size: 13px; line-height: 19px; color: #8E8E93">Drawn from ctimothe/isla-mac at 27e2e39 (release 0.5.0, 2026-11-15). English and Russian. macOS 15 and later.</p>
</div>
<div style="width: 520px">{hero}</div>
</div>
<div style="display: flex; flex-wrap: wrap; gap: 16px">{rl}</div>
<div>{h2("Pages")}{rows}</div>
</div>'''
print('Main', page('Main.dc.html', 'Isla design canvas', 1440, 960, body))

# ---------------- Colour ----------------
def chip(bg, ic_bg=None, label='', a='', b='', note=''):
    # swatch over the island's black, standard and increase-contrast
    def sw(c): return f'<div style="width: 100px; height: 44px; border-radius: 10px; background: #000; position: relative; overflow: hidden; border: 1px solid rgba(255,255,255,0.08)"><div style="position: absolute; inset: 0; background: {c}"></div></div>'
    return f'''<div style="display: flex; align-items: center; gap: 16px; padding: 10px 0; border-top: 1px solid rgba(255,255,255,0.08)">
<div style="width: 170px"><div style="font-size: 14px; font-weight: 600">{label}</div><div style="margin-top: 2px">{src(note)}</div></div>
{sw(bg)}<div style="width: 70px; font-family: {MONO}; font-size: 12px; color: #D1D1D6">{a}</div>
{sw(ic_bg) if ic_bg else '<div style="width: 102px"></div>'}<div style="width: 70px; font-family: {MONO}; font-size: 12px; color: #D1D1D6">{b}</div></div>'''
def wop(o): return f'rgba(255,255,255,{o})'
ink = [('primary', 1, 1, 'Color.white'), ('secondary', .55, .75, 'Theme.secondary'), ('tertiary', .50, .65, 'Theme.tertiary'), ('quaternary', .30, .50, 'Theme.quaternary')]
fills = [('surface', .16, .28, 'Theme.surface'), ('surfaceHover', .26, .38, 'Theme.surfaceHover'), ('selectedChip', .18, .30, 'Theme.selectedChip'),
         ('hairline', .10, .55, 'Theme.hairline'), ('settingsGroup', .065, .14, 'Theme.settingsGroupFill'), ('clipboardWell', .08, .18, 'Theme.clipboardWell'),
         ('translateCard', .07, .16, 'Theme.translateCardFill'), ('translateCardEdge', .08, .35, 'Theme.translateCardEdge'), ('popUp', .12, .24, 'Theme.popUpFill')]
card = [('cardSecondary', .75, .85, 'Theme.cardSecondary'), ('cardTertiary', .62, .75, 'Theme.cardTertiary'), ('cardFill', .16, .28, 'Theme.cardFill'),
        ('cardTrack', .22, .36, 'Theme.cardTrack'), ('cardHairline', .25, .55, 'Theme.cardHairline')]
def block(title, items):
    head = f'<div style="display: flex; gap: 16px; font-size: 11px; font-weight: 600; color: #8E8E93; text-transform: uppercase; letter-spacing: 0.4px; padding-bottom: 6px"><div style="width: 170px">Token</div><div style="width: 188px">Standard</div><div style="width: 188px">Increase Contrast</div></div>'
    return f'<div>{h2(title)}{head}' + ''.join(chip(wop(a), wop(b), n, f'white {a}', f'white {b}', s) for n, a, b, s in items) + '</div>'
solids = [
 ('accent', hx(255,69,58), 'Theme.accent', 'Recording, the favourite heart'),
 ('danger', hx(255,115,102), 'Theme.danger', 'Destructive text'),
 ('warning', hx(255,159,10), 'Theme.warning', 'Warnings'),
 ('chargingGreen', hx(48,209,88), 'Theme.chargingGreen', 'Contrast: ' + hx(48,219,91)),
 ('lowBatteryRed', hx(255,69,58), 'Theme.lowBatteryRed', 'Contrast: ' + hx(255,105,97)),
 ('islandHover', hx(28,28,30), 'Theme.islandHover', 'Lock card, solid style'),
 ('sheetFill', hx(42,42,44), 'Theme.sheetFill', 'Sheets over the panel'),
 ('syncPillFill', hx(58,58,60), 'Theme.syncPillFill', 'at 0.96'),
 ('findHighlight', hx(255,214,10), 'Theme.findHighlight', 'Text on it ' + hx(29,29,31)),
 ('updateInstallTitle', hx(62,142,247), 'Theme.updateInstallTitle', 'Install title'),
 ('spotifyMark', hx(29,185,84), 'Theme.spotifyMark', 'Ink ' + hx(25,20,20)),
]
sol = ''.join(f'<div style="display: flex; align-items: center; gap: 12px; width: 300px"><div style="width: 44px; height: 44px; border-radius: 10px; background: {c}; border: 1px solid rgba(255,255,255,0.12)"></div><div><div style="font-size: 13px; font-weight: 600">{n} <span style="font-family: {MONO}; font-weight: 400; color: #D1D1D6">{c}</span></div><div style="font-size: 11px; color: #8E8E93; margin-top: 2px">{d}</div></div></div>' for n, c, s, d in solids)
system = ['controlAccentColor: the switch, the recording ring, Update', 'selectedContentBackgroundColor: sidebar selection, Shelf caption', 'labelColor, secondaryLabelColor, separatorColor: Settings text', 'Settings tints: systemGray, systemBlue, systemPink, systemOrange, systemIndigo']
body = f'''<div style="padding: 48px 56px; display: flex; flex-direction: column; gap: 36px">
{header("Tokens · Colour", "Colour", "Isla draws white at set opacities on the island's black. Each token has two values, and SystemAppearance switches to the second live when Increase Contrast is on. Solid colours are few and each has one job.")}
<div style="display: flex; gap: 56px; flex-wrap: wrap">
<div style="flex: 1 1 0; min-width: 0; display: flex; flex-direction: column; gap: 32px">{block("Ink · text and glyphs", ink)}{block("Fills · wells, chips and lines", fills)}</div>
<div style="flex: 1 1 0; min-width: 0; display: flex; flex-direction: column; gap: 32px">{block("Lock card ink and fills", card)}
<div>{h2("Solid colours")}<div style="display: flex; flex-wrap: wrap; gap: 16px 24px">{sol}</div></div>
<div>{h2("From the system, at runtime")}<div style="font-size: 13px; line-height: 21px; color: #AEAEB2">{"<br>".join(system)}</div><div style="margin-top: 8px">{src("Theme+Colour.swift · Theme+Surfaces.swift")}</div></div>
</div></div></div>'''
print('Colour', page('TokensColour.dc.html', 'Colour tokens', 1440, 1246, body))

# ---------------- Type ----------------
roles = [('caption',10,'medium',500),('body',11,'medium',500),('reading',12.5,'medium',500),('subhead',13,'medium',500),('title',16,'semibold',600),('lyric',17,'medium',500),('display',21,'medium',500),('hero',28,'medium',500)]
def trk(s): return 0.07 if s < 12 else 0 if s < 15 else -0.2 if s < 18 else -0.35 if s < 23 else -0.5
tr = ''.join(f'''<div style="display: flex; align-items: baseline; gap: 20px; padding: 14px 0; border-top: 1px solid rgba(255,255,255,0.08)">
<div style="width: 120px; font-size: 14px; font-weight: 600">{n}</div>
<div style="width: 210px; font-family: {MONO}; font-size: 12px; color: #D1D1D6">{s} pt · {wn} · {trk(s):+}</div>
<div style="flex: 1; font-size: {s}px; font-weight: {w}; letter-spacing: {trk(s)}px">The island opens into the player — Остров открывает плеер</div></div>''' for n, s, wn, w in roles)
named = [('Header title', '13 semibold', 'SurfaceHeaderLayout'), ('Player title / artist', '16 / 14, white 0.80 / 0.50', 'PlayerLayout'),
 ('Stage lyric', '22 bold, line 28, pitch 38', 'LyricsStage.Metrics.stage'), ('Lyric translation', '13 regular', 'PlayerLayout.translationStyle'),
 ('Translate text', '15, line height 1.35', 'TranslateLayout'), ('Shelf name / info', '12 on 14 / 11 on 13', 'ShelfLayout'),
 ('HUD pop-up text', '13', 'HUD layout'), ('Compact charging', '14 at 0.88', 'CompactIslandLayout')]
nm = ''.join(f'<div style="display: flex; gap: 16px; padding: 9px 0; border-top: 1px solid rgba(255,255,255,0.08); font-size: 13px"><div style="width: 170px; font-weight: 600">{a}</div><div style="width: 210px; color: #D1D1D6">{b}</div><div>{src(c)}</div></div>' for a, b, c in named)
track = ''.join(f'<div style="display: flex; gap: 16px; padding: 8px 0; border-top: 1px solid rgba(255,255,255,0.08); font-size: 13px"><div style="width: 120px">{a}</div><div style="font-family: {MONO}; color: #D1D1D6">{b}</div></div>' for a, b in [('under 12 pt','+0.07'),('12 to 15','0'),('15 to 18','−0.2'),('18 to 23','−0.35'),('23 and over','−0.5')])
body = f'''<div style="padding: 48px 56px; display: flex; flex-direction: column; gap: 32px">
{header("Tokens · Type", "Type", "The system font (SF Pro) at eight roles. Medium is the default weight and Title is semibold. SwiftUI does not track fixed sizes, so Theme.tracking(forSize:) sets it by size. Samples show English and Russian, the two shipped languages.")}
<div>{h2("Roles · Theme.TypeRole")}{tr}</div>
<div style="display: flex; gap: 56px; flex-wrap: wrap">
<div style="flex: 1 1 620px">{h2("Named sizes outside the roles")}{nm}</div>
<div style="flex: 0 1 360px">{h2("Tracking by size")}{track}<div style="margin-top: 10px">{src("Theme+Type.swift · tracking(forSize:)")}</div></div>
</div></div>'''
print('Type', page('TokensType.dc.html', 'Type tokens', 1440, 1060, body))
