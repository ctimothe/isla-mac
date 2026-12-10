# Page 8 · Motion: the motion sheet and three playable boards (the panel opening and turning a
# page, music arriving in the notch, the lock banner growing into its card). Springs are Isla's
# own tokens (Theme.swift), written the way Apple publishes springs (duration / bounce), played
# here through CSS linear() curves sampled from the same spring equation.
import math
from b_more import *
import b_screens as S
import build as _b
DH = _b.header  # b_screens.header shadows build.header
def spring_linear(duration, bounce, span=None, n=48):
    w = 2*math.pi/duration; z = 1 - bounce; span = span or duration*1.8; pts = []
    for i in range(n+1):
        t = span*i/n
        if z < 1:
            wd = w*math.sqrt(1 - z*z); x = 1 - math.exp(-z*w*t)*(math.cos(wd*t) + z*w/wd*math.sin(wd*t))
        else:
            x = 1 - math.exp(-w*t)*(1 + w*t)
        pts.append(f'{x:.4f}')
    pts[-1] = '1'
    return f'linear({", ".join(pts)})', round(span, 3)
ISL, T_ISL = spring_linear(0.5, 0.25)       # Theme.islandSpring 0.5 / 0.75
SWAP, T_SWAP = spring_linear(0.3, 0.0)      # Theme.trackSwapSpring 0.3 / 1.0
MORPH, T_MORPH = spring_linear(0.36, 0.0)   # Theme.lockCardMorph 0.36 / 1.0
CTL = '''.ctl{display:flex;align-items:center;gap:12px;padding:12px 20px 0}
.btn{height:28px;padding:0 14px;border:0;border-radius:14px;background:rgba(255,255,255,0.14);color:#fff;font:600 12px/28px inherit;font-family:inherit;cursor:pointer}
.btn:active{transform:scale(.97)}
.hint{font-size:12px;color:#AEAEB2}'''
def finish(fname, logic):
    p = OUT + fname; s = open(p).read()
    a = s.index('class Component extends DCLogic'); b = s.index('</script>', a)
    open(p, 'w').write(s[:a] + logic + '\n' + s[b:])
def ctl(hint): return f'<div class="ctl"><button type="button" class="btn" onClick="{{{{play}}}}">Replay</button><span class="hint">{hint}</span></div>'
def cap(t): return f'<div style="padding: 12px 20px 18px; font-size: 12px; line-height: 17px; color: #AEAEB2">{t}</div>'
BASE_LOGIC = '''class Component extends DCLogic {
  constructor(props) { super(props); this.state = { st: 'S0' }; this.timers = []; }
  componentDidMount() { this.play(); }
  componentWillUnmount() { this.clear(); }
  clear() { this.timers.forEach(clearTimeout); this.timers = []; }
  later(ms, fn) { this.timers.push(setTimeout(fn, ms)); }
  go(st) { this.setState({ st }); }
  play() { this.clear(); this.go('S0'); SCRIPT }
  METHODS
  renderVals() {
    const st = this.state.st;
    return { cls: 'isl ' + st, play: () => this.play(), VALS };
  }
}'''
def logic(s0, script, methods, vals):
    return BASE_LOGIC.replace('SCRIPT', script).replace('METHODS', methods).replace('VALS', vals).replace('S0', s0)

