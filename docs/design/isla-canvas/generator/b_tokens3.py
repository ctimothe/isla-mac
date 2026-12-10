# Two token boards that state design targets: the expanded shape scale and the contrast floor.
from build import *
def shape_cell(name, w, h, tr, br, app, uses):
    return f'''<div style="display: flex; flex-direction: column; gap: 10px; align-items: flex-start"><div style="height: 170px; display: flex; align-items: flex-start">{island(w, h, tr, br, True, name)}</div>
<div style="font-size: 15px; font-weight: 600">{name} · {w:g} × {h:g} · radii {tr:g} / {br:g}</div>
<div style="font-size: 12px; line-height: 17px; color: #AEAEB2; max-width: 340px">{uses}</div>
<div style="font-size: 11px; line-height: 16px; color: #8E8E93; max-width: 340px">In release 0.5.0: {app}</div></div>'''
body = f'''<div style="padding: 40px 48px">{header('Tokens · design target', 'Expanded shape scale', 'Three shapes, one step per amount of content, in whole points. The compact island, the volume pop-up, the drop surface and the panel keep their own shapes.')}
<div style="display: flex; gap: 48px; margin-top: 28px">
{shape_cell('Small', 306, 108, 18, 36, '305.5 × 108 at 18 / 36 (Full Battery, Timer done) and 370.3 × 95 at 20 / 38 (Headphones).', 'One line of status: Full Battery, Timer done, Headphones connected.')}
{shape_cell('Medium', 336, 120, 24, 36, '335.4 × 120 at 24 / 36 (controls) and 325.4 × 113 at 22 / 40 (Battery Low).', 'Controls, or a title with up to three lines of advice: Timer, Microphone, Battery Low.')}
{shape_cell('Large', 336, 158, 24, 36, '335.4 × 158 at 24 / 36.', 'A message with two buttons: Update ready.')}
</div></div>'''
page('TokensShapeScale.dc.html', 'Expanded shape scale', 1280, 500, body)

def crow(op, ratio, verdict, col):
    return f'<div style="display: flex; align-items: center; gap: 24px; padding: 14px 20px; background: #000; border-radius: 12px"><span style="flex: 0 0 290px; white-space: nowrap; font-size: 11px; font-weight: 500; color: rgba(255,255,255,{op})">Connect a charger soon, or turn on Low Power Mode.</span><span style="flex: 0 0 80px; font-size: 13px; color: rgba(255,255,255,{op})">Connected</span><span style="flex: 0 0 60px; font-family: {MONO}; font-size: 12px">{op:.2f}</span><span style="flex: 0 0 60px; font-family: {MONO}; font-size: 12px">{ratio} : 1</span><span style="font-size: 12px; font-weight: 600; color: {col}">{verdict}</span></div>'
body = f'''<div style="padding: 40px 48px">{header('Tokens · design target', 'Small text stays at 0.50 or above', 'White on black at 11 and 13 pt, where text needs 4.5 : 1. Dimmer values are kept for lyric lines around the sung one, which are decoration.')}
<div style="display: flex; flex-direction: column; gap: 10px; margin-top: 24px">
{crow(.40, '3.7', 'Retired. Release 0.5.0 uses it for labels and times.', '#FF453A')}{crow(.45, '4.4', 'Retired. Release 0.5.0 uses it for advice lines.', '#FF9F0A')}{crow(.50, '5.3', 'Theme.tertiary, the floor.', '#30D158')}{crow(.55, '6.4', 'Theme.secondary. What the retired values become.', '#30D158')}
</div></div>'''
page('TokensContrast.dc.html', 'Contrast floor', 900, 460, body)
print('tokens3 ok')
