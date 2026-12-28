"""Draw the engraved Ludington chart (App/Resources/Art). Only what belongs to the ground is in the picture, chart-base.jpg:
shoreline, hills, depth lines, grid. Everything that should stay one size on the screen comes out separately:
soundings.json (where each depth is printed, and from what zoom), one picture per place name, and the compass rose.
Real shoreline and depths. Style follows the approved look "A1" (chart table).
Usage: make_chart.py WORK_DIR FONT_DIR OUT_DIR"""
import json, math, sys, base64, subprocess, io, os
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from skimage import measure
work, fonts, out = sys.argv[1:4]
g = np.load(f'{work}/grid.npz'); M = json.load(open(f'{work}/grid.json')); depth, elev, lake = g['depth'], g['elev'], g['lake']
U = 48.5 * M['CELL'] / 1852            # chart units per grid cell: 48.5 units to a nautical mile
H, W = depth.shape; CW, CH = W * U, H * U; PX = 3
xy = lambda lat, lon: ((lon - M['LON0']) * M['KX'] / M['CELL'] * U, (M['LAT1'] - lat) * M['KY'] / M['CELL'] * U)
def path(field, lev, pad, minlen=30, tol=.5, up=1):
    f = np.pad(field.astype(float), 1, constant_values=pad); f = nd.zoom(f, up, order=1) if up > 1 else f; d = ''
    for c in measure.find_contours(f, lev):
        if len(c) < minlen: continue
        c = measure.approximate_polygon(c / up, tol / up if up > 1 else tol)
        if len(c) > 3: d += 'M' + 'L'.join(f'{(q[1] - .5) * U:.1f} {(q[0] - .5) * U:.1f}' for q in c) + 'Z'
    return d
sm = nd.gaussian_filter(lake.astype(float), .8)
land = path(1 - sm, .5, 0, 40, .35)
elv = nd.gaussian_filter(elev, .6)
flat = nd.maximum_filter(elev, 3) - nd.minimum_filter(elev, 3) < .12
lab, n = nd.label(nd.binary_opening((flat | (elev < 177.3)) & ~lake, iterations=1)); size = nd.sum(np.ones_like(lab), lab, range(1, n + 1))
inner = np.isin(lab, [i + 1 for i, s in enumerate(size) if s > 90]); inner = nd.binary_closing(inner, iterations=2)
innerp = path(nd.gaussian_filter(inner.astype(float), .7), .5, 0, 24, .35)
ft = np.where(lake, depth * 3.28084, 0); fts = nd.gaussian_filter(ft, 5); fts = np.where(lake, fts, 0)
near = g['near'] / M['CELL'] * U
deep = {k: path(fts, k, 0 if k < 700 else 0, 60, .6) for k in (18, 30, 60, 120, 240, 360, 480)}
wl = [path(np.where(lake, near, 0), k, 0, 60, .3) for k in (1.4, 3.1, 5.2, 7.9, 11.3, 15.5)]
gy, gx = np.gradient(nd.zoom(elv, 3, order=3) / 1.0)
sh = np.clip(.95 - (gx + gy) * 3 * .062 * (50 / 38), .35, 1)
b = io.BytesIO(); Image.fromarray((sh * 255).astype('u1')).save(b, 'PNG'); shade = base64.b64encode(b.getvalue()).decode()
ink = '#231d18'
T = lambda x, y, s, z, f, o='': f'<text x="{x:.1f}" y="{y:.1f}" font-size="{z}" font-family="{f}" {o}>{s}</text>'
def rose(cx, cy, r):
    s = ''; P = lambda k, a: (cx + k * math.sin(math.radians(a)), cy - k * math.cos(math.radians(a)))
    for k, L in ((r, 1), (r * .66, .7)):
        s += f'<circle cx="{cx}" cy="{cy}" r="{k}"/><circle cx="{cx}" cy="{cy}" r="{k-1.6}"/>'; d = ''
        for a in range(0, 360, 2 if k == r else 5):
            l = (3 if a % 10 else 5 if a % 30 else 8) * L; p, q = P(k - 1.6, a), P(k - 1.6 - l, a); d += 'M%.2f %.2fL%.2f %.2f' % (*p, *q)
        s += f'<path d="{d}"/>'
    n = ''
    for a in range(0, 360, 30):
        x, y = P(r - 14, a); n += f'<text x="{x:.1f}" y="{y:.1f}" font-size="5.6" text-anchor="middle" stroke="none" transform="rotate({a} {x:.1f} {y:.1f})" font-family="Fell">{a:03d}</text>'
    def pt(a, l, w):
        q = math.radians(a); x, y = math.sin(q), -math.cos(q)
        return (f'<path d="M{cx+l*x} {cy+l*y}L{cx+w*(x*.7-y*.7)} {cy+w*(y*.7+x*.7)}L{cx} {cy}Z" stroke-width=".4"/>'
                f'<path d="M{cx+l*x} {cy+l*y}L{cx+w*(x*.7+y*.7)} {cy+w*(y*.7-x*.7)}L{cx} {cy}Z" fill="none" stroke-width=".4"/>')
    n += ''.join(pt(a, r * .4, r * .1) for a in (45, 135, 225, 315)) + ''.join(pt(a, r * .58, r * .12) for a in (0, 90, 180, 270))
    rh = ''.join('M%.1f %.1fL%.1f %.1f' % (*P(r, a * 22.5), *P(1700, a * 22.5)) for a in range(16))
    return f'<path d="{rh}" stroke="#7a2036" stroke-width=".25" opacity=".5" fill="none"/>', f'<g fill="none" stroke="#8c1f3a" stroke-width=".45">{s}</g><g fill="#8c1f3a" stroke="#8c1f3a" stroke-width=".3">{n}</g>'
