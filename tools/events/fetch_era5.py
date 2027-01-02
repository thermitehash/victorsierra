"""Hourly wind over the water off an event place, for make_world_days.py.
SOURCE: ERA5, the hourly reanalysis of the European Union's Copernicus Climate Change Service, 10 metre wind on a quarter-degree grid. Licence CC BY 4.0: the
app credits it. Read from NCAR's public copy, nsf-ncar-era5.s3.amazonaws.com, only the pieces of each file that hold the place.
NOAA's station records (ISD) can't be used abroad: they may not be passed on for stations outside the United States (WMO Resolution 40, the archive's readme.txt).
Usage: fetch_era5.py OUT_DIR [PLACE ...]            writes PLACE.npz with t (hours since 1900), u and v in metres a second"""
import calendar, io, sys, time, urllib.request
from multiprocessing import Pool
import h5py, numpy as np
# A point in open water, and the months and years that are read.
PLACES = dict(sanjuan=(18.75, -66.0, range(1, 13), range(2021, 2024)), falmouth=(50.0, -5.0, range(5, 10), range(2016, 2024)), auckland=(-36.5, 175.0, (10, 11, 12, 1, 2, 3, 4), range(2004, 2024)))
class Remote(io.RawIOBase):
    """A file on the web that is read in blocks."""
    def __init__(s, u, block=1 << 19):
        s.u, s.p, s.b, s.kept = u, 0, block, {}; s.n = int(urllib.request.urlopen(urllib.request.Request(u, method='HEAD'), timeout=40).headers['Content-Length'])
    def seekable(s): return True
    def readable(s): return True
    def tell(s): return s.p
    def seek(s, o, w=0): s.p = o + (0, s.p, s.n)[w]; return s.p
    def get(s, a, b):
        for k in range(6):
            try: return urllib.request.urlopen(urllib.request.Request(s.u, headers={'Range': f'bytes={a}-{b - 1}'}), timeout=40).read()
            except Exception: time.sleep(1 + k)
        raise IOError(s.u)
    def readinto(s, to):
        n = min(len(to), s.n - s.p)
        if n > s.b: d = s.get(s.p, s.p + n)          # one big piece, straight through
        else:
            i, j = s.p // s.b, (s.p + n - 1) // s.b
            for k in range(i, j + 1):
                if k not in s.kept: s.kept[k] = s.get(k * s.b, min((k + 1) * s.b, s.n))
            d = b''.join(s.kept[k] for k in range(i, j + 1))[s.p - i * s.b:][:n]
        to[:len(d)] = d; s.p += len(d); return len(d)
def one(job):
    place, y, m, name, code = job; la, lo = PLACES[place][:2]; n = calendar.monthrange(y, m)[1]
    with h5py.File(Remote(f'https://nsf-ncar-era5.s3.amazonaws.com/e5.oper.an.sfc/{y}{m:02}/e5.oper.an.sfc.128_{code}_{name}.ll025sc.{y}{m:02}0100_{y}{m:02}{n}23.nc'), 'r') as f:
        i, j = int(round((90 - la) * 4)), int(round(lo % 360 * 4)); return place, name, f['time'][:].astype(int), f[f'VAR_{name.upper()}'][:, i, j]
if __name__ == '__main__':
    PLACES = {k: v for k, v in PLACES.items() if k in (sys.argv[2:] or PLACES)}
    jobs = [(p, y, m, *v) for p, (_, _, months, years) in PLACES.items() for y in years for m in months for v in (('10u', 165), ('10v', 166))]; got = {}
    with Pool(24) as pool:
        for k, (p, name, t, a) in enumerate(pool.imap_unordered(one, jobs)):
            got.setdefault((p, name), []).append((t, a)); print(k + 1, 'of', len(jobs), p, flush=True) if k % 20 == 0 else None
    for p in PLACES:
        o = {}
        for name in ('10u', '10v'):
            s = sorted(got[p, name], key=lambda q: q[0][0]); o[name] = np.concatenate([q[1] for q in s]); o['t'] = np.concatenate([q[0] for q in s])
        np.savez_compressed(f'{sys.argv[1]}/{p}.npz', t=o['t'], u=o['10u'], v=o['10v'])
    print('done')
