# Playable boards: the battery alerts in motion, drawn the way the iPhone's island shows them.
# Layout: the island's own Charging activity (spec §19.4): the notch plus
# NotchMetrics.compactChargingExtension (180) at the notch's height, words in the left wing at 14 /
# medium / 0.88, the level and IslandBattery (28 x 16 at radius 6, cap 2 x 6) in the right.
# Apple's Live Activities guidance is the rulebook: one glanceable line, medium weight or heavier,
# content snug against the camera housing, both wings balanced, opaque black, no animation past 2 s,
# one tap target. Design target: the app shows these two alerts as a box under the notch today.
from build import *
BOUNCE = 'cubic-bezier(0.3, 1.3, 0.5, 1)'   # the extending transition, with the system's small overshoot
W_ = 365                                      # 185 + 180
CSS = f'''
.desk{{position:relative;width:640px;height:150px;overflow:hidden;background:linear-gradient(180deg,{WALL[0]} 0%,{WALL[1]} 55%,{WALL[2]} 100%)}}
.bar{{position:absolute;left:0;right:0;top:0;height:38px;background:rgba(0,0,0,0.22)}}
.isl{{--t:TINT;position:absolute;top:0;left:50%;width:185px;height:38px;margin-left:-92.5px;background:#000;border-radius:0 0 12.67px 12.67px;cursor:pointer;
  transition:width .5s {BOUNCE},margin-left .5s {BOUNCE}}}
.isl.open{{width:{W_}px;margin-left:-{W_/2}px}}
.isl.lpm{{--t:255,214,10}}
.isl:active{{transform:scale(.985);transform-origin:50% 0}}
.sh{{position:absolute;top:0;width:8.67px;height:8.67px}}
.sh.l{{left:-8.67px;background:radial-gradient(circle at 0 100%,transparent 8.17px,#000 8.67px)}}
.sh.r{{right:-8.67px;background:radial-gradient(circle at 100% 100%,transparent 8.17px,#000 8.67px)}}
.clip{{position:absolute;inset:0;overflow:hidden;border-radius:inherit}}
.wing{{position:absolute;top:0;height:38px;opacity:0;filter:blur(5px);transform:scale(.92);transition:opacity .15s,filter .15s,transform .15s}}
.wing.l{{left:0;width:110px;transform-origin:100% 50%}}
.wing.r{{right:0;width:110px;transform-origin:0 50%}}
.open .wing{{opacity:1;filter:blur(0);transform:scale(1);transition:opacity .25s .16s,filter .3s .16s,transform .4s {BOUNCE} .16s}}
.lbl{{position:absolute;left:18.5px;top:11.96px;font-size:14px;line-height:1;font-weight:500;white-space:nowrap;color:rgba(255,255,255,0.88);transition:opacity .25s}}
.lbl.off{{opacity:0}}
.pct{{position:absolute;right:56.8px;top:11.96px;font-size:14px;line-height:1;font-weight:500;font-variant-numeric:tabular-nums;color:rgb(var(--t));transition:color .35s}}
.bat{{position:absolute;right:19.3px;top:11px;width:31.5px;height:16px}}
.bat .b{{position:absolute;left:0;top:0;width:28px;height:16px;border-radius:6px;background:rgba(var(--t),0.30);overflow:hidden;transition:background-color .35s}}
.bat .c{{position:absolute;left:29.5px;top:5px;width:2px;height:6px;border-radius:1.5px;background:rgba(var(--t),0.30);transition:background-color .35s}}
.bat .v{{position:absolute;left:0;top:0;bottom:0;width:LVL%;background:rgb(var(--t));transition:background-color .35s}}
.ring{{position:absolute;right:26.8px;top:11px;width:16px;height:16px;border-radius:50%;border:1.5px solid rgb(var(--t));opacity:0;pointer-events:none}}
XCSSX
.ctl{{display:flex;align-items:center;gap:12px;padding:12px 20px 0}}
.btn{{height:28px;padding:0 14px;border:0;border-radius:14px;background:rgba(255,255,255,0.14);color:#fff;font:600 12px/28px inherit;font-family:inherit;cursor:pointer}}
.btn:active{{transform:scale(.97)}}
.hint{{font-size:12px;color:#AEAEB2}}
@media (prefers-reduced-motion: reduce){{.isl,.wing{{transition:opacity .2s!important;filter:none!important;transform:none!important}}.open .ring{{animation:none!important}}}}
'''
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
    this.later(500 + 5000, () => this.setState({ open: false }));
  }
  press() {
    if (!this.state.open) { this.play(); return; }
    PRESS
  }
  renderVals() {
    const s = this.state;
    return { cls: 'isl' + (s.open ? ' open' : '') + (s.lpm ? ' lpm' : ''),
             lblA: 'lbl' + (s.lpm ? ' off' : ''), lblB: 'lbl' + (s.lpm ? '' : ' off'),
             play: () => this.play(), press: () => this.press() };
  }
}'''
def make(fname, title, tint, lvl, extra_css, left, pct, ring, press, hint, caption, h):
    body = f'''<div class="desk"><div class="bar"></div>
