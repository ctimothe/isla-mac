from build import *
from glyphs import H
W = lambda o: f'rgba(255,255,255,{o})'
def ab(x, y, w, h, inner='', style=''):
    return f'<div style="position: absolute; left: {x:.2f}px; top: {y:.2f}px; width: {w:.2f}px; height: {h:.2f}px; {style}">{inner}</div>'
def header_well(name='gear', on=False, badge=False, hover=False):
    fill = .18 if on else (.14 if hover else .08)
    b = '<span style="position: absolute; right: 3px; top: 3px; width: 5px; height: 5px; border-radius: 50%; background: #FF453A"></span>' if badge else ''
    return f'<button type="button" aria-label="{name}" style="position: relative; width: 26px; height: 26px; border: 0; padding: 0; border-radius: 8px; background: {W(fill)}; display: flex; align-items: center; justify-content: center">{G(name, 14, "#fff", 1 if on else .55)}{b}</button>'
def header_title(glyph, text):
    g = G(glyph, 14) if glyph else '<span style="width: 14px; height: 14px; border-radius: 3.5px; background: linear-gradient(180deg,#FF5E6E,#F9304A); display: inline-block"></span>'
    return f'<div style="display: flex; align-items: center; gap: 6px; height: 16px"><span style="width: 18px; height: 16px; display: flex; align-items: center; justify-content: center">{g}</span><span style="font-size: 13px; font-weight: 600; letter-spacing: 0">{text}</span></div>'
def dots(n=4, cur=0):
    return '<div style="display: flex; gap: 8px; align-items: center" aria-label="pages">' + ''.join(f'<span style="width: 6px; height: 6px; border-radius: 50%; background: {W(.9 if i==cur else .3)}"></span>' for i in range(n)) + '</div>'
def eq(heights=(6,12,16,9,14,7), side=18, bar=2.2):
    return f'<div style="width: {side}px; height: {side}px; display: flex; align-items: center; justify-content: space-between" aria-hidden="true">' + ''.join(f'<span style="width: {bar}px; height: {h}px; border-radius: {bar/2}px; background: #fff"></span>' for h in heights) + '</div>'
def scrubber(w, frac=.34, h=7, r=3.5, track=.15, fill=.5):
    return f'<div style="width: {w:.2f}px; height: {h}px; border-radius: {r}px; background: {W(track)}; overflow: hidden"><div style="width: {frac*100}%; height: 100%; border-radius: {r}px; background: {W(fill)}"></div></div>'
def switch(on):
    knob = f'<span style="position: absolute; top: 1px; left: {21 if on else 1}px; width: 14px; height: 14px; border-radius: 50%; background: #fff; box-shadow: 0 1px 2px rgba(0,0,0,0.3)"></span>'
    return f'<span role="switch" aria-checked="{str(on).lower()}" style="position: relative; display: inline-block; width: 36px; height: 16px; border-radius: 8px; background: {"#0A84FF" if on else W(.08)}">{knob}</span>'
def cover_well(side, r, note=None):
    note = note or round(side*35/60)
    return f'<div style="width: {side}px; height: {side}px; border-radius: {r}px; background: {W(.08)}; display: flex; align-items: center; justify-content: center">{G("music", note, "#fff", .30)}</div>'
def battery(level=.8, color='#30D158', bolt=False):
    # IslandBattery: the track is the tint at 0.30 (white when the battery only holds), the level the tint.
    # BatteryBolt, while charging: a white bolt at 10 pt over a black one at 12 pt, centred on the body.
    # A glyph set at a point size gets a box of 1.2 times it, rounded to a half: 12 and 14.5.
    r, g, b = (int(color[i:i+2], 16) for i in (1, 3, 5))
    track = f'rgba({r},{g},{b},0.30)'
    mark = ''
    if bolt:
        mark = ('<div style="position: absolute; inset: 0; display: flex; align-items: center; justify-content: center">' + G('bolt', 14.5, '#000') + '</div>'
                '<div style="position: absolute; inset: 0; display: flex; align-items: center; justify-content: center">' + G('bolt', 12, '#fff') + '</div>')
    return f'<div style="display: flex; align-items: center; gap: 1.5px"><div style="width: 28px; height: 16px; border-radius: 6px; background: {track}; overflow: hidden; position: relative"><div style="position: absolute; left: 0; top: 0; bottom: 0; width: {level*100}%; background: {color}"></div>{mark}</div><div style="width: 2px; height: 6px; border-radius: 1.5px; background: {track}"></div></div>'
