"""Carry the close-up shapes of close.json over the rest of the sheet that make_chart.py draws, from the grid of extend_grid.py.
The squares of the rules' grid, with the harbor in them, are left as make_harbor.py made them.
Usage: extend_close.py WORK_DIR CLOSE_JSON OUT_DIR        run after make_harbor.py, whose close.json this packs into close.bin for the app
"""
import json, os, struct, sys
import numpy as np
from scipy import ndimage as nd
from skimage import measure
from shapely import clip_by_rect, make_valid
from shapely.geometry import Polygon, box
from shapely.ops import unary_union
from sheet import inland
work, first, out = sys.argv[1:4]
g = np.load(f'{work}/grid.npz'); M = json.load(open(f'{work}/grid.json')); U = 48.5 * M['CELL'] / 1852; METRE = 48.5 / 1852
lake = inland(g['lake'], g['surveyed']); depth = np.where(lake, g['depth'], -1); elev = g['elev']
OX, OY = -M['WEST'] * U, -M['NORTH'] * U; HW, HH = M['HOME'][0] * U, M['HOME'][1] * U; SX, SY, SW, SH = -768, -1536, 6144, 6912; A = 32
def rings(field, lev, pad, least, tol):
    r = []
    for c in measure.find_contours(np.pad(field.astype('f4'), 1, constant_values=pad), lev):
        if len(c) < least: continue
        c = measure.approximate_polygon(c, tol)
        for _ in range(2): p, q = c[:-1], c[1:]; c = np.stack([p * .75 + q * .25, p * .25 + q * .75], 1).reshape(-1, 2); c = np.vstack([c, c[:1]])
        if len(c) > 3: r.append(Polygon(np.stack([(c[:, 1] - .5) * U + OX, (c[:, 0] - .5) * U + OY], 1)))
    return r
sm = nd.gaussian_filter(lake.astype('f4'), .8); land = rings(1 - sm, .5, 0, 40, .35)
flat_ = nd.maximum_filter(elev, 3) - nd.minimum_filter(elev, 3) < .12; lab, c = nd.label(nd.binary_opening((flat_ | (elev < 177.3)) & ~lake, iterations=1)); size = np.bincount(lab.ravel())
inner = nd.binary_closing((size[lab] > 90) & (lab > 0), iterations=2); lakes = rings(nd.gaussian_filter(inner.astype('f4'), .7), .5, 0, 24, .35)
ft = np.where(lake, depth * 3.28084, 0); fts = np.where(lake, nd.gaussian_filter(ft, 5), 0); deep = {k: rings(fts, k, 0, 60, .6) for k in (18, 30, 60, 120, 240, 360, 480)}
def area(rs, b):       # the rings in one part of the sheet as one shape, some of them holes
    s = Polygon(); parts = [make_valid(p).intersection(b) for p in rs if p.bounds[0] < b.bounds[2] and p.bounds[2] > b.bounds[0] and p.bounds[1] < b.bounds[3] and p.bounds[3] > b.bounds[1]]
    for p in sorted(parts, key=lambda p: -p.area): s = s.symmetric_difference(p)
    return s.buffer(0)
f = json.load(open(first)); home = lambda i, j: 0 <= i * A < HW and 0 <= j * A < HH
cells = {k: v for k, v in f['cells'].items() if home(*map(int, k.split(',')))}
flat = lambda c: [round(v, 2) for p in c for v in p]
def put(k, name, rows): cells.setdefault(k, {}).setdefault(name, []).extend(rows)
def fill(s, k, b, name):
    for q in getattr(p := s.intersection(b), 'geoms', [p]):
        if q.geom_type == 'Polygon' and q.area > 1e-3: put(k, name, [flat(r.coords) for r in (q.exterior, *q.interiors)])
def stroke(l, k, b, name):
    for q in getattr(p := l.intersection(b), 'geoms', [p]):
        if q.geom_type == 'LineString' and q.length > .02: put(k, name, [flat(q.coords)])
S = 256
for x in range(SX, SX + SW, S):
    for y in range(SY, SY + SH, S):
        if x >= 0 and y >= 0 and x + S <= HW and y + S <= HH: continue
        b = box(x - 6, y - 6, x + S + 6, y + S + 6); sea = area(land, b); pond = area(lakes, b).intersection(sea); d = {k: area(v, b) for k, v in deep.items()}
        inside = b.buffer(-1); edge = sea.boundary.intersection(inside); lines = unary_union([v.boundary for v in d.values()]).intersection(inside).difference(sea.buffer(.2)) if d else None
        ripples = [sea.simplify(.08).buffer(m * METRE, quad_segs=2).simplify(.06).boundary.intersection(inside) for m in (14, 34, 62)]
        for i in range(x // A, (x + S) // A):
            for j in range(y // A, (y + S) // A):
                if home(i, j): continue
                c = box(i * A, j * A, i * A + A, j * A + A); k = f'{i},{j}'
                fill(sea, k, c, 'land'); fill(pond, k, c, 'lake'); fill(d[60].difference(sea), k, c, 'deep60'); fill(d[120].difference(sea), k, c, 'deep120')
                stroke(edge, k, c, 'shore'); stroke(pond.boundary.intersection(inside), k, c, 'shore'); stroke(lines, k, c, 'depth')
                for n, r in enumerate(ripples): stroke(r, k, c, f'ripple{n}')
# close.bin: for each square its column, row and number of parts; for each part its kind and number of lines; for each line its number of points,
# and the points in 900ths of a chart point from the square's corner. Little-endian. A quarter of the size of the same thing as text, and read at once.
KINDS = ['land', 'lake', 'shore', 'deep60', 'deep120', 'depth', 'ripple0', 'ripple1', 'ripple2']; b = [struct.pack('<4sHHI', b'VSC1', A, 900, len(cells))]
for k, v in cells.items():
    i, j = map(int, k.split(',')); b.append(struct.pack('<hhH', i, j, len(v)))
    for name, rows in v.items():
        b.append(struct.pack('<HH', KINDS.index(name), len(rows)))
        for r in rows:
            q = np.asarray(r).reshape(-1, 2) - (i * A, j * A); assert np.abs(q).max() < 36, (k, name, np.abs(q).max())
            b.append(struct.pack('<H', len(q)) + np.round(q * 900).astype('<i2').tobytes())
open(f'{out}/close.bin', 'wb').write(b''.join(b)); print('close.bin', os.path.getsize(f'{out}/close.bin') // 1000, 'KB', len(cells), 'squares')