# ---------------------------------------------------------------- the island as a morphing box
def island_css(states, top_extra=''):
    # states: name -> (body width, height, shoulder, bottom radius)
    out = f'''.desk{{position:relative;overflow:hidden;background:linear-gradient(180deg,{WALL[0]} 0%,{WALL[1]} 55%,{WALL[2]} 100%)}}
.bar{{position:absolute;left:0;right:0;top:0;height:38px;background:rgba(0,0,0,0.22)}}
.back{{position:absolute;inset:0}}
.isl{{position:absolute;top:0;left:50%;background:#000;cursor:pointer;width:var(--w);height:var(--h);margin-left:calc(var(--w) / -2);border-radius:0 0 var(--br) var(--br);
  transition:width {T_ISL}s {ISL},height {T_ISL}s {ISL},margin-left {T_ISL}s {ISL},border-radius {T_ISL}s {ISL},filter .4s}}
.sh{{position:absolute;top:0;width:var(--tr);height:var(--tr);transition:width {T_ISL}s {ISL},height {T_ISL}s {ISL},left {T_ISL}s {ISL},right {T_ISL}s {ISL}}}
.sh.l{{left:calc(var(--tr) * -1);background:radial-gradient(farthest-side circle at 0 100%,transparent 97%,#000 100%)}}
.sh.r{{right:calc(var(--tr) * -1);background:radial-gradient(farthest-side circle at 100% 100%,transparent 97%,#000 100%)}}
.clip{{position:absolute;inset:0;overflow:hidden;border-radius:inherit}}
.lay{{position:absolute;top:0;left:50%;opacity:0;filter:blur(6px);pointer-events:none;transition:opacity .14s,filter .14s}}
'''
    for name, (w, h, tr, br) in states.items():
        shadow = 'filter:drop-shadow(0 6px 14px rgba(0,0,0,0.22));' if h >= 68 else ''
        out += f'.isl.{name}{{--w:{w}px;--h:{h}px;--tr:{tr}px;--br:{br}px;{shadow}}}\n'
        out += f'.isl.{name} .lay.{name}{{opacity:1;filter:blur(0);transition:opacity .22s .16s,filter .26s .16s}}\n'
    return out + top_extra
def layer(name, ow, inner): return f'<div class="lay {name}" style="width: {ow:.2f}px; margin-left: {-ow/2:.2f}px">{inner}</div>'

# ---------------------------------------------------------------- 1 · the panel opens and turns
st = {'rest': (255, 38, 8.67, 12.67), 'music': (357.4, 214, 34, 44), 'shelf': (560, 316, 34, 44)}
css = island_css(st, '''@keyframes eqb{0%{transform:scaleY(.45)}50%{transform:scaleY(1)}100%{transform:scaleY(.6)}}
.hot{position:absolute;z-index:5;left:50%;width:120px;height:28px;margin-left:-60px;cursor:pointer}
''' ) + CTL + '\n@media (prefers-reduced-motion: reduce){.isl,.sh{transition:none!important}.lay{filter:none!important}}'
body = f'''<div class="desk" style="width: 760px; height: 372px"><div class="bar"></div><div class="back" onClick="{{{{close}}}}"></div>
<div class="{{{{cls}}}}" onClick="{{{{open}}}}" role="button" aria-label="The island"><div class="sh l"></div><div class="sh r"></div>
<div class="clip">{layer('rest', S.COMPACT_MUSIC_W, S.INNER_COMPACT_MUSIC)}{layer('music', 425.4, S.INNER_PANEL_MUSIC)}{layer('shelf', 628, S.INNER_PANEL_SHELF)}</div></div>
<sc-if value="{{{{isMusic}}}}" hint-placeholder-val="{{{{false}}}}"><div class="hot" style="top: 190px" onClick="{{{{turn}}}}" role="button" aria-label="Next page"></div></sc-if>
<sc-if value="{{{{isShelf}}}}" hint-placeholder-val="{{{{false}}}}"><div class="hot" style="top: 292px" onClick="{{{{turn}}}}" role="button" aria-label="Next page"></div></sc-if>
</div>''' + ctl('Click the island to open it, the dots to turn the page, the wallpaper to close.') + cap(
 'One outline for everything. A click opens the player: the outline grows on islandSpring (response 0.5, damping 0.75, about 3 % past once), the wings\' content blurs out and the player\'s blurs in 0.16 s later, so content never stretches with the shape. Turning the page keeps the outline and resizes it to the next page (425 × 214 to 628 × 316); only the content is replaced. Closing runs the same spring. Values from Theme.swift; the blur-replace is Apple\'s default content transition for Live Activities. Under Reduce Motion the travel becomes a 0.24 s fade.')
page('PlayOpenPanel.dc.html', 'The panel opens and turns', 760, 545, body, extra_css=css)
finish('PlayOpenPanel.dc.html', logic('rest',
  "this.later(700, () => this.go('music')); this.later(3000, () => this.go('shelf')); this.later(5400, () => this.go('music')); this.later(7400, () => this.go('rest'));",
  "open() { this.clear(); if (this.state.st === 'rest') this.go('music'); }\n  close() { this.clear(); this.go('rest'); }\n  turn() { this.clear(); this.go(this.state.st === 'music' ? 'shelf' : 'music'); }",
  "open: () => this.open(), close: () => this.close(), turn: () => this.turn(), isMusic: st === 'music', isShelf: st === 'shelf'"))