<div class="{{{{cls}}}}" onClick="{{{{press}}}}" role="button" aria-label="{title}"><div class="sh l"></div><div class="sh r"></div>
<div class="clip"><div class="wing l">{left}</div>
<div class="wing r">{'<div class="ring"></div><div class="ring two"></div>' if ring else ''}<div class="pct">{pct}</div><div class="bat"><div class="b"><div class="v"></div></div><div class="c"></div></div></div></div></div></div>
<div class="ctl"><button type="button" class="btn" onClick="{{{{play}}}}">Replay</button><span class="hint">{hint}</span></div>
<div style="padding: 12px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">{caption}</div>'''
    page(fname, title, 640, h, body, extra_css=CSS.replace('TINT', tint).replace('LVL', str(lvl)).replace('XCSSX', extra_css))
    p = OUT + fname; s = open(p).read()
    a = s.index('class Component extends DCLogic'); b = s.index('</script>', a)
    open(p, 'w').write(s[:a] + LOGIC.replace('PRESS', press) + '\n' + s[b:])

make('PlayBatteryLow.dc.html', 'Low battery, in motion', '255,69,58', 18,
  '@keyframes radar{0%{transform:scale(.6);opacity:.75}100%{transform:scale(3.4);opacity:0}}\n.open .ring{animation:radar .85s ease-out .5s 1 both}\n.open .ring.two{animation-delay:.95s}\n.open.lpm .ring{animation:none}',
  '<div class="{{lblA}}">Low Battery</div><div class="{{lblB}}">Low Power Mode</div>', '18%', True,
  'if (this.state.lpm) return;\n    this.clear();\n    this.setState({ lpm: true });\n    this.later(2200, () => this.setState({ open: false }));',
  'Click the alert to turn on Low Power Mode. Click the notch to play again.',
  'The iPhone\'s alert, on the notch. The island extends sideways at the notch\'s height (the notch plus 180, as Charging does) with the system\'s small overshoot; "Low Battery" sits in the left wing at 14, medium, 0.88, the level and the battery in red in the right, and two red rings leave the battery like a radar pulse, done inside 2 s. After 5 s it folds back. A click turns on Low Power Mode: the words change, red turns to yellow, and it leaves after 2.2 s. Design target, ahead of release 0.5.0, where this alert is a 336 x 120 box under the notch with a line of advice. Whether a Mac app may switch Low Power Mode without an admin password is not settled; if it may not, the click opens Battery settings.', 380)

make('PlayBatteryFull.dc.html', 'Full battery, in motion', '48,209,88', 100, '',
  '<div class="lbl">Full Battery</div>', '100%', False,
  'this.clear(); this.setState({ open: false });',
  'Click the alert to dismiss it. Click the notch to play again.',
  'The iPhone has no alert for a full battery; this one follows its Charging alert, which Isla\'s own Charging activity already matches: the notch plus 180 at the notch\'s height, "Full Battery" in the left wing, 100 % and a full battery in green in the right, no second line. It extends with the same small overshoot and folds back after 5 s. Design target, ahead of release 0.5.0, where this alert is a 306 x 108 box under the notch.', 330)
print('play ok')

# Both boards sit under the alerts on page 4 and carry is_interactive, which gives them a Play button.
import json as _json
_cp = OUT + 'canvas.json'; _c = _json.load(open(_cp))
for _f, _x, _h, _t in (('PlayBatteryLow.dc.html', 0, 380, 'Play · Battery low'), ('PlayBatteryFull.dc.html', 720, 330, 'Play · Full battery')):
    _c['boards'][_f] = {'x': _x, 'y': 1860, 'w': 640, 'h': _h, 'page': 'island', 'title': _t, 'is_interactive': True}
    if _f not in _c['order']: _c['order'].append(_f)
_json.dump(_c, open(_cp, 'w'), ensure_ascii=False, indent=2)
