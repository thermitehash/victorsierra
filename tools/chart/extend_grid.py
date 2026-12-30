"""Carry the Ludington grid outward for the pictures of the chart: south past Muskegon to Holland, north to Traverse City, and west
to the whole Wisconsin shore. The rules keep the grid of make_grid.py, and those cells are copied here one for one, so nothing moves.

Sources: NOAA BlueTopo for depths, Terrarium elevation tiles at zoom 12 for land.
Usage: extend_grid.py GRID_DIR TILE_SCHEME.gpkg TILE_CACHE_DIR WORK_DIR        GRID_DIR and WORK_DIR hold grid.npz and grid.json
"""
import json, math, os, sqlite3, struct, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np, rasterio
from rasterio.transform import from_origin
from rasterio.warp import reproject, transform_bounds, Resampling
from PIL import Image
from scipy import ndimage as nd
src, scheme, cache, work = sys.argv[1:5]; os.makedirs(work, exist_ok=True); os.makedirs(cache, exist_ok=True)
WEST, NORTH, EAST, SOUTH = 610, 1334, 1440, 1700        # cells of 50 m added on each side
LAKE = 176.6
g = np.load(f'{src}/grid.npz'); M = json.load(open(f'{src}/grid.json')); KX, KY, CELL = M['KX'], M['KY'], M['CELL']
HH, HW = g['depth'].shape; W, H = WEST + HW + EAST, NORTH + HH + SOUTH; at = np.s_[NORTH:NORTH + HH, WEST:WEST + HW]
LON0, LAT1 = M['LON0'] - WEST * CELL / KX, M['LAT1'] + NORTH * CELL / KY; LON1, LAT0 = LON0 + W * CELL / KX, LAT1 - H * CELL / KY
lon = LON0 + (np.arange(W) + .5) * CELL / KX; lat = LAT1 - (np.arange(H) + .5) * CELL / KY
Z = 12; n = 256 * 2 ** Z; px = (lon + 180) / 360 * n; py = (1 - np.arcsinh(np.tan(np.radians(lat))) / math.pi) / 2 * n
x0, x1, y0, y1 = int(px[0] // 256), int(px[-1] // 256), int(py[0] // 256), int(py[-1] // 256)
def tile(t):
    x, y = t; p = f'{cache}/{x}_{y}.png'
    if not os.path.exists(p): urllib.request.urlretrieve(f'https://elevation-tiles-prod.s3.amazonaws.com/terrarium/{Z}/{x}/{y}.png', p + '.part'); os.replace(p + '.part', p)
    a = np.asarray(Image.open(p).convert('RGB')).astype(np.float32); return t, a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
E = np.zeros(((y1 - y0 + 1) * 256, (x1 - x0 + 1) * 256), np.float32)
with ThreadPoolExecutor(24) as ex:
    for (x, y), a in ex.map(tile, [(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)]): E[(y - y0) * 256:(y - y0 + 1) * 256, (x - x0) * 256:(x - x0 + 1) * 256] = a
elev = nd.map_coordinates(E, np.meshgrid(py - y0 * 256 - .5, px - x0 * 256 - .5, indexing='ij'), order=1, mode='nearest'); del E
# Lake Michigan, and Green Bay and Grand Traverse Bay, whose mouths lie north of the picture
lab, k = nd.label(elev < 177.3); size = np.bincount(lab.ravel()); big = [i for i in range(1, k + 1) if size[i] * CELL * CELL > 60e6]; lake = np.isin(lab, big)
print('open water', [(round(size[i] * CELL * CELL / 1e6), tuple(round(v, 2) for v in (LAT1 - c[0] * CELL / KY, LON0 + c[1] * CELL / KX))) for i, c in zip(big, nd.center_of_mass(lake, lab, big))])
if os.path.exists(f'{work}/z.npy'): z = np.load(f'{work}/z.npy')
else:
    db = sqlite3.connect(scheme); t = db.execute('select table_name, column_name from gpkg_geometry_columns').fetchone()
    cols = [c[1] for c in db.execute(f'pragma table_info("{t[0]}")')]; hit = []
    for r in db.execute(f'select "{t[1]}", * from "{t[0]}"'):
        b = r[0]
        if not (b[3] >> 1) & 7: continue
        w, e, s, no = struct.unpack(('<' if b[3] & 1 else '>') + '4d', b[8:40])
        if e > LON0 and w < LON1 and no > LAT0 and s < LAT1:
            v = dict(zip(cols, r[1:]))
            if v.get('GeoTIFF_Link'): hit.append(v)
    hit.sort(key=lambda d: -float(str(d['Resolution']).rstrip('m')))
    def one(d):
        with rasterio.open('/vsicurl/' + d['GeoTIFF_Link']) as s:
            a = s.read(1); a = np.where(np.isfinite(a) & (np.abs(a) < 1e5), a, np.nan).astype('f4')
            w, so, e, no = transform_bounds(s.crs, 'EPSG:4326', *s.bounds)
            i0, i1 = max(int((LAT1 - no) * KY / CELL) - 2, 0), min(int((LAT1 - so) * KY / CELL) + 3, H); j0, j1 = max(int((w - LON0) * KX / CELL) - 2, 0), min(int((e - LON0) * KX / CELL) + 3, W)
            if i0 >= i1 or j0 >= j1: return None
            o = np.full((i1 - i0, j1 - j0), np.nan, 'f4')
            reproject(a, o, src_transform=s.transform, src_crs=s.crs, src_nodata=np.nan, dst_nodata=np.nan, dst_transform=from_origin(LON0 + j0 * CELL / KX, LAT1 - i0 * CELL / KY, CELL / KX, CELL / KY), dst_crs='EPSG:4326', resampling=Resampling.average)
            return np.s_[i0:i1, j0:j1], o
    z = np.full((H, W), np.nan, 'f4'); print(len(hit), 'depth tiles', flush=True)
    with ThreadPoolExecutor(8) as ex:
        for r in ex.map(one, hit):
            if r: z[r[0]] = np.where(np.isfinite(r[1]), r[1], z[r[0]])
    np.save(f'{work}/z.npy', z)
print('water with a survey', round(float(np.isfinite(z[lake]).mean()), 3))
# The land tiles have false strips a metre high along the seams between them. Low specks that the depth survey covers are water.
isl, k = nd.label(~lake)
for i, b in enumerate(nd.find_objects(isl), 1):
    m = isl[b] == i
    if m.size < 4e6 and elev[b][m].max() < 178.9 and np.isfinite(z[b][m]).mean() > .5: lake[b] |= m
near = nd.distance_transform_edt(lake) * CELL
depth = LAKE - z; depth[~lake] = np.nan
def fill(a, mask): return a[tuple(nd.distance_transform_edt(mask, return_distances=False, return_indices=True))]
bad = ~np.isfinite(depth); d0 = fill(depth, bad); med = np.kron(nd.median_filter(d0[::4, ::4], 11), np.ones((4, 4), 'f4'))[:H, :W]
spike = (np.abs(d0 - med) > np.maximum(6, .35 * med)) & (near > 1500); d0 = fill(depth, bad | spike)
d0 = np.where(near < 150, np.minimum(d0, np.maximum(np.minimum(near / 60, 3), .3)), d0); d0 = np.maximum(nd.gaussian_filter(d0, 1.0), .3); depth = np.where(lake, d0, -1)
old = {k: g[k] for k in ('depth', 'elev', 'lake')}
print('shore cells that differ from the rules grid', int((lake[at] != old['lake']).sum()), 'depth differs by', float(np.percentile(np.abs(depth[at] - old['depth'])[lake[at] & old['lake']], 99)), 'm')
depth[at], elev[at], lake[at] = old['depth'], old['elev'], old['lake']; near = nd.distance_transform_edt(lake) * CELL
np.savez_compressed(f'{work}/grid.npz', depth=depth.astype('f4'), elev=elev.astype('f4'), lake=lake, near=near.astype('f4'), surveyed=np.isfinite(z) | (nd.distance_transform_edt(~np.isfinite(z)) < 40))
U = 48.5 * CELL / 1852
json.dump(dict(W=W, H=H, CELL=CELL, LAT0=LAT0, LAT1=LAT1, LON0=LON0, LON1=LON1, KX=KX, KY=KY, WEST=WEST, NORTH=NORTH, HOME=[HW, HH]), open(f'{work}/grid.json', 'w'))
print('grid', W, H, 'south', LAT0, 'north', LAT1, 'west', LON0, 'east', LON1, 'points', W * U, H * U)
