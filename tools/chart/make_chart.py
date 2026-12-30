"""Draw the engraved chart of Lake Michigan off Ludington (App/Resources/Art), or of the place that WORK_DIR/grid.json names. Only what belongs to the ground is in the pictures:
shoreline, hills, depth lines, grid. They are tiles, chart-LEVEL-COLUMN-ROW.jpg, sharper at each level, so only what is on the screen loads. Everything that should stay one size on the screen comes out separately:
soundings.json (where each depth is printed, and from what zoom), one picture per place name, and the compass rose.
Real shoreline and depths. Style follows the approved look "A1" (chart table).
Usage: make_chart.py WORK_DIR FONT_DIR OUT_DIR [close]
With "close" it draws only level 3, for looking closely: 192 points across, with finer lines, as WebP because there are hundreds."""
import json, math, sys, base64, subprocess, io, os
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from skimage import measure
work, fonts, out = sys.argv[1:4]; close = sys.argv[4:] == ['close']
g = np.load(f'{work}/grid.npz'); M = json.load(open(f'{work}/grid.json')); depth, elev, lake = g['depth'], g['elev'], g['lake']
PLACE = M.get('place', 'ludington'); HOME = PLACE == 'ludington'
U = 48.5 * M['CELL'] / 1852            # chart units per grid cell: 48.5 units to a nautical mile
H, W = depth.shape; CW, CH = W * U, H * U; PX = 3
xy = lambda lat, lon: ((lon - M['LON0']) * M['KX'] / M['CELL'] * U, (M['LAT1'] - lat) * M['KY'] / M['CELL'] * U)
def path(field, lev, pad, minlen=30, tol=.5, up=1):
    f = np.pad(field.astype(float), 1, constant_values=pad); f = nd.zoom(f, up, order=1) if up > 1 else f; d = ''
    n = 2 if close else 1
    for c in measure.find_contours(f, lev):
        if len(c) < minlen: continue
        c = measure.approximate_polygon(c / up, tol / up if up > 1 else tol)
        if close:       # round the corners, which show from this near
            for _ in range(2): p, q = c[:-1], c[1:]; c = np.stack([p * .75 + q * .25, p * .25 + q * .75], 1).reshape(-1, 2); c = np.vstack([c, c[:1]])
        if len(c) > 3: d += 'M' + 'L'.join(f'{(q[1] - .5) * U:.{n}f} {(q[0] - .5) * U:.{n}f}' for q in c) + 'Z'
    return d
sm = nd.gaussian_filter(lake.astype(float), .8)
land = path(1 - sm, .5, 0, 40 if HOME else 9, .35)      # small enough for Granite Island off Marquette
elv = nd.gaussian_filter(elev, .6)
flat = nd.maximum_filter(elev, 3) - nd.minimum_filter(elev, 3) < .12
lab, n = nd.label(nd.binary_opening((flat | (elev < (177.3 if HOME else float(np.median(elev[lake])) + .7))) & ~lake, iterations=1)); size = nd.sum(np.ones_like(lab), lab, range(1, n + 1))
inner = np.isin(lab, [i + 1 for i, s in enumerate(size) if s > 90]); inner = nd.binary_closing(inner, iterations=2)
innerp = path(nd.gaussian_filter(inner.astype(float), .7), .5, 0, 24, .35)
ft = np.where(lake, depth * 3.28084, 0); fts = nd.gaussian_filter(ft, 5); fts = np.where(lake, fts, 0)
near = g['near'] / M['CELL'] * U
deep = {k: path(fts, k, 0 if k < 700 else 0, 60, .6) for k in (18, 30, 60, 120, 240, 360, 480)}
wl = [path(np.where(lake, near, 0), k, 0, 60, .3) for k in (1.4, 3.1, 5.2, 7.9, 11.3, 15.5)]
def shade(x, y, w, h):
    """The hills in one part of the chart, as a picture that fills it exactly. Light falls from the north-west."""
    m = 6; i0, j0, i1, j1 = int(y / U) - m, int(x / U) - m, int((y + h) / U) + m + 2, int((x + w) / U) + m + 2
    e = np.pad(elv, 40, mode='edge')[i0 + 40:i1 + 40, j0 + 40:j1 + 40].astype(np.float32); Z = 3
    Y, X = np.meshgrid(((y + (np.arange(round(h / U * Z)) + .5) * U / Z) / U - .5 - i0), ((x + (np.arange(round(w / U * Z)) + .5) * U / Z) / U - .5 - j0), indexing='ij')
    gy, gx = np.gradient(nd.map_coordinates(e, [Y, X], order=3)); sh = np.clip(.95 - (gx + gy) * Z * .062 * (50 / 38), .35, 1)
    b = io.BytesIO(); Image.fromarray((sh * 255).astype('u1')).save(b, 'PNG'); return base64.b64encode(b.getvalue()).decode()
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
    return f'<g fill="none" stroke="#8c1f3a" stroke-width=".45">{s}</g><g fill="#8c1f3a" stroke="#8c1f3a" stroke-width=".3">{n}</g>'
