from build import *
import math
# ---------------- Shape & size ----------------
radii = [
 ('Island, compact · shoulder / bottom', '8.67 / 12.67', 'Theme.collapsedTop/BottomRadius', 255+17.34, 38, 8.67, 12.67),
 ('Resting in the notch · bottom', '12.67', 'Theme.restingNotchBottomRadius', 185, 38, 0, 12.67),
 ('Panel · shoulder / bottom', '34 / 44', 'Surface.topRadius / bottomRadius', 220, 120, 34, 44),
 ('Drop surface', '24 / 34', 'Surface.drop', 200, 100, 24, 34),
 ('Volume pop-up', '18.67 / 22.67', 'ExpandedAlertShape.volume', 200, 65, 18.67, 22.67),
 ('Expanded, Small · 306 × 108', '18 / 36', 'target: status alerts', 220, 70, 18, 36),
 ('Expanded, Medium and Large · 336 × 120, 158', '24 / 36', 'target: controls, advice, update', 220, 100, 24, 36),
]
rshapes = ''.join(f'''<div style="width: 300px; display: flex; flex-direction: column; gap: 8px">
<div style="height: 130px; background: #2C2C2E; border-radius: 12px; display: flex; justify-content: center; align-items: flex-start; overflow: hidden">{island(w*0.9 if w>250 else w, h, a, b)}</div>
<div style="font-size: 13px; font-weight: 600">{n}</div><div style="font-family: {MONO}; font-size: 12px; color: #D1D1D6">{v}</div>{src(s)}</div>''' for n, v, s, w, h, a, b in radii)
rr = [('Lock card', '30 · compact 28', 'LockCardLayout.cardRadius'), ('Lock banner', '22', 'LockCardLayout.bannerRadius'), ('Shelf tile', '16', 'ShelfLayout.tileRadius'),
 ('Translate card · drop well', '14', 'TranslateLayout.cardRadius'), ('Bubble · bottom', '14', 'IslandBubble.bottomRadius'), ('Player cover · Settings group', '10', 'PlayerLayout.coverRadius'),
 ('Mismatch notice · clipboard alert', '9', 'Theme.mismatchNoticeRadius'), ('Header well · search field · image', '8', 'HeaderIcon.wellRadius'),
 ('Clipboard row · style preview', '7', 'ClipboardLayout.rowRadius'), ('Sidebar selection · battery', '6', 'SettingsLayout'), ('Compact cover', '5', 'Theme.artworkMetrics'),
 ('Sidebar icon', '4.5', 'SettingsLayout.sidebarIconRadius'), ('Scrubber', '3.5', 'PlayerLayout.progressRadius')]
rrs = ''.join(f'<div style="display: flex; align-items: center; gap: 14px; padding: 8px 0; border-top: 1px solid rgba(255,255,255,0.08)"><div style="width: 40px; height: 28px; border: 1.5px solid #D1D1D6; border-radius: {v.split()[0]}px; border-right: 0; border-bottom: 0"></div><div style="width: 250px; font-size: 13px; font-weight: 600">{n}</div><div style="width: 120px; font-family: {MONO}; font-size: 12px; color: #D1D1D6">{v}</div>{src(s)}</div>' for n, v, s in rr)
sizes = [('Reference notch', '185 × 38', 'the 14-inch MacBook Pro; heights read from the hardware'),
 ('Panel width', '480 · 560 default · 620', 'NotchMetrics, Settings › Panel Width'),
 ('Player body', '357.4 × 160 (+16 dots)', 'SurfaceLayout.playerReference 425.4 × 198 less shoulders'),
 ('Tool pages', '300 tall', 'Shelf, Clipboard, Translate'), ('Lyrics stage · Settings', '400 tall', 'SurfaceLayout'), ('Drop surface', '176 tall', 'SurfaceLayout.dropHeight'),
 ('Window, cut once', '700 × 444', 'NotchMetrics.maximumWindow; never resized'), ('Page dots band', '16', 'dots 6, pitch 14, centre 10 above the bottom'),
 ('Compact wings', 'music +70 · shelf +75 · charging +180', 'split equally between the two wings'),
 ('Hit targets', 'minimum 24 × 20 · header 24 · player 42', 'Theme.minimumHitSize'),
 ('Press', 'scale 0.97 · dim 0.85', 'Theme.pressScale / pressDimOpacity'),
 ('Island stroke', '2 pt · tint 0.21 + white 0.14', 'contrast 0.42 + 0.30'),
 ('Island shadow', '0.22 at radius 14', 'from 68 pt tall'),
 ('Lock card', '460 × 300 · compact 420 × 236', 'banner 360 × 64')]
