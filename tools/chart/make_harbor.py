"""Draw the close-up chart: the shoreline, breakwaters, docks and depth lines as shapes, so they stay sharp however near the chart is.

Ludington harbor (4 by 4 km) comes from a 1 metre survey: USACE National Coastal Mapping Program topobathy lidar, 2019, public domain,
https://noaa-nos-coastal-lidar-pds.s3.amazonaws.com/dem/USACE_Lake_Mich_MI_DEM_2019_9920/ . Where the laser could not reach the bottom
of the dredged harbor, and inland of the survey, Terrarium tiles at zoom 15 say what is water. Everywhere else the shapes are the
50 metre shoreline and depth lines of `make_chart.py`, with their corners rounded. The two are blended over 400 metres.
Usage: make_harbor.py WORK_DIR CACHE_DIR OUT_DIR        WORK_DIR holds grid.npz and grid.json from make_grid.py; run after make_chart.py
The app reads close.bin, which extend_close.py packs from the close.json made here.
"""
import json, math, os, sys, urllib.request, io
from concurrent.futures import ThreadPoolExecutor
import numpy as np, rasterio
from PIL import Image
from scipy import ndimage as nd
from skimage import measure
from rasterio.warp import transform
from shapely.geometry import Polygon, LineString, box
from shapely.ops import unary_union
work, cache, out = sys.argv[1:4]; os.makedirs(cache, exist_ok=True)
X0, Y1, N = 540998.5, 4869000.5, 4002          # the survey's north-west corner, UTM 16 north, metres
WATER = 177.0                                    # IGLD 1985. Land is what stands above this.
SITE = 'https://noaa-nos-coastal-lidar-pds.s3.amazonaws.com/dem/USACE_Lake_Mich_MI_DEM_2019_9920/2019_NCMP_MI_Michigan_16TEP{}_BareEarth_1mGrid.tif'
a = np.full((N, N), np.nan, 'f4')
def get(k):
    p = f'{cache}/n{k}.tif'
    if not os.path.exists(p): urllib.request.urlretrieve(SITE.format(k), p)
    return p
with ThreadPoolExecutor(6) as ex: files = list(ex.map(get, [f'{x}{y}' for x in range(41, 45) for y in range(65, 69) if (x, y) != (44, 68)]))
for p in files:
    s = rasterio.open(p); b = s.read(1).astype('f4'); b[np.abs(b) > 1e4] = np.nan
    j, i = round(s.transform.c - X0), round(Y1 - s.transform.f); v = a[i:i + b.shape[0], j:j + b.shape[1]]; b = b[:v.shape[0], :v.shape[1]]; v[:] = np.where(np.isfinite(b), b, v)
S = 2; a = a[::S, ::S]; n = a.shape[0]            # every second metre is plenty for the shapes
gx, gy = np.meshgrid(X0 + (np.arange(n) + .5) * S, Y1 - (np.arange(n) + .5) * S)
k = 40                                           # longitude and latitude are worked out on a coarse net and filled in between
lo, la = transform('EPSG:26916', 'EPSG:4326', gx[::k, ::k].ravel(), gy[::k, ::k].ravel()); sh = gx[::k, ::k].shape
at = np.meshgrid(np.arange(n) / k, np.arange(n) / k, indexing='ij')
lon, lat = (nd.map_coordinates(np.array(v).reshape(sh), at, order=1, mode='nearest') for v in (lo, la))
# `mode=nearest` flattens the last strip, so it is continued by hand.
for v in (lon, lat):
    m = (sh[0] - 1) * k; v[m:, :] = v[m - 1:m, :] + (v[m - 1:m, :] - v[m - 2:m - 1, :]) * np.arange(1, n - m + 1)[:, None]; v[:, m:] = v[:, m - 1:m] + (v[:, m - 1:m] - v[:, m - 2:m - 1]) * np.arange(1, n - m + 1)[None]
