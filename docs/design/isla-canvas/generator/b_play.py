# Playable boards: the battery alerts in motion. Press Play on the canvas.
# The layout is Isla's own (the box under the notch, as the static alert boards draw it). The motion
# follows the iPhone's island and Apple's Live Activities guidance: the extending transition with
# its small overshoot, content that comes into focus, two rings leaving the battery like a radar
# pulse (iOS 26), red to yellow when Low Power Mode goes on, and nothing animating past 2 s.
# AmbientActivity.batteryHold (5 s) is the code's. All of the motion is a design target.
from build import *
SPRING = 'cubic-bezier(0.3, 1.3, 0.5, 1)'  # the extending transition, with the system's small overshoot
CSS = f'''
.desk{{position:relative;width:640px;height:230px;overflow:hidden;background:linear-gradient(180deg,{WALL[0]} 0%,{WALL[1]} 55%,{WALL[2]} 100%)}}
.bar{{position:absolute;left:0;right:0;top:0;height:38px;background:rgba(0,0,0,0.22)}}
.isl{{--t:TINT;position:absolute;top:0;left:50%;width:185px;height:38px;margin-left:-92.5px;background:#000;border-radius:0 0 12.67px 12.67px;cursor:pointer;
  transition:width .5s {SPRING},height .5s {SPRING},margin-left .5s {SPRING},border-radius .5s {SPRING},filter .4s}}
.isl:active{{transform:scale(.985);transform-origin:50% 0}}
.isl.open{{width:BWpx;height:BHpx;margin-left:-HALFpx;border-radius:0 0 36px 36px;filter:drop-shadow(0 6px 14px rgba(0,0,0,0.22))}}
.isl.lpm{{--t:255,214,10}}
.sh{{position:absolute;top:0;width:TRpx;height:TRpx;opacity:0;transition:opacity .3s}}
.sh.l{{left:-TRpx;background:radial-gradient(circle at 0 100%,transparent TRINpx,#000 TRpx)}}
.sh.r{{right:-TRpx;background:radial-gradient(circle at 100% 100%,transparent TRINpx,#000 TRpx)}}
.open .sh{{opacity:1}}
.clip{{position:absolute;inset:0;overflow:hidden;border-radius:inherit}}
.content{{position:absolute;left:0;top:0;width:BWpx;height:BHpx;opacity:0;filter:blur(6px);transform:scale(.96);transform-origin:50% 0;transition:opacity .18s,filter .2s,transform .2s}}
.open .content{{opacity:1;filter:blur(0);transform:scale(1);transition:opacity .25s .14s,filter .3s .14s,transform .4s {SPRING} .14s}}
.ttl{{position:absolute;white-space:nowrap;font-size:14px;line-height:1;font-weight:600;color:rgba(255,255,255,0.86)}}
.pct{{font-size:13px;font-weight:400;font-variant-numeric:tabular-nums;margin-left:8px;color:rgb(var(--t));transition:color .35s}}
.adv{{position:absolute;font-size:11px;line-height:13px;font-weight:500;color:rgba(255,255,255,0.55)}}
.cap{{position:absolute;border-radius:999px;background:rgba(var(--t),0.20);transition:background-color .35s}}
.body{{position:absolute;border-radius:10px;background:rgba(var(--t),BOP);transition:background-color .35s}}
.nub{{position:absolute;border-radius:1.5px;background:rgba(var(--t),BOP);transition:background-color .35s}}
.lvl{{position:absolute;border-radius:4px;width:0;background:linear-gradient(90deg,rgba(var(--t),0.82),rgb(var(--t)));transition:width .25s}}
.open .lvl{{width:LVLpx;transition:width .6s cubic-bezier(0.2,0.8,0.2,1) .35s}}
.ring{{position:absolute;width:24px;height:24px;border-radius:50%;border:1.5px solid rgb(var(--t));opacity:0;pointer-events:none}}
XCSSX
.ctl{{display:flex;align-items:center;gap:12px;padding:12px 20px 0}}
.btn{{height:28px;padding:0 14px;border:0;border-radius:14px;background:rgba(255,255,255,0.14);color:#fff;font:600 12px/28px inherit;font-family:inherit;cursor:pointer}}
.btn:active{{transform:scale(.97)}}
.hint{{font-size:12px;color:#AEAEB2}}
@media (prefers-reduced-motion: reduce){{.isl,.content,.lvl,.sh{{transition-duration:.01s!important;transition-delay:0s!important}}.open .ring{{animation:none!important}}}}
'''
def css(tint, bw, bh, tr, bop, lvl, extra):
    return (CSS.replace('TINT', tint).replace('BW', str(bw)).replace('BH', str(bh)).replace('HALF', str(bw/2))
            .replace('TRIN', str(tr-0.5)).replace('TR', str(tr)).replace('BOP', str(bop)).replace('LVL', str(lvl)).replace('XCSSX', extra))