sz = ''.join(f'<div style="display: flex; gap: 16px; padding: 9px 0; border-top: 1px solid rgba(255,255,255,0.08); font-size: 13px"><div style="width: 170px; font-weight: 600">{a}</div><div style="width: 280px; font-family: {MONO}; font-size: 12px; color: #D1D1D6">{b}</div><div style="flex: 1; color: #8E8E93">{c}</div></div>' for a, b, c in sizes)
body = f'''<div style="padding: 48px 56px; display: flex; flex-direction: column; gap: 36px">
{header("Tokens · Shape and size", "Shape and size", "The island is one shape, NotchShape: quadratic shoulders that flare out of the bezel and quadratic bottom corners. Every state is that shape at a size and two radii, which is why one spring can morph any state into any other.")}
<div>{h2("Island radii · shoulder / bottom")}<div style="display: flex; flex-wrap: wrap; gap: 24px">{rshapes}</div></div>
<div style="display: flex; gap: 56px; flex-wrap: wrap">
<div style="flex: 1 1 620px">{h2("Corner radii inside surfaces")}{rrs}</div>
<div style="flex: 1 1 620px">{h2("Sizes")}{sz}</div></div></div>'''
print('Shape', page('TokensShape.dc.html', 'Shape and size tokens', 1440, 1320, body))

# ---------------- Motion ----------------
def spring(resp, damp, t):
    w = 2*math.pi/resp
    if damp < 1:
        wd = w*math.sqrt(1-damp*damp)
        return 1 - math.exp(-damp*w*t)*(math.cos(wd*t) + damp*w/wd*math.sin(wd*t))
    return 1 - math.exp(-w*t)*(1+w*t)
def ease_out(t): return 1-(1-t)**2  # display only
def curve(fn, dur=1.0, W=240, H=80, delay=0):
    pts=[]
    for i in range(121):
        t = dur*i/120
        v = 0 if t < delay else fn(t-delay)
        pts.append(f'{W*i/120:.1f},{H - v*H*0.8 - 4:.1f}')
    top = H - 0.8*H - 4
    return f'<svg width="{W}" height="{H}" role="img" aria-label="curve"><line x1="0" x2="{W}" y1="{top:.1f}" y2="{top:.1f}" stroke="rgba(255,255,255,0.15)" stroke-dasharray="3 3"/><polyline points="{" ".join(pts)}" fill="none" stroke="#fff" stroke-width="2"/></svg>'