# ---------------------------------------------------------------- 2 · music arrives, a new track
def cover(side, r, a, b): return f'<div style="width: {side}px; height: {side}px; border-radius: {r}px; background: linear-gradient(135deg,{a},{b})"></div>'
A, B = ('#FF8A5C', '#C2255C'), ('#5CC8FF', '#3B3BD6')
def eq_live(side=18):
    hs = (6, 12, 16, 9, 14, 7)
    return f'<div style="width: {side}px; height: {side}px; display: flex; align-items: center; justify-content: space-between">' + ''.join(
        f'<span class="eqb" style="width: 2.2px; height: {h}px; border-radius: 1.1px; background: rgba(255,255,255,0.9); animation-delay: {-0.13*i:.2f}s"></span>' for i, h in enumerate(hs)) + '</div>'
cw = S.COMPACT_MUSIC_W
def compact_inner(c): return ab(8.67+17.3, 8, 22, 22, cover(22, 5, *c)) + ab(cw-8.67-19.3-18, 10, 18, 18, eq_live())
vw, vh = 245.4, 103
def peek_inner(title, artist, c): return T(34, 58, 15, title, 500, .90) + ab(34, 70.5, 20, 20, cover(20, 5, *c)) + T(64, 85, 13, artist, 500, .55) + ab(vw-34.5-18, 80.5-9, 18, 18, eq_live())
st = {'idle': (185, 38, 0.01, 12.67), 'a': (255, 38, 8.67, 12.67), 'peek': (208, 103, 18.67, 22.67), 'b': (255, 38, 8.67, 12.67)}
css = island_css(st, '''@keyframes eqb{0%{transform:scaleY(.4)}35%{transform:scaleY(1)}70%{transform:scaleY(.55)}100%{transform:scaleY(.4)}}
.eqb{animation:eqb .9s ease-in-out infinite;transform-origin:50% 50%}
''') + CTL + '\n@media (prefers-reduced-motion: reduce){.isl,.sh{transition:none!important}.lay{filter:none!important}.eqb{animation:none}}'
body = f'''<div class="desk" style="width: 640px; height: 190px"><div class="bar"></div>
<div class="{{{{cls}}}}" onClick="{{{{next}}}}" role="button" aria-label="The island"><div class="sh l"></div><div class="sh r"></div>
<div class="clip">{layer('a', cw, compact_inner(A))}{layer('peek', vw, peek_inner('Next song', 'Another artist', B))}{layer('b', cw, compact_inner(B))}</div></div>
</div>''' + ctl('Click the island to start the next track.') + cap(
 'Music starts: the notch grows two wings (the notch plus 70) on islandSpring, the cover in the left, the equalizer in the right. When the next song starts while the island is shut, it peeks for 2.2 s (NotchMetrics.sneakPeekDuration) on the pop-up\'s shape, 245 × 103, with the title and artist, then settles back with the new cover. Each piece of content is replaced with a blur, never slid. Covers here are stand-ins. Under Reduce Motion the peek fades in place.')
page('PlayCompactMusic.dc.html', 'Music arrives, then a new track', 640, 360, body, extra_css=css)
finish('PlayCompactMusic.dc.html', logic('idle',
  "this.later(700, () => this.go('a')); this.later(3000, () => this.go('peek')); this.later(5200, () => this.go('b'));",
  "next() { this.clear(); const s = this.state.st; if (s === 'idle') { this.go('a'); return; } this.go('peek'); this.later(2200, () => this.go(s === 'b' ? 'a' : 'b')); }",
  "next: () => this.next()"))

# ---------------------------------------------------------------- 3 · lock banner into card
def strip(html):  # the content of an ab(...) wrapper
    return html[html.index('>')+1: html.rindex('</div>')]