LOGIC = '''class Component extends DCLogic {
  constructor(props) { super(props); this.state = { open: false, lpm: false, pct: START }; this.timers = []; }
  componentDidMount() { this.play(); }
  componentWillUnmount() { this.clear(); }
  clear() { this.timers.forEach(clearTimeout); this.timers = []; }
  later(ms, fn) { this.timers.push(setTimeout(fn, ms)); }
  play() {
    this.clear();
    this.setState({ open: false, lpm: false, pct: START });
    this.later(500, () => this.setState({ open: true }));
    COUNT
    this.later(500 + HOLD, () => this.setState({ open: false }));
  }
  press() {
    if (!this.state.open) { this.play(); return; }
    PRESS
  }
  renderVals() {
    const s = this.state;
    return { cls: 'isl' + (s.open ? ' open' : '') + (s.lpm ? ' lpm' : ''), pct: s.pct + '%', lpm: s.lpm, notLpm: !s.lpm,
             play: () => this.play(), press: () => this.press() };
  }
}'''
def make(fname, title, bw, bh, tr, tint, bop, lvl, extra_css, content, logic, hint, caption, h):
    body = f'''<div class="desk"><div class="bar"></div>
<div class="{{{{cls}}}}" onClick="{{{{press}}}}" role="button" aria-label="{title}"><div class="sh l"></div><div class="sh r"></div>
<div class="clip"><div class="content">{content}</div></div></div></div>
<div class="ctl"><button type="button" class="btn" onClick="{{{{play}}}}">Replay</button><span class="hint">{hint}</span></div>
<div style="padding: 12px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">{caption}</div>'''
    page(fname, title, 640, h, body, extra_css=css(tint, bw, bh, tr, bop, lvl, extra_css))
    p = OUT + fname; s = open(p).read()
    a = s.index('class Component extends DCLogic'); b = s.index('</script>', a)
    open(p, 'w').write(s[:a] + logic + '\n' + s[b:])

# Battery Low on Medium: body 288 x 120 between 24 pt shoulders
low = '''<div class="ttl" style="left: 21px; top: 48.4px">Battery Low<span class="pct">18%</span></div>
<sc-if value="{{notLpm}}" hint-placeholder-val="{{true}}"><div class="adv" style="left: 21px; top: 65.9px; width: 164px">Click to turn on Low Power Mode.</div></sc-if>
<sc-if value="{{lpm}}" hint-placeholder-val="{{false}}"><div class="adv" style="left: 21px; top: 65.9px; width: 164px">Low Power Mode is on.</div></sc-if>
<div style="position: absolute; left: 197.2px; top: 50.4px; width: 70px; height: 40px"><div class="cap" style="inset: 0"></div><div class="body" style="left: 9.6px; top: 8.5px; width: 40px; height: 23px"></div><div class="nub" style="left: 52.1px; top: 16.25px; width: 2.5px; height: 7.5px"></div><div class="lvl" style="left: 15.8px; top: 13px; height: 14px"></div><div class="ring" style="left: 17.6px; top: 8px"></div><div class="ring two" style="left: 17.6px; top: 8px"></div></div>'''
make('PlayBatteryLow.dc.html', 'Battery low, in motion', 288, 120, 24, '255,69,58', 0.45, 8,
  '@keyframes radar{0%{transform:scale(.7);opacity:.8}100%{transform:scale(2.9);opacity:0}}\n.open .ring{animation:radar .9s ease-out .55s 1 both}\n.open .ring.two{animation-delay:1s}\n.open.lpm .ring{animation:none}',
  low,
  LOGIC.replace('START', '18').replace('COUNT', '').replace('HOLD', '5000').replace('PRESS', 'if (this.state.lpm) return;\n    this.clear();\n    this.setState({ lpm: true });\n    this.later(2200, () => this.setState({ open: false }));'),
  'Click the alert to turn on Low Power Mode. Click the notch to play again.',
  'Isla\'s own alert, moving the way the iPhone\'s island does. It extends from the notch with the system\'s small overshoot, the words come into focus, the level settles at 18 % and two red rings leave the battery like a radar pulse, all inside 2 s; then it rests, and folds back after 5 s. A click turns on Low Power Mode: red turns to yellow, the line changes and the alert leaves after 2.2 s. Design target, ahead of release 0.5.0, which has a critically damped spring, a level that blinks once a second and no click. Whether a Mac app may switch Low Power Mode without an admin password is not settled; if it may not, the click opens Battery settings.', 420)

# Full Battery on Small: body 270 x 108 between 18 pt shoulders
full = '''<div class="ttl" style="left: 22px; top: 52.6px">Full Battery<span class="pct">{{pct}}</span></div>
<div class="adv" style="left: 22px; top: 70.1px; width: 150px">You can unplug the charger.</div>
<div class="ind" style="position: absolute; left: 178.5px; top: 45.5px; width: 75px; height: 45px"><div class="cap" style="inset: 0"></div><div class="body" style="left: 13px; top: 10.5px; width: 44px; height: 24px"></div><div class="nub" style="left: 59px; top: 18.5px; width: 3px; height: 8px"></div><div class="lvl" style="left: 18px; top: 15.5px; height: 14px"></div></div>'''
make('PlayBatteryFull.dc.html', 'Full battery, in motion', 270, 108, 18, '48,209,88', 0.40, 34,
  '',
  full,
  LOGIC.replace('START', '100').replace('COUNT', '').replace('HOLD', '5000').replace('PRESS', 'this.setState({ open: false }); this.clear();'),
  'Click the alert to dismiss it. Click the notch to play again.',
  'Isla\'s own alert, moving the way the iPhone\'s island does. It extends from the notch with the system\'s small overshoot, the words come into focus and the level runs up to full in green once; then it rests, and folds back after 5 s. No count and no glow: the iPhone\'s charging alert has neither. Design target, ahead of release 0.5.0, which has a critically damped spring and the level drawn full from the start.', 400)
print('play ok')

# Both boards sit under the alerts on page 4 and carry is_interactive, which gives them a Play button.
import json as _json
_cp = OUT + 'canvas.json'; _c = _json.load(open(_cp))
for _f, _x, _h, _t in (('PlayBatteryLow.dc.html', 0, 420, 'Play · Battery low'), ('PlayBatteryFull.dc.html', 720, 400, 'Play · Full battery')):
    _c['boards'][_f] = {'x': _x, 'y': 1860, 'w': 640, 'h': _h, 'page': 'island', 'title': _t, 'is_interactive': True}
    if _f not in _c['order']: _c['order'].append(_f)
_json.dump(_c, open(_cp, 'w'), ensure_ascii=False, indent=2)