# The real breakwaters, light to shore, as in Geo.swift. SOURCE: the survey in make_harbor.py.
walls = ''.join('M' + 'L'.join('%.2f %.2f' % xy(*p) for p in w) for w in (((43.95355, -86.46955), (43.95674, -86.46444), (43.95667, -86.46183)), ((43.95193, -86.46920), (43.94864, -86.46522), (43.94837, -86.46016))))
bs = xy(44.0577, -86.5144); nb = xy(43.95355, -86.46955); sb = xy(43.9515, -86.4690); lud = xy(43.9553, -86.4526)
LIGHTS = [bs, nb, xy(43.65167, -86.53889), xy(44.2517, -86.3464), xy(44.09275, -87.64359)]      # Little Sable Point, Manistee, Manitowoc
if not HOME:      # positions from the United States Coast Pilot 6, chapter 13
    LIGHTS = [xy(*p) for p in {'marquette': [(46.54667, -87.37611), (46.53389, -87.37472), (46.57444, -87.37444), (46.84333, -87.68333), (46.72083, -87.41139), (46.55972, -86.68)]}[PLACE]]
compass = rose(48, 48, 46)
def soundings(gap=36, z0=.15, z1=3.3):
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
            free = 9 / near[i, j]        # clear of the shore, and of names and lights
            for ax, ay, l, u, w, d in KEEP:
                x_, y_ = X - ax, Y - ay
                if abs(x_) < 900 and abs(y_) < 900: free = max(free, min((w if x_ > 0 else l) / max(abs(x_), .1), (d if y_ > 0 else u) / max(abs(y_), .1)))
            pts.append((X, Y, fa, fe, free))
    r.shuffle(pts); done = []; left = pts; z = z0
    while z < z1:       # a depth is kept if nothing kept lies within the gap, looked up in squares one gap wide
        d = gap / z; box = {}; rest = []
        for q in done: box.setdefault((int(q[0] / d), int(q[1] / d)), []).append(q)
        for q in left:
            a, b = int(q[0] / d), int(q[1] / d)
            if q[4] > z or any(math.hypot(q[0] - n[0], q[1] - n[1]) < d for k in range(a - 1, a + 2) for l in range(b - 1, b + 2) for n in box.get((k, l), ())): rest.append(q); continue
            n = q[:4] + (z,); done.append(n); box.setdefault((a, b), []).append(n)
        left = rest; z *= 1.05
    return [[round(q[0], 1), round(q[1], 1), int(q[2]), int(q[3]), round(q[4], 2)] for q in done]
grid = ''
for m in range(0, 60, 5):
    for base in range(int(M['LAT0']), int(M['LAT1']) + 1):
        la = base + m / 60
        if M['LAT0'] < la < M['LAT1']:
            y = xy(la, M['LON0'])[1]; grid += f'M0 {y:.1f}H{CW:.1f}'
