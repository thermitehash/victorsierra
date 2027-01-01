"""Add the small lights on breakwaters, piers and jetties to the charts' marks, and choose where and from which zoom their lettering fits.
Usage: python harbor_lights.py LIGHT_LIST_9.txt LIGHT_LIST_5.txt      (pdftotext -layout of the weekly Light Lists of districts 9 and 5)
The lists are at navcen.uscg.gov/sites/default/files/pdf/lightLists/weeklyUpdates/: v7d09WeeklyChanges.pdf and v2d05WeeklyChanges.pdf.
Everything about a light is read from its entry there. Only its number, its name on the chart and its picture are given here.
For a new station, go through the Light List's own harbor entries and see which are missing here. Lists of lighthouses leave the small lights out."""
import json, math, os, re, sys
R, G, RB, GB, T = 'post-red', 'post-green', 'pole-red', 'pole-green', 'tower-red'        # a board on a post, a white tower with a colored band, a red tower
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../Packages/StationCore/Sources/StationCore/Resources')
LIGHTS = {
    'ludington': (1, 40, [
        (18555, 'Ludington South Breakwater', RB), (18540, 'Ludington North Pierhead', G), (18560, 'Ludington South Pierhead', R),
        (18460, 'Manistee South Breakwater', RB), (18465, 'Manistee South Pierhead', R), (18630, 'Pentwater South Pierhead', R),
        (18415, 'Portage Lake North Pierhead', GB), (18420, 'Portage Lake South Pierhead', R), (18425, 'Portage Lake Inner', R), (18405, 'Arcadia 1', G), (18410, 'Arcadia 2', RB),
        (18385, 'Frankfort South Breakwater', RB), (18390, 'Frankfort North Pierhead', G), (18395, 'Frankfort South Pierhead', R),
        (18650, 'White Lake North Pierhead', GB), (18655, 'White Lake South Pierhead', R), (18660, 'White Lake Pierhead Inner', R),
        (18720, 'Muskegon North Breakwater', GB), (18710, 'Muskegon South Pierhead', T), (18725, 'Muskegon North Pier Outer', G), (18730, 'Muskegon North Pier Inner', G), (18735, 'Muskegon Lake', RB),
        (18980, 'Grand Haven North Pierhead', GB), (18975, 'Grand Haven South Pierhead Inner', T),
        (19280, 'Holland North Breakwater', GB), (19285, 'Holland South Breakwater', RB), (19290, 'Holland North Pierhead', G),
        (20645, 'Milwaukee Breakwater South Side', GB), (20650, 'Milwaukee South Entrance 1', G), (20655, 'Milwaukee South Entrance 2', RB), (20660, 'Milwaukee North Entrance 1', GB), (20665, 'Milwaukee North Entrance 2', R), (20670, 'Milwaukee Pierhead', T), (20675, 'Milwaukee South Pierhead', G),
        (20780, 'Port Washington Breakwater 1', GB), (20790, 'Port Washington Harbor 4', R), (20830, 'Sheboygan South Pierhead', G), (20835, 'Sheboygan North Pierhead', R),
        (20855, 'Manitowoc South Breakwater', GB), (20875, 'Manitowoc Pierhead', R), (20925, 'Two Rivers North Pierhead', RB), (20930, 'Two Rivers South Pierhead', G),
        (20950, 'Kewaunee Shoal', GB), (20965, 'Kewaunee Breakwater', RB), (20970, 'Kewaunee North Pierhead', R), (20980, 'Algoma 1', G), (20985, 'Algoma 2', R), (21025, 'Sturgeon Bay Canal South Pierhead', GB)]),
    'marquette': (1, 5, [(14640, 'Marquette Breakwater Inner', R), (14715, 'Big Bay Harbor West Pier', R)]),
    'littlecreek': (2, 5, [(10505, 'Little Creek Jetty 3', G), (10510, 'Little Creek Jetty 4', R), (10515, 'Little Creek Jetty 6', R), (10520, 'Little Creek 5', G), (10530, 'Little Creek 8', R),
        (10130, 'Lynnhaven Inlet 1L', G), (10135, 'Lynnhaven Inlet 2', R), (10136, 'Lynnhaven Inlet 3', G), (10138, 'Lynnhaven Inlet 4', R), (10142, 'Lynnhaven Inlet 5', G)]),
}
def entry(text, number):
    """One entry of the list: its place, what it shows and how high. Columns shift from page to page, so each fact is found by its shape."""
    lines = text.split('\n'); i = next(i for i, l in enumerate(lines) if re.match(rf' *{number} +\S', l)); b = [lines[i]]
    for l in lines[i + 1:i + 9]:
        if re.match(r' *\d{3,5}(\.\d+)? +\S', l): break
        b.append(l)
    t = ' '.join(b); deg = lambda m: int(m[1]) + int(m[2]) / 60 + float(m[3]) / 3600
    lat, lon = re.search(r'(\d\d)-(\d\d)-([\d.]+)N', t), re.search(r'(\d{3})-(\d\d)-([\d.]+)W', t)
    shows = re.search(r'N +(Fl|Iso|Oc|F|Q) ?([RGW])(?: ([\d.]+)s)? +(\d+)\b', b[0]); kind, color, every, feet = shows.groups(); every = float(every) if every else None
    if kind == 'Q': every = 1.0                                         # SOURCE: U.S. Chart No. 1, P 10.6: 50 to 79 flashes a minute, usually 50 or 60
    lamp = dict(kind=kind, color=color)
    # GUESS: a flash lasts a tenth of the rhythm, as for the lighthouses. A quick one is lit long enough to see it come and go.
    if every: every = int(every) if every == int(every) else every; lamp |= dict(period=every, lit=[[0, {'Fl': round(every * .1, 2), 'Iso': every / 2, 'Oc': every * .75, 'Q': .35}[kind]]])
    h = re.search(r'HORN: (\d) blasts? ev (\d+)s \((\d)s bl', t)
    return dict(latitude=round(deg(lat), 5), longitude=-round(deg(lon), 5), feet=int(feet), lamp=lamp) | (dict(horn=dict(blasts=int(h[1]), length=int(h[3]), every=int(h[2]))) if h else {})
