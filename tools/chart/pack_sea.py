"""Pack what the phone needs to draw a chart's open water and inland by itself, and keep picture tiles only where the shore is.
The look is the one of make_chart.py, step for step; App/Chart/ChartInk.swift draws it.

Usage: pack_sea.py WORK_DIR ART_DIR        run after make_chart.py, both with and without "close"
WORK_DIR holds grid.npz and grid.json. ART_DIR holds every tile, as make_chart.py wrote them (webp or jpg). Afterwards it holds:
  PREFIXchart-LEVEL-COLUMN-ROW.heic   the tiles with a shore in them, and every tile of levels 0 and 1, which are few
  PREFIXsea.bin      depth lines, lakes, bridges, and the lines of the printed grid, as curves in chart points
  PREFIXhills.heic   the shadow of the hills, one pixel a point, in squares for only those tiles that are drawn and lie on land
  PREFIXsheet.json   which tiles the phone draws, where the squares of the hills go, and a version that changes with any of it
The stain and the grain of the paper need no file: they are the same noise as in make_chart.py, which the phone works out.
"""
import glob, hashlib, json, math, os, re, struct, sys
import numpy as np
from PIL import Image
from pillow_heif import register_heif_opener
from scipy import ndimage as nd
from skimage import measure
from sheet import inland
register_heif_opener()
QUALITY = 50        # x265's scale. Compared by eye and by error with the tiles before; see docs/DECISIONS.md

def load(work):
    g = np.load(f'{work}/grid.npz'); M = json.load(open(f'{work}/grid.json')); depth, elev, lake = g['depth'], g['elev'], g['lake']; M['WIDE'] = 'WEST' in M
    if M['WIDE']: lake = inland(lake, g['surveyed']); depth = np.where(lake, depth, -1)
    U = 48.5 * M['CELL'] / 1852; M |= dict(U=U, OX=-M.get('WEST', 0) * U, OY=-M.get('NORTH', 0) * U, PLACE=M.get('place', 'ludington'))
    M['SHEET'] = (-768, -1536, 6144, 6912) if M['WIDE'] else (0, 0, lake.shape[1] * U, lake.shape[0] * U)
    M['HOMESIZE'] = (M['HOME'][0] * U, M['HOME'][1] * U) if M['WIDE'] else (lake.shape[1] * U, lake.shape[0] * U)
    return M, depth, elev, lake

def curves(M, field, lev, minlen, tol):
    out = []
    for c in measure.find_contours(np.pad(field.astype(float), 1), lev):
        if len(c) < minlen: continue
        c = measure.approximate_polygon(c, tol)
        # Round the corners, but not where the chart ends: the water goes on there, and cutting a corner off would leave a wedge of the wrong color.
        end = lambda v: (v[:, 0] < 1.6) | (v[:, 1] < 1.6) | (v[:, 0] > field.shape[0] - .6) | (v[:, 1] > field.shape[1] - .6)
        for _ in range(2):
            p, q = c[:-1], c[1:]; a, b = end(p)[:, None], end(q)[:, None]
            c = np.stack([np.where(a, p, p * .75 + q * .25), np.where(b, q, p * .25 + q * .75)], 1).reshape(-1, 2); c = np.vstack([c, c[:1]])
        if len(c) > 3: out.append(np.stack([(c[:, 1] - .5) * M['U'] + M['OX'], (c[:, 0] - .5) * M['U'] + M['OY']], 1))
    return out

# What a curve is. The same numbers are in ChartInk.swift.
DEPTH, MIDDLE, DEEP, LAKE, BRIDGE, GRID, FOLD = range(7)
FEET = (18, 30, 60, 120, 240, 360, 480)