for m in range(0, 180, 5):
    lo = -(86 + m / 60); x = xy(M['LAT0'], lo)[0]
    if 0 < x < CW: grid += f'M{x:.1f} 0V{CH:.1f}'
hm = xy(44.047, -86.463)
fell = [('Fell', 'imfellenglish_IMFeENrm28P.ttf'), ('FellI', 'imfellenglish_IMFeENit28P.ttf'), ('FellSC', 'imfellenglishsc_IMFeENsc28P.ttf')]
css = ''.join(f"@font-face{{font-family:'{n}';src:url(data:font/ttf;base64,{base64.b64encode(open(f'{fonts}/{f}','rb').read()).decode()})}}" for n, f in fell)
full = f'width="{CW:.1f}" height="{CH:.1f}"'; frame = f'M0 0H{CW:.1f}V{CH:.1f}H0Z'
folds = ''.join(f'M{CW*k/10:.0f} 0V{CH:.0f}' for k in range(1, 10)) + ''.join(f'M0 {CH*k/8:.0f}H{CW:.0f}' for k in range(1, 8))
def piers(f):
    if HOME: return f'<path d="{walls}" stroke-linejoin="round" stroke="{ink}" stroke-width="{1.6*f}" fill="none"/>'
    # ends at the lights; where each one leaves the shore is read off the depth grid, and so is approximate
    those = {'marquette': [((46.5455, -87.3765), (46.5385, -87.3775), (46.53389, -87.37472)), ((46.5800, -87.3835), (46.57444, -87.37444))]}[PLACE]
    return ''.join(f'<path d="M{"L".join(f"{a:.2f} {b:.2f}" for a, b in (xy(*p) for p in w))}" stroke="{ink}" stroke-width="{1.6*f}" fill="none"/>' for w in those)
