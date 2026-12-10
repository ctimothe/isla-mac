# Playable boards: the battery alerts in motion. Press Play on the canvas.
# The shape is Isla's own (the box under the notch). What moves follows the iPhone's island, value
# by value, from docs/…/research "Apple island battery alert motion" (2026-12-10):
#  - MEASURED from 60 fps iOS 26 footage: the pill's proportions and colours, the pulse (one ring
#    every 2.0 s, born as the level bar's outline, a circle by 1.18 s, final radius 1.36 x the
#    bar's height; the bar flashing to #FE979F), and the Low Power Mode change (0.5 s to #FDBD38).
#  - APPLE-PUBLISHED: the wording pattern ("20% Battery" / "Tap to turn on Low Power Mode"), text
#    at medium weight or heavier, and the spring presets: .snappy (duration 0.5, bounce 0.15) to
#    extend, .smooth (duration 0.5, bounce 0) to fold. Apple says the presets are "based on spring
#    values that are used in iOS"; the island's own spring is not published.
#  - ISLA'S CODE: the 5 s hold (AmbientActivity.batteryHold) and the box sizes.
# All of it is a design target, ahead of release 0.5.0.
import math
from build import *
def spring_linear(duration, bounce, span=0.9, n=45):
    # SwiftUI's Spring(duration:bounce:) at mass 1: stiffness (2pi/d)^2, damping 4pi(1-bounce)/d
    w = 2*math.pi/duration; z = 1 - bounce; pts = []
    for i in range(n+1):
        t = span*i/n
        if z < 1:
            wd = w*math.sqrt(1 - z*z); x = 1 - math.exp(-z*w*t)*(math.cos(wd*t) + z*w/wd*math.sin(wd*t))
        else:
            x = 1 - math.exp(-w*t)*(1 + w*t)
        pts.append(f'{x:.4f}')
    pts[-1] = '1'
    return f'linear({", ".join(pts)})', span
SNAPPY, T_OPEN = spring_linear(0.5, 0.15)
SMOOTH, T_CLOSE = spring_linear(0.5, 0.0)

# The pill, from the footage, scaled to Isla's 40 pt indicator height: 1386 x 917 px -> 60.4 x 40
K = 40/917
PW, PH = 1386*K, 40
BW, BH = 704*K, 366*K                 # battery body
NW, NG = 41*K, 34*K                   # nub and its gap
BX = (PW - (BW + NG + NW))/2; BY = (PH - BH)/2
LW, LH = 120*K, 264*K                 # level bar; LH is the build sheet's H
LX, LY = BX + 60*K, BY + 52*K
CX, CY = LX + LW/2, LY + LH/2         # the ring's centre
RING = [(0, .33, .58), (6, .41, .67), (13, .53, .77), (22, .69, .88), (33, .88, 1.00), (45.5, 1.07, 1.13), (59, 1.24, 1.24), (66.5, 1.31, 1.29), (75, 1.36, 1.36), (100, 1.36, 1.36)]
OPAC = {0: 0, 16: 1, 34.5: 1, 41.5: .65, 46: .5, 54: .3, 66.5: .15, 75: .05, 89: 0, 100: 0}
def ring_kf():
    stops = sorted(set([p for p, _, _ in RING]) | set(OPAC))
    def lerp(table, p):
        ks = sorted(table)
        for a, b in zip(ks, ks[1:]):
            if a <= p <= b: return table[a] + (table[b]-table[a])*(p-a)/(b-a)
        return table[ks[-1]]
    hw = {p: a for p, a, _ in RING}; hh = {p: b for p, _, b in RING}
    out = []
    for p in stops:
        w2, h2 = lerp(hw, p)*LH*2, lerp(hh, p)*LH*2
        stroke = (0.064 + (0.114-0.064)*min(p, 75)/75)*LH
        rad = 28 + 22*min(p, 59)/59    # the bar's rounded outline at birth, a circle from 1.18 s
        out.append(f'{p}%{{width:{w2:.2f}px;height:{h2:.2f}px;margin:{-h2/2:.2f}px 0 0 {-w2/2:.2f}px;border-width:{stroke:.2f}px;border-radius:{rad:.0f}%;opacity:{lerp(OPAC, p):.2f}}}')
    return '@keyframes ring{' + ''.join(out) + '}'
