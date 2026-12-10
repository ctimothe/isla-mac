# The last step: fit each new board to its measured height, then place everything on its page.
# Run after every other generator (and before b_compare.py, which reads the fitted sizes).
#   heights.json  content heights measured in the real viewer (the artifact emulator); a board
#                 whose generator guessed too short or too tall is corrected from it.
# Pages 4 · Island and 5 · Panel are laid out in rows by theme; page 8 · Motion is new.
import json, os, re
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'project') if os.path.isdir(os.path.join(HERE, '..', 'project')) else '/home/user/isla-canvas/project'
P = lambda f: os.path.join(OUT, f)
for f, h in json.load(open(os.path.join(HERE, 'heights.json'))).items():
    s = open(P(f)).read()
    s = re.sub(r'("width":\d+,"height":)\d+', lambda m: m.group(1) + str(h), s, count=1)
    s = re.sub(r'(width: \d+px; min-height: )\d+px', lambda m: m.group(1) + f'{h}px', s, count=1)
    open(P(f), 'w').write(s)
def size(f):
    w, h = re.search(r'width: (\d+)px; min-height: (\d+)px', open(P(f)).read()).groups()
    return int(w), int(h)
def title(f): return re.search(r'<title>(.*?)</title>', open(P(f)).read()).group(1)
c = json.load(open(P('canvas.json')))
def place(page, rows, x0=0, y0=0, gap=120, col=None, interactive=False):
    y = y0
    for row in rows:
        x = x0; hmax = 0
        for name in row:
            f = name + '.dc.html'; w, h = size(f)
            old = c['boards'].get(f, {})
            c['boards'][f] = {'x': x, 'y': y, 'w': w, 'h': h, 'page': page, 'title': old.get('title') or title(f)}
            if interactive: c['boards'][f]['is_interactive'] = True
            if f not in c['order']: c['order'].append(f)
            x += (col or (w + 80)); hmax = max(hmax, h)
        y += hmax + gap
    return y
if not any(p['id'] == 'motion' for p in c['pages']): c['pages'].append({'id': 'motion', 'name': '8 · Motion'})

# 4 · Island: the rows above the alerts keep their places; alerts and the battery get a row each
place('island', [['IslandResting', 'IslandMusic', 'IslandShelf', 'IslandCharging']], y0=0, col=720)
ALERT_Y = 1410
y = place('island', [
    ['AlertUpdate', 'AlertUpdateDownloading', 'AlertUpdateInstalling', 'AlertUpdateRu', 'AlertNewTrack'],
    ['AlertBatteryLow', 'AlertBatteryLowOpen', 'AlertBatteryLowPower', 'AlertBatteryFull', 'AlertBatteryLowRu'],
], y0=ALERT_Y, col=720)

# 5 · Panel: one row per page of the panel, then Settings
place('panel', [
    ['PanelMusic', 'PanelShelf', 'PanelClipboard', 'PanelTranslate'],
    ['PanelMusicEmpty', 'PanelLyrics', 'PanelLyricsLooking', 'PanelLyricsNone', 'PanelLyricsOff', 'PanelLyricsEditor'],
    ['PanelShelfEmpty', 'PanelDrop', 'PanelWelcome', 'PanelWelcomeRu'],
    ['PanelClipboardEmpty', 'PanelClipboardOff', 'PanelClipboardBlocked', 'PanelClipboardNoResults', 'PanelClipboardConfirm'],
    ['PanelTranslateEmpty', 'PanelTranslateWorking', 'PanelTranslateFailed', 'PanelTranslateNeedsOnline', 'PanelTranslateHistory'],
    ['PanelSettings', 'PanelSettingsMusic', 'PanelSettingsLock', 'PanelSettingsLockOff'],
    ['PanelSettingsTools', 'PanelSettingsPrivacy', 'PanelSettingsAbout', 'PanelSettingsAboutUpdate'],
    ['SettingsLowPowerApproval', 'PanelSettingsRu'],
])   # 760-wide boards land on the page's 840 pitch, Settings boards on 1322
# 8 · Motion: the sheet, then everything that plays
mw, mh = size('MotionSpec.dc.html')
c['boards']['MotionSpec.dc.html'] = {'x': 0, 'y': 0, 'w': mw, 'h': mh, 'page': 'motion', 'title': 'How everything moves'}
if 'MotionSpec.dc.html' not in c['order']: c['order'].append('MotionSpec.dc.html')
PLAY = {'PlayOpenPanel': 'Play · The panel opens and turns', 'PlayCompactMusic': 'Play · Music arrives, then a new track', 'PlayLockCard': 'Play · The lock banner opens into its card',
        'PlayBatteryLow': 'Play · Battery low', 'PlayBatteryFull': 'Play · Full battery'}
place('motion', [['PlayOpenPanel', 'PlayCompactMusic', 'PlayLockCard'], ['PlayBatteryLow', 'PlayBatteryFull']], x0=mw + 120, interactive=True)
for n, t in PLAY.items(): c['boards'][n + '.dc.html']['title'] = t

# no two boards of a page may overlap
by = {}
for f, b in c['boards'].items(): by.setdefault(b['page'], []).append((f, b))
bad = 0
for page, items in by.items():
    for i, (f1, a) in enumerate(items):
        for f2, b in items[i+1:]:
            if a['x'] < b['x'] + b['w'] and b['x'] < a['x'] + a['w'] and a['y'] < b['y'] + b['h'] and b['y'] < a['y'] + a['h']:
                print('OVERLAP', page, f1, f2); bad += 1
missing = [f for f in c['boards'] if not os.path.exists(P(f))]
orphans = sorted(f for f in os.listdir(OUT) if f.endswith('.dc.html') and f not in c['boards'])
json.dump(c, open(P('canvas.json'), 'w'), indent=2, ensure_ascii=False)
print('layout ok', len(c['boards']), 'boards', len(c['pages']), 'pages; overlaps', bad, '; missing', missing, '; unplaced', orphans)
