"""Merge every NOAA BlueTopo tile over the Ludington area into one 25 m GeoTIFF.
Usage: fetch_bluetopo.py TILE_SCHEME.gpkg OUT.tiff"""
import sqlite3, struct, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np, rasterio
from rasterio.enums import Resampling
from rasterio.warp import transform_bounds
from rasterio.transform import from_origin
from rasterio.warp import reproject
B = (-86.95, 43.78, -86.33, 44.19)
db = sqlite3.connect(sys.argv[1])
t = db.execute("select table_name, column_name from gpkg_geometry_columns").fetchone()
cols = [c[1] for c in db.execute(f'pragma table_info("{t[0]}")')]; print(cols)
rows = db.execute(f'select "{t[1]}", * from "{t[0]}"').fetchall(); hit = []
for r in rows:
    g = r[0]; env = (g[3] >> 1) & 7
    if not env: continue
    x0, x1, y0, y1 = struct.unpack(('<' if g[3] & 1 else '>') + '4d', g[8:40])
    if x1 > B[0] and x0 < B[2] and y1 > B[1] and y0 < B[3]:
        d = dict(zip(cols, r[1:]));
        if d.get('GeoTIFF_Link'): hit.append(d)
hit.sort(key=lambda d: -float(str(d['Resolution']).rstrip('m')))
print(len(hit), [(d['tile'], d['Resolution']) for d in hit])
L, T, S = 500000, 4895000, 25; W, H = 2200, 2000
tr = from_origin(L, T, S, S)
def one(d):
    with rasterio.open('/vsicurl/' + d['GeoTIFF_Link']) as s:
        a = s.read(1)      # full read: these tiles are small, and decimated reads came back empty
        a = np.where(np.isfinite(a) & (np.abs(a) < 1e5), a, np.nan).astype('f4'); o = np.full((H, W), np.nan, 'f4')
        reproject(a, o, src_transform=s.transform * s.transform.scale(s.width / a.shape[1], s.height / a.shape[0]), src_crs='EPSG:26916',
                  src_nodata=np.nan, dst_nodata=np.nan, dst_transform=tr, dst_crs='EPSG:26916', resampling=Resampling.average)
        return d['tile'], o
z = np.full((H, W), np.nan, 'f4')
with ThreadPoolExecutor(6) as ex:
    for name, o in ex.map(one, hit): z = np.where(np.isfinite(o), o, z); print(name, np.isfinite(o).mean().round(3), flush=True)
with rasterio.open(sys.argv[2], 'w', driver='GTiff', width=W, height=H, count=1, dtype='float32', crs='EPSG:26916', transform=tr, nodata=np.nan, compress='deflate') as o: o.write(z, 1)
print('filled', np.isfinite(z).mean())