# water in the gaps, from Terrarium
Z = 15; q = 2 ** Z; TX = (lon + 180) / 360 * q; TY = (1 - np.arcsinh(np.tan(np.radians(lat))) / math.pi) / 2 * q
x0, x1, y0, y1 = int(TX.min()), int(TX.max()), int(TY.min()), int(TY.max()); E = np.zeros(((y1 - y0 + 1) * 256, (x1 - x0 + 1) * 256), 'f4')
def tile(t):
    p = f'{cache}/t{t[0]}_{t[1]}.png'
    if not os.path.exists(p): urllib.request.urlretrieve(f'https://elevation-tiles-prod.s3.amazonaws.com/terrarium/{Z}/{t[0]}/{t[1]}.png', p)
    e = np.asarray(Image.open(p).convert('RGB')).astype('f4'); return t, e[..., 0] * 256 + e[..., 1] + e[..., 2] / 256 - 32768
with ThreadPoolExecutor(8) as ex:
    for (x, y), e in ex.map(tile, [(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)]): E[(y - y0) * 256:(y - y0 + 1) * 256, (x - x0) * 256:(x - x0 + 1) * 256] = e
far = nd.map_coordinates(E, [(TY - y0) * 256 - .5, (TX - x0) * 256 - .5], order=1)
gap = np.isnan(a); land = np.where(gap, far > 177.15, a > WATER)
lab, c = nd.label(~land); size = nd.sum(~land, lab, range(1, c + 1)); land |= np.isin(lab, [i + 1 for i, v in enumerate(size) if v * S * S < 2500])      # puddles
lab, c = nd.label(land); size = nd.sum(land, lab, range(1, c + 1)); land &= ~np.isin(lab, [i + 1 for i, v in enumerate(size) if v * S * S < 60])           # specks
# the 50 metre shoreline at the same places
g = np.load(f'{work}/grid.npz'); M = json.load(open(f'{work}/grid.json')); depth, elev, lake = g['depth'], g['elev'], g['lake']
H, W = depth.shape; U = 48.5 * M['CELL'] / 1852; CW, CH = W * U, H * U
cx, cy = (lon - M['LON0']) * M['KX'] / M['CELL'], (M['LAT1'] - lat) * M['KY'] / M['CELL']       # grid cells
old = nd.map_coordinates(nd.gaussian_filter(lake.astype('f4'), .8), [cy - .5, cx - .5], order=1) < .5
# Inland lakes are not open water in the grid, so inside the survey's middle only the survey counts.
sdf = lambda m: (nd.distance_transform_edt(~m) - nd.distance_transform_edt(m)) * S            # metres, negative on land
edge = np.minimum.reduce([np.arange(n)[None].repeat(n, 0), np.arange(n)[:, None].repeat(n, 1), n - 1 - np.arange(n)[None].repeat(n, 0), n - 1 - np.arange(n)[:, None].repeat(n, 1)]) * S
mix = np.clip(edge / 400, 0, 1); mix = mix * mix * (3 - 2 * mix); d = sdf(land) * mix + sdf(old) * (1 - mix)
chart = lambda i, j: (np.interp(j, np.arange(n), cx[n // 2]) * U, np.interp(i, np.arange(n), cy[:, n // 2]) * U)
def where(c):       # rows and columns to chart points
    i, j = c[:, 0], c[:, 1]; return np.stack([nd.map_coordinates(cx, [i, j], order=1, mode='nearest') * U, nd.map_coordinates(cy, [i, j], order=1, mode='nearest') * U], 1)
def rings(f, level, tol, pad):
    p = np.pad(f, 1, constant_values=pad); r = []
    for c in measure.find_contours(p, level):
        c = where(np.clip(c - 1, 0, n - 1)); c = measure.approximate_polygon(c, tol)
        if len(c) > 3: r.append(c)
    return r
def area(rs):       # rings, some of them holes, to one shape
    s = Polygon()
    for c in sorted((Polygon(c).buffer(0) for c in rs), key=lambda p: -p.area): s = s.symmetric_difference(c)
    return s.buffer(0)
frame = Polygon([where(np.array([[i, j]], float))[0] for i, j in ((0, 0), (0, n - 1), (n - 1, n - 1), (n - 1, 0))]).buffer(-.05)
METRE = 48.5 / 1852
def coarse(field, lev, pad, least, tol):
    r = []
    for c in measure.find_contours(np.pad(field.astype(float), 1, constant_values=pad), lev):
        if len(c) < least: continue
        c = measure.approximate_polygon(c, tol)
        for _ in range(3): p, q_ = c[:-1], c[1:]; c = np.stack([p * .75 + q_ * .25, p * .25 + q_ * .75], 1).reshape(-1, 2); c = np.vstack([c, c[:1]])
        if len(c) > 3: r.append(np.stack([(c[:, 1] - .5) * U, (c[:, 0] - .5) * U], 1))
    return r
sm = nd.gaussian_filter(lake.astype(float), .8)
inside = area(rings(-d, 0, 1.0 * METRE, -1e3)).intersection(frame)
allland = unary_union([area(coarse(1 - sm, .5, 0, 40, .35)).difference(frame), inside]).buffer(.0004).buffer(-.0004)
# inland lakes, found as in make_chart.py
elv = nd.gaussian_filter(elev, .6); flat_ = nd.maximum_filter(elev, 3) - nd.minimum_filter(elev, 3) < .12
lab, c = nd.label(nd.binary_opening((flat_ | (elev < 177.3)) & ~lake, iterations=1)); size = nd.sum(np.ones_like(lab), lab, range(1, c + 1))
inner = nd.binary_closing(np.isin(lab, [i + 1 for i, s in enumerate(size) if s > 90]), iterations=2)
lakes = area(coarse(nd.gaussian_filter(inner.astype(float), .7), .5, 0, 24, .35)).difference(frame.buffer(-400 * METRE)).intersection(allland)
ft = np.where(lake, depth * 3.28084, 0); fts = np.where(lake, nd.gaussian_filter(ft, 5), 0)
deep = {k: area(coarse(fts, k, 0, 60, .6)) for k in (18, 30, 60, 120, 240, 360, 480)}
# Near the harbor the 18 foot line comes from the survey.
fine = np.where(gap, np.nan, (176.6 - a) * 3.28084); hole = np.isnan(fine); base = nd.map_coordinates(ft, [cy - .5, cx - .5], order=1)
fine = nd.gaussian_filter(np.where(hole, base, fine), 6); fine = np.where(land, 0, fine * mix + base * (1 - mix))
# waterlines: the thin lines that follow the shore
lines = {}
def cut(shape, kind, w=0):          # into squares, so only what is on the screen is drawn
    A = 32
    for i in range(int(CW // A) + 1):
        for j in range(int(CH // A) + 1):
            part = shape.intersection(box(i * A, j * A, i * A + A, j * A + A))
            if part.is_empty: continue
            yield f'{i},{j}', part
cells = {}
def flat(c): return [round(v, 3) for p in c for v in p]
def fill(shape, name):
    for k_, p in cut(shape, name):
        for q_ in getattr(p, 'geoms', [p]):
            if q_.geom_type == 'Polygon' and q_.area > 1e-5: cells.setdefault(k_, {}).setdefault(name, []).extend(flat(r.coords) for r in [q_.exterior, *q_.interiors])
def stroke(line, name):
    for k_, p in cut(line, name):
        for q_ in getattr(p, 'geoms', [p]):
            if q_.geom_type == 'LineString' and q_.length > 1e-4: cells.setdefault(k_, {}).setdefault(name, []).append(flat(q_.coords))
border = box(.3, .3, CW - .3, CH - .3)
fill(allland, 'land'); stroke(allland.boundary.intersection(border), 'shore')
fill(lakes, 'lake'); stroke(lakes.boundary.intersection(border), 'shore')
for k_ in (60, 120): fill(deep[k_].difference(allland), f'deep{k_}')
for k_, s in deep.items(): stroke(s.boundary.intersection(border).difference(allland.buffer(.2)), 'depth')
for i, m in enumerate((14, 34, 62)): stroke(allland.simplify(1.5 * METRE).buffer(m * METRE, quad_segs=3).simplify(1.2 * METRE).boundary.intersection(border), f'ripple{i}')
json.dump(dict(cell=32, cells=cells), open(f'{out}/close.json', 'w'), separators=(',', ':'))
print('close.json', os.path.getsize(f'{out}/close.json') // 1000, 'KB', len(cells), 'squares')
# the ground of the harbor: streets, dunes and docks, as a soft shadow with the light from the north-west
h = nd.gaussian_filter(np.where(gap, far, a), 1.0); gy_, gx_ = np.gradient(h, S); shade = np.clip(.97 - (gx_ + gy_) * 1.5, .55, 1.0)
known = nd.gaussian_filter((~gap).astype('f4'), 12) * nd.gaussian_filter((~nd.binary_dilation(gap, iterations=8)).astype('f4'), 8); fade = np.clip(mix * 1.5, 0, 1) * np.clip(known, 0, 1) * nd.gaussian_filter(land.astype('f4'), .7)
alpha = np.clip((1 - shade) * fade * 1.15, 0, 1)
# The picture is laid on the chart as a rectangle, so it is drawn again on the chart's own axes.
l, t = cx[n // 2, 0] * U, cy[0, n // 2] * U; r_, b_ = cx[n // 2, -1] * U, cy[-1, n // 2] * U
P = 2000; I = np.linspace(t, b_, P) / U; J = np.linspace(l, r_, P) / U
fi, fj = np.gradient(cy, axis=0).mean(), np.gradient(cx, axis=1).mean(); si, sj = np.gradient(cx, axis=0).mean(), np.gradient(cy, axis=1).mean()
A = np.linalg.inv(np.array([[fi, sj], [si, fj]])); JJ, II = np.meshgrid(J, I); o = np.stack([II - cy[0, 0], JJ - cx[0, 0]]); rc = np.tensordot(A, o, 1)
img = nd.map_coordinates(alpha, rc, order=1, cval=0)
rgba = np.zeros((P, P, 4), 'u1'); rgba[..., :3] = (0x3a, 0x2c, 0x1c); rgba[..., 3] = (img * 255).astype('u1'); Image.fromarray(rgba).save(f'{out}/harbor-ground.webp', quality=70, alpha_quality=60, method=6)
# depths printed near the harbor, more of them the nearer the chart is; and none left standing on a dock
old_s = json.load(open(f'{out}/soundings.json')); from shapely.prepared import prep; from shapely.geometry import Point
clear = prep(allland.buffer(10 * METRE)); keep = [s for s in old_s if s[4] < 3.4 and not clear.contains(Point(s[0], s[1]))]
near = [s for s in keep if frame.buffer(3).contains(Point(s[0], s[1]))]; rnd = np.random.default_rng(31); pts = []
for _ in range(9000):
    i, j = rnd.uniform(60, n - 60, 2); x, y = where(np.array([[i, j]]))[0]; v = fine[int(i), int(j)]
    if v < 2 or clear.contains(Point(x, y)): continue
    fa, fe = (int(v // 6), round(v % 6)) if v < 66 else (round(v / 6), 0); fa, fe = (fa + 1, 0) if fe == 6 else (fa, fe); pts.append((x, y, fa, fe))
new = []; z = 3.5
while z < 18:
    gap_ = 42 / z; rest = []
    for q_ in pts:
        if any(abs(q_[0] - s[0]) < gap_ and abs(q_[1] - s[1]) < gap_ and math.hypot(q_[0] - s[0], q_[1] - s[1]) < gap_ for s in near): rest.append(q_); continue
        s = [round(q_[0], 2), round(q_[1], 2), int(q_[2]), int(q_[3]), round(z, 2)]; near.append(s); new.append(s)
    pts = rest; z *= 1.12
json.dump(sorted(keep, key=lambda s: s[4]) + new, open(f'{out}/soundings.json', 'w'), separators=(',', ':')); print(len(old_s), 'soundings before,', len(keep), 'kept,', len(new), 'new')
print('ground', dict(x=round(float(l), 3), y=round(float(t), 3), width=round(float(r_ - l), 3), height=round(float(b_ - t), 3)))
import pickle; pickle.dump(dict(land=allland, deep=deep), open(f'{work}/close.pkl', 'wb'))
