"""Finds the roads in Roads.swift: the fastest way between two places by road class.
SOURCE: USGS National Transportation Dataset, 12 February 2026 (public domain; roads from the US Census Bureau), the state's zip from
https://prd-tnm.s3.amazonaws.com/index.html?prefix=StagedProducts/Tran/Shape/. Unpack its Trans_RoadSegment_* files into a folder.
Usage: python3 -I roads.py FOLDER south,west,north,east lat,lon lat,lon [lat,lon ...]   (each place after the first is one road from the first)
Needs pyshp. Speeds by class are GUESSES."""
import sys, glob, heapq, math
if len(sys.argv) > 1 and sys.argv[1] == '--lib': sys.path.insert(0, sys.argv[2]); del sys.argv[1:3]
import shapefile
MPH = {'S1100': 65, 'S1200': 50, 'S1400': 32, 'S1630': 35, 'S1640': 20, 'S1730': 10, 'S1740': 15, 'S1780': 8}
s, w, n, e = map(float, sys.argv[2].split(','))
places = [tuple(map(float, a.split(','))) for a in sys.argv[3:]]
def far(a, b): return math.hypot((a[0] - b[0]) * 111200, (a[1] - b[1]) * 111320 * math.cos(math.radians(a[0])))
graph, names = {}, {}
for f in sorted(glob.glob(sys.argv[1] + '/**/Trans_RoadSegment*.shp', recursive=True)):
    r = shapefile.Reader(f, encodingErrors='replace'); fields = [x[0].lower() for x in r.fields[1:]]
    code, name = fields.index('mtfcc_code'), fields.index('full_street') if 'full_street' in fields else fields.index('name')
    for sh in r.iterShapes(bbox=[w, s, e, n]):
        rec = r.record(sh.oid); mph = MPH.get(rec[code])
        if not mph: continue
        parts = list(sh.parts) + [len(sh.points)]
        for i, j in zip(parts, parts[1:]):
            p = [(round(y, 5), round(x, 5)) for x, y, *_ in sh.points[i:j]]
            for a, b in zip(p, p[1:]):
                t = far(a, b) / (mph * 0.44704)
                graph.setdefault(a, []).append((b, t)); graph.setdefault(b, []).append((a, t)); names[a, b] = names[b, a] = rec[name]
def near(p): return min(graph, key=lambda q: far(p, q))
def thin(p, tol=12):
    if len(p) < 3: return p
    k = math.cos(math.radians(p[0][0])); xy = [(q[1] * 111320 * k, q[0] * 111200) for q in p]; (ax, ay), (bx, by) = xy[0], xy[-1]; d = math.hypot(bx - ax, by - ay)
    off = [abs((bx - ax) * (ay - y) - (ax - x) * (by - ay)) / d if d else math.hypot(x - ax, y - ay) for x, y in xy]; i = max(range(len(p)), key=off.__getitem__)
    return [p[0], p[-1]] if off[i] < tol else thin(p[:i + 1], tol)[:-1] + thin(p[i:], tol)
start = near(places[0]); best, last, heap = {start: 0}, {}, [(0, start)]
while heap:
    t, a = heapq.heappop(heap)
    if t > best[a]: continue
    for b, dt in graph[a]:
        if t + dt < best.get(b, 1e18): best[b] = t + dt; last[b] = a; heapq.heappush(heap, (t + dt, b))
for goal in places[1:]:
    q = near(goal); assert q in best, 'no road there'
    p = [q]
    while p[-1] != start: p.append(last[p[-1]])
    p.reverse(); street = []
    for a, b in zip(p, p[1:]):
        if not street or street[-1] != names[a, b]: street.append(names[a, b])
    print(f'{goal}: ends {far(goal, q):.0f} m away, {sum(far(a, b) for a, b in zip(p, p[1:])):.0f} m, {best[q] / 60:.1f} min\n  by {street}\n  way([{", ".join(f"({a:.5f}, {b:.5f})" for a, b in thin(p))}]),')
