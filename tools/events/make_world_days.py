"""Picks single real days of weather for the weekly events outside the Great Lakes, and writes PLACE-days.json for the rules package.
Each place has one kind of case, and each kind needs its own kind of day. See make_days.py, which does the same for Marquette.
SOURCE: hourly wind from ERA5 (fetch_era5.py). Contains modified Copernicus Climate Change Service information; licence CC BY 4.0.
GUESS: how far one can see, because ERA5 doesn't say. It is drawn from a few usual distances, the same one every time for a day.
Usage: make_world_days.py ERA5_DIR PLACE [--look]"""
import datetime as D, json, math, os, random, sys
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); folder, place = sys.argv[1:3]
# kind of case, months, hours ahead of universal time by month, kilometres of open water every 30 degrees (the same as in EventCoast.swift), and how many miles one can see.
P = dict(
    sanjuan=dict(kind='breakwater', months=range(1, 13), utc=lambda m: -4, fetch=[300, 300, 300, 300, 60, 8, 6, 6, 8, 60, 300, 300], sight=[10, 10, 10, 9, 8, 7]),
    falmouth=dict(kind='sinking', months=range(5, 10), utc=lambda m: 1 if 4 <= m <= 10 else 0, fetch=[6, 6, 15, 45, 180, 180, 180, 300, 90, 20, 8, 6], sight=[10, 10, 9, 8, 7, 6]),
    auckland=dict(kind='disabled', months=(10, 11, 12, 1, 2, 3, 4), utc=lambda m: 13 if m >= 10 or m <= 3 else 12, fetch=[150, 120, 50, 45, 40, 45, 20, 10, 10, 15, 20, 60], sight=[10, 10, 10, 9, 8]))[place]
Z = np.load(f'{folder}/{place}.npz'); at = {int(t): i for i, t in enumerate(Z['t'])}
def record(day):
    """49 hours of wind from midnight."""
    first = int((day - D.timedelta(hours=P['utc'](day.month)) - D.datetime(1900, 1, 1)).total_seconds() // 3600); i = [at.get(first + k) for k in range(49)]
    if None in i: return None
    u, v = Z['u'][i], Z['v'][i]; r = random.Random(day.toordinal())
    return dict(year=day.year, month=day.month, day=day.day, speed=[int(round(float(s) * 10)) for s in np.hypot(u, v)], angle=[int(round(float(a))) % 360 for a in np.degrees(np.arctan2(-u, -v)) % 360], sight=r.choice(P['sight']))
# The same sums as Weather.swift.
def blow(w, t):
    i = min(max(int(t), 0), 47); k = min(max(t - i, 0), 1); a, b = [(-w['speed'][j] / 10 * math.sin(math.radians(w['angle'][j])), -w['speed'][j] / 10 * math.cos(math.radians(w['angle'][j]))) for j in (i, i + 1)]
    return a[0] * (1 - k) + b[0] * k, a[1] * (1 - k) + b[1] * k
def knots(w, t): return math.hypot(*blow(w, t)) / 0.514444
def seas(w, t):
    v = [blow(w, t - 3 + (k + .5) / 6) for k in range(18)]; x, y = sum(a for a, _ in v) / 18, sum(b for _, b in v) / 18; u = max(math.hypot(x, y), .5)
    d = (math.degrees(math.atan2(-x, -y)) % 360) / 30; i = int(d); f = 1000 * (P['fetch'][i % 12] * (1 - d + i) + P['fetch'][(i + 1) % 12] * (d - i))
    return max(.3, .283 * math.tanh(.0125 * (9.81 * f / u / u) ** .42) * u * u / 9.81 / .3048)
def gale(w):
    """A quiet start, then a front with more wind than a small boat should be out in while the case runs."""
    for o in (12, 13, 14, 15, 16):
        s = next((o + k / 6 for k in range(48) if knots(w, o + k / 6) > 25.2), None)
        if s and s > o + 1.3 and knots(w, o) < 20 and seas(w, o) < 2.95 and max(knots(w, s + k / 2) for k in range(9)) >= 27: return True
    return False
def waves(w):
    """Waves from the open ocean onto the rocks, in a wind the boat can go out in."""
    return sum(3.5 < seas(w, o) < 5 and seas(w, o + 2) < 5.4 and knots(w, o) < 22 and (w['angle'][o] <= 100 or w['angle'][o] >= 330) for o in range(12, 19)) >= 4
def lumpy(w):
    return sum(2.1 < seas(w, o) < 4.4 and seas(w, o + 5) < 5 and max(knots(w, o + k) for k in range(6)) < 23 for o in range(9, 17)) >= 4
fits = dict(disabled=gale, breakwater=waves, sinking=lumpy)[P['kind']]; found = []; last = None; whole = 0
t0, t1 = (D.datetime(1900, 1, 1) + D.timedelta(hours=int(t)) for t in (Z['t'][0], Z['t'][-1])); d = D.datetime(t0.year, t0.month, t0.day)
while d < t1:
    if d.month in P['months'] and (w := record(d)):
        whole += 1
        # Two days in a row share a night, so the second is left out.
        if fits(w) and (last is None or d - last > D.timedelta(days=1)): found.append(w); last = d
    d += D.timedelta(days=1)
print(place, P['kind'], len(found), 'of', whole, 'days fit; by month', {m: sum(w['month'] == m for w in found) for m in P['months']})
random.Random(45790).shuffle(found); out = {P['kind']: found[:104]}            # every place has thirteen turns a year, so eight years
if '--look' not in sys.argv:
    p = os.path.join(here, '../../Packages/StationCore/Sources/StationCore/Resources', place + '-days.json'); json.dump(out, open(p, 'w'), separators=(',', ':')); print(len(out[P['kind']]), 'days,', os.path.getsize(p) // 1024, 'KB')
