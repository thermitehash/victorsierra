"""Hourly surface currents, water height above chart datum and temperature at the mouth of Chesapeake Bay, from the nowcasts of NOAA's
Chesapeake Bay Operational Forecast System (CBOFS), read by byte ranges from NOAA's open bucket. Public domain.
Usage: fetch_currents.py WORK_DIR FIRST_DAY DAYS     such as  fetch_currents.py work 2026-07-01 30"""
import sys, os, datetime as D, h5py, fsspec, numpy as np
from concurrent.futures import ProcessPoolExecutor
BUCKET = 'https://noaa-nos-ofs-pds.s3.amazonaws.com/cbofs/netcdf'
SOUTH, NORTH, WEST = 36.40, 37.60, -76.6
def open_(day, cycle, hour): return fsspec.open(f'{BUCKET}/{day:%Y/%m/%d}/cbofs.t{cycle:02d}z.{day:%Y%m%d}.regulargrid.n{hour:03d}.nc', block_size=2 ** 17, cache_type='readahead')
def window(h):
    la, lo = h['Latitude'][:], h['Longitude'][:]
    s = np.s_[int((SOUTH - la[0, 0]) / (la[1, 0] - la[0, 0])):int((NORTH - la[0, 0]) / (la[1, 0] - la[0, 0])), int((WEST - lo[0, 0]) / (lo[0, 1] - lo[0, 0])):lo.shape[1]]
    return s, la[s], lo[s]
def one(job):
    work, s, day, cycle, hour = job; p = f'{work}/cur/{day:%Y%m%d}{cycle:02d}{hour}.npz'
    if os.path.exists(p): return 1
    for _ in range(3):
        try:
            with open_(day, cycle, hour) as g, h5py.File(g) as h:
                np.savez_compressed(p, t=h['time'][0], u=h['u_eastward'][0, 0][s], v=h['v_northward'][0, 0][s], z=h['zetatomllw'][0][s], T=h['temp'][0, 0][s]); return 1
        except FileNotFoundError: return 0
        except Exception as e: err = e
    print(day, cycle, hour, repr(err)[:120]); return 0
if __name__ == '__main__':
    work, first, days = sys.argv[1], D.date.fromisoformat(sys.argv[2]), int(sys.argv[3]); os.makedirs(f'{work}/cur', exist_ok=True)
    with open_(first, 0, 1) as g, h5py.File(g) as h: s, la, lo = window(h)
    np.savez(f'{work}/where.npz', la=la, lo=lo)
    jobs = [(work, s, first + D.timedelta(i), c, n) for i in range(days) for c in (0, 6, 12, 18) for n in range(1, 7)]
    with ProcessPoolExecutor(12) as ex: r = list(ex.map(one, jobs))
    print(sum(r), 'of', len(r), 'hours')
