import re, json, math, sys, os
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../../Sources/IslaKit/UI/Hugeicons.swift')).read()
icons = {}
for m in re.finditer(r'static let `?(\w+)`?: \[GlyphElement\] = \[(.*?)\n    \]', src, re.S):
    els = []
    for e in re.finditer(r'\.(path|circle|ellipse|rect)\((.*?)\),?\n', m.group(2)+'\n'):
        kind, args = e.group(1), e.group(2)
        if kind == 'path':
            d = re.match(r'"([^"]*)"', args).group(1)
            eo = 'evenOdd: true' in args
            els.append(('path', d, eo))
        else:
            kv = dict(re.findall(r'(\w+): ([\d.]+)', args))
            els.append((kind, kv))
    icons[m.group(1)] = els

def closed(el):
    if el[0] != 'path': return True
    return el[1].strip()[-1:] in 'Zz'

def shape(el, attrs):
    if el[0] == 'path':
        fr = ' fill-rule="evenodd"' if el[2] else ''
        return f'<path d="{el[1]}"{fr}{attrs}/>'
    kv = el[1]
    if el[0] == 'circle': return f'<circle cx="{kv["cx"]}" cy="{kv["cy"]}" r="{kv["r"]}"{attrs}/>'
    if el[0] == 'ellipse': return f'<ellipse cx="{kv["cx"]}" cy="{kv["cy"]}" rx="{kv["rx"]}" ry="{kv["ry"]}"{attrs}/>'
    return f'<rect x="{kv["x"]}" y="{kv["y"]}" width="{kv["width"]}" height="{kv["height"]}" rx="{kv.get("rx",0)}"{attrs}/>'

def jsround2(v): return math.floor(v*100+0.5)/100
def stroke_at(box): return jsround2(2*pow(22/box, 0.35))

def place_tf(p):
    if not p: return ''
    at = p.get('at',(12,12)); s=p.get('scale',1); turn=p.get('turn',0); mirror=p.get('mirror',False); st=p.get('stretch',1)
    sx = s*(-1 if mirror else 1)
    return f' transform="translate({at[0]} {at[1]}) scale({sx} {s*st}) rotate({turn}) translate(-12 -12)"'

# layers: list of (elements, parts list, placement)
def svg(layers, size=24, view=(0,0,24,24), uid='g'):
    line = stroke_at(size*24/view[2])
    solids=[]; cuts=[]; outlines=[]; inlays=[]
    for els, parts, place in layers:
        tf = place_tf(place)
        sc = place.get('scale',1) if place else 1
        st = place.get('stretch',1) if place else 1
        nonscale = place and st != 1
        def w(k):
            # widths stay in grid units after the layer's transform
            if nonscale: return f' stroke-width="{k*line*size/view[2]:.3f}" vector-effect="non-scaling-stroke"'
            return f' stroke-width="{k*line/sc:.3f}"'
        for i, el in enumerate(els):
            part = parts[i] if i < len(parts) else 'line'
            g = lambda s: f'<g{tf}>{s}</g>' if tf else s
            if part == 'line': outlines.append(g(shape(el, ' fill="none" stroke="currentColor"'+w(1))))
            elif part == 'fill': solids.append(g(shape(el, ' fill="currentColor"')))
            elif part == 'heavy': solids.append(g(shape(el, ' fill="currentColor" stroke="currentColor"'+w(1))))
            elif part == 'cut':
                cuts.append(g(shape(el, ' fill="black"' if closed(el) else ' fill="none" stroke="black"'+w(1))))
            elif part == 'gap':
                cuts.append(g(shape(el, ' fill="none" stroke="black"'+w(3))))
                outlines.append(g(shape(el, ' fill="none" stroke="currentColor"'+w(1))))
            elif part == 'inlay':
                cuts.append(g(shape(el, ' fill="none" stroke="black"'+w(2))))
                inlays.append(g(shape(el, ' fill="currentColor"')))
    vb = f'{view[0]} {view[1]} {view[2]} {view[3]}'
    out = f'<svg width="{size}" height="{size}" viewBox="{vb}" fill="none" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">'
    if solids:
        if cuts:
            out += f'<defs><mask id="m-{uid}" maskUnits="userSpaceOnUse" x="-4" y="-4" width="32" height="32"><rect x="-4" y="-4" width="32" height="32" fill="white"/>{"".join(cuts)}</mask></defs><g mask="url(#m-{uid})">{"".join(solids)}</g>'
        else: out += ''.join(solids)
    out += ''.join(outlines) + ''.join(inlays) + '</svg>'
    return out

