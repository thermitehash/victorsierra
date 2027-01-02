"""The chart for the November storm: the shores of eastern Lake Superior, from Michipicoten Island to Sault Ste. Marie.

Source: Terrarium elevation tiles at zoom 10, and 8 where those are blank (see docs/SOURCES.md), the same land data as the other charts. Depths are not on it.
Usage: python3 make_chart.py WORK_DIR OUT.json [PREVIEW.png]        (needs numpy, scipy, pillow, scikit-image and shapely)

The file holds closed outlines in metres from the south-west corner, east and north, and a grid of half-kilometre squares that says where the lake is.
"""
import base64, json, math, os, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from skimage import measure
from shapely.geometry import Polygon, box
work, out = sys.argv[1:3]
LAT0, LAT1, LON0, LON1 = 46.30, 48.05, -87.05, -84.15          # south, north, west, east
NM = 1852.0; KX = 60 * NM * math.cos(math.radians(47.0)); KY = 60 * NM; CELL = 125.0; MASK = 4
W, H = int((LON1 - LON0) * KX / CELL) // MASK * MASK, int((LAT1 - LAT0) * KY / CELL) // MASK * MASK
lon = LON0 + (np.arange(W) + .5) * CELL / KX; lat = LAT0 + H * CELL / KY - (np.arange(H) + .5) * CELL / KY
os.makedirs(work, exist_ok=True)
def heights(Z):
    n = 256 * 2 ** Z; px = (lon + 180) / 360 * n; py = (1 - np.arcsinh(np.tan(np.radians(lat))) / math.pi) / 2 * n
    x0, x1, y0, y1 = int(px[0] // 256), int(px[-1] // 256), int(py[0] // 256), int(py[-1] // 256)
    def tile(t):
        x, y = t; p = f'{work}/{Z}_{x}_{y}.png'
        if not os.path.exists(p): urllib.request.urlretrieve(f'https://elevation-tiles-prod.s3.amazonaws.com/terrarium/{Z}/{x}/{y}.png', p)
        a = np.asarray(Image.open(p).convert('RGB')).astype(np.float32); return t, a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
    E = np.zeros(((y1 - y0 + 1) * 256, (x1 - x0 + 1) * 256), np.float32)
    with ThreadPoolExecutor(12) as ex:
        for (x, y), a in ex.map(tile, [(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)]): E[(y - y0) * 256:(y - y0 + 1) * 256, (x - x0) * 256:(x - x0 + 1) * 256] = a
    gy, gx = np.meshgrid(py - y0 * 256 - .5, px - x0 * 256 - .5, indexing='ij')
    return nd.map_coordinates(E, [gy, gx], order=1, mode='nearest')
# The sharp tiles are blank water (184 m) over the north half of Michipicoten Island and on some Canadian shore. The coarser ones have the land there.
elev, coarse = heights(10), heights(8); blank = np.abs(elev - 184) < .3; elev = np.where(blank & (coarse > 181.5), coarse, elev); print('filled from the coarse tiles', int((blank & (coarse > 181.5)).sum()))
def cell(a, o): return int((lat[0] - a) * KY / CELL), int((o - LON0) * KX / CELL)
# The tiles hold the lake bed in places, so anything at or under the lake's level that joins the open lake is lake.
flat = float(elev[cell(47.0, -85.6)]); level = max(flat, 183.0); print('the open lake is drawn at', round(flat, 1))
lab, _ = nd.label(elev < level + 1.2); lake = lab == lab[cell(47.0, -85.6)]
lake &= ~nd.binary_closing(np.pad(~lake, 9, mode='edge'), iterations=4)[9:-9, 9:-9]        # closes the hairlines where two tiles meet
isl, k = nd.label(~lake); size = nd.sum(~lake, isl, range(1, k + 1))
for i, s in enumerate(size, 1):
    if s < 24: lake[isl == i] = True                           # specks under a third of a square kilometre
land = np.pad(~lake, 1); shapes = []
for c in measure.find_contours(land.astype(float), .5):
    p = Polygon([(x - .5, H - (y - .5)) for y, x in c]).buffer(0)
    for g in getattr(p, 'geoms', [p]):
        g = g.simplify(1.1).intersection(box(0, 0, W, H))
        for q in getattr(g, 'geoms', [g]):
            if q.geom_type == 'Polygon' and q.area > 20: shapes.append(q)
# A lake inside the land is an outline inside another one. Only the big lake is wanted, so those are left out.
shapes.sort(key=lambda q: -q.area); keep = []
for q in shapes:
    r = q.representative_point(); i, j = int(H - r.y), int(r.x)
    if not lake[min(i, H - 1), min(j, W - 1)]: keep.append(q)
rows = [[round(v * CELL) for p in q.exterior.coords[:-1] for v in p] for q in keep]
mask = nd.uniform_filter(lake.astype(float), MASK)[MASK // 2::MASK, MASK // 2::MASK] > .5
bits = np.packbits(mask.ravel()); print(len(rows), 'outlines', sum(map(len, rows)) // 2, 'points', mask.shape)
json.dump(dict(south=LAT0, west=LON0, metresPerDegreeLongitude=KX, width=W * CELL, height=H * CELL, columns=mask.shape[1], rows=mask.shape[0], cell=CELL * MASK,
               lake=base64.b64encode(bits.tobytes()).decode(), land=rows), open(out, 'w'), separators=(',', ':'))
print(os.path.getsize(out), 'bytes')
if len(sys.argv) > 3:
    k = .25 * .4; im = Image.new('RGB', (int(W * k * 10 / 2.5), int(H * k * 10 / 2.5)), '#c9d8dc'); d = ImageDraw.Draw(im); s = im.width / (W * CELL)
    for r in rows: d.polygon([(r[i] * s, im.height - r[i + 1] * s) for i in range(0, len(r), 2)], fill='#e7d9b4', outline='#333')
    for name, a, o in [('Whitefish Pt', 46.771, -84.957), ('Sault', 46.50, -84.35), ('Grand Marais', 46.67, -85.98), ('Caribou I', 47.37, -85.81), ('Michipicoten I', 47.75, -85.80), ('Crisp Pt', 46.753, -85.257), ('Coppermine Pt', 46.98, -84.78)]:
        x, y = (o - LON0) * KX * s, im.height - (a - LAT0) * KY * s; d.ellipse((x - 3, y - 3, x + 3, y + 3), fill='red'); d.text((x + 5, y - 5), name, fill='black')
    im.save(sys.argv[3])