def short(m):
    l = m['lamp']; c = '' if l['color'] == 'W' else ' ' + l['color']; p = '' if l['kind'] == 'Q' or 'period' not in l else f" {l['period']}s"
    return f"{l['kind']}{c}{p} {m['feet']}ft" + (' HORN' if 'horn' in m else '')
def label(m, side):
    """What a mark's lettering covers around its place, in points: Art.Name in ChartView.swift, with its letters a little narrower than the room kept for them."""
    left = side == 'left'
    if m['kind'] == 'light':
        lines = ([] if m.get('isNamed') else [re.sub(' Light$', '', m['name'])]) + ([short(m)] if 'lamp' in m else []); w = 20 + 5.6 * max(map(len, lines), default=0)
        return lines and (-w if left else 11, -26, -11 if left else w, 8 if len(lines) > 1 else -8)
    n = max(map(len, m['label'].split('\n'))); w = 12 + 7.6 * n
    return {'town': (-w if left else 8, -24, -8 if left else w, 0), 'point': (10, -18, w, 4), 'airport': (8, -8, w, 12)}.get(m['kind'])
def meet(a, b, d): return a[0] < b[2] + d[0] and b[0] + d[0] < a[2] and a[1] < b[3] + d[1] and b[1] + d[1] < a[3]
def place(marks, closest):
    """Each small light gets the side and the lowest zoom at which its lettering is clear of every other name and tower. Some never do, and stay without."""
    points = lambda m, o: ((o['longitude'] - m['longitude']) * 60 * math.cos(math.radians(m['latitude'])) * 48.5, (m['latitude'] - o['latitude']) * 60 * 48.5)
    done = [m for m in marks if 'tower' not in m]; zooms = [z for z in (3, 4, 4.9, 6, 8, 10, 12, 15, 18, 22, 27, 33, 38) if z < closest]
    for m in [m for m in marks if 'tower' in m]:
        m.pop('side', None); m.pop('zoom', None); best = None
        for z in zooms:
            for side in (['left', None] if closest > 5 and m['longitude'] > -87 else [None, 'left']):        # the lake side first
                mine = label(m, side)
                def free(o):
                    d = points(m, o); d = (d[0] * z, d[1] * z)
                    if o['kind'] == 'light' and meet(mine, (-6, -20, 6, 4), d): return False                # its tower
                    their = label(o, o.get('side')) if o in done else None
                    if not their or (o['kind'] != 'light' or 'tower' in o) and o.get('zoom', 99) > z: return not (o in done and their and 'tower' in o and meet(mine, their, tuple(v * o.get('zoom', 99) / z for v in d)))
                    return not meet(mine, their, d)
                if all(free(o) for o in marks if o is not m): best = (z, side); break
            if best: break
        if best: m['zoom'] = best[0]; m |= dict(side='left') if best[1] else {}
        done.append(m)
if __name__ == '__main__':
    texts = {1: open(sys.argv[1]).read(), 2: open(sys.argv[2]).read()}
    for coast, (book, closest, lights) in LIGHTS.items():
        path = f'{HERE}/{coast}-marks.json'; data = json.load(open(path)); old = [m for m in data['marks'] if 'tower' not in m]
        new = [dict(id=re.sub(r'[^a-z0-9]+', '-', name.lower()) + '-light', kind='light', name=name + ' Light', tower=tower, **entry(texts[book], n), source=f"Light List, volume {[7, 2][book - 1]}, December 30, 2026, number {n}") for n, name, tower in lights]
        last = max(i for i, m in enumerate(old) if m['kind'] == 'light') + 1; marks = old[:last] + new + old[last:]; place(marks, closest)
        with open(path, 'w') as f: f.write('{\n "note": ' + json.dumps(data['note']) + ',\n "marks": [\n' + ',\n'.join('  ' + json.dumps(m, ensure_ascii=False) for m in marks) + '\n ]\n}\n')
        for m in new: print(coast, m['name'], short(m), m.get('zoom'), m.get('side', 'right'), m['latitude'], m['longitude'])
