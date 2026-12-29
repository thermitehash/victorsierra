"""Build the Ludington depth and land grid used by the rules and the chart art.

The grid grew outward from the one builds 1 to 3 used. That first grid (HOME below) stays exactly as it was, cell for cell,
and positions are still measured from its south-west corner, so saved cases and seeded cases keep their places.

Sources (see docs/SOURCES.md): NOAA BlueTopo (4 m and 16 m) for depths,
Terrarium elevation tiles at zoom 12 for land.
Usage: make_grid.py BLUETOPO.tiff TILE_CACHE_DIR WORK_DIR PACKAGE_RESOURCE_DIR HOME_GRID.npz
"""
import json, math, os, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np
import rasterio
from rasterio.warp import reproject, Resampling
from rasterio.transform import from_origin
from PIL import Image
from scipy import ndimage as nd

tiff, cache, work, res, home = sys.argv[1:6]
HOME = (43.80, 44.17, -86.92, -86.36); LAT0, LAT1, LON0, LON1 = HOME
LAKE = 176.6           # m NAVD88, summer lake level. An estimate.
NM = 1852.0
KX = 60 * NM * math.cos(math.radians((LAT0 + LAT1) / 2))   # metres per degree of longitude
KY = 60 * NM
CELL = 50.0            # metres
HW = int(round((LON1 - LON0) * KX / CELL)); HH = int(round((LAT1 - LAT0) * KY / CELL))
even = lambda v: int(round(v / 2)) * 2      # whole cells of the 100 m rules grid
WEST, NORTH, EAST, SOUTH = even((LON0 + 87.80) * KX / CELL), even((44.55 - LAT1) * KY / CELL), even((-86.05 - LON1) * KX / CELL), even((LAT0 - 43.45) * KY / CELL)
W, H = WEST + HW + EAST, NORTH + HH + SOUTH
LON0 -= WEST * CELL / KX; LON1 = LON0 + W * CELL / KX; LAT1 += NORTH * CELL / KY; LAT0 = LAT1 - H * CELL / KY
lon = LON0 + (np.arange(W) + .5) * CELL / KX
lat = LAT1 - (np.arange(H) + .5) * CELL / KY

# --- land from Terrarium tiles
Z = 12; n = 256 * 2 ** Z
px = (lon + 180) / 360 * n
py = (1 - np.arcsinh(np.tan(np.radians(lat))) / math.pi) / 2 * n
x0, x1, y0, y1 = int(px[0] // 256), int(px[-1] // 256), int(py[0] // 256), int(py[-1] // 256)
def tile(t):
    x, y = t; p = f'{cache}/{x}_{y}.png'
    if not os.path.exists(p):
        urllib.request.urlretrieve(f'https://elevation-tiles-prod.s3.amazonaws.com/terrarium/{Z}/{x}/{y}.png', p)
    a = np.asarray(Image.open(p).convert('RGB')).astype(np.float32)
    return t, a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
E_ = np.zeros(((y1 - y0 + 1) * 256, (x1 - x0 + 1) * 256), np.float32)
with ThreadPoolExecutor(12) as ex:
    for (x, y), a in ex.map(tile, [(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)]):
        E_[(y - y0) * 256:(y - y0 + 1) * 256, (x - x0) * 256:(x - x0 + 1) * 256] = a
gy, gx = np.meshgrid(py - y0 * 256 - .5, px - x0 * 256 - .5, indexing='ij')
elev = nd.map_coordinates(E_, [gy, gx], order=1, mode='nearest')
low = elev < 177.3
lab, _ = nd.label(low)
lake = lab == lab[NORTH + HH // 2, WEST + 5]
land = ~lake

# --- depths from BlueTopo
with rasterio.open(tiff) as s:
    src = s.read(1); nod = s.nodata
    src = np.where((src == nod) | (src > 1e5), np.nan, src)
    print('bluetopo', s.crs, s.bounds, 'values', np.nanmin(src), np.nanmax(src))
    z = np.full((H, W), np.nan, np.float32)
    reproject(src, z, src_transform=s.transform, src_crs=s.crs, src_nodata=np.nan, dst_nodata=np.nan,
              dst_transform=from_origin(LON0, LAT1, CELL / KX, CELL / KY), dst_crs='EPSG:4326', resampling=Resampling.average)
print('median raw', np.nanmedian(z[lake]), 'filled', np.isfinite(z[lake]).mean())
depth = LAKE - z
depth[land] = np.nan
# despike: drop cells far from the local median, then fill gaps from neighbours
def fill(a, mask):
    i = nd.distance_transform_edt(mask, return_distances=False, return_indices=True); return a[tuple(i)]
bad = ~np.isfinite(depth)
d0 = fill(depth, bad)
med = nd.median_filter(d0, 41)
spike = np.abs(d0 - med) > np.maximum(6, .35 * med)
near = nd.distance_transform_edt(lake) * CELL
spike &= near > 1500
print('spikes removed', int((spike & ~bad).sum()))
d0 = fill(depth, bad | spike)
shore = np.minimum(near / 60, 3)          # keep a beach slope where the survey stops short
d0 = np.where(near < 150, np.minimum(d0, np.maximum(shore, .3)), d0)
d0 = np.maximum(nd.gaussian_filter(d0, 1.0), .3)
depth = np.where(lake, d0, -1)
h = np.load(home); at = np.s_[NORTH:NORTH + HH, WEST:WEST + HW]
print('home differs by at most', np.abs(depth[at] - h['depth'])[lake[at] & h['lake']].max(), 'm, shore cells changed', int((lake[at] != h['lake']).sum()))
depth[at], elev[at], lake[at] = h['depth'], h['elev'], h['lake']; near = nd.distance_transform_edt(lake) * CELL

dec = np.where(lake, np.clip(np.round(depth * 10), 1, 32000), 0).astype('<i2')
step = 2                                   # 100 m grid for the rules
g = dec[::step, ::step]
os.makedirs(res, exist_ok=True)
g.tofile(f'{res}/ludington-depth.bin')
json.dump(dict(width=g.shape[1], height=g.shape[0], cellMetres=CELL * step, north=LAT1, west=LON0,
               originX=WEST * CELL, originY=g.shape[0] * CELL * step - (NORTH * CELL + HH * CELL),
               note='Row 0 is the northern edge. Int16 little endian, decimetres of water below 176.6 m NAVD88, 0 is land. originX and originY: how far the origin of every position lies east and north of the south-west corner, in metres.'),
          open(f'{res}/ludington-depth.json', 'w'), indent=1)
np.savez_compressed(f'{work}/grid.npz', depth=depth, elev=elev, lake=lake, near=near)
json.dump(dict(W=W, H=H, CELL=CELL, LAT0=LAT0, LAT1=LAT1, LON0=LON0, LON1=LON1, KX=KX, KY=KY), open(f'{work}/grid.json', 'w'))
print('grid', W, H, 'deepest', depth.max(), 'rules grid', g.shape)