def sheet(x, y, w, h, f=1):       # f makes lines finer
    part = f'x="{x}" y="{y}" width="{w}" height="{h}"'
    return f'''<svg width="{w}" height="{h}" viewBox="{x} {y} {w} {h}" xmlns="http://www.w3.org/2000/svg" style="display:block"><defs>
<filter id="paper" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency=".012" numOctaves="5" seed="4"/><feColorMatrix values="0 0 0 0 .45  0 0 0 0 .28  0 0 0 0 .1  0 0 0 1.5 -.62"/></filter>
<filter id="grain" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency="{.8/f}" numOctaves="2" seed="9"/><feColorMatrix values="0 0 0 0 .2  0 0 0 0 .14  0 0 0 0 .08  0 0 0 .5 -.2"/></filter>
<clipPath id="L"><path d="{land}" clip-rule="evenodd"/></clipPath><clipPath id="in"><rect x="4" y="4" width="{CW-8:.0f}" height="{CH-8:.0f}"/></clipPath></defs>
<path d="{frame}" fill="#d1d9c4"/><path d="{deep[60]}" fill="#e4e1c8" fill-rule="evenodd"/><path d="{deep[120]}" fill="#ece1c4" fill-rule="evenodd"/>
<g clip-path="url(#in)" fill="none" stroke="{ink}" stroke-width="{.55*f}" stroke-dasharray="{.5*f} {2.4*f}" stroke-linecap="round">{''.join(f'<path d="{d}"/>' for d in deep.values())}</g>
<g fill="none" stroke="#2b4a55">{''.join(f'<path d="{d}" stroke-width="{(.6-.06*i)*f}" opacity="{.85-.1*i}"/>' for i, d in enumerate(wl))}</g>
<path d="{land}" fill="#eadcb8" fill-rule="evenodd"/>
<g clip-path="url(#L)"><image href="data:image/png;base64,{shade(x, y, w, h)}" {part} preserveAspectRatio="none" style="mix-blend-mode:multiply" opacity=".78"/></g>
<path d="{innerp}" fill="#c3d3c6" stroke="{ink}" stroke-width="{.5*f}"/><path d="{land}" fill="none" stroke="{ink}" stroke-width="{1.1*f}"/>
{piers(f)}
<path d="{grid}" stroke="{ink}" stroke-width="{.4*f}" opacity=".6"/>
<rect {part} filter="url(#paper)" opacity=".42"/><rect {part} filter="url(#grain)" opacity=".5"/>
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
C, E = 'text-anchor="middle"', 'text-anchor="end"'
def town(lat, lon, text, side):      # inland of its harbor
    w = 14 + 8.2 * len(text); return (*xy(lat, lon), *((0, 28, w, 2) if side > 0 else (w, 28, 0, 2)), T(10 * side, -10, text, 15, 'FellSC', '' if side > 0 else E), .15)
# x, y, room left, above, right and below the anchor, the lettering, and the zoom from which it shows
names = {
    'big-sable': (*bs, 2, 20, 112, 10, T(22, -2, 'Big Sable Pt.', 14, 'FellI'), .3),
    'little-sable': (*LIGHTS[2], 2, 20, 122, 10, T(22, -2, 'Little Sable Pt.', 14, 'FellI'), .3),
    'hamlin-lake': (*hm, 32, 14, 32, 20, T(0, 0, 'Hamlin', 12, 'FellI', C) + T(0, 12, 'Lake', 12, 'FellI', C), .55),
    'ludington': town(43.9553, -86.4526, 'Ludington', 1), 'pentwater': town(43.7817, -86.4331, 'Pentwater', 1), 'manistee': town(44.2444, -86.3243, 'Manistee', 1),
    'manitowoc': town(44.0886, -87.6576, 'Manitowoc', -1), 'two-rivers': town(44.1539, -87.5692, 'Two Rivers', -1), 'kewaunee': town(44.4583, -87.5031, 'Kewaunee', -1), 'sheboygan': town(43.7508, -87.7145, 'Sheboygan', -1)}
def cape(p, text, z=.3): return (*xy(*p), 2, 20, 16 + round(7 * len(text)), 10, T(12, -4, text, 14, 'FellI'), z)
if PLACE == 'marquette':
    names = {'marquette': town(46.5330, -87.4000, 'Marquette', -1), 'munising': town(46.4111, -86.6479, 'Munising', 1), 'big-bay': town(46.8180, -87.7300, 'Big Bay', -1),
             'granite-island': cape((46.72083, -87.41139), 'Granite I.'), 'big-bay-point': cape((46.84333, -87.68333), 'Big Bay Pt.'),
             'presque-isle': cape((46.59333, -87.38), 'Presque Isle Pt.', .4), 'grand-island': cape((46.55972, -86.68), 'Grand I.')}
KEEP = [n[:6] for n in names.values()] + [(*l, 22, 12, 8, 12) for l in LIGHTS]
from concurrent.futures import ThreadPoolExecutor
def paler(name, m):        # as in the approved picture
    a = np.asarray(Image.open(f'{work}/{name}.png').convert('RGB')).astype(np.float32)[m:-m, m:-m]
    l = a.mean(-1, keepdims=True); a = (l + (a - l) * .80) * 1.07; a = np.where(a > 225, 225 + 28 * (1 - np.exp(-(a - 225) / 28)), a)
    return Image.fromarray(np.clip(a, 0, 255).astype('u1'))
if close:
    Q = 86        # lower smooths the paper away
    m = 2 / 6      # 2 pixels all round, so no seam shows
    todo = [(i, j) for i in range(math.ceil(CW / 192)) for j in range(math.ceil(CH / 192))]
    with ThreadPoolExecutor(4) as ex: list(ex.map(lambda t: shoot(f'close-{t[0]}-{t[1]}', sheet(t[0] * 192 - 4, t[1] * 192 - 4, 200, 200, .5), 200, 200, 6, False), todo))
    for i, j in todo: paler(f'close-{i}-{j}', 22).save(f'{out}/chart-3-{i}-{j}.webp', quality=Q, method=6)
    print(len(todo), 'close tiles'); sys.exit()
PART, MARGIN = 768, 4       # drawn in parts, each with a margin that hides the joins
parts = [(i, j) for j in range(math.ceil(CH / PART)) for i in range(math.ceil(CW / PART))]
jobs = [(f'part-{i}-{j}', sheet(i * PART - MARGIN, j * PART - MARGIN, PART + 2 * MARGIN, PART + 2 * MARGIN), PART + 2 * MARGIN, PART + 2 * MARGIN, PX, False) for i, j in parts]
jobs += [('rose', f'<svg width="96" height="96" viewBox="0 0 96 96" xmlns="http://www.w3.org/2000/svg" style="display:block">{compass}</svg>', 96, 96, 6, True)]
for n_, (x, y, l, u, r, d, body, _) in names.items():
    jobs.append((f'name-{n_}', f'<svg width="{l+r}" height="{u+d}" viewBox="{-l} {-u} {l+r} {u+d}" xmlns="http://www.w3.org/2000/svg" style="display:block"><g fill="{ink}">{body}</g></svg>', l + r, u + d, 6, True))
with ThreadPoolExecutor(4) as ex: list(ex.map(lambda j: shoot(*j), jobs))
for f in os.listdir(out):
    if f.startswith('chart-') and not f.startswith('chart-3') and f.endswith('.jpg'): os.remove(f'{out}/{f}')
whole = Image.new('RGB', (math.ceil(CW / PART) * PART * PX, math.ceil(CH / PART) * PART * PX))
for i, j in parts: whole.paste(paler(f'part-{i}-{j}', MARGIN * PX), (i * PART * PX, j * PART * PX))
whole = whole.crop((0, 0, round(CW * PX), round(CH * PX)))
# Level 0 is the whole chart in one picture. Levels 1 and 2 are 1,152 pixel tiles, 768 and 384 points across. Each tile
# carries 2 more pixels all round so that no seam shows.
whole.resize((round(CW * .75), round(CH * .75)), Image.LANCZOS).save(f'{out}/chart-0-0-0.jpg', quality=82)
half = whole.resize((round(CW * PX / 2), round(CH * PX / 2)), Image.LANCZOS); count = 1
for level, im in ((1, half), (2, whole)):
    edge = Image.fromarray(np.pad(np.asarray(im), ((2, 1154), (2, 1154), (0, 0)), mode='edge'))
    for j in range(math.ceil(im.height / 1152)):
        for i in range(math.ceil(im.width / 1152)):
            edge.crop((i * 1152, j * 1152, i * 1152 + 1156, j * 1152 + 1156)).save(f'{out}/chart-{level}-{i}-{j}.jpg', quality=78); count += 1
print(count, 'tiles', whole.size, CW, CH)
flat('rose', (0x8c, 0x1f, 0x3a)); q = soundings(); json.dump(q, open(f'{out}/soundings.json', 'w'), separators=(',', ':')); print(len(q), 'soundings')
for n_ in names: flat(f'name-{n_}')
json.dump(dict(width=CW, height=CH, note='Chart points: 48.5 to a nautical mile, origin at the north-west corner. The picture sits with its anchor on (x, y).',
    names=[dict(file=f'name-{n_}', x=round(x, 1), y=round(y, 1), width=round(l + r, 1), height=u + d, anchorX=round(l, 1), anchorY=u, zoom=z) for n_, (x, y, l, u, r, d, _, z) in names.items()]), open(f'{out}/names.json', 'w'), indent=1)
# water mask at 1 pixel per point: white is open water, black is land and inland lakes
g_ = nd.zoom(nd.gaussian_filter(lake.astype(float), .8), (CH / H, CW / W), order=1); m = np.clip((g_ - .5) * 4, 0, 1)
Image.fromarray((m * 255).astype('u1')).save(f'{out}/water-mask.png')
