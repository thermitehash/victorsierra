"""Packs the sharp coastline that the app draws when the world map is zoomed in, and the bare paper behind it.

Source: Natural Earth, 1:10m land, minor islands and lakes, public domain (naturalearthdata.com).
Run: python3 make_coast.py [folder for downloads]. Needs shapely and Pillow. Run `make_world.py` first: it draws the paper too.
Written for `WorldCoast` in App/Career/WorldCoast.swift, which must match. All little-endian:
  two levels, a coarse one and a fine one, each COLS x ROWS squares of the picture from the top left, and in each square
  four groups (land, lakes, coast, lake shores), each a count of outlines, and each outline a count of points and the points,
  every number 16 bits. A point is (pixel of the picture + 8) x 19.
"""
import json, math, os, struct, sys, urllib.request
from shapely import affinity, make_valid, set_precision
from shapely.geometry import Polygon, box, shape
from shapely.ops import unary_union, linemerge
from shapely import transform
from shapely.strtree import STRtree
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); cache = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else '/tmp/world'; os.makedirs(cache, exist_ok=True)
W, H, WEST, EAST, NORTH = 3344, 2354, 131, 319, 71          # as in make_world.py
COLS, ROWS, PAD, STEP = 32, 23, 8, 19
k = W / (EAST - WEST)
def load(n):
    p = f'{cache}/{n}.geojson'
    if not os.path.exists(p): urllib.request.urlretrieve(f'https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/{n}.geojson', p)
    return json.load(open(p))['features']
def m(lat): return np.degrees(np.log(np.tan(np.pi / 4 + np.radians(np.clip(lat, -80, 83)) / 2)))
def flat(x, y): return (np.asarray(x) - WEST) * k, (m(NORTH) - m(np.asarray(y))) * k
window = box(-PAD, -PAD, W + PAD, H + PAD)
def area(*names):
    out = []
    for n in names:
        for f in load(n):
            if not f['geometry']: continue
            g = shape(f['geometry'])
            for turn in (0, 360):
                q = transform(affinity.translate(g, turn), lambda c: np.column_stack(flat(c[:, 0], c[:, 1])))
                if q.intersects(window): out.append(make_valid(q))
    # Joining also closes the cut the data has at 180 degrees, which is no coast.
    return set_precision(unary_union(out), 1e-4)
def polygons(g): return [p for p in getattr(g, 'geoms', [g]) for p in (polygons(p) if hasattr(p, 'geoms') else [p]) if p.geom_type == 'Polygon' and p.area > 0]
def lines(g):
    if g.geom_type in ('MultiLineString', 'GeometryCollection'): g = [l for l in g.geoms if l.geom_type == 'LineString']; g = linemerge(g) if len(g) > 1 else g[0] if g else None
    return [] if g is None else [l for l in getattr(g, 'geoms', [g]) if l.geom_type == 'LineString' and l.length > 0]
def pack(paths):
    out, n = b'', 0
    for p in paths:
        q = [(round((a + PAD) * STEP), round((b + PAD) * STEP)) for a, b in p]; q = [c for i, c in enumerate(q) if i == 0 or c != q[i - 1]]
        if len(q) < 2: continue
        assert all(0 <= v < 65536 for c in q for v in c); n += 1
        out += struct.pack('<H', len(q)) + struct.pack(f'<{2 * len(q)}H', *[v for c in q for v in c])
    return struct.pack('<H', n) + out
land, lakes = area('ne_10m_land', 'ne_10m_minor_islands'), area('ne_10m_lakes')
data, points = b'', 0
# The coarse level is for the first steps in, where the fine one would only be slower. The squares overlap, so no seam shows between them.
for coarse, tiny, pond, overlap in ((0.35, 0.6, 8, 2), (0.045, 0, 0, 0.6)):
    def level(g, smallest):
        ps = [q for p in polygons(g) if p.area > smallest for q in polygons(make_valid(p.simplify(coarse)))]
        edge = [r for p in ps for r in (p.exterior, *p.interiors)]
        return ps, STRtree(ps), edge, STRtree(edge)
    (lp, lt, le, lz), (ap, at, ae, az) = level(land, tiny), level(lakes, pond); w, h = W / COLS, H / ROWS; start = len(data)
    for r in range(ROWS):
        for c in range(COLS):
            x0, y0 = c * w if c else -PAD, r * h if r else -PAD; x1, y1 = (c + 1) * w if c < COLS - 1 else W + PAD, (r + 1) * h if r < ROWS - 1 else H + PAD
            cell = box(x0, y0, x1, y1); wide = box(max(x0 - overlap, -PAD), max(y0 - overlap, -PAD), min(x1 + overlap, W + PAD), min(y1 + overlap, H + PAD))
            def fill(ps, t): return [list(ring.coords) for i in t.query(wide) for q in polygons(ps[i].intersection(wide)) for ring in (q.exterior, *q.interiors)]
            def ink(es, t): return [list(l.coords) for i in t.query(cell) for l in lines(es[i].intersection(cell))]
            for part in (fill(lp, lt), fill(ap, at), ink(le, lz), ink(ae, az)): data += pack(part)
    print('level', coarse, (len(data) - start) // 1024, 'KB')
out = os.path.abspath(os.path.join(here, '../../App/Resources/Art/world-coast.bin')); open(out, 'wb').write(data); print(out, len(data) // 1024, 'KB')
