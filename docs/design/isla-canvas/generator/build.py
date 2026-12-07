import os, sys, json, math, itertools, html
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glyphs import RECIPES, svg as gsvg
import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'project') + '/'
FONT = "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Helvetica Neue', Inter, system-ui, sans-serif"
MONO = "'SF Mono', ui-monospace, Menlo, monospace"
_uid = itertools.count()
def G(name, size, color='#fff', op=1, style=''):
    L, v = RECIPES[name]
    s = gsvg(L, size, v, f'{name}{next(_uid)}')
    return f'<span style="display:inline-flex;color:{color};opacity:{op};{style}">{s}</span>'

def page(fname, title, w, h, body, bg='#0E0E10', extra_css=''):
    doc = f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<style>
body{{margin:0}}
a{{color:#8AB4FF}}a:hover{{color:#B5D0FF}}
{extra_css}
</style>
</helmet>
<div style="width: {w}px; min-height: {h}px; box-sizing: border-box; background: {bg}; color: #F2F2F7; font-family: {FONT}; position: relative; overflow: hidden">
{body}
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":{w},"height":{h}}}}}'>
class Component extends DCLogic {{
  renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>
'''
    open(OUT + fname, 'w').write(doc)
    return len(doc)

def hx(r, g, b): return '#%02X%02X%02X' % (round(r), round(g), round(b))
def header(kicker, title, sub=''):
    s = f'<div style="font-size: 12px; font-weight: 600; letter-spacing: 0.6px; text-transform: uppercase; color: #8E8E93">{kicker}</div>'
    s += f'<h1 style="margin: 6px 0 0; font-size: 32px; line-height: 38px; font-weight: 700; letter-spacing: -0.5px">{title}</h1>'
    if sub: s += f'<p style="margin: 8px 0 0; font-size: 14px; line-height: 20px; color: #AEAEB2; max-width: 860px">{sub}</p>'
    return '<div>' + s + '</div>'
def src(t): return f'<code style="font-family: {MONO}; font-size: 11px; color: #8E8E93">{t}</code>'
def h2(t): return f'<h2 style="margin: 0 0 12px; font-size: 17px; font-weight: 600; letter-spacing: -0.2px">{t}</h2>'

# ---------- the island outline (NotchShape.openPath, quadratic corners) ----------
def outline_d(w, h, tr, br, x0=0, y0=0):
    tr = max(0, min(tr, w/2)); br = max(0, min(br, w/2 - tr, h))
    L = x0 + tr; Rr = x0 + w - tr; T = y0; B = y0 + h
    f = lambda v: f'{v:.2f}'.rstrip('0').rstrip('.')
    return (f'M{f(x0)} {f(T)} Q{f(L)} {f(T)} {f(L)} {f(T+tr)} L{f(L)} {f(B-br)} Q{f(L)} {f(B)} {f(L+br)} {f(B)} '
            f'L{f(Rr-br)} {f(B)} Q{f(Rr)} {f(B)} {f(Rr)} {f(B-br)} L{f(Rr)} {f(T+tr)} Q{f(Rr)} {f(T)} {f(x0+w)} {f(T)} Z')
def island(w, h, tr, br, stroke=False, label=''):
    st = ' stroke="rgba(255,255,255,0.14)" stroke-width="2"' if stroke else ''
    return f'<svg width="{w:.1f}" height="{h:.1f}" viewBox="0 0 {w:.2f} {h:.2f}" style="display:block; overflow:visible" role="img" aria-label="{label or "island outline"}"><path d="{outline_d(w,h,tr,br)}" fill="#000"{st}/></svg>'

WALL = ['#F2745A', '#3F8F5B', '#6F7BE8']  # Theme.settingsPreviewWallpaper (Sonoma's three bands)
def wallpaper(): return f'background: linear-gradient(180deg, {WALL[0]} 0%, {WALL[1]} 55%, {WALL[2]} 100%)'
