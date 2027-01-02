"""Depth and land grid for a coast away from Ludington. Ludington has its own scripts, because its first grid must never change.

Sources: NOAA BlueTopo for depths, Terrarium elevation tiles at zoom 12 for land.
Abroad, EMODnet Bathymetry or GEBCO for depths (see `file` below), and ESA WorldCover 2021 for what is land.
Usage: place_grid.py PLACE TILE_SCHEME.gpkg WORK_DIR PACKAGE_RESOURCE_DIR
"""
import json, math, os, sqlite3, struct, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np, rasterio
from rasterio.transform import from_origin
from rasterio.warp import reproject, Resampling
from PIL import Image
from scipy import ndimage as nd
place, scheme, work, res = sys.argv[1:5]
# Window (south, north, west, east), a point in open water, and the lake level in metres NAVD88 (an estimate for summer).
P = dict(marquette=dict(box=(46.40, 47.05, -88.00, -86.55), water=(46.80, -87.20), lake=183.4),
         # The mouth of the Chesapeake Bay. Depths are below mean lower low water, which stands about half a metre under NAVD88 here. GUESS for the half metre.
         littlecreek=dict(box=(36.55, 37.45, -76.45, -75.45), water=(37.05, -76.10), lake=-0.5, low=.2,
                          # The four islands of the bridge-tunnel, which the survey leaves out. SOURCE for the first two: Coast Pilot 3, chapter 9. The others are the ends of the road.
                          # GUESS for their size here: about 450 by 100 metres, end to end along the road.
                          islands=[(36.9650, -76.1131, 20), (36.9825, -76.1058, 20), (37.0315, -76.0848, 48), (37.0465, -76.0621, 48)]),
         # San Juan, Puerto Rico. A small sheet, because only weekly events are played here. Depths there are below mean sea level, as the survey tiles say.
         sanjuan=dict(box=(18.36, 18.72, -66.36, -65.84), water=(18.55, -66.10), lake=0.0, low=.5, steep=60, survey=True),
         # Falmouth, Cornwall. TILE_SCHEME is then a GeoTIFF of heights cut from EMODnet Bathymetry's "emodnet__mean" (ows.emodnet-bathymetry.eu), cells of about 115 metres.
         # Its depths are below the lowest tide, so at other times there is more water.
         falmouth=dict(box=(49.80, 50.30, -5.45, -4.60), water=(49.95, -4.90), lake=0.0, low=.5, steep=120, file=True),
         # Auckland, New Zealand. The same from the GEBCO 2024 grid, cells of about 450 metres, so small channels are smoothed away.
         auckland=dict(box=(-36.95, -36.40, 174.65, 175.45), water=(-36.60, 175.00), lake=0.0, low=.5, steep=150, file=True))[place]
LAT0, LAT1, LON0, LON1 = P['box']; LAKE = P['lake']
NM = 1852.0; KX = 60 * NM * math.cos(math.radians((LAT0 + LAT1) / 2)); KY = 60 * NM; CELL = 50.0
W, H = (int(round(v / 2)) * 2 for v in ((LON1 - LON0) * KX / CELL, (LAT1 - LAT0) * KY / CELL))
LON1 = LON0 + W * CELL / KX; LAT0 = LAT1 - H * CELL / KY
lon = LON0 + (np.arange(W) + .5) * CELL / KX; lat = LAT1 - (np.arange(H) + .5) * CELL / KY
os.makedirs(f'{work}/tiles', exist_ok=True)

