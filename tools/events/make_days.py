"""Picks single real days of weather for the weekly events that are not about a kayak, and writes them for the rules package.

Each of those cases needs its own kind of day: a gale that arrives in the afternoon, waves over the breakwater, or a sea that a rescue boat can still work in.
Source: NOAA Integrated Surface Database, public domain, from NOAA's own open data bucket.
  Wind: station 994200, Stannard Rock, a lighthouse on a reef in Lake Superior north of Marquette, hourly. The harbor gauge that the kayak weeks
  use is sheltered, and no gale ever shows there.
  Its anemometer stands about 35 m above the lake (NDBC station page, STDM4). The usual power law for wind over water, exponent 0.11, brings
  the speeds down to the 10 m the rest of the game works with. GUESS: that the wind near Marquette is then the same as out there.
  Visibility: Sawyer International Airport, as for the kayak weeks.
Run: python3 make_days.py [folder for downloads]
"""
import datetime as D, gzip, json, math, os, random, sys, urllib.error, urllib.request
here = os.path.dirname(os.path.abspath(__file__))
cache = sys.argv[1] if len(sys.argv) > 1 else '/tmp/events'; os.makedirs(cache, exist_ok=True)
LIGHT, AIRPORT = '994200-99999', '726284-94836'
UTC_TO_LOCAL = D.timedelta(hours=-4)
DOWN = (10 / 35) ** 0.11
FETCH = [230, 210, 190, 150, 40, 15, 10, 8, 8, 10, 25, 110]            # km, the same as in Coast.swift

def lines(station, y):
    p = f'{cache}/{station}-{y}.gz'
    if not os.path.exists(p):
        try: urllib.request.urlretrieve(f'https://noaa-isd-pds.s3.amazonaws.com/data/{y}/{station}-{y}.gz', p)
        except urllib.error.HTTPError as e: print(station, y, e.code); return []
    return gzip.open(p, 'rt', errors='replace').read().splitlines()
def when(l): return D.datetime.strptime(l[15:27], '%Y%m%d%H%M') + UTC_TO_LOCAL

wind, sight = {}, {}
for y in range(2005, 2025):
    for l in lines(LIGHT, y):
        if l[65:69] == '9999' or l[69] in '2367' or l[63] in '2367': continue
        t = when(l); h = (t + D.timedelta(minutes=30)).replace(minute=0); off = abs((t - h).total_seconds())
        if h not in wind or off < wind[h][2]: wind[h] = (int(l[65:69]) * DOWN, None if l[60:63] == '999' else int(l[60:63]), off)
    for l in lines(AIRPORT, y):
        if l[78:84] != '999999' and l[84] not in '2367': sight.setdefault(when(l).replace(minute=0), int(l[78:84]))

def record(day):
    """49 hours of wind from midnight, without gaps longer than two hours."""
    speed, angle, gap = [], [], 0
    for i in range(49):
        w = wind.get(day + D.timedelta(hours=i))
        if w is None:
            gap += 1
            if gap > 2 or not speed: return None
            speed.append(None); angle.append(None); continue
        gap = 0; speed.append(w[0]); angle.append(w[1])
    if speed[-1] is None: return None
    for i, s in enumerate(speed):
        if s is None:
            j = next(k for k in range(i, 49) if speed[k] is not None); speed[i] = speed[i - 1] + (speed[j] - speed[i - 1]) / (j - i + 1)
    last = next((a for a in angle if a is not None), 0)
    for i, a in enumerate(angle): last = angle[i] = last if a is None else a
    v = [sight[t] for h in range(8, 20) if (t := day + D.timedelta(hours=h)) in sight]
    if len(v) < 6: return None
    return dict(year=day.year, month=day.month, day=day.day, speed=[round(s) for s in speed], angle=angle, sight=min(10, max(1, round(sorted(v)[len(v) // 2] / 1852))))

# The same sums as Weather.swift.
def blow(w, t):
    i = min(int(t), 47); k = t - i; a, b = [(-w['speed'][j] / 10 * math.sin(math.radians(w['angle'][j])), -w['speed'][j] / 10 * math.cos(math.radians(w['angle'][j]))) for j in (i, i + 1)]
    return a[0] * (1 - k) + b[0] * k, a[1] * (1 - k) + b[1] * k
def knots(w, t): return math.hypot(*blow(w, t)) / 0.514444
def seas(w, t):
    v = [blow(w, t - 3 + (k + .5) / 6) for k in range(18)]; x, y = sum(a for a, _ in v) / 18, sum(b for _, b in v) / 18; u = max(math.hypot(x, y), .5)
    d = (math.degrees(math.atan2(-x, -y)) % 360) / 30; i = int(d); f = 1000 * (FETCH[i % 12] * (1 - d + i) + FETCH[(i + 1) % 12] * (d - i))
    return max(.3, .283 * math.tanh(.0125 * (9.81 * f / u / u) ** .42) * u * u / 9.81 / .3048)

def gale(w):
    """A quiet start, then a front with more wind than the rescue boat goes out in while the case runs."""
    for o in (12, 13, 14, 15, 16):
        s = next((o + k / 6 for k in range(48) if knots(w, o + k / 6) > 25.2), None)
        if s and s > o + 1.3 and knots(w, o) < 20 and seas(w, o) < 2.95 and max(knots(w, s + k / 2) for k in range(9)) >= 27: return True
    return False
def waves(w):
    """Waves over the breakwater that run along it, not through it, in a wind the boat can go out in."""
    return sum(3.4 < seas(w, o) < 5 and seas(w, o + 2) < 5.4 and knots(w, o) < 22.5 and (w['angle'][o] >= 310 or w['angle'][o] <= 15) for o in range(12, 19)) >= 3
def lumpy(w):
    return sum(2.1 < seas(w, o) < 4.4 and seas(w, o + 5) < 5 and max(knots(w, o + k) for k in range(6)) < 23 for o in range(9, 17)) >= 4 and w['sight'] >= 5

found = dict(disabled=[], breakwater=[], sinking=[])
for y in range(2005, 2025):
    d = D.datetime(y, 5, 10)
    while d < D.datetime(y, 10, 28):
        if (w := record(d)):
            for k, f in (('disabled', gale), ('breakwater', waves), ('sinking', lumpy)):
                if f(w) and w['sight'] >= 4 and (k != 'breakwater' or w['month'] >= 6): found[k].append(w); break
        d += D.timedelta(days=1)
r = random.Random(45790); out = {}
for k, all in found.items():
    print(k, len(all), 'days fit; by month', [sum(w['month'] == m for w in all) for m in range(5, 11)])
    r.shuffle(all); out[k] = all[:91]                                   # seven years of that kind
if '--look' not in sys.argv:
    p = os.path.join(here, '../../Packages/StationCore/Sources/StationCore/Resources/marquette-days.json')
    json.dump(out, open(p, 'w'), separators=(',', ':')); print({k: len(v) for k, v in out.items()}, os.path.getsize(p) // 1024, 'KB')
