"""Fit a month of hourly currents from fetch_world.py to a mean flow and five tides, and pack them on a grid for the rules, like fit_tide.py.
SOURCE: NOAA STOFS-2D-Global (public domain). Its points are about 2 km apart, so what the tide does inside a narrow harbor isn't in it.
The last week is kept out of a first fit, to see how far off it is; the numbers that are packed come from the whole month.
Usage: fit_world.py MONTH.npz NAME SOUTH NORTH WEST EAST OUT_DIR"""
import json, sys
import numpy as np
from scipy.interpolate import griddata
SPEEDS = [28.9841042, 30.0, 28.4397295, 15.0410686, 13.9430356]
src, name, (S, N, W, E), out = sys.argv[1], sys.argv[2], map(float, sys.argv[3:7]), sys.argv[7]
z = np.load(src); t = z['t']; wet = ~(np.isnan(z['u']).any(0) | np.isnan(z['v']).any(0)); u, v, x, y = z['u'][:, wet], z['v'][:, wet], z['x'][wet], z['y'][wet]
def parts(t): return np.stack([np.ones_like(t)] + [f(np.radians(s * t % 360)) for s in SPEEDS for f in (np.cos, np.sin)], 1)
X = parts(t); early = t < t.max() - 24 * 7
off = [a[~early] - X[~early] @ np.linalg.lstsq(X[early], a[early], rcond=None)[0] for a in (u, v)]
all_ = np.concatenate([np.stack([u[~early], v[~early]])]).ravel(); miss = np.concatenate([o.ravel() for o in off])
print(name, wet.sum(), 'points; fastest', round(float(np.hypot(u, v).max()), 2), 'm/s; in the week it never saw it is off by', round(float(np.sqrt((miss ** 2).mean())), 3), 'm/s of', round(float(np.sqrt((all_ ** 2).mean())), 3), 'correlation', round(float(np.corrcoef(all_, all_ - miss)[0, 1]), 3))
q = np.stack([np.linalg.lstsq(X, a, rcond=None)[0] for a in (u, v)], -1)          # 11, points, 2
step = (0.02, 0.02 / np.cos(np.radians((S + N) / 2))); la = np.arange(S, N + 1e-9, step[0]); lo = np.arange(W, E + 1e-9, step[1]); gx, gy = np.meshgrid(lo, la); k = np.cos(np.radians((S + N) / 2))
g = np.empty((len(la), len(lo), 11, 2))
for i in range(11):
    for j in range(2):
        a = griddata((x * k, y), q[i, :, j], (gx * k, gy), 'linear'); b = griddata((x * k, y), q[i, :, j], (gx * k, gy), 'nearest'); g[:, :, i, j] = np.where(np.isnan(a), b, a)
np.round(g * 1000).astype('<i2').tofile(f'{out}/{name}-tide.bin')
json.dump(dict(rows=len(la), columns=len(lo), south=S, west=W, step=[round(step[0], 6), round(step[1], 6)], speeds=SPEEDS, height=[0] * 11,
    note='Tidal current: mean, then cosine and sine for each speed, east and north, mm/s. NOAA STOFS-2D-Global, 29 days. No heights.'), open(f'{out}/{name}-tide.json', 'w'), indent=1)
print(g.shape)
