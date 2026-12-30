"""The Great Lakes around the printed chart, for zooming out to the aircraft's base and its range (App/Resources/Art/wide.json).
SOURCE: Natural Earth 1:10m land and lakes, public domain, github.com/nvkelso/natural-earth-vector.
Points are in chart points (48.5 to a nautical mile) from the chart's north-west corner. The chart is flat. Close to it a degree of
longitude is as wide as on the chart, and farther off it narrows with latitude, so distances from the base hold to about 1.5 percent.
Usage: make_wide.py NATURAL_EARTH_DIR GRID_JSON OUT_DIR"""
import json, math, sys
from shapely.geometry import shape, box
from shapely.ops import unary_union
src, grid, out = sys.argv[1:4]
M = json.load(open(grid)); U = 48.5 / 1852; MID = -85.5822; B = box(-103, 38, -70, 51)
read = lambda f: [shape(x['geometry']).buffer(0).intersection(B) for x in json.load(open(f'{src}/{f}.json'))['features']]
km2 = lambda g: g.area * 111 * 80
lakes = [g for g in read('ne_10m_lakes') if km2(g) > 60]
land = unary_union(read('ne_10m_land')).difference(unary_union(lakes)).simplify(.004)
def at(lon, lat):
    k = M['KX'] * math.cos(math.radians(lat)) / math.cos(math.radians(min(max(lat, 42.6), 45.2)))
    return round(((MID - M['LON0']) * M['KX'] + (lon - MID) * k) * U, 1), round((M['LAT1'] - lat) * M['KY'] * U, 1)
rings = []
for p in land.geoms:
    if km2(p) < 3: continue
    p = p.segmentize(.5); rings += [[v for q in r.coords for v in at(*q)] for r in (p.exterior, *p.interiors)]
json.dump({'land': rings}, open(f'{out}/wide.json', 'w'), separators=(',', ':'))
print(len(rings), 'outlines', sum(map(len, rings)) // 2, 'points', 'edges', at(-103, 51), at(-70, 38))
print({n: at(*p) for n, p in {'Traverse City base': (-85.5822, 44.7406), 'Milwaukee': (-87.89, 43.035), 'Chicago': (-87.61, 41.88), 'Green Bay': (-88.0, 44.53), 'Detroit': (-83.05, 42.33), 'Sault Ste. Marie': (-84.35, 46.49), 'Duluth': (-92.09, 46.78), 'Cleveland': (-81.69, 41.5), 'Muskegon': (-86.25, 43.23), 'Marquette': (-87.38, 46.54), 'Lake Michigan': (-87.0, 43.2), 'Lake Huron': (-82.4, 44.7), 'Lake Superior': (-87.8, 47.7), 'Lake Erie': (-81.2, 42.2), 'Lake Ontario': (-77.9, 43.65), 'Toronto': (-79.38, 43.65)}.items()})