def kf(name, prop, stops, total):
    return f'@keyframes {name}{{' + ''.join(f'{100*t/total:.1f}%{{{prop}:{c}}}' for t, c in stops) + '}'
CSS = f'''
.desk{{position:relative;width:640px;height:230px;overflow:hidden;background:linear-gradient(180deg,{WALL[0]} 0%,{WALL[1]} 55%,{WALL[2]} 100%)}}
.bar{{position:absolute;left:0;right:0;top:0;height:38px;background:rgba(0,0,0,0.22)}}
.isl{{position:absolute;top:0;left:50%;width:185px;height:38px;margin-left:-92.5px;background:#000;border-radius:0 0 12.67px 12.67px;cursor:pointer;
  transition:width {T_CLOSE}s {SMOOTH},height {T_CLOSE}s {SMOOTH},margin-left {T_CLOSE}s {SMOOTH},border-radius {T_CLOSE}s {SMOOTH},filter .4s}}
.isl.open{{width:BWpx;height:BHpx;margin-left:-HALFpx;border-radius:0 0 36px 36px;filter:drop-shadow(0 6px 14px rgba(0,0,0,0.22));
  transition:width {T_OPEN}s {SNAPPY},height {T_OPEN}s {SNAPPY},margin-left {T_OPEN}s {SNAPPY},border-radius {T_OPEN}s {SNAPPY},filter .4s}}
.sh{{position:absolute;top:0;width:TRpx;height:TRpx;opacity:0;transition:opacity .3s}}
.sh.l{{left:-TRpx;background:radial-gradient(circle at 0 100%,transparent TRINpx,#000 TRpx)}}
.sh.r{{right:-TRpx;background:radial-gradient(circle at 100% 100%,transparent TRINpx,#000 TRpx)}}
.open .sh{{opacity:1}}
.clip{{position:absolute;inset:0;overflow:hidden;border-radius:inherit}}
.content{{position:absolute;left:0;top:0;width:BWpx;height:BHpx;opacity:0;filter:blur(6px);transition:opacity .15s,filter .15s}}
.open .content{{opacity:1;filter:blur(0);transition:opacity .25s .14s,filter .3s .14s}}
.ttl{{position:absolute;white-space:nowrap;font-size:14px;line-height:1;font-weight:600;color:rgba(255,255,255,0.86)}}
.adv{{position:absolute;font-size:11px;line-height:13px;font-weight:500;color:rgba(255,255,255,0.55)}}
.pill{{position:absolute;width:{PW:.2f}px;height:{PH}px;border-radius:{PH/2}px;overflow:hidden;background:PILL}}
.body{{position:absolute;left:{BX:.2f}px;top:{BY:.2f}px;width:{BW:.2f}px;height:{BH:.2f}px;border-radius:{BH*0.34:.2f}px;background:BODY}}
.nub{{position:absolute;left:{BX+BW+NG:.2f}px;top:{PH/2-BH*0.19:.2f}px;width:{NW:.2f}px;height:{BH*0.38:.2f}px;border-radius:{NW/2:.2f}px;background:NUB}}
.lvl{{position:absolute;left:{LX:.2f}px;top:{LY:.2f}px;width:LVWpx;height:{LH:.2f}px;border-radius:{LW*0.42:.2f}px;background:LEVEL;transform-origin:0 50%}}
.ring{{position:absolute;left:{CX:.2f}px;top:{CY:.2f}px;box-sizing:border-box;border:1px solid #FF4450;opacity:0;pointer-events:none}}
XCSSX
.ctl{{display:flex;align-items:center;gap:12px;padding:12px 20px 0}}
.btn{{height:28px;padding:0 14px;border:0;border-radius:14px;background:rgba(255,255,255,0.14);color:#fff;font:600 12px/28px inherit;font-family:inherit;cursor:pointer}}
.btn:active{{transform:scale(.97)}}
.hint{{font-size:12px;color:#AEAEB2}}
@media (prefers-reduced-motion: reduce){{.isl,.isl.open,.content{{transition:opacity .2s!important}}.open .ring,.open .lvl{{animation:none!important}}}}
'''
def css(bw, bh, tr, pill, body, nub, level, lvw, extra):
    return (CSS.replace('BWpx', f'{bw}px').replace('BHpx', f'{bh}px').replace('HALF', str(bw/2))
            .replace('TRIN', str(tr-0.5)).replace('TR', str(tr)).replace('PILL', pill).replace('BODY', body).replace('NUB', nub)
            .replace('LEVEL', level).replace('LVW', f'{lvw:.2f}').replace('XCSSX', extra))