# Apple's own Charging island, measured at 3x from an iPhone screenshot (research/apple-island-battery-alert-motion.md,
# "The Charging island"): the label SF 15 medium in white, the level SF 15 semibold in 85 255 171, 6 pt, then this battery.
# Body 33 x 17.33 at radius 6.33; the level runs 95 254 150 to 99 254 64 left to right (9 pt wide at 24%); the rest of the
# body and the cap, 2 x 6.33 at radius 1 and 1.67 away, are 61 106 77. Apple's island draws no bolt. The bolt here is the
# status bar's, measured on the same phone: as tall as the body, centred on it, cut out of the battery by a tenth of the
# body's height (1.73 pt here). Its drawing is Hugeicons' flash, as every Isla glyph is; Apple's own bolt is narrower.
APPLE_CHARGE = {'text': 'rgb(85,255,171)', 'level': 'linear-gradient(90deg, rgb(95,254,150), rgb(99,254,64))', 'track': 'rgb(61,106,77)'}
APPLE_BATTERY_W = 33 + 1.67 + 2
def apple_battery(level_w=9.0, bolt=True, cut='#000'):
    bw, bh = 33, 17.33
    mark = ''
    if bolt:
        d = H['flash'][0][1]
        size = bh / 20.1 * 24          # the flash's ink is 20.1 of its 24 units tall
        sw = 2 * 1.73 / (size / 24)    # the cut, in the drawing's units
        mark = (f'<svg width="{size:.2f}" height="{size:.2f}" viewBox="0 0 24 24" aria-hidden="true" style="position: absolute; left: {(bw-size)/2:.2f}px; top: {(bh-size)/2:.2f}px; overflow: visible">'
                f'<path d="{d}" fill="{cut}" stroke="{cut}" stroke-width="{sw:.2f}" stroke-linejoin="round"/><path d="{d}" fill="#fff"/></svg>')
    return (f'<div style="position: relative; display: flex; align-items: center; gap: 1.67px; height: {bh}px">'
            f'<div style="position: relative; width: {bw}px; height: {bh}px; border-radius: 6.33px; background: {APPLE_CHARGE["track"]}; overflow: hidden">'
            f'<div style="position: absolute; left: 0; top: 0; bottom: 0; width: {level_w}px; background: {APPLE_CHARGE["level"]}"></div></div>'
            f'<div style="width: 2px; height: 6.33px; border-radius: 1px; background: {APPLE_CHARGE["track"]}"></div>{mark}</div>')
def tile(name, info, glyph='documentText', selected=False):
    sel = f'background: {W(.15)};' if selected else ''
    return f'''<div style="position: relative; width: 80px; height: 94px; border-radius: 16px; {sel}">
<div style="position: absolute; left: 19px; top: 7px; width: 42px; height: 42px; display: flex; align-items: center; justify-content: center">{G(glyph, 36, "#fff", .85)}</div>
<div style="position: absolute; left: 4px; top: 53px; width: 72px; text-align: center; font-size: 12px; line-height: 14px; font-weight: 500; white-space: nowrap; overflow: hidden; text-overflow: ellipsis">{name}</div>
<div style="position: absolute; left: 4px; top: 67px; width: 72px; text-align: center; font-size: 11px; line-height: 13px; color: {W(.55)}">{info}</div></div>'''
def clip_row(w, glyph, title, detail, age, hover=False, pinned=False):
    bg = W(.08) if hover else 'transparent'
    btns = f'<div style="display: flex; gap: 2px">{"".join(f"<button type=button aria-label={n} style=&quot;&quot; ></button>" for n in [])}</div>'
    acts = ''
    if hover:
        acts = '<div style="display: flex; gap: 2px">' + ''.join(f'<button type="button" aria-label="{n}" style="width: 22px; height: 22px; border: 0; padding: 0; background: transparent; display: flex; align-items: center; justify-content: center">{G(g, 14, "#fff", .55)}</button>' for n, g in (("Pin","pin"),("Copy","copy"),("Delete","trash"))) + '</div>'
    pin = G('pinFilled', 11, '#fff', .5, 'margin-right: 4px') if pinned else ''
    return f'''<div style="width: {w:.0f}px; height: 30px; border-radius: 7px; background: {bg}; display: flex; align-items: center; box-sizing: border-box; padding: 0 8px; gap: 8px">
<div style="width: 20px; height: 20px; display: flex; align-items: center; justify-content: center">{G(glyph, 16, "#fff", .55)}</div>
<div style="flex: 1; min-width: 0; display: flex; align-items: baseline; gap: 8px; white-space: nowrap; overflow: hidden"><span style="font-size: 13px; font-weight: 500; overflow: hidden; text-overflow: ellipsis">{pin}{title}</span><span style="font-size: 11px; color: {W(.5)}">{detail}</span></div>
{acts if hover else f'<span style="font-size: 11px; color: {W(.5)}">{age}</span>'}</div>'''
def settings_group(rows, w):
    out = f'<div style="width: {w}px; border-radius: 10px; background: {W(.065)}">'
    for i, (label, ctl) in enumerate(rows):
        line = f'<div style="position: absolute; left: 10px; right: 10px; top: 0; height: 0.5px; background: rgba(255,255,255,0.12)"></div>' if i else ''
        out += f'<div style="position: relative; height: 38px; display: flex; align-items: center; justify-content: space-between; padding: 0 10px">{line}<span style="font-size: 13px; font-weight: 500; color: rgba(255,255,255,0.85)">{label}</span>{ctl}</div>'
    return out + '</div>'