def main(work, art):
    M, depth, elev, lake = load(work); U, OX, OY, home = M['U'], M['OX'], M['OY'], M['PLACE'] == 'ludington'; SX, SY, SW, SH = M['SHEET']; HW, HH = M['HOMESIZE']; pre = '' if home else M['PLACE'] + '-'
    xy = lambda lat, lon: ((lon - M['LON0']) * M['KX'] / M['CELL'] * U + OX, (M['LAT1'] - lat) * M['KY'] / M['CELL'] * U + OY)
    ft = np.where(lake, depth * 3.28084, 0); fts = np.where(lake, nd.gaussian_filter(ft, 5), 0); all_ = []
    for k in FEET:
        for c in curves(M, fts, k, 60, .6): all_.append(({60: MIDDLE, 120: DEEP}.get(k, DEPTH), c))
    flat = nd.maximum_filter(elev, 3) - nd.minimum_filter(elev, 3) < .12
    if 'low' in M: flat &= elev < .6
    lab, n = nd.label(nd.binary_opening((flat | (elev < (177.3 if home else M.get('low', float(np.median(elev[lake])) + .7)))) & ~lake, iterations=1)); size = np.bincount(lab.ravel())
    inner = nd.binary_closing((size[lab] > 90) & (lab > 0), iterations=2)
    for c in curves(M, nd.gaussian_filter(inner.astype(float), .7), .5, 24, .35): all_.append((LAKE, c))
    if M['PLACE'] == 'littlecreek':
        from trestles import TRESTLES
        for t in TRESTLES: all_.append((BRIDGE, np.array([xy(*p) for p in t])))
    for m in range(0, 60, 5):
        for b in range(int(M['LAT0']), int(M['LAT1']) + 1):
            if M['LAT0'] < b + m / 60 < M['LAT1']: y = round(xy(b + m / 60, M['LON0'])[1], 1); all_.append((GRID, np.array([(SX, y), (SX + SW, y)])))
    for m in range(int(-M['LON1'] - 1) * 60, int(-M['LON0'] + 2) * 60, 5):
        x = round(xy(M['LAT0'], -m / 60)[0], 1)
        if SX < x < SX + SW: all_.append((GRID, np.array([(x, SY), (x, SY + SH)])))
    for k in range(-30, 30):
        x, y = round(HW * k / 10), round(HH * k / 8)
        if SX < x < SX + SW and (M['WIDE'] or 0 < k < 10): all_.append((FOLD, np.array([(x, SY), (x, SY + SH)])))
        if SY < y < SY + SH and (M['WIDE'] or 0 < k < 8): all_.append((FOLD, np.array([(SX, y), (SX + SW, y)])))
    # Little endian: "VSS1", the number of curves, then for each its kind, its number of points, and the points in 1/64 of a chart point. Each point after the
    # first is a step from the one before it.
    b = [b'VSS1', struct.pack('<I', len(all_))]
    for k, c in all_:
        q = np.round(c * 64).astype('<i4'); d = np.diff(q, axis=0); long = np.abs(d).max(initial=0) > 32767
        b.append(struct.pack('<HHI', k, int(long), len(q)) + q[0].tobytes() + d.astype('<i4' if long else '<i2').tobytes())
    open(f'{art}/{pre}sea.bin', 'wb').write(b''.join(b))
    # Which tiles hold a shore, or the lines that run beside it for 15.5 points? Those stay pictures.
    near = nd.distance_transform_edt(lake) * U; shore = (near < 17.5) & lake; shore |= nd.binary_dilation(lake, iterations=2) & ~lake
    drawn, kept, before, after = [], 0, 0, 0
    for f in sorted(glob.glob(f'{art}/{pre}chart-[0-3]-*')):
        m = re.search(r'chart-(\d)-(\d+)-(\d+)\.(webp|jpg)$', f)
        if not m: continue
        l, i, j = map(int, m.groups()[:3]); a = {0: 1536, 1: 768, 2: 384, 3: 192}[l]; o = (0, 0) if l == 3 else (SX, SY); before += os.path.getsize(f)
        if not home and l == 0:
            whole = Image.open(f).convert('RGB'); whole.save(f[:-len(m.group(4))] + 'heic', quality=QUALITY); after += os.path.getsize(f[:-len(m.group(4))] + 'heic'); os.remove(f); kept += 1; continue
        y0, x0 = int((j * a + o[1] - OY) / U) - 1, int((i * a + o[0] - OX) / U) - 1; n = int(a / U) + 4
        whole = y0 + n <= lake.shape[0] + 3 and x0 + n <= lake.shape[1] + 3
        if l >= 2 and whole and not shore[max(y0, 0):y0 + n, max(x0, 0):x0 + n].any(): drawn.append([l, i, j, int(not lake[max(y0, 0):y0 + n, max(x0, 0):x0 + n].any())]); os.remove(f); continue
        g = f[:-len(m.group(4))] + 'heic'; Image.open(f).convert('RGB').save(g, quality=QUALITY); after += os.path.getsize(g); os.remove(f); kept += 1
    if home and os.path.exists(f'{art}/chart-whole.jpg'): Image.open(f'{art}/chart-whole.jpg').save(f'{art}/chart-whole.heic', quality=QUALITY); os.remove(f'{art}/chart-whole.jpg')
    # Light on the hills, as in make_chart.py's shade(), in squares of 192 points. What is kept is how much light is missing.
    e = nd.gaussian_filter(elev, .6).astype('f4'); Z, S, PAD = 3, 192, 4; cells = set()
    for l, i, j, land in drawn:
        if land:
            k = {2: 2, 3: 1}[l]; o = (0, 0) if l == 3 else (SX // S, SY // S)
            cells |= {(int(i * k + o[0]) + u, int(j * k + o[1]) + v) for u in range(k) for v in range(k)}
    cells = sorted(cells, key=lambda c: (c[1], c[0])); n = S + 2 * PAD; across = max(math.ceil(math.sqrt(len(cells))), 1); atlas = np.zeros((math.ceil(len(cells) / across) * n, across * n), 'u1')
    for q, (cx, cy) in enumerate(cells):
        m = PAD + 4; t = lambda c, O: ((c * S - m - O) + (np.arange((S + 2 * m) * Z) + .5) / Z) / U - .5; ys, xs = t(cy, OY), t(cx, OX); i0, j0 = int(ys[0]) - 8, int(xs[0]) - 8
        part = e[np.ix_(np.clip(np.arange(i0, int(ys[-1]) + 9), 0, e.shape[0] - 1), np.clip(np.arange(j0, int(xs[-1]) + 9), 0, e.shape[1] - 1))]
        z = nd.map_coordinates(part, np.meshgrid(ys - i0, xs - j0, indexing='ij'), order=3, mode='nearest'); gy, gx = np.gradient(z); s = nd.gaussian_filter(np.clip(.95 - (gx + gy) * Z * .062 * (50 / 38), .35, 1), .8)
        s = s.reshape(s.shape[0] // Z, Z, -1, Z).mean((1, 3))[4:-4, 4:-4]; y, x = q // across * n, q % across * n; atlas[y:y + n, x:x + n] = ((1 - s) * 255).round()
    # In three equal colors. iOS bends the middle tones of a picture that holds only gray when it opens it.
    if cells: Image.fromarray(atlas).convert('RGB').save(f'{art}/{pre}hills.heic', quality=65)
    sheet = dict(note='Made by tools/chart/pack_sea.py. drawn: tiles the phone draws, as level, column, row and 1 for land. hills: the squares of the hills picture in its order, counted in steps of 192 points.',
                 x=SX, y=SY, width=SW, height=SH, drawn=drawn, hills=cells, hillsAcross=across)
    h = hashlib.sha256(json.dumps(sheet, sort_keys=True).encode())
    for f in ('sea.bin', 'hills.heic'):
        if os.path.exists(f'{art}/{pre}{f}'): h.update(open(f'{art}/{pre}{f}', 'rb').read())
    json.dump(sheet | dict(version=h.hexdigest()[:10]), open(f'{art}/{pre}sheet.json', 'w'), separators=(',', ':'))
    print(M['PLACE'], 'tiles before', round(before / 1e6, 2), 'MB; pictures kept', kept, round(after / 1e6, 2), 'MB; drawn', len(drawn), 'hills', atlas.shape, {f: round(os.path.getsize(f'{art}/{pre}{f}') / 1e6, 3) for f in ('sea.bin', 'hills.heic', 'sheet.json') if os.path.exists(f'{art}/{pre}{f}')})

if __name__ == '__main__': main(*sys.argv[1:3])