LOGIC = '''class Component extends DCLogic {
  constructor(props) { super(props); this.state = { open: false, lpm: false }; this.timers = []; }
  componentDidMount() { this.play(); }
  componentWillUnmount() { this.clear(); }
  clear() { this.timers.forEach(clearTimeout); this.timers = []; }
  later(ms, fn) { this.timers.push(setTimeout(fn, ms)); }
  play() {
    this.clear();
    this.setState({ open: false, lpm: false });
    this.later(500, () => this.setState({ open: true }));
    this.later(500 + HOLD, () => this.setState({ open: false }));
  }
  press() {
    if (!this.state.open) { this.play(); return; }
    PRESS
  }
  renderVals() {
    const s = this.state;
    return { cls: 'isl' + (s.open ? ' open' : '') + (s.lpm ? ' lpm' : ''), lpm: s.lpm, notLpm: !s.lpm,
             play: () => this.play(), press: () => this.press() };
  }
}'''
PILL_HTML = '<div class="pill" style="left: {x:.2f}px; top: {y:.2f}px"><div class="body"></div><div class="nub"></div><div class="lvl"></div>{ring}</div>'
def make(fname, title, bw, bh, tr, colours, lvw, extra_css, content, logic, hint, caption, h):
    body = f'''<div class="desk"><div class="bar"></div>
<div class="{{{{cls}}}}" onClick="{{{{press}}}}" role="button" aria-label="{title}"><div class="sh l"></div><div class="sh r"></div>
<div class="clip"><div class="content">{content}</div></div></div></div>
<div class="ctl"><button type="button" class="btn" onClick="{{{{play}}}}">Replay</button><span class="hint">{hint}</span></div>
<div style="padding: 12px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">{caption}</div>'''
    page(fname, title, 640, h, body, extra_css=css(bw, bh, tr, *colours, lvw, extra_css))
    p = OUT + fname; s = open(p).read()
    a = s.index('class Component extends DCLogic'); b = s.index('</script>', a)
    open(p, 'w').write(s[:a] + logic + '\n' + s[b:])