Z = 12; n = 256 * 2 ** Z; px = (lon + 180) / 360 * n; py = (1 - np.arcsinh(np.tan(np.radians(lat))) / math.pi) / 2 * n
x0, x1, y0, y1 = int(px[0] // 256), int(px[-1] // 256), int(py[0] // 256), int(py[-1] // 256)
def tile(t):
    x, y = t; p = f'{work}/tiles/{x}_{y}.png'
    if not os.path.exists(p): urllib.request.urlretrieve(f'https://elevation-tiles-prod.s3.amazonaws.com/terrarium/{Z}/{x}/{y}.png', p)
    a = np.asarray(Image.open(p).convert('RGB')).astype(np.float32); return t, a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
E = np.zeros(((y1 - y0 + 1) * 256, (x1 - x0 + 1) * 256), np.float32)
with ThreadPoolExecutor(12) as ex:
    for (x, y), a in ex.map(tile, [(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)]): E[(y - y0) * 256:(y - y0 + 1) * 256, (x - x0) * 256:(x - x0 + 1) * 256] = a
gy, gx = np.meshgrid(py - y0 * 256 - .5, px - x0 * 256 - .5, indexing='ij')
elev = nd.map_coordinates(E, [gy, gx], order=1, mode='nearest')
wj, wi = int((LAT1 - P['water'][0]) * KY / CELL), int((P['water'][1] - LON0) * KX / CELL)
flat = 0.0 if P.get('file') else float(elev[wj, wi]); print('lake drawn at', flat)
lab, _ = nd.label(elev < flat + .6); lake = lab == lab[wj, wi]

hit = []
if not P.get('file'):
    db = sqlite3.connect(scheme); t = db.execute('select table_name, column_name from gpkg_geometry_columns').fetchone()
    cols = [c[1] for c in db.execute(f'pragma table_info("{t[0]}")')]; hit = []
    for r in db.execute(f'select "{t[1]}", * from "{t[0]}"'):
        g = r[0]
        if not (g[3] >> 1) & 7: continue
        a, b, c, d = struct.unpack(('<' if g[3] & 1 else '>') + '4d', g[8:40])
        if b > LON0 and a < LON1 and d > LAT0 and c < LAT1:
            v = dict(zip(cols, r[1:]))
            if v.get('GeoTIFF_Link'): hit.append(v)
    hit.sort(key=lambda d: -float(str(d['Resolution']).rstrip('m')))
tr = from_origin(LON0, LAT1, CELL / KX, CELL / KY)
def one(d, smooth=False):
    with rasterio.open(d['GeoTIFF_Link'] if smooth else '/vsicurl/' + d['GeoTIFF_Link']) as s:
        a = s.read(1); a = np.where(np.isfinite(a) & (np.abs(a) < 1e5), a, np.nan).astype('f4'); o = np.full((H, W), np.nan, 'f4')
        reproject(a, o, src_transform=s.transform, src_crs=s.crs, src_nodata=np.nan, dst_nodata=np.nan, dst_transform=tr, dst_crs='EPSG:4326', resampling=Resampling.bilinear if smooth else Resampling.average)
        return o
z = np.full((H, W), np.nan, 'f4')
if P.get('file'): z = one(dict(GeoTIFF_Link=scheme), smooth=True); z[z >= -.3] = np.nan
with ThreadPoolExecutor(8) as ex:
    for o in ex.map(one, hit): z = np.where(np.isfinite(o), o, z)
print(len(hit), 'depth tiles, resolutions', sorted({str(d['Resolution']) for d in hit}), 'water covered', round(float(np.isfinite(z[lake]).mean()), 3))

# `survey`: the land tiles can lie a hundred metres off, which closes half of a narrow harbor. Where the survey has been, on land too, it says what is water.
if P.get('survey'):
    lake = np.where(np.isfinite(z), z < LAKE - .2, lake); lab, _ = nd.label(lake); lake = lab == lab[wj, wi]; elev = np.where(~lake & (elev < flat + 1), flat + 1, elev)
# Abroad the land tiles can't tell land from sea: where two surveys of them meet, off Cornwall, they have false islands up to 30 metres high, kilometres long,
# and around Auckland every shore lies about a hundred metres too far out. So the 10-metre satellite map says what is water there. Ponds and lakes stay as they are.
if P.get('file'):
    wet = np.zeros((H, W), 'f4')
    for a in range(int(LAT0 // 3) * 3, int(LAT1 // 3) * 3 + 1, 3):
        for o in range(int(LON0 // 3) * 3, int(LON1 // 3) * 3 + 1, 3):
            name = f"{'NS'[a < 0]}{abs(a):02}{'EW'[o < 0]}{abs(o):03}"; part = np.zeros((H, W), 'f4')
            with rasterio.open(f'/vsicurl/https://esa-worldcover.s3.eu-central-1.amazonaws.com/v200/2021/map/ESA_WorldCover_10m_2021_v200_{name}_Map.tif') as s:
                w = s.window(max(LON0, o), max(LAT0, a), min(LON1, o + 3), min(LAT1, a + 3)).round_offsets().round_lengths(); b = s.read(1, window=w)
                reproject(((b == 80) | (b == 0)).astype('f4'), part, src_transform=s.window_transform(w), src_crs=s.crs, dst_transform=tr, dst_crs='EPSG:4326', resampling=Resampling.average)
            wet = np.maximum(wet, part)
    wet = wet > .5; lab, _ = nd.label(wet); lake = lab == lab[wj, wi]; elev = np.where(wet, np.minimum(elev, flat), np.maximum(elev, flat + 1))
# The land tiles have false strips a metre high along the seams between them. Low specks that the depth survey covers are water.
isl, k = nd.label(~lake)
for i, b in enumerate(nd.find_objects(isl), 1):
    m = isl[b] == i
    if not P.get('file') and elev[b][m].max() < flat + 2 and np.isfinite(z[b][m]).mean() > .5: lake[b] |= m; print('false island removed', round(LAT1 - b[0].start * CELL / KY, 3), round(LON0 + b[1].start * CELL / KX, 3), int(m.sum()))
for a, o, way in P.get('islands', []):
    e, n = (lon[None] - o) * KX, (lat[:, None] - a) * KY; t = math.radians(way); lake &= ~((np.abs(e * math.sin(t) + n * math.cos(t)) < 230) & (np.abs(e * math.cos(t) - n * math.sin(t)) < 55))
depth = LAKE - z; depth[~lake] = np.nan
def fill(a, mask): return a[tuple(nd.distance_transform_edt(mask, return_distances=False, return_indices=True))]
bad = ~np.isfinite(depth); d0 = fill(depth, bad); med = nd.median_filter(d0, 21); near = nd.distance_transform_edt(lake) * CELL
spike = (np.abs(d0 - med) > np.maximum(12, .5 * med)) & (near > 1500); d0 = fill(depth, bad | spike)
# The survey stops short of most shores, so the water shoals over the last 150 metres. Where it reaches the rocks it is believed, up to `steep`.
shoal = P.get('steep', 150)
d0 = np.where(near < shoal, np.minimum(d0, np.maximum(np.minimum(near / (shoal / 2.5), 3), .3)), d0); d0 = np.maximum(nd.gaussian_filter(d0, 1.0), .3); depth = np.where(lake, d0, -1)
g = np.where(lake, np.clip(np.round(depth * 10), 1, 32000), 0).astype('<i2')[::2, ::2]; g.tofile(f'{res}/{place}-depth.bin')
json.dump(dict(width=g.shape[1], height=g.shape[0], cellMetres=CELL * 2, north=LAT1, west=LON0, originX=0, originY=0, middleLatitude=(P['box'][0] + P['box'][1]) / 2,
               note=f'Row 0 is the northern edge. Int16 little endian, decimetres of water below {LAKE} m NAVD88, 0 is land.'), open(f'{res}/{place}-depth.json', 'w'), indent=1)
np.savez_compressed(f'{work}/grid.npz', depth=depth, elev=elev, lake=lake, near=near)
json.dump(dict(place=place, W=W, H=H, CELL=CELL, LAT0=LAT0, LAT1=LAT1, LON0=LON0, LON1=LON1, KX=KX, KY=KY, **({'low': P['low']} if 'low' in P else {})), open(f'{work}/grid.json', 'w'))
print('grid', W, H, 'deepest', float(depth.max()), 'spikes', int(spike.sum()), 'size', os.path.getsize(f'{res}/{place}-depth.bin') // 1024, 'KB')