H = icons
def R(name, parts='line', place=None, view=None, layers=None, els=None):
    e = els if els is not None else H[name]
    ps = parts if isinstance(parts, list) else [parts]*len(e)
    L = [(e, ps, place)] + (layers or [])
    return (L, view or (0,0,24,24))

def centred(ink, share):
    side = jsround2(ink/share); start = jsround2(12 - side/2); return (start,start,side,side)

RECIPES = {
 'play': R(None, 'fill', {'at':(12.4,12),'scale':0.8,'turn':90}, els=H['triangle01'][:1]),
 'pause': R('pause','fill'),
 'previousTrack': R('fastForward','fill',{'mirror':True}),
 'nextTrack': R('fastForward','fill'),
 'music': R('musicNote03',['fill','fill','line','line']),
 'audioOutput': R(None,'fill',view=centred(21,21/27.5),els=H['volumeHigh'][:1],layers=[(H['volumeHigh'][1:3],['line']*2,{'stretch':1.35})]),
 'microphone': R('mic01',['fill','line']),
 'timer': R('stopWatch',['heavy','line','cut']),
 'shuffle': R('shuffle'), 'repeatAll': R('repeat'),
 'lyrics': R('messageSquareQuote'), 'lyricsFilled': R('messageSquareQuote',['fill','cut','cut']),
 'translateBubbleFilled': R('bubbleChatTranslate',['fill','cut']),
 'translate': R('translate'), 'swap': R('arrowDataTransferHorizontal'),
 'clipboardListFilled': R('task01',['gap','cut','fill']),
 'trayFullFilled': R('inbox',['fill','cut']),
 'gear': R('settings01'), 'gearFilled': R('settings01',['fill','cut']),
 'copy': R('copy01'), 'trash': R('delete02'), 'pin': R('pin'), 'pinFilled': R('pin',['line','fill']),
 'search': R('search01'), 'history': R('history'), 'close': R('cancel01'),
 'closeCircleFilled': R('cancelCircle',['fill','cut']), 'check': R('tick02'),
 'checkCircle': R('checkmarkCircle02'), 'plus': R('add01'), 'more': R('moreHorizontal'),
 'chevronRight': R('arrowRight01'), 'chevronLeft': R('arrowLeft01'), 'chevronUpDown': R('unfoldMore'),
 'link': R('link01'), 'photo': R('image01'), 'code': R('braces'), 'documentText': R('file02'),
 'folder': R('folder01'), 'airDrop': R('airdrop'), 'openApp': R('arrowUpRight01'),
 'headphones': R('headphones'), 'airPods': R('airpod03'), 'laptop': R('laptop',['line','fill']),
 'desktop': R('computer'), 'airPlay': R('airplayLine'), 'speakerHome': R('speaker01'),
 'bolt': R('flash','fill'), 'batteryCharging': R('batteryCharging01'), 'batteryLow': R('batteryLow'),
 'brightness': R('sun03',['fill','line']), 'speakerQuiet': R('volumeLow',['line','fill']),
 'speakerMuted': R(None,['gap','fill'],els=[H['volumeOff'][0],H['volumeOff'][3]]),
 'microphoneMuted': R('micOff01',['fill','gap','line']), 'video': R('video02',['cut','fill','fill']),
 'starFilled': R('star','fill'), 'star': R('star'), 'globe': R('globe02'), 'keyboard': R('keyboard'),
 'lock': R('squareLock02',['cut','line','fill']), 'eye': R('view'), 'eyeSlash': R('viewOff'),
 'power': R('shutDown'), 'appearance': R('contrast'), 'panelTop': R('layoutTop'),
 'pointerClick': R('mousePointerClick'), 'download': R('download01'), 'info': R('informationCircle'),
 'warning': R('alert02'), 'waveform': R('audioWave01'), 'pencil': R(None, els=H['pencilEdit01'][:1]),
}
if __name__ == '__main__':
    out = {}
    for k,(L,v) in RECIPES.items():
        out[k] = svg(L, 24, v, k)
    json.dump(out, open('/dev/null','w'))
    print(len(out), 'glyphs;', sum(len(s) for s in out.values()), 'chars')
