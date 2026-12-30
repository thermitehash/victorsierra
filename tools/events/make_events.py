"""Picks the real weeks of weather that the weekly events use, and writes them for the rules package.

Source: NOAA Integrated Surface Database, public domain, from NOAA's own open data bucket.
  Wind: station 997261, "9087023 - LUDINGTON MI", the gauge in Ludington harbor, hourly.
  Visibility: station 726385, Manistee County Blacker Airport, the nearest airport with a long record.
Other places are in PLACES below, each with the harbor gauge and airport nearest to it.
Run: python3 make_events.py [folder for downloads] [place]
"""
import datetime as D, gzip, json, os, random, sys, urllib.error, urllib.request
here = os.path.dirname(os.path.abspath(__file__))
cache = sys.argv[1] if len(sys.argv) > 1 else '/tmp/events'; os.makedirs(cache, exist_ok=True)
place = sys.argv[2] if len(sys.argv) > 2 else 'ludington'
GAUGE, AIRPORT, OUT = dict(ludington=('997261-99999', '726385-94894', 'event-weeks'),
                           # "9099018 - MARQUETTE C.G. MI", and Sawyer International Airport, 20 km inland and 190 m higher
                           marquette=('997262-99999', '726284-94836', 'marquette-weeks'))[place]
years = [y for y in range(2008, 2025) if y not in (2012, 2016)]      # no Ludington harbor file for those two
UTC_TO_LOCAL = D.timedelta(hours=-4)                                  # Eastern Daylight Time, like the rest of the game

def lines(station, y):
    p = f'{cache}/{station}-{y}.gz'
    if not os.path.exists(p):
        try: urllib.request.urlretrieve(f'https://noaa-isd-pds.s3.amazonaws.com/data/{y}/{station}-{y}.gz', p)
        except urllib.error.HTTPError as e: print(station, y, e.code); return []
    return gzip.open(p, 'rt', errors='replace').read().splitlines()
def when(l): return D.datetime.strptime(l[15:27], '%Y%m%d%H%M') + UTC_TO_LOCAL

wind, sight = {}, {}
for y in years:
    for l in lines(GAUGE, y):
        speed, angle = l[65:69], l[60:63]
        if speed == '9999' or l[69] in '2367' or l[63] in '2367': continue       # missing, suspect or wrong
        t = when(l); h = (t + D.timedelta(minutes=30)).replace(minute=0); off = abs((t - h).total_seconds())
        if h not in wind or off < wind[h][2]: wind[h] = (int(speed), None if angle == '999' else int(angle), off)
    for l in lines(AIRPORT, y):
        if l[78:84] != '999999' and l[84] not in '2367': sight.setdefault(when(l).replace(minute=0), int(l[78:84]))

def week(monday):
    """Hourly wind for the seven days and the night after, or None when more than three hours in a row are missing."""
    speed, angle, gap = [], [], 0
    for i in range(6 * 24 + 49):
        w = wind.get(monday + D.timedelta(hours=i))
        if w is None:
            gap += 1
            if gap > 3 or not speed: return None
            speed.append(None); angle.append(None); continue
        gap = 0; speed.append(w[0]); angle.append(w[1])
    if speed[-1] is None: return None
    for i, s in enumerate(speed):           # a short gap is filled in a straight line
        if s is None:
            j = next(k for k in range(i, len(speed)) if speed[k] is not None)
            speed[i] = round(speed[i - 1] + (speed[j] - speed[i - 1]) / (j - i + 1))
    last = next((a for a in angle if a is not None), 0)
    for i, a in enumerate(angle): last = angle[i] = last if a is None else a
    see = []
    for d in range(7):
        v = [sight[t] for h in range(8, 20) if (t := monday + D.timedelta(days=d, hours=h)) in sight]
        if len(v) < 6: return None
        see.append(min(10, max(1, round(sorted(v)[len(v) // 2] / 1852))))
    # A paddler must be able to set out, and the boat to follow, on every day. See Truth.generate.
    for d in range(7):
        k = [s / 10 / 0.514444 for s in speed[d * 24:d * 24 + 30]]
        if sum(all(x < 14 for x in k[h:h + 5]) for h in range(8, 15)) < 4: return None
    return dict(year=monday.year, month=monday.month, day=monday.day, speed=speed, angle=angle, sight=see)

found = []
for y in years:
    d = D.datetime(y, 5, 10)
    while d.weekday(): d += D.timedelta(days=1)
    while d < D.datetime(y, 10, 12):
        if (w := week(d)): found.append(w)
        d += D.timedelta(days=7)
r = random.Random(29500); r.shuffle(found)
print(len(found), 'weeks fit;', 'months', [sum(w['month'] == m for w in found) for m in range(5, 11)])
# Spread over the season and the years, and keep the windier ones first, because they make the better cases.
blow = lambda w: sorted(w['speed'])[int(len(w['speed']) * .9)]
picked = []
for m, n in ((5, 7), (6, 9), (7, 9), (8, 9), (9, 11), (10, 7)):
    picked += sorted((w for w in found if w['month'] == m), key=blow, reverse=True)[:n]
rest = [w for w in found if w not in picked]; picked += rest[:52 - len(picked)]
r.shuffle(picked)
out = os.path.join(here, '../../Packages/StationCore/Sources/StationCore/Resources/' + OUT + '.json')
json.dump(picked[:52], open(out, 'w'), separators=(',', ':'))
print(len(picked[:52]), 'weeks written,', os.path.getsize(out) // 1024, 'KB')
