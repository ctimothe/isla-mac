# The "Before and after" page: each board the design target changed, beside release 0.5.0's.
# before/ holds the boards as they stood at 0.5.0; the After boards are copies of the live ones,
# made here so they cannot drift. Run after b_more.py. Delete a pair when its change ships.
import json, os, re, shutil
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'project') if os.path.isdir(os.path.join(HERE, '..', 'project')) else '/home/user/isla-canvas/project'
PAIRS = [  # (before file, after file, name)
 ('IslandHeadphones', 'IslandHeadphones', 'Headphones connected'), ('LiveTimerDone', 'LiveTimerDone', 'Timer done'),
 ('AlertUpdate', 'AlertUpdate', 'Update ready'), ('AlertBatteryLow', 'AlertBatteryLow', 'Battery low'),
 ('AlertBatteryFull', 'AlertBatteryFull', 'Full battery'), ('PanelMusic', 'PanelMusic', 'Music'),
 ('PanelWelcome', 'PanelWelcome', 'Welcome'), ('PanelShelfEmpty', 'PanelShelfEmpty', 'Shelf, empty'),
 ('PanelClipboardEmpty', 'PanelClipboardEmpty', 'Clipboard, empty'), ('PanelLyricsEditor', 'PanelLyricsEditor', 'Lyrics editor'),
 ('PanelSettings', 'PanelSettings', 'Settings'), ('LockCard', 'LockCard', 'Lock card, Standard'),
 ('LockCardTinted', 'LockCardAutomatic', 'Lock card: Tinted folds into Automatic'),
 ('IslandCharging', 'IslandCharging', 'Charger connected'),
]
def size(path):
    w, h = re.search(r'width: (\d+)px; min-height: (\d+)px', open(path).read()).groups()
    return int(w), int(h)
c = json.load(open(os.path.join(OUT, 'canvas.json')))
for f in [f for f in c['boards'] if f.startswith(('Before', 'After'))]:
    del c['boards'][f]; c['order'].remove(f)
if not any(p['id'] == 'compare' for p in c['pages']): c['pages'].append({'id': 'compare', 'name': '7 · Before and after'})
y = 0
for b, a, name in PAIRS:
    bf, af = f'Before{b}.dc.html', f'After{a}.dc.html'
    shutil.copyfile(os.path.join(HERE, 'before', b + '.dc.html'), os.path.join(OUT, bf))
    shutil.copyfile(os.path.join(OUT, a + '.dc.html'), os.path.join(OUT, af))
    (bw, bh), (aw, ah) = size(os.path.join(OUT, bf)), size(os.path.join(OUT, af))
    c['boards'][bf] = {'x': 0, 'y': y, 'w': bw, 'h': bh, 'page': 'compare', 'title': f'Before (0.5.0) · {name}'}
    c['boards'][af] = {'x': 840, 'y': y, 'w': aw, 'h': ah, 'page': 'compare', 'title': f'After · {name}'}
    c['order'] += [bf, af]
    y += max(bh, ah) + 120
json.dump(c, open(os.path.join(OUT, 'canvas.json'), 'w'), indent=2, ensure_ascii=False)
print('compare ok', len(c['boards']))
