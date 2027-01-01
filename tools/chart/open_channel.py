"""Open the south side of Ludington's harbor channel to where it really is.

The 2019 survey behind make_harbor.py has a hole there, and the coarse tiles that filled it put the south bulkhead up to 65 metres too far north, so the channel
was 45 metres wide instead of about 110. The line below was traced from USGS aerial imagery (public domain, USGSImageryOnly, read January 1, 2027),
and the recorded tracks of the real car ferry run down the middle of the opened channel.
Usage: open_channel.py CLOSE_BIN        changes it in place; run once after extend_close.py. Running it again changes nothing.
"""
import math, struct, sys
import numpy as np
from shapely.geometry import Polygon, LineString, box
from shapely.ops import unary_union
B = 48.5 / 1852; CX, CY = -70400., 83300.; KX = 60 * 1852 * math.cos(math.radians((43.80 + 44.17) / 2)); KY = 60 * 1852
KINDS = ['land', 'lake', 'shore', 'deep60', 'deep120', 'depth', 'ripple0', 'ripple1', 'ripple2']
dock = np.array([(-86.4516 + 86.92) * KX, 41100 - (44.17 - 43.949) * KY])
def chart(p): q = np.asarray(p, float) + dock; return np.stack([(q[:, 0] - CX) * B, (CY - q[:, 1]) * B], 1)
# Metres east and north of 43.9490 N, 86.4516 W: the old line to the north, the bulkhead to the south.
BULKHEAD = [(-631, 289), (-527, 278.5), (-521, 281), (-456, 275), (-432, 263.5), (-380, 238.5)]
WRONG = Polygon(chart(BULKHEAD + [(-355, 250), (-355, 330), (-400, 372), (-600, 372), (-634, 365)]))
path = sys.argv[1]; raw = open(path, 'rb').read(); magic, A, Q, n = struct.unpack_from('<4sHHI', raw, 0); at = 12; cells = {}
for _ in range(n):
    i, j, parts = struct.unpack_from('<hhH', raw, at); at += 6; c = cells[i, j] = {}
    for _ in range(parts):
        k, rows = struct.unpack_from('<HH', raw, at); at += 4; c[KINDS[k]] = rs = []
        for _ in range(rows):
            m, = struct.unpack_from('<H', raw, at); at += 2; rs.append(np.frombuffer(raw, '<i2', 2 * m, at).reshape(-1, 2) / Q + (i * A, j * A)); at += 4 * m
M = B; W = box(*WRONG.buffer(70 * M).bounds); wide = W.buffer(90 * M)
square = lambda k: box(k[0] * A, k[1] * A, k[0] * A + A, k[1] * A + A)
def shape(rs):
    s = Polygon()
    for r in rs:
        if len(r) > 3: s = s.symmetric_difference(Polygon(r).buffer(0))
    return s
near = [k for k in cells if square(k).intersects(wide)]
land = unary_union([shape(cells[k].get('land', [])).buffer(.0006) for k in near]).buffer(-.0006); new = land.difference(WRONG)
# Slivers the cut leaves along its edge go too.
new = new.buffer(-1.5 * M).buffer(1.5 * M, join_style=2).intersection(W).union(new.difference(W))
changed = land.symmetric_difference(new).buffer(1.2 * M)
def lines(g): return [np.array(q.coords) for q in getattr(g, 'geoms', [g]) if q.geom_type == 'LineString' and q.length > 1e-3]
def keep(c, name, where, k): 
    out = []
    for r in c.get(name, []): out += lines(LineString(r).difference(where))
    return out
rip = [new.simplify(1.5 * M).buffer(m * M, quad_segs=3).simplify(1.2 * M).boundary.intersection(W) for m in (14, 34, 62)]
for k in near:
    s = square(k)
    if not s.intersects(W): continue
    c = cells[k]; p = new.intersection(s); c['land'] = [np.array(r.coords) for q in getattr(p, 'geoms', [p]) if q.geom_type == 'Polygon' and q.area > 1e-5 for r in (q.exterior, *q.interiors)]
    c['shore'] = keep(c, 'shore', changed, k) + lines(new.boundary.intersection(changed).intersection(s))
    for i, r in enumerate(rip): c[f'ripple{i}'] = keep(c, f'ripple{i}', W, k) + lines(r.intersection(s))
    c['depth'] = keep(c, 'depth', changed, k)
    for name in list(c):
        if not c[name]: del c[name]
b = [struct.pack('<4sHHI', magic, A, Q, len(cells))]
for (i, j), v in cells.items():
    b.append(struct.pack('<hhH', i, j, len(v)))
    for name, rows in v.items():
        b.append(struct.pack('<HH', KINDS.index(name), len(rows)))
        for r in rows: b.append(struct.pack('<H', len(r)) + np.round((r - (i * A, j * A)) * Q).astype('<i2').tobytes())
open(path, 'wb').write(b''.join(b)); print('opened', round(land.difference(new).area / M / M), 'square metres of water;', len(raw), '->', sum(map(len, b)), 'bytes')
