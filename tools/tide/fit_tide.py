"""Fit a month of hourly currents to a mean flow and five tides, and pack them for the rules. Run after fetch_currents.py.
The speeds of the tides, in degrees an hour, are the standard ones: M2, S2, N2, K1, O1. A month is long enough to tell these five apart.
Time is counted in hours from the start of 2016 in universal time, as the model's files do.
Usage: fit_tide.py WORK_DIR NAME OUT_DIR MONTH   writes NAME-tide.bin and NAME-tide.json. MONTH is such as 202607."""
import sys, glob, json, warnings, numpy as np
from scipy import ndimage as nd
warnings.filterwarnings('ignore', category=RuntimeWarning)
work, name, out, month = sys.argv[1:5]
SPEEDS = [28.9841042, 30.0, 28.4397295, 15.0410686, 13.9430356]
SOUTH, NORTH, WEST, EAST = 36.5, 37.5, -76.5, -75.4
D = [np.load(f) for f in sorted(glob.glob(f'{work}/cur/{month}*.npz'))]; w = np.load(f'{work}/where.npz'); la, lo = w['la'][:, 0], w['lo'][0]
t = np.array([float(d['t']) for d in D]) / 3600
X = np.stack([np.ones_like(t)] + [f(np.radians(s) * t) for s in SPEEDS for f in (np.cos, np.sin)], 1); P = np.linalg.pinv(X)
def fit(k):
    a = np.stack([np.where(np.abs(np.ma.filled(d[k], np.nan)) > 1e3, np.nan, np.ma.filled(d[k], np.nan)) for d in D]).astype('f4'); q = np.tensordot(P, a, 1)
    print(k, 'left over, median of the standard deviations: %.3f' % np.nanmedian(np.nanstd(a - np.tensordot(X, q, 1), 0))); return q
U, V, Z = fit('u'), fit('v'), fit('z')
js = np.where((la >= SOUTH) & (la <= NORTH))[0]; i_ = np.where((lo >= WEST) & (lo <= EAST))[0]; nj, ni = len(js) // 2 * 2, len(i_) // 2 * 2
def pack(Q):       # every second cell, as the mean of the water in four, then carried a little way toward the shore
    q = Q[:, js[0]:js[0] + nj, i_[0]:i_[0] + ni]; q = np.nanmean(q.reshape(11, nj // 2, 2, ni // 2, 2), axis=(2, 4)); dry = np.isnan(q[0])
    far, k = nd.distance_transform_edt(dry, return_indices=True); q = q[:, k[0], k[1]]; q[:, far > 3] = 0; return q
q = np.stack([pack(U), pack(V)], -1)                      # 11, rows, columns, 2
np.moveaxis(np.round(q * 1000), 0, 2).astype('<i2').tofile(f'{out}/{name}-tide.bin')      # rows from the south, columns from the west, millimetres a second
dy, dx = la[1] - la[0], lo[1] - lo[0]
j, i = abs(la - 36.965).argmin(), abs(lo + 76.02).argmin()          # the height is taken at the bay's mouth
json.dump(dict(rows=nj // 2, columns=ni // 2, south=round(float(la[js[0]] + dy / 2), 5), west=round(float(lo[i_[0]] + dx / 2), 5), step=[round(float(2 * dy), 6), round(float(2 * dx), 6)], speeds=SPEEDS,
    height=[round(float(x), 4) for x in Z[:, j, i]], note='Surface current: mean, then cosine and sine for each speed, east and north, mm/s. NOAA CBOFS nowcasts, ' + month), open(f'{out}/{name}-tide.json', 'w'), indent=1)