banner_inner = strip(S.banner)
card_html, cw2, chh = lock_card('solid', 'compact', 'player')
card_inner = strip(card_html)
css = f'''.desk{{position:relative;overflow:hidden;background:linear-gradient(180deg,{WALL[0]} 0%,{WALL[1]} 55%,{WALL[2]} 100%)}}
.dim{{position:absolute;inset:0;background:rgba(0,0,0,0.25)}}
.isl{{position:absolute;top:40px;left:50%;background:#1C1C1E;cursor:pointer;overflow:hidden;width:360px;height:64px;margin-left:-180px;border-radius:22px;
  transition:width {T_MORPH}s {MORPH},height {T_MORPH}s {MORPH},margin-left {T_MORPH}s {MORPH},border-radius {T_MORPH}s {MORPH}}}
.isl.card{{width:{cw2}px;height:{chh}px;margin-left:-{cw2/2}px;border-radius:28px}}
.lay{{position:absolute;left:0;top:0;opacity:0;pointer-events:none;transition:opacity .12s}}
.isl.banner .lay.banner,.isl.card .lay.card{{opacity:1;transition:opacity .2s .14s}}
''' + CTL + '\n@media (prefers-reduced-motion: reduce){.isl{transition:none!important}}'
body = f'''<div class="desk" style="width: 640px; height: 316px"><div class="dim"></div>
<div class="{{{{cls}}}}" onClick="{{{{toggle}}}}" role="button" aria-label="The lock screen card">
<div class="lay banner" style="width: 360px; height: 64px">{banner_inner}</div><div class="lay card" style="width: {cw2}px; height: {chh}px">{card_inner}</div></div>
</div>''' + ctl('Click the banner to open the card, the card to fold it back.') + cap(
 'On the lock screen the card rests as a banner under the clock. A click grows it in place into the card on lockCardMorph (response 0.36, damping 1.0: no overshoot, because a click moved it), 360 × 64 at radius 22 to 420 × 236 at 28. The banner\'s content fades out in 0.12 s and the card\'s fades in 0.14 s later, so nothing stretches. The Solid style is shown; the others morph the same way. Under Reduce Motion the two cross-fade.')
page('PlayLockCard.dc.html', 'The lock banner opens into its card', 640, 480, body, extra_css=css)
finish('PlayLockCard.dc.html', logic('banner',
  "this.later(900, () => this.go('card')); this.later(3600, () => this.go('banner'));",
  "toggle() { this.clear(); this.go(this.state.st === 'banner' ? 'card' : 'banner'); }",
  "toggle: () => this.toggle()"))

# ---------------------------------------------------------------- the motion sheet
def row(cells, head=False):
    widths = (190, 150, 150, 150, 0)
    st_ = 'font-size: 11px; font-weight: 600; letter-spacing: 0.4px; text-transform: uppercase; color: #8E8E93' if head else 'font-size: 13px; line-height: 18px'
    return f'<div style="display: flex; gap: 16px; padding: {"0 0 8px" if head else "10px 0"}; border-top: {"0" if head else "0.5px solid rgba(255,255,255,0.10)"}; {st_}">' + ''.join(
        f'<div style="min-width: 0; overflow-wrap: anywhere; flex: {"1" if w == 0 else f"0 0 {w}px"}; {"font-family: " + MONO + "; font-size: 12px;" if (i in (1, 2) and not head) else ""} {"color: #AEAEB2;" if (i == 4 and not head) else ""}">{c}</div>' for i, (c, w) in enumerate(zip(cells, widths))) + '</div>'