def popup(text):
    return f'<span style="display: inline-flex; align-items: center; gap: 4px; height: 22px; padding: 0 8px; border-radius: 6px; background: {W(.12)}; font-size: 12px; font-weight: 500; color: rgba(255,255,255,0.85)">{text}{G("chevronUpDown", 10, "#fff", .55)}</span>'
def sidebar_row(label, tint, glyph, selected=False):
    bg = 'background: #0A64D8;' if selected else ''
    return f'<div style="height: 28px; border-radius: 6px; {bg} display: flex; align-items: center; gap: 8px; padding-left: 6px; box-sizing: border-box"><span style="width: 20px; height: 20px; border-radius: 4.5px; background: {tint}; display: flex; align-items: center; justify-content: center">{G(glyph, 13)}</span><span style="font-size: 13px; font-weight: 500">{label}</span></div>'
def transport(play=True, scale=1.0, fav=True, out=True):
    # PlayerLayout.Control glyph boxes; the glyph fills its box's height
    items = []
    if fav: items.append(('starFilled' if False else 'star', 27, .5, -133))
    items += [('previousTrack', 22, .9, -69), ('pause' if play else 'play', 34, .9, 0), ('nextTrack', 22, .9, 69)]
    if out: items.append(('audioOutput', 27, .5, 133))
    return items

# The battery pill of the island's alerts, measured from iOS 26 footage (research/apple-island-
# battery-alert-motion.md): 1386 x 917 px, scaled to a 40 pt height. Colours per state.
PILL_K = 40/917
PILL_W, PILL_H = 1386*PILL_K, 40
PILL_STATES = {
    'low':   dict(pill='#2D0F0F', body='linear-gradient(90deg,#861F25,#7B1D23)', nub='#791B21', bar='#FF4450', level=None),
    'lpm':   dict(pill='#FDBD38', body='#000', nub='#000', bar='#FDBD3A', level=None),
    'full':  dict(pill='#09260F', body='#196D2E', nub='#196D2E', bar='#30D158', level=1.0),
}
def battery_pill(state='low'):
    k = PILL_K; s = PILL_STATES[state]
    bw, bh, nw, ng = 704*k, 366*k, 41*k, 34*k
    bx = (PILL_W - (bw + ng + nw))/2; by = (PILL_H - bh)/2
    lw, lh = 120*k, 264*k
    if state == 'lpm': lw, lh = lw*1.19, lh*0.95
    if s['level']: lw = bw - 2*60*k
    lx, ly = bx + 60*k, by + (bh - lh)/2
    return (f'<div style="position: relative; width: {PILL_W:.2f}px; height: {PILL_H}px; border-radius: {PILL_H/2}px; background: {s["pill"]}; overflow: hidden">'
            f'<div style="position: absolute; left: {bx:.2f}px; top: {by:.2f}px; width: {bw:.2f}px; height: {bh:.2f}px; border-radius: {bh*0.34:.2f}px; background: {s["body"]}"></div>'
            f'<div style="position: absolute; left: {bx+bw+ng:.2f}px; top: {PILL_H/2-bh*0.19:.2f}px; width: {nw:.2f}px; height: {bh*0.38:.2f}px; border-radius: {nw/2:.2f}px; background: {s["nub"]}"></div>'
            f'<div style="position: absolute; left: {lx:.2f}px; top: {ly:.2f}px; width: {lw:.2f}px; height: {lh:.2f}px; border-radius: {120*k*0.42:.2f}px; background: {s["bar"]}"></div></div>')
