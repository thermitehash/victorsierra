"""Draw the engraved chart of Lake Michigan off Ludington (App/Resources/Art), or of the place that WORK_DIR/grid.json names. Only what belongs to the ground is in the pictures:
shoreline, hills, depth lines, grid. They are tiles, chart-LEVEL-COLUMN-ROW.webp, sharper at each level, so only what is on the screen loads. Everything that should stay one size on the screen comes out separately:
soundings.json (where each depth is printed, and from what zoom), one picture per place name, and the compass rose.
Real shoreline and depths. Style follows the approved look "A1" (chart table).
Usage: make_chart.py WORK_DIR FONT_DIR OUT_DIR [close]
Ludington's pictures cover more than the grid of the rules: WORK_DIR then holds the grid of extend_grid.py. All places are still counted from the
north-west corner of the rules' grid, so some are negative, and the tiles lie in the same squares as before.
With "close" it draws only level 3, for looking closely: 192 points across, with finer lines, as WebP because there are hundreds."""
import json, math, sys, base64, subprocess, io, os
import numpy as np, shapely
from PIL import Image
from scipy import ndimage as nd
from skimage import measure
from sheet import inland, pack_water
work, fonts, out = sys.argv[1:4]; close = sys.argv[4:] == ['close']
g = np.load(f'{work}/grid.npz'); M = json.load(open(f'{work}/grid.json')); depth, elev, lake = g['depth'], g['elev'], g['lake']
WIDE = 'WEST' in M
if WIDE:       # lakes behind the shore that are surveyed only in part, such as Muskegon Lake, are drawn like the other inland lakes
    lake = inland(lake, g['surveyed']); depth = np.where(lake, depth, -1)
PLACE = M.get('place', 'ludington'); HOME = PLACE == 'ludington'
U = 48.5 * M['CELL'] / 1852            # chart units per grid cell: 48.5 units to a nautical mile
H, W = depth.shape; CW, CH = W * U, H * U; PX = 3
OX, OY = (-M['WEST'] * U, -M['NORTH'] * U) if WIDE else (0, 0)       # where the grid begins, in chart points
HW, HH = (M['HOME'][0] * U, M['HOME'][1] * U) if WIDE else (CW, CH)
SX, SY, SW, SH = (-768, -1536, 6144, 6912) if WIDE else (0, 0, CW, CH)   # the sheet that is drawn
xy = lambda lat, lon: ((lon - M['LON0']) * M['KX'] / M['CELL'] * U + OX, (M['LAT1'] - lat) * M['KY'] / M['CELL'] * U + OY)
def path(field, lev, pad, minlen=30, tol=.5, up=1):
    f = np.pad(field.astype(float), 1, constant_values=pad); f = nd.zoom(f, up, order=1) if up > 1 else f; d = []
    n = 2 if close else 1
    for c in measure.find_contours(f, lev):
        if len(c) < minlen: continue
        c = measure.approximate_polygon(c / up, tol / up if up > 1 else tol)
        if close:       # round the corners, which show from this near
            for _ in range(2): p, q = c[:-1], c[1:]; c = np.stack([p * .75 + q * .25, p * .25 + q * .75], 1).reshape(-1, 2); c = np.vstack([c, c[:1]])
        if len(c) > 3: d.append(np.round(np.stack([(c[:, 1] - .5) * U + OX, (c[:, 0] - .5) * U + OY], 1), n))
    return [(q, q.min(0), q.max(0)) for q in d]
def cut(rings, x, y, w, h):
    """The rings as a path, cut well outside this part of the chart, so that a page holds only what it shows."""
    a, b, c, e = x - 30, y - 30, x + w + 30, y + h + 30; d = ''
    for q, lo, hi in rings:
        if lo[0] > c or hi[0] < a or lo[1] > e or hi[1] < b: continue
        parts = [q]
        if lo[0] < a or hi[0] > c or lo[1] < b or hi[1] > e:
            k = shapely.clip_by_rect(shapely.Polygon(q), a, b, c, e)
            parts = [np.asarray(p.exterior.coords) for p in getattr(k, 'geoms', [k]) if p.geom_type == 'Polygon' and not p.is_empty]
        d += ''.join('M' + 'L'.join(f'{v[0]:.2f} {v[1]:.2f}' for v in p) + 'Z' for p in parts)
    return d