bs = xy(44.0577, -86.5144); nb = xy(43.9536, -86.4694); sb = xy(43.9515, -86.4690); lud = xy(43.9553, -86.4526)
TX, TY = 250, 130; RX, RY = 470, 560
rhumbs, compass = rose(RX, RY, 46)
def soundings(gap=36, z0=.45, z1=3.3):
    """Depths that keep one size on the screen. The first ones show at every zoom, and more fill in between as there is room.
    `gap` is the least distance between two of them on the screen, in points. Returns [x, y, fathoms, feet, zoom it appears at]."""
    r = np.random.default_rng(29); step = gap / z1 * .7; pts = []
    for y in np.arange(4, CH - 4, step):
        for x in np.arange(4, CW - 4, step):
            X, Y = x + r.uniform(-.4, .4) * step, y + r.uniform(-.4, .4) * step; i, j = int(Y / U), int(X / U)
            if not (0 <= i < H and 0 <= j < W and lake[i, j]): continue
            v = ft[max(i - 1, 0):i + 2, max(j - 1, 0):j + 2].mean(); fa, fe = (int(v // 6), round(v % 6)) if v < 66 else (round(v / 6), 0)
            if fe == 6: fa, fe = fa + 1, 0
            if v < 2: continue
            free = max(9 / near[i, j], 56 / max(math.hypot(X - RX, Y - RY), .1))        # clear of the shore and the compass rose
            for ax, ay, l, u, w, d in ((TX, TY, 185, 42, 185, 54), (bs[0], bs[1], 40, 52, 122, 34), (nb[0], nb[1], 22, 12, 60, 26)):     # and of names and lights
                x_, y_ = X - ax, Y - ay; free = max(free, min((w if x_ > 0 else l) / max(abs(x_), .1), (d if y_ > 0 else u) / max(abs(y_), .1)))
            pts.append((X, Y, fa, fe, free))
    r.shuffle(pts); from scipy.spatial import cKDTree
    done = []; z = z0
    while z < z1:
        tree = cKDTree([q[:2] for q in done]) if done else None; new = []; taken = set((q[0], q[1]) for q in done)
        for q in pts:
            if q[4] > z or (q[0], q[1]) in taken: continue
            if tree and tree.query(q[:2])[0] * z < gap or any(math.hypot(q[0] - n[0], q[1] - n[1]) * z < gap for n in new): continue
            new.append(q[:4] + (z,))
        done += new; z *= 1.05
    return [[round(q[0], 1), round(q[1], 1), int(q[2]), int(q[3]), round(q[4], 2)] for q in done]
grid = ''
for m in range(0, 60, 5):
    for base in (43, 44):
        la = base + m / 60
        if M['LAT0'] < la < M['LAT1']:
            y = xy(la, -86.5)[1]; grid += f'M0 {y:.1f}H{CW:.1f}'
for m in range(20, 60, 5):
    lo = -(86 + m / 60); x = xy(44, lo)[0]
    if 0 < x < CW: grid += f'M{x:.1f} 0V{CH:.1f}'
hm = xy(44.047, -86.463)
fell = [('Fell', 'imfellenglish_IMFeENrm28P.ttf'), ('FellI', 'imfellenglish_IMFeENit28P.ttf'), ('FellSC', 'imfellenglishsc_IMFeENsc28P.ttf')]
css = ''.join(f"@font-face{{font-family:'{n}';src:url(data:font/ttf;base64,{base64.b64encode(open(f'{fonts}/{f}','rb').read()).decode()})}}" for n, f in fell)
full = f'width="{CW:.1f}" height="{CH:.1f}"'; frame = f'M0 0H{CW:.1f}V{CH:.1f}H0Z'
folds = ''.join(f'M{CW*k/5:.0f} 0V{CH:.0f}' for k in range(1, 5)) + ''.join(f'M0 {CH*k/4:.0f}H{CW:.0f}' for k in range(1, 4))
svg = f'''<svg {full} viewBox="0 0 {CW:.1f} {CH:.1f}" xmlns="http://www.w3.org/2000/svg" style="display:block"><defs>
<filter id="paper" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency=".012" numOctaves="5" seed="4"/><feColorMatrix values="0 0 0 0 .45  0 0 0 0 .28  0 0 0 0 .1  0 0 0 1.5 -.62"/></filter>
<filter id="grain" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency=".8" numOctaves="2" seed="9"/><feColorMatrix values="0 0 0 0 .2  0 0 0 0 .14  0 0 0 0 .08  0 0 0 .5 -.2"/></filter>
<clipPath id="L"><path d="{land}" clip-rule="evenodd"/></clipPath><clipPath id="in"><rect x="4" y="4" width="{CW-8:.0f}" height="{CH-8:.0f}"/></clipPath></defs>
<path d="{frame}" fill="#d1d9c4"/><path d="{deep[60]}" fill="#e4e1c8" fill-rule="evenodd"/><path d="{deep[120]}" fill="#ece1c4" fill-rule="evenodd"/>
<g clip-path="url(#in)" fill="none" stroke="{ink}" stroke-width=".55" stroke-dasharray=".5 2.4" stroke-linecap="round">{''.join(f'<path d="{d}"/>' for d in deep.values())}</g>
<g fill="none" stroke="#2b4a55">{''.join(f'<path d="{d}" stroke-width="{.6-.06*i}" opacity="{.85-.1*i}"/>' for i, d in enumerate(wl))}</g>
{rhumbs}
<path d="{land}" fill="#eadcb8" fill-rule="evenodd"/>
<g clip-path="url(#L)"><image href="data:image/png;base64,{shade}" {full} preserveAspectRatio="none" style="mix-blend-mode:multiply" opacity=".78"/></g>
<path d="{innerp}" fill="#c3d3c6" stroke="{ink}" stroke-width=".5"/><path d="{land}" fill="none" stroke="{ink}" stroke-width="1.1"/>
<path d="M{xy(43.9572,-86.4600)[0]} {xy(43.9572,-86.4600)[1]}L{nb[0]} {nb[1]-.8}M{xy(43.9492,-86.4612)[0]} {xy(43.9492,-86.4612)[1]}L{sb[0]} {sb[1]+1.2}" stroke="{ink}" stroke-width="1.6" fill="none"/>
<path d="{grid}" stroke="{ink}" stroke-width=".4" opacity=".6"/>
<rect {full} filter="url(#paper)" opacity=".42"/><rect {full} filter="url(#grain)" opacity=".5"/>
<path d="{folds}" opacity=".10" stroke="#3a2a14" stroke-width="1.6"/></svg>'''

face = f'<meta charset=utf-8><style>{css}body{{margin:0;background:transparent}}</style>'
def shoot(name, svg, w, h, px, clear):
    open(f'{work}/{name}.html', 'w').write(face + svg)
    js = f"""const{{chromium}}=require('playwright');(async()=>{{const b=await chromium.launch();const p=await b.newPage({{viewport:{{width:{math.ceil(w)},height:{math.ceil(h)}}},deviceScaleFactor:{px}}});await p.goto('file://{os.path.abspath(work)}/{name}.html');await p.evaluate(()=>document.fonts.ready);await p.screenshot({{path:'{os.path.abspath(work)}/{name}.png',omitBackground:{str(clear).lower()},clip:{{x:0,y:0,width:{w},height:{h}}}}});await b.close()}})()"""
    subprocess.run(['node', '-e', js], check=True)
os.makedirs(out, exist_ok=True)
def flat(name, ink=(0x23, 0x1d, 0x18)):      # one ink colour, so 16 levels of alpha are enough
    a = np.asarray(Image.open(f'{work}/{name}.png').convert('RGBA'))[..., 3]
    p = Image.fromarray((a / 17).round().astype('u1'), 'P'); p.putpalette(list(ink) * 256)
    p.save(f'{out}/{name}.png', bits=4, transparency=bytes(i * 17 for i in range(16)))
# place names: text drawn round its anchor, which is the point that stays put on the chart
C = 'text-anchor="middle"'
names = {
    'lake-michigan': (TX, TY, 175, 32, 175, 48, T(0, 0, 'LAKE MICHIGAN', 26, 'FellSC', C + ' letter-spacing="1.5"') + T(0, 17, 'Big Sable Point to Ludington', 13, 'FellI', C) + f'<path d="M-55 23H55M-55 25H55" stroke="{ink}" stroke-width=".5"/>' + T(0, 37, 'Soundings in fathoms and feet', 9.5, 'FellI', C)),
    'big-sable': (bs[0], bs[1], 2, 20, 112, 10, T(22, -2, 'Big Sable Pt.', 14, 'FellI')),
    'hamlin-lake': (hm[0], hm[1], 32, 14, 32, 20, T(0, 0, 'Hamlin', 12, 'FellI', C) + T(0, 12, 'Lake', 12, 'FellI', C)),
    'ludington': (lud[0], lud[1], 0, 28, 90, 2, T(10, -10, 'Ludington', 15, 'FellSC'))}
from concurrent.futures import ThreadPoolExecutor
jobs = [('chart-base', svg, CW, CH, PX, False), ('rose', f'<svg width="96" height="96" viewBox="{RX-48} {RY-48} 96 96" xmlns="http://www.w3.org/2000/svg" style="display:block">{compass}</svg>', 96, 96, 6, True)]
for n_, (x, y, l, u, r, d, body) in names.items():
    jobs.append((f'name-{n_}', f'<svg width="{l+r}" height="{u+d}" viewBox="{-l} {-u} {l+r} {u+d}" xmlns="http://www.w3.org/2000/svg" style="display:block"><g fill="{ink}">{body}</g></svg>', l + r, u + d, 6, True))
with ThreadPoolExecutor(4) as ex: list(ex.map(lambda j: shoot(*j), jobs))
a = np.asarray(Image.open(f'{work}/chart-base.png').convert('RGB')).astype(np.float32)   # paler, as in the approved picture
l = a.mean(-1, keepdims=True); a = (l + (a - l) * .80) * 1.07; a = np.where(a > 225, 225 + 28 * (1 - np.exp(-(a - 225) / 28)), a)
im = Image.fromarray(np.clip(a, 0, 255).astype('u1')); im.save(f'{out}/chart-base.jpg', quality=82); print(im.size, CW, CH)
flat('rose', (0x8c, 0x1f, 0x3a)); q = soundings(); json.dump(q, open(f'{out}/soundings.json', 'w'), separators=(',', ':')); print(len(q), 'soundings')
for n_ in names: flat(f'name-{n_}')
json.dump(dict(chartWidth=CW, chartHeight=CH, note='Chart points: 48.5 to a nautical mile, origin at the north-west corner. The picture sits with its anchor on (x, y).',
    names=[dict(file=f'name-{n_}.png', x=round(x, 1), y=round(y, 1), width=l + r, height=u + d, anchorX=l, anchorY=u) for n_, (x, y, l, u, r, d, _) in names.items()]), open(f'{out}/names.json', 'w'), indent=1)
# water mask at 1 pixel per point: white is open water, black is land and inland lakes
g_ = nd.zoom(nd.gaussian_filter(lake.astype(float), .8), (CH / H, CW / W), order=1); m = np.clip((g_ - .5) * 4, 0, 1)
Image.fromarray((m * 255).astype('u1')).save(f'{out}/water-mask.png')