# Battery Low on Medium: body 288 x 120 between 24 pt shoulders
PX = 288 - 21 - PW
low = f'''<div class="ttl" style="left: 21px; top: 48.4px">18% Battery</div>
<sc-if value="{{{{notLpm}}}}" hint-placeholder-val="{{{{true}}}}"><div class="adv" style="left: 21px; top: 65.9px; width: {PX-12-21:.0f}px">Click to turn on Low Power Mode</div></sc-if>
<sc-if value="{{{{lpm}}}}" hint-placeholder-val="{{{{false}}}}"><div class="adv" style="left: 21px; top: 65.9px; width: {PX-12-21:.0f}px">Low Power Mode is on</div></sc-if>
''' + PILL_HTML.format(x=PX, y=50.4, ring='<div class="ring"></div>')
low_css = '\n'.join([
  ring_kf(),
  kf('flash', 'background-color', [(0, '#FF4450'), (.28, '#FE979F'), (.82, '#FE979F'), (1.03, '#FF848C'), (1.33, '#FF666E'), (1.56, '#FF535D'), (1.84, '#FF4450'), (2, '#FF4450')], 2),
  '.open .ring{animation:ring 2s linear .7s infinite}',
  '.open .lvl{animation:flash 2s linear .7s infinite}',
  kf('lpmPill', 'background-color', [(0, '#2D0F0F'), (.03, '#4E1916'), (.07, '#792C21'), (.11, '#AD4E2B'), (.16, '#D37234'), (.21, '#E98F38'), (.28, '#F5A639'), (.35, '#FEB53B'), (.5, '#FDBD38')], .5),
  kf('lpmBar', 'background-color', [(0, '#FF4450'), (.07, '#FF5F52'), (.11, '#FE6F4C'), (.16, '#FE8445'), (.21, '#FF9742'), (.26, '#FEA33D'), (.32, '#FEB03E'), (.44, '#FFB93A'), (.5, '#FDBD3A')], .5),
  kf('lpmBody', 'background-color', [(0, '#861F25'), (.07, '#5F181D'), (.14, '#360E11'), (.22, '#1B0608'), (.4, '#000000')], .4),
  '.lpm .pill{animation:lpmPill .5s linear both}',
  '.open.lpm .lvl,.lpm .lvl{animation:lpmBar .5s linear both;transform:scale(1.19,.95);transition:transform .4s ease-out}',
  '.lpm .body{background-image:none;animation:lpmBody .4s linear both;transform:scaleY(1.03);transition:transform .4s ease-out}',
  '.lpm .nub{animation:lpmBody .4s linear both}',
  '.open.lpm .ring,.lpm .ring{animation:none;opacity:0}',
])
make('PlayBatteryLow.dc.html', 'Battery low, in motion', 288, 120, 24, ('#2D0F0F', 'linear-gradient(90deg,#861F25,#7B1D23)', '#791B21', '#FF4450'), LW, low_css, low,
  LOGIC.replace('HOLD', '5000').replace('PRESS', 'if (this.state.lpm) return;\n    this.clear();\n    this.setState({ lpm: true });\n    this.later(2600, () => this.setState({ open: false }));'),
  'Click the alert to turn on Low Power Mode. Click the notch to play again.',
  'Isla\'s shape, the iPhone\'s motion. Measured from iOS 26 footage: the pill (1.51 : 1, #2D0F0F, body #861F25, bar #FF4450); one ring every 2.0 s, born as the bar\'s outline, a circle by 1.18 s, 1.36 bar-heights in radius, fading by 1.78 s while the bar flashes to #FE979F; and the change to Low Power Mode, 0.5 s to #FDBD38 with the battery gone black and no more rings. Apple-published: the wording ("20% Battery", "Tap to turn on Low Power Mode") and the springs, .snappy (0.5 s, bounce 0.15) out and .smooth back. Not known from Apple: how its island grows, how long it stays (5 s here is Isla\'s) and what the words do after the click. Design target, ahead of release 0.5.0. On a Mac the click cannot switch Low Power Mode silently: it needs an administrator once, or it opens Battery settings.', 440)

# Full Battery on Small: body 270 x 108 between 18 pt shoulders. The iPhone has no alert for a full
# battery, so the measured pill is recoloured with Apple's published system green (48, 209, 88, dark)
# at the red pill's ratios: the pill about 18 % over black, the body about 52 %.
PXF = 270 - 22 - PW
full = f'''<div class="ttl" style="left: 22px; top: 44.6px">100% Battery</div>
<div class="adv" style="left: 22px; top: 62.1px; width: {PXF-12-22:.0f}px">You can unplug the charger</div>
''' + PILL_HTML.format(x=PXF, y=44.5, ring='')
make('PlayBatteryFull.dc.html', 'Full battery, in motion', 270, 108, 18, ('#09260F', '#196D2E', '#196D2E', '#30D158'), BW - 2*60*K, '', full,
  LOGIC.replace('HOLD', '5000').replace('PRESS', 'this.clear(); this.setState({ open: false });'),
  'Click the alert to dismiss it. Click the notch to play again.',
  'The iPhone has no alert for a full battery, so nothing here is measured from one. It borrows the Low Battery alert\'s pill, at the same proportions, in Apple\'s published system green (48, 209, 88) with the level full, and the same published springs: .snappy (0.5 s, bounce 0.15) out, .smooth back. No ring: the pulse is the low alert\'s alone. It folds back after 5 s, Isla\'s own hold. Design target, ahead of release 0.5.0.', 400)
print('play ok')

# Both boards sit under the alerts on page 4 and carry is_interactive, which gives them a Play button.
import json as _json
_cp = OUT + 'canvas.json'; _c = _json.load(open(_cp))
for _f, _x, _h, _t in (('PlayBatteryLow.dc.html', 0, 440, 'Play · Battery low'), ('PlayBatteryFull.dc.html', 720, 400, 'Play · Full battery')):
    _c['boards'][_f] = {'x': _x, 'y': 1860, 'w': 640, 'h': _h, 'page': 'island', 'title': _t, 'is_interactive': True}
    if _f not in _c['order']: _c['order'].append(_f)
_json.dump(_c, open(_cp, 'w'), ensure_ascii=False, indent=2)