sm = nd.gaussian_filter(lake.astype(float), .8)
land = path(1 - sm, .5, 0, 40 if HOME else 9, .35)      # small enough for Granite Island off Marquette
elv = nd.gaussian_filter(elev, .6)
flat = nd.maximum_filter(elev, 3) - nd.minimum_filter(elev, 3) < .12
if 'low' in M: flat &= elev < .6      # by the sea, flat ground higher than this is fields
lab, n = nd.label(nd.binary_opening((flat | (elev < (177.3 if HOME else M.get('low', float(np.median(elev[lake])) + .7)))) & ~lake, iterations=1)); size = nd.sum(np.ones_like(lab), lab, range(1, n + 1))
inner = np.isin(lab, [i + 1 for i, s in enumerate(size) if s > 90]); inner = nd.binary_closing(inner, iterations=2)
innerp = path(nd.gaussian_filter(inner.astype(float), .7), .5, 0, 24, .35)
ft = np.where(lake, depth * 3.28084, 0); fts = nd.gaussian_filter(ft, 5); fts = np.where(lake, fts, 0)
near = g['near'] / M['CELL'] * U
deep = {k: path(fts, k, 0 if k < 700 else 0, 60, .6) for k in (18, 30, 60, 120, 240, 360, 480)}
wl = [path(np.where(lake, near, 0), k, 0, 60, .3) for k in (1.4, 3.1, 5.2, 7.9, 11.3, 15.5)]
def shade(x, y, w, h):
    """The hills in one part of the chart, as a picture that fills it exactly. Light falls from the north-west."""
    m = 6; x, y = x - OX, y - OY; i0, j0, i1, j1 = int(y / U) - m, int(x / U) - m, int((y + h) / U) + m + 2, int((x + w) / U) + m + 2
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
# SOURCE for Muskegon, Point Betsie and Frankfort: Coast Pilot 6, chapter 11. The rest: Wikipedia's lists of lighthouses in Michigan and Wisconsin,
# which take them from the Light List. The same places are in Coast.swift.
if WIDE: LIGHTS += [xy(*p) for p in ((43.22417, -86.34694), (44.69139, -86.25528), (44.63083, -86.25222), (43.05694, -86.25583), (42.77278, -86.2125), (43.37472, -86.42444), (45.00778, -86.09389), (45.01833, -85.50611),
                                     (43.02694, -87.88194), (43.38528, -87.85972), (43.74944, -87.69278), (44.4575, -87.49278), (44.60694, -87.42917), (44.79194, -87.30944), (44.65306, -87.90139))]
if not HOME:      # positions from the United States Coast Pilot 6, chapter 13
    LIGHTS = [xy(*p) for p in {'marquette': [(46.54667, -87.37611), (46.53389, -87.37472), (46.57444, -87.37444), (46.84333, -87.68333), (46.72083, -87.41139), (46.55972, -86.68)],
                                  # Cape Henry and Thimble Shoal: United States Coast Pilot 3, chapter 9
                                  'littlecreek': [(36.92639, -76.00722), (37.01444, -76.23972)]}[PLACE]]