def bounce(resp, damp): return f'{resp:g} s · bounce {1-damp:.2f}'
rows = [
 ('The outline: open, close, every size change', 'islandSpring 0.5 / 0.75', bounce(.5, .75), 'between .snappy (0.15) and .bouncy (0.30)', 'The one deliberate overshoot, about 3 % once: the object arriving out of the bezel. Apple describes its island\'s transitions as having "deliberate elasticity" and publishes no number.'),
 ('Close', 'closeAnimation 0.5 / 0.75, 30 ms late', bounce(.5, .75), 'same', 'The body is mostly gone before the clip reaches it.'),
 ('Alerts arriving and leaving', 'islandSpring', bounce(.5, .75), 'same', 'Battery, headphones, update, timer done: the outline\'s own spring, then a hold (5 s for the battery).'),
 ('Volume and brightness pop-up', 'hudSpring 0.3 / 1.0', bounce(.3, 1), '.smooth, faster', 'A key moved it: no overshoot. Content fades over 0.1 s; the level steps with the key.'),
 ('One song for the next', 'trackSwapSpring 0.3 / 1.0', bounce(.3, 1), '.smooth, faster', 'Cover from 0.96, words replaced with a blur.'),
 ('Lock banner into card', 'lockCardMorph 0.36 / 1.0', bounce(.36, 1), '.smooth, faster', 'A click moved it: no overshoot, in place.'),
 ('Lyric page', 'lyricScroll 0.42 / 0.86', bounce(.42, .86), '.snappy (0.15)', 'Carried by the voice: about 0.24 pt past a 48 pt step.'),
 ('Hover nudge', 'hoverNudge 0.34 / 0.72', bounce(.34, .72), '.bouncy (0.30)', 'One bump, 8 wide, 3 deep, under the pointer.'),
 ('Content replaced inside a shape', 'contentAnimation ease-out 0.16', 'blur 6 → 0, 0.16 s late', 'Apple\'s default: "blurred content transitions"', 'Text and glyphs never stretch with the outline: old content blurs out, new content blurs in once the shape is most of the way.'),
 ('Numbers changing', 'contentTransition(.numericText)', 'per digit', 'Apple\'s numeric content transition', 'Timer, stopwatch, battery level, volume value. Tabular digits so the width holds.'),
 ('Low battery pulse', 'measured', '2.0 s a ring', 'iOS 26, from footage', 'One ring each 2 s from the level bar, a circle by 1.18 s, gone by 1.78 s; the bar flashes to #FE979F. Replaces the level that blinks once a second.'),
 ('Low Power Mode goes on', 'measured', '0.5 s', 'iOS 26, from footage', 'A click on the alert switches it on. Pill #2D0F0F to #FDBD38, 90 % of the way in 0.21 s; the battery goes black; the ring stops.'),
 ('Reduce Motion', 'reducedMotion ease-in-out 0.24', '0.24 s', 'HIG: cross-fade in place of travel', 'Every travel becomes a fade; scales become fades; the pulse does not play.'),
]
rules = [
 ('Nothing animates for more than 2 s.', 'HIG, Live Activities: "a maximum duration of two seconds".'),
 ('Text is medium weight or heavier.', 'HIG, Live Activities: "a medium weight or higher".'),
 ('One thing to click in an alert.', 'HIG: "prefer limiting it to a single element".'),
 ('The island is opaque black; colour belongs to content.', 'HIG: "Live Activities in the Dynamic Island use a black opaque background".'),
 ('Margins are even and concentric with the outline.', 'HIG: "Use consistent margins and concentric placement".'),
 ('Nothing a click moved overshoots; momentum may.', 'WWDC 2018, Designing Fluid Interfaces; SwiftUI: bounce above about 0.4 is to be used with care.'),
]
body = f'''<div style="padding: 40px 48px">{DH('Motion · design target', 'How everything moves', 'Isla\'s springs as they are in Theme.swift, written the way Apple publishes springs (duration and bounce, where bounce is 1 minus damping), beside the nearest SwiftUI preset. Apple\'s presets are .smooth, .snappy and .bouncy: 0.5 s with bounce 0, 0.15 and 0.30. Apple does not publish its own island\'s spring, so the outline keeps Isla\'s, which sits inside that family. The two battery rows are measured from iOS 26 footage. The boards beside this one play each kind of movement.')}
<div style="display: flex; gap: 48px; margin-top: 28px; align-items: flex-start">
<div style="flex: 1 1 0">{row(('Movement', 'Token', 'As Apple writes it', 'Nearest preset or source', 'What it does'), True)}{''.join(row(r) for r in rows)}
<div style="margin-top: 12px">{src('Theme.swift · NotchMetrics.swift · AmbientActivity.swift · research/apple-island-battery-alert-motion.md')}</div></div>
<div style="flex: 0 0 380px">{h2("Apple's rules the island follows")}''' + ''.join(f'<div style="padding: 10px 0; border-top: 0.5px solid rgba(255,255,255,0.10)"><div style="font-size: 13px; font-weight: 600">{a}</div><div style="margin-top: 3px; font-size: 12px; line-height: 17px; color: #AEAEB2">{b}</div></div>' for a, b in rules) + f'''
<div style="margin-top: 22px">{h2("What Apple does not publish")}<div style="font-size: 12px; line-height: 17px; color: #AEAEB2">The island\'s own extend and contract spring, how long a system alert stays, its haptics, and its Reduce Motion variant. These stay Isla\'s own values until a screen recording from an iPhone settles them.</div></div></div>
</div></div>'''
page('MotionSpec.dc.html', 'How everything moves', 1440, 1010, body)
print('motion ok')
