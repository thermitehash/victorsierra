"""A month of hourly currents and heights around a place anywhere in the world, for fit_world.py.
SOURCE: NOAA's Global Surge and Tide Operational Forecast System, STOFS-2D-Global (public domain), noaa-gestofs-pds.s3.amazonaws.com. It counts on a mesh of
triangles, about 2 km wide off Britain and New Zealand and far finer at Puerto Rico. Only the nodes in the box are read, out of files of 38 GB, by asking for
their bytes: the files are NetCDF "classic", where a number's place can be worked out from the header.
Usage: fetch_world.py NAME SOUTH NORTH WEST EAST FIRST_DAY(YYYYMMDD) DAYS OUT.npz"""
import datetime, struct, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np
name, (S, N, W, E), first, days, out = sys.argv[1], map(float, sys.argv[2:6]), sys.argv[6], int(sys.argv[7]), sys.argv[8]
url = lambda d: f'https://noaa-gestofs-pds.s3.amazonaws.com/stofs_2d_glo.{d:%Y%m%d}/stofs_2d_glo.t00z.fields.cwl.vel.nc'
def get(u, a, n):
    for k in range(5):
        try:
            b = urllib.request.urlopen(urllib.request.Request(u, headers={'Range': f'bytes={a}-{a + n - 1}'}), timeout=40).read()
            if len(b) == n: return b
        except urllib.error.HTTPError as e:
            if e.code == 404: raise
        except Exception: pass
        time.sleep(1 + k)
    raise IOError(u)
def header(u):
    """Where each variable begins. Only what version 1 and 2 of the format have."""
    b = get(u, 0, 12000); p = 4; wide = b[3] == 2; v = {}
    def i4():
        nonlocal p; p += 4; return struct.unpack('>i', b[p - 4:p])[0]
    def word():
        nonlocal p; n = i4(); p += (n + 3) // 4 * 4; return b[p - (n + 3) // 4 * 4:][:n].decode()
    def notes():
        nonlocal p; i4()
        for _ in range(i4()): k = word(); t = i4(); m = i4() * {1: 1, 2: 1, 3: 2, 4: 4, 5: 4, 6: 8}[t]; v.setdefault('notes', []).append((k, b[p:p + m])); p += (m + 3) // 4 * 4
    i4(); i4(); dims = [(word(), i4()) for _ in range(i4())]; notes(); i4()
    for _ in range(i4()):
        k = word(); d = [dims[i4()] for _ in range(i4())]; notes(); i4(); i4(); p += 8 if wide else 4; v[k] = (struct.unpack('>q', b[p - 8:p])[0] if wide else struct.unpack('>I', b[p - 4:p])[0], d)
    return v
D = [datetime.datetime.strptime(first, '%Y%m%d') + datetime.timedelta(k) for k in range(days)]
def start(d):
    """Hours from the start of 2016 in universal time to the file's first record."""
    h = header(url(d)); since = next(x for k, x in h['notes'] if k in ('base_date', 'units') and b'20' in x).decode().replace('seconds since', '').split('!')[0].strip()
    return ((datetime.datetime.strptime(since[:19], '%Y-%m-%d %H:%M:%S') - datetime.datetime(2016, 1, 1)).total_seconds() + struct.unpack('>d', get(url(d), h['time'][0], 8))[0]) / 3600
V = header(url(D[0])); n = V['x'][1][0][1]; whole = lambda k: np.frombuffer(get(url(D[0]), V[k][0], n * 8), '>f8').astype('f8')
x, y, z = whole('x'), whole('y'), whole('depth'); at = np.where((y >= S) & (y <= N) & (x >= W) & (x <= E))[0]
runs = np.split(at, np.where(np.diff(at) > 3000)[0] + 1); print(name, len(at), 'nodes in', len(runs), 'pieces', flush=True); record = 8 + 2 * n * 8
def one(job):
    d, h, k = job; o = V[k][0] + h * record; u = url(d)
    return np.concatenate([np.frombuffer(get(u, o + int(r[0]) * 8, int(r[-1] - r[0] + 1) * 8), '>f8').astype('f4')[r - r[0]] for r in runs])
# The first day of each run is the nearest to what was measured.
jobs = [(d, h, k) for d in D for h in range(24) for k in ('u-vel', 'v-vel')]
with ThreadPoolExecutor(32) as ex: a = list(ex.map(one, jobs))
a = np.stack(a).reshape(len(D), 24, 2, -1); a[np.abs(a) > 1e3] = np.nan
b = [start(d) for d in D]; print('first hours', b[:3]); t = np.array([[q + h for h in range(24)] for q in b])
np.savez_compressed(out, u=a[:, :, 0].reshape(-1, len(at)), v=a[:, :, 1].reshape(-1, len(at)), t=t.ravel(), x=x[at], y=y[at], depth=z[at]); print('done', a.shape)