compass = rose(48, 48, 46)
def soundings(gap=36, z0=.15, z1=3.3, kept=()):
    """Depths that keep one size on the screen. The first ones show at every zoom, and more fill in between as there is room.
    `gap` is the least distance between two of them on the screen, in points. Returns [x, y, fathoms, feet, zoom it appears at].
    `kept` are those already printed, within the rules' grid. New ones then fill only the rest of the sheet."""
    r = np.random.default_rng(29); step = gap / z1 * .7; pts = []
    for y in np.arange(SY + 4, SY + SH - 4, step):
        for x in np.arange(SX + 4, SX + SW - 4, step):
            if kept and 0 <= x < HW and 0 <= y < HH: continue
            X, Y = x + r.uniform(-.4, .4) * step, y + r.uniform(-.4, .4) * step; i, j = int((Y - OY) / U), int((X - OX) / U)
            if not (0 <= i < H and 0 <= j < W and lake[i, j]): continue
            v = ft[max(i - 1, 0):i + 2, max(j - 1, 0):j + 2].mean(); fa, fe = (int(v // 6), round(v % 6)) if v < 66 else (round(v / 6), 0)
            if fe == 6: fa, fe = fa + 1, 0
            if v < 2: continue
            free = 9 / near[i, j]        # clear of the shore, and of names and lights
            for ax, ay, l, u, w, d in KEEP:
                x_, y_ = X - ax, Y - ay
                if abs(x_) < 900 and abs(y_) < 900: free = max(free, min((w if x_ > 0 else l) / max(abs(x_), .1), (d if y_ > 0 else u) / max(abs(y_), .1)))
            pts.append((X, Y, fa, fe, free))
    r.shuffle(pts); done = []; wait = sorted(map(tuple, kept), key=lambda q: q[4]); left = pts; z = z0
    while z < z1:       # a depth is kept if nothing kept lies within the gap, looked up in squares one gap wide
        d = gap / z; box = {}; rest = []
        while wait and wait[0][4] <= z: done.append(wait.pop(0))
        for q in done: box.setdefault((int(q[0] / d), int(q[1] / d)), []).append(q)
        for q in left:
            a, b = int(q[0] / d), int(q[1] / d)
            if any(math.hypot(q[0] - k[0], q[1] - k[1]) < gap / k[4] for k in wait if abs(q[1] - k[1]) < d and abs(q[0] - k[0]) < d): continue        # an older depth that comes out later has this place
            if q[4] > z or any(math.hypot(q[0] - n[0], q[1] - n[1]) < d for k in range(a - 1, a + 2) for l in range(b - 1, b + 2) for n in box.get((k, l), ())): rest.append(q); continue
            n = q[:4] + (z,); done.append(n); box.setdefault((a, b), []).append(n)
        left = rest; z *= 1.05
    return [[round(q[0], 1), round(q[1], 1), int(q[2]), int(q[3]), round(q[4], 2)] for q in done if not (kept and 0 <= q[0] < HW and 0 <= q[1] < HH)]
grid = ''
for m in range(0, 60, 5):
    for base in range(int(M['LAT0']), int(M['LAT1']) + 1):
        la = base + m / 60
        if M['LAT0'] < la < M['LAT1']:
            y = xy(la, M['LON0'])[1]; grid += f'M{SX:.1f} {y:.1f}H{SX + SW:.1f}'
for m in range(int(-M['LON1'] - 1) * 60, int(-M['LON0'] + 2) * 60, 5):
    lo = -m / 60; x = xy(M['LAT0'], lo)[0]
    if SX < x < SX + SW: grid += f'M{x:.1f} {SY:.1f}V{SY + SH:.1f}'
hm = xy(44.047, -86.463)
fell = [('Fell', 'imfellenglish_IMFeENrm28P.ttf'), ('FellI', 'imfellenglish_IMFeENit28P.ttf'), ('FellSC', 'imfellenglishsc_IMFeENsc28P.ttf')]
css = ''.join(f"@font-face{{font-family:'{n}';src:url(data:font/ttf;base64,{base64.b64encode(open(f'{fonts}/{f}','rb').read()).decode()})}}" for n, f in fell)
full = f'width="{CW:.1f}" height="{CH:.1f}"'; frame = f'M{SX:.1f} {SY:.1f}H{SX + SW:.1f}V{SY + SH:.1f}H{SX:.1f}Z'
folds = ''.join(f'M{HW*k/10:.0f} {SY:.0f}V{SY + SH:.0f}' for k in range(-30, 30) if SX < HW * k / 10 < SX + SW and (WIDE or 0 < k < 10)) + ''.join(f'M{SX:.0f} {HH*k/8:.0f}H{SX + SW:.0f}' for k in range(-30, 30) if SY < HH * k / 8 < SY + SH and (WIDE or 0 < k < 8))
# The three trestles of the Chesapeake Bay Bridge-Tunnel. Between them the road runs under the two ship channels, and the water is open.
# SOURCE: USGS National Transportation Dataset, Virginia (public domain). The islands at the tunnel ends are in place_grid.py.
TRESTLES = [((36.9190, -76.1297), (36.9447, -76.1214), (36.9592, -76.1161), (36.9648, -76.1132)), ((36.9837, -76.1054), (36.9885, -76.1043), (37.0001, -76.0995), (37.0277, -76.0881), (37.0304, -76.0862)),
            ((37.0474, -76.0608), (37.0567, -76.0488), (37.0820, -76.0110), (37.0877, -75.9997), (37.0924, -75.9750))]
def piers(f):
    if HOME: return f'<path d="{walls}" stroke-linejoin="round" stroke="{ink}" stroke-width="{1.6*f}" fill="none"/>'
    # ends at the lights; where each one leaves the shore is read off the depth grid, and so is approximate
    those = {'marquette': [((46.5455, -87.3765), (46.5385, -87.3775), (46.53389, -87.37472)), ((46.5800, -87.3835), (46.57444, -87.37444))],
             'littlecreek': TRESTLES}[PLACE]
    return ''.join(f'<path d="M{"L".join(f"{a:.2f} {b:.2f}" for a, b in (xy(*p) for p in w))}" stroke="{ink}" stroke-width="{1.6*f}" fill="none"/>' for w in those)
def sheet(x, y, w, h, f=1):       # f makes lines finer
    part = f'x="{x}" y="{y}" width="{w}" height="{h}"'; C_ = lambda k: cut(k, x, y, w, h); ground = C_(land)
    return f'''<svg width="{w}" height="{h}" viewBox="{x} {y} {w} {h}" xmlns="http://www.w3.org/2000/svg" style="display:block"><defs>
<filter id="paper" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency=".012" numOctaves="5" seed="4"/><feColorMatrix values="0 0 0 0 .45  0 0 0 0 .28  0 0 0 0 .1  0 0 0 1.5 -.62"/></filter>
<filter id="grain" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency="{.8/f}" numOctaves="2" seed="9"/><feColorMatrix values="0 0 0 0 .2  0 0 0 0 .14  0 0 0 0 .08  0 0 0 .5 -.2"/></filter>
<clipPath id="L"><path d="{ground}" clip-rule="evenodd"/></clipPath><clipPath id="in"><rect x="{SX+4}" y="{SY+4}" width="{SW-8:.0f}" height="{SH-8:.0f}"/></clipPath></defs>
<path d="{frame}" fill="#d1d9c4"/><path d="{C_(deep[60])}" fill="#e4e1c8" fill-rule="evenodd"/><path d="{C_(deep[120])}" fill="#ece1c4" fill-rule="evenodd"/>
<g clip-path="url(#in)" fill="none" stroke="{ink}" stroke-width="{.55*f}" stroke-dasharray="{.5*f} {2.4*f}" stroke-linecap="round">{''.join(f'<path d="{C_(d)}"/>' for d in deep.values())}</g>
<g fill="none" stroke="#2b4a55">{''.join(f'<path d="{C_(d)}" stroke-width="{(.6-.06*i)*f}" opacity="{.85-.1*i}"/>' for i, d in enumerate(wl))}</g>
<path d="{ground}" fill="#eadcb8" fill-rule="evenodd"/>
<g clip-path="url(#L)"><image href="data:image/png;base64,{shade(x, y, w, h)}" {part} preserveAspectRatio="none" style="mix-blend-mode:multiply" opacity=".78"/></g>
<path d="{C_(innerp)}" fill="#c3d3c6" stroke="{ink}" stroke-width="{.5*f}"/><path d="{ground}" fill="none" stroke="{ink}" stroke-width="{1.1*f}"/>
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
    'little-sable': (*xy(43.65167, -86.53889), 2, 20, 122, 10, T(22, -2, 'Little Sable Pt.', 14, 'FellI'), .3),
    'hamlin-lake': (*hm, 32, 14, 32, 20, T(0, 0, 'Hamlin', 12, 'FellI', C) + T(0, 12, 'Lake', 12, 'FellI', C), .55),
    'ludington': town(43.9553, -86.4526, 'Ludington', 1), 'pentwater': town(43.7817, -86.4331, 'Pentwater', 1), 'manistee': town(44.2444, -86.3243, 'Manistee', 1),
    'manitowoc': town(44.0886, -87.6576, 'Manitowoc', -1), 'two-rivers': town(44.1539, -87.5692, 'Two Rivers', -1), 'kewaunee': town(44.4583, -87.5031, 'Kewaunee', -1), 'sheboygan': town(43.7508, -87.7145, 'Sheboygan', -1)}
if WIDE: names |= {
    'muskegon': town(43.2340, -86.2750, 'Muskegon', 1), 'grand-haven': town(43.0631, -86.2284, 'Grand Haven', 1), 'whitehall': town(43.4100, -86.3487, 'Whitehall', 1), 'holland': town(42.7876, -86.1300, 'Holland', 1),
    'frankfort': town(44.6336, -86.2200, 'Frankfort', 1), 'leland': town(45.0231, -85.7500, 'Leland', 1), 'traverse-city': town(44.7631, -85.6206, 'Traverse City', -1),
    'milwaukee': town(43.0389, -87.9065, 'Milwaukee', -1), 'port-washington': town(43.3872, -87.8756, 'Port Washington', -1), 'algoma': town(44.6089, -87.4326, 'Algoma', -1), 'sturgeon-bay': town(44.8342, -87.3770, 'Sturgeon Bay', 1), 'green-bay': town(44.5133, -88.0133, 'Green Bay', -1),
    'point-betsie': (*xy(44.69139, -86.25528), 2, 20, 96, 10, T(12, -4, 'Pt. Betsie', 14, 'FellI'), .3), 'sleeping-bear': (*xy(44.9083, -86.0500), 2, 20, 128, 10, T(12, -4, 'Sleeping Bear Pt.', 14, 'FellI'), .3),
    'south-manitou': (*xy(45.012, -86.118), 60, 8, 60, 20, T(0, 0, 'S. Manitou', 12, 'FellI', C) + T(0, 12, 'Island', 12, 'FellI', C), .4)}
def cape(p, text, z=.3): return (*xy(*p), 2, 20, 16 + round(7 * len(text)), 10, T(12, -4, text, 14, 'FellI'), z)
if PLACE == 'marquette':
    names = {'marquette': town(46.5330, -87.4000, 'Marquette', -1), 'munising': town(46.4111, -86.6479, 'Munising', 1), 'big-bay': town(46.8180, -87.7300, 'Big Bay', -1),
             'granite-island': cape((46.72083, -87.41139), 'Granite I.'), 'big-bay-point': cape((46.84333, -87.68333), 'Big Bay Pt.'),
             'presque-isle': cape((46.59333, -87.38), 'Presque Isle Pt.', .4), 'grand-island': cape((46.55972, -86.68), 'Grand I.')}
if PLACE == 'littlecreek':
    names = {'cape-henry': cape((36.9290, -76.0072), 'Cape Henry'), 'cape-charles': cape((37.1230, -75.9700), 'Cape Charles', .3), 'virginia-beach': town(36.8450, -75.9760, 'Virginia Beach', -1),
             'little-creek': town(36.9130, -76.1780, 'Little Creek', -1), 'lynnhaven': town(36.9000, -76.0930, 'Lynnhaven', 1), 'norfolk': town(36.8800, -76.2900, 'Norfolk', 1), 'hampton': town(37.0300, -76.3400, 'Hampton', -1),
             'thimble-shoal': cape((37.01444, -76.23972), 'Thimble Shoal', .4), 'first-island': cape((36.9650, -76.1131), 'First Island', .6), 'second-island': cape((36.9825, -76.1058), 'Second Island', .6),
             'third-island': cape((37.0315, -76.0850), 'Third Island', .6), 'fourth-island': cape((37.0465, -76.0621), 'Fourth Island', .6), 'fishermans-island': cape((37.0900, -75.9650), "Fisherman's I.", .4)}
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
parts = [(i, j) for j in range(math.floor(SY / PART), math.ceil((SY + SH) / PART)) for i in range(math.floor(SX / PART), math.ceil((SX + SW) / PART))]
jobs = [(f'part-{i}-{j}', sheet(i * PART - MARGIN, j * PART - MARGIN, PART + 2 * MARGIN, PART + 2 * MARGIN), PART + 2 * MARGIN, PART + 2 * MARGIN, PX, False) for i, j in parts]
jobs += [('rose', f'<svg width="96" height="96" viewBox="0 0 96 96" xmlns="http://www.w3.org/2000/svg" style="display:block">{compass}</svg>', 96, 96, 6, True)]
for n_, (x, y, l, u, r, d, body, _) in names.items():
    jobs.append((f'name-{n_}', f'<svg width="{l+r}" height="{u+d}" viewBox="{-l} {-u} {l+r} {u+d}" xmlns="http://www.w3.org/2000/svg" style="display:block"><g fill="{ink}">{body}</g></svg>', l + r, u + d, 6, True))
with ThreadPoolExecutor(4) as ex: list(ex.map(lambda j: shoot(*j), jobs))
for f in os.listdir(out):
    if f.startswith('chart-') and not f.startswith('chart-3'): os.remove(f'{out}/{f}')
whole = Image.new('RGB', (math.ceil(SW / PART) * PART * PX, math.ceil(SH / PART) * PART * PX))
for i, j in parts: whole.paste(paler(f'part-{i}-{j}', MARGIN * PX), (int(i * PART - SX) * PX, int(j * PART - SY) * PX))
whole = whole.crop((0, 0, round(SW * PX), round(SH * PX)))
# "whole" is the chart in one soft picture. Levels 0, 1 and 2 are tiles 1,536, 768 and 384 points across and 1,152 pixels wide, or 768 pixels
# for the sharpest ones away from any shore. They are counted from the sheet's own corner, and each carries a little more all round so that no seam shows.
soft = .375 if WIDE else .75
whole.resize((round(SW * soft), round(SH * soft)), Image.LANCZOS).save(f'{out}/chart-whole.jpg', quality=82); count = 1; small = 0
shore = nd.zoom(nd.maximum_filter(lake, 5) & ~nd.minimum_filter(lake, 5), .25, order=0) if WIDE else None
def shored(x, y, a):       # does this square of the chart hold any shoreline, or any water at all?
    i0, j0, k = int(max((y - OY) / U, 0)), int(max((x - OX) / U, 0)), int(a / U) + 2; b = lake[i0:i0 + k, j0:j0 + k]; return b.any() and not b.all(), b.any()
def save(t):
    level, i, j = t; a = {0: 1536, 1: 768, 2: 384}[level]; m = a / 1152 * 2; n = 1156
    x, y = i * a, j * a; mixed, wet = shored(x + SX, y + SY, a); home = 0 <= x + SX < HW - 1 and 0 <= y + SY < HH - 1
    if level == 2 and WIDE and not home:
        if not wet and not shored(x + SX - a, y + SY - a, 3 * a)[1]: return 0       # deep inland, where nothing happens, level 1 is enough
        if not mixed: n = 771
    box_ = [round((v - m) * PX) for v in (x, y)] + [round((v + a + m) * PX) for v in (x, y)]
    im = edge.crop([v + 12 for v in box_]).resize((n, n), Image.LANCZOS) if box_[2] - box_[0] != n else edge.crop([v + 12 for v in box_])
    im.save(f'{out}/chart-{level}-{i}-{j}.webp', quality=78 if level < 2 else 74, method=5); return 1
extra = 1536 * PX; edge = Image.new('RGB', (whole.width + 12 + extra, whole.height + 12 + extra), (0xd8, 0xd6, 0xc4)); edge.paste(whole.crop((0, 0, whole.width, 1)).resize((whole.width, 12)), (12, 0)); edge.paste(whole.crop((0, 0, 1, whole.height)).resize((12, whole.height)), (0, 12))
edge.paste(whole.crop((whole.width - 1, 0, whole.width, whole.height)).resize((extra, whole.height)), (12 + whole.width, 12)); edge.paste(whole.crop((0, whole.height - 1, whole.width, whole.height)).resize((whole.width, extra)), (12, 12 + whole.height)); edge.paste(whole, (12, 12))
todo = [(l, i, j) for l, a in ((0, 1536), (1, 768), (2, 384)) if WIDE or l for i in range(math.ceil(SW / a)) for j in range(math.ceil(SH / a))]
with ThreadPoolExecutor(4) as ex: count += sum(ex.map(save, todo))
print(count, 'tiles', whole.size, SW, SH)
flat('rose', (0x8c, 0x1f, 0x3a)); before = [q for q in json.load(open(f'{out}/soundings.json')) if 0 <= q[0] < HW and 0 <= q[1] < HH] if WIDE else []
q = sorted(before + soundings(z1=1.5, kept=before), key=lambda q: q[4]) if WIDE else soundings(); json.dump(q, open(f'{out}/soundings.json', 'w'), separators=(',', ':')); print(len(q), 'soundings')
for n_ in names: flat(f'name-{n_}')
json.dump(dict(x=SX, y=SY, width=SW, height=SH, note='Chart points: 48.5 to a nautical mile, origin at the north-west corner. The picture sits with its anchor on (x, y).',
    names=[dict(file=f'name-{n_}', x=round(x, 1), y=round(y, 1), width=round(l + r, 1), height=u + d, anchorX=round(l, 1), anchorY=u, zoom=z) for n_, (x, y, l, u, r, d, _, z) in names.items()]), open(f'{out}/names.json', 'w'), indent=1)
# water mask at 1 pixel per point: white is open water, black is land and inland lakes
g_ = nd.gaussian_filter(lake.astype('f4'), .8); I, J = [(np.arange(round(n)) + .5 + a - b) / U - .5 for n, a, b in ((SH, SY, OY), (SW, SX, OX))]
m = np.concatenate([nd.map_coordinates(g_, np.meshgrid(k, J, indexing='ij'), order=1, mode='nearest') for k in np.array_split(I, 16)]); m = np.clip((m - .5) * 4, 0, 1)
if WIDE: j = json.load(open(f'{out}/names.json')); j['water'] = pack_water((m * 255).astype('u1'), SX, SY, out); json.dump(j, open(f'{out}/names.json', 'w'), separators=(',', ':'))
else: Image.fromarray((m * 255).astype('u1')).save(f'{out}/water-mask.png')