springs = [
 ('islandSpring', 0.5, 0.75, 0, 'The outline: every size change, open, close, pill fold. The one deliberate overshoot, about 3 % once.'),
 ('closeAnimation', 0.5, 0.75, 0.03, 'Close: the outline’s spring 30 ms late, so the body is mostly gone before the clip reaches it.'),
 ('hudSpring', 0.3, 1.0, 0, 'Volume and brightness pop-up. Content only fades, over 0.1 s.'),
 ('expandAnimation', 0.40, 1.0, 0, 'The Settings update card changing stage.'),
 ('lockCardMorph', 0.36, 1.0, 0, 'Lock banner into card and back, in place.'),
 ('trackSwapSpring', 0.3, 1.0, 0, 'One song for the next: cover from 0.96, words crossfade.'),
 ('lyricScroll', 0.42, 0.86, 0, 'The lyric page carried by the voice. About 0.24 pt past a 48 pt step.'),
 ('captionTurnOut / In', 0.18, 1.0, 0, 'The caption’s old line out at 0.18; the new one in at 0.29 after 0.04.'),
 ('hoverNudge', 0.34, 0.72, 0, 'The hidden island bumping under the pointer: one bump, 8 wide, 3 deep.'),
]
cards = ''.join(f'''<div style="width: 300px; background: #1C1C1E; border-radius: 14px; padding: 16px; box-sizing: border-box; display: flex; flex-direction: column; gap: 8px">
<div style="display: flex; justify-content: space-between; align-items: baseline"><div style="font-size: 14px; font-weight: 600">{n}</div><div style="font-family: {MONO}; font-size: 11px; color: #D1D1D6">{r} / {d}{f" +{dl}s" if dl else ""}</div></div>
{curve(lambda t, r=r, d=d: spring(r, d, t), 1.0, 268, 80, dl)}
<div style="font-size: 12px; line-height: 17px; color: #AEAEB2">{txt}</div></div>''' for n, r, d, dl, txt in springs)
eases = [('contentAnimation', 'ease-out 0.16', 'badges and small content'), ('paneIn / paneOut', 'ease-out 0.20 after 0.04 / ease-out 0.10', 'open: body in; close: body out at its fastest'),
 ('swapOut → swapIn', 'ease-out 0.08 → ease-out 0.20 after 0.08', 'one surface for another, never both visible'), ('paneAnimation', 'ease-out 0.18', 'pane switching'),
 ('hudContentFade', 'ease-out 0.10', 'pop-up content'), ('reducedMotion', 'ease-in-out 0.24', 'every travel under Reduce Motion; scales become fades')]
es = ''.join(f'<div style="display: flex; gap: 16px; padding: 9px 0; border-top: 1px solid rgba(255,255,255,0.08); font-size: 13px"><div style="width: 170px; font-weight: 600">{a}</div><div style="width: 330px; font-family: {MONO}; font-size: 12px; color: #D1D1D6">{b}</div><div style="flex: 1; color: #8E8E93">{c}</div></div>' for a, b, c in eases)
times = [('Open on hover', '0.05 s'), ('Close after the pointer leaves', '0.32 s'), ('Pop-up stays after the last key', '1.5 s'), ('New-track peek', '2.2 s'), ('Shrinking body settles', '0.5 s'), ('Pane swap scales', 'in from 0.97, out to 0.98'), ('Cover on a track swap', 'from 0.96')]
ts = ''.join(f'<div style="display: flex; gap: 16px; padding: 9px 0; border-top: 1px solid rgba(255,255,255,0.08); font-size: 13px"><div style="width: 250px; font-weight: 600">{a}</div><div style="font-family: {MONO}; font-size: 12px; color: #D1D1D6">{b}</div></div>' for a, b in times)
body = f'''<div style="padding: 48px 56px; display: flex; flex-direction: column; gap: 36px">
{header("Tokens · Motion", "Motion", "Springs are written as response / damping, as SwiftUI takes them. The rule: nothing a click moved overshoots. The outline is the exception because it is the object arriving out of the bezel, and the lyric page and hover nudge carry momentum. Curves show one second; the dashed line is the end value.")}
<div style="display: flex; flex-wrap: wrap; gap: 20px">{cards}</div>
<div style="display: flex; gap: 56px; flex-wrap: wrap">
<div style="flex: 1 1 720px">{h2("Eases")}{es}</div>
<div style="flex: 1 1 440px">{h2("Timing")}{ts}<div style="margin-top: 10px">{src("Theme.swift · NotchMetrics.swift · MotionValuesTests")}</div></div></div></div>'''
print('Motion', page('TokensMotion.dc.html', 'Motion tokens', 1440, 1000, body))
