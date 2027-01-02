"""Write <coast>-buoys.json for the rules: every buoy of the Light List that floats on a chart's water.
Usage: python3 make_buoys.py {ludington|marquette|littlecreek|sanjuan} LIGHT_LIST.pdf GRID_DIR OUT.json [--look]     (needs numpy, pillow, pillow-heif, and pdftotext)
GRID_DIR holds <place>-grid.npz and .json, the fine map grids the chart was drawn from.
The names, places, lights, colors and dates are the Light List's own. What is worked out here: the picture each one gets, the zoom it shows from,
how far the wind can build waves toward it, and the looks of the few whose entry leaves them out (see `looks`)."""
import json, math, os, re, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from light_list import rows
coast, pdf, grids, out = sys.argv[1:5]
here = os.path.dirname(os.path.abspath(__file__)); BASE = 48.5 / 1852
M = {m: i + 1 for i, m in enumerate('jan feb mar apr may jun jul aug sep oct nov dec'.split())}

def dates(t):
    """Two dates as [month, day, month, day], written either way round: "Nov. 14 to May. 01", "07 May to 21 Nov"."""
    d = re.findall(r'([A-Za-z]{3})[a-z]*\.? ?(\d{1,2})\b|\b(\d{1,2}) ([A-Za-z]{3})', t); d = [(M[(a or e).lower()], int(b or c)) for a, b, c, e in d if (a or e).lower() in M]
    return [*d[0], *d[1]] if len(d) >= 2 else None
def season(r):
    """(when it is out, when something stands in for it, what that is)"""
    t = r['remarks']; m = re.search(r'(Maintained|Replaced(?: by (can|nun))?|unlighted) from (.*)', t, re.I)
    if not m: return None, None, None
    d = dates(m[3]); assert d, (r['number'], t)
    k = m[1].lower()
    return (d, None, None) if k == 'maintained' else (None, d, 'dark' if k == 'unlighted' else m[2] or 'unlit')
def lamp(t):
    """SOURCE for the rhythms: the Light List. It gives no flash lengths: a tenth of the period, as for the lighthouses, and the usual ones for the others, are a GUESS."""
    m = re.fullmatch(r'(Fl|Q|Iso|Mo) ?(\([\dA+]+\))? ?([WRGY])(?: (\d+(?:\.\d+)?)s)?', t)
    if not m: return None
    k, g, c, p = m[1], m[2] or '', m[3], float(m[4]) if m[4] else None
    if k == 'Q': p = 1.0; lit = [[0, .3]]
    elif k == 'Iso': lit = [[0, p / 2]]
    elif k == 'Mo': assert g == '(A)'; p = p or 8.0; lit = [[0, .4], [1, 2]]
    elif g == '(2+1)': lit = [[0, .3], [.7, .3], [2.2, .3]]
    elif g: lit = [[i * (1.0 if int(g[1:-1]) < 4 else 2.0), .5] for i in range(int(g[1:-1]))]
    else: lit = [[0, round(p / 10, 2)]]
    n = lambda v: int(v) if v == int(v) else v
    return dict(kind=k + g, color=c, period=n(p), lit=[[n(round(a, 2)), n(b)] for a, b in lit])
def looks(r, lit):
    """Which picture. Lighted buoys have a tower; the others are a flat-topped can or a pointed nun. Where the entry says nothing, the color follows its
    number (even is red, a pointed nun; odd is green, a can) or its purpose. SOURCE: 33 CFR 62.25, 62.31 to 62.35 and 62.43."""
    s, n = r['structure'].lower(), r['name'].lower(); number = re.search(r'(\d+)[a-z]*$', n)
    shape = 'pillar' if lit else 'can' if 'can' in s else 'nun' if 'nun' in s else None
    if 'mooring' in n or 'blue band' in s: return 'mooring'
    if 'disc' in s or re.search(r'data|research|weather|glerl', n): return 'data'
    if 'black' in s or 'isolated danger' in s: return 'danger'
    if 'stripes' in s: return 'pillar-safe'
    if 'red and green' in s: return ('pillar' if lit else 'nun') + '-red-green'
    if 'green and red' in s: return ('pillar' if lit else 'can') + '-green-red'
    if 'white' in s or re.search('exclusion|warning|outfall|regulatory|no wake|danger', n): return 'notice-lit' if lit else 'notice'
    if 'yellow triangle' in s: return 'nun-red'
    if 'yellow square' in s: return 'can-green'
    color = next((c for c in ['yellow', 'red', 'green'] if c in s), None)
    if not color and r['shows'][-1:] and lit: color = {'R': 'red', 'G': 'green', 'Y': 'yellow'}.get(lit['color'])
    if not color and number: color = 'green' if int(number[1]) % 2 else 'red'
    if not color: return 'notice-lit' if lit else 'notice'
    return f"{shape or ('nun' if color == 'red' else 'can')}-{color}"

sheet = json.load(open(f"{here}/../../App/Resources/Art/{'' if coast == 'ludington' else coast + '-'}sheet.json"))
depth = json.load(open(f'{here}/../../Packages/StationCore/Sources/StationCore/Resources/{coast}-depth.json'))
G = json.load(open(f'{grids}/{coast}-grid.json')); Z = np.load(f'{grids}/{coast}-grid.npz')
if '--keys' in sys.argv: print({k: (Z[k].shape, Z[k].dtype, float(np.nanmin(Z[k])), float(np.nanmax(Z[k]))) for k in Z.files}); sys.exit()
W = Z['lake']
def cell(la, lo): return (lo - G['LON0']) * G['KX'] / G['CELL'], (G['LAT1'] - la) * G['KY'] / G['CELL']
def wet(x, y): i, j = int(x), int(y); return 0 <= j < W.shape[0] and 0 <= i < W.shape[1] and bool(W[j, i])
def near(x, y, r=2): return any(wet(x + a, y + b) for a in range(-r, r + 1) for b in range(-r, r + 1) if a * a + b * b <= r * r + 1)
def drawn(x, y):
    """Water in the printed picture too, which has the small lakes that the grid leaves out. Paper is redder than it is green, and water is not."""
    from PIL import Image; import pillow_heif; pillow_heif.register_heif_opener()
    p = f"{here}/../../App/Resources/Art/{'' if coast == 'ludington' else coast + '-'}chart-"
    for level, side in ((3, 192), (2, 384), (1, 768)):
        i, u = divmod(x - sheet['x'], side); j, v = divmod(y - sheet['y'], side); f = f'{p}{level}-{int(i)}-{int(j)}.heic'
        if os.path.exists(f):
            t = Image.open(f).convert('RGB'); k = (t.width - 4) / side; q = np.asarray(t)[max(int(v * k) - 2, 0):int(v * k) + 7, max(int(u * k) - 2, 0):int(u * k) + 7].reshape(-1, 3)
            return bool(np.median(q[:, 0].astype(int) - q[:, 1]) <= 1)
    return False
def fetch(x, y):
    """Kilometres of open water in twelve directions, from north by way of east. The edge of the map counts as open to 300."""
    o = []
    for k in range(12):
        a, d, miss = math.radians(30 * k), 0.0, 0
        while d < 300000:
            d += G['CELL']; i, j = x + math.sin(a) * d / G['CELL'], y - math.cos(a) * d / G['CELL']
            if not (0 <= i < W.shape[1] and 0 <= j < W.shape[0]): d = 300000; break
            miss = 0 if W[int(j), int(i)] else miss + 1
            if miss > 2 and d > 250: d -= miss * G['CELL']; break
        o.append(round(max(d, 50) / 1000, 1) if d < 10000 else round(d / 1000))
    return o
# chart points, as the app counts them: 48.5 to a nautical mile from the corner of the rules' chart
top, left = depth['north'], depth['west']; KX = G['KX']
def point(la, lo): return (lo - left) * KX * BASE, (top - la) * 111120 * BASE

listed, date = rows(pdf); done, dry, seen = [], [], set()
for r in listed:
    if 'buoy' not in r['name'].lower() or 'latitude' not in r or re.search(r'depot', r['name'], re.I): continue
    la, lo = round(r['latitude'], 5), round(r['longitude'], 5); x, y = point(la, lo)
    if not (sheet['x'] + 4 < x < sheet['x'] + sheet['width'] - 4 and sheet['y'] + 4 < y < sheet['y'] + sheet['height'] - 4): continue
    if (r['name'], la, lo) in seen: continue        # the same buoy is listed again with the channel it also belongs to
    seen.add((r['name'], la, lo)); cx, cy = cell(la, lo)
    if not near(cx, cy) and not drawn(x, y): dry.append((r['number'], r['name'], la, lo)); continue
    lit = lamp(r['shows']); pic = looks(r, lit or ('Lighted' in r['name'] and r['structure'].lower() not in ('green can.', 'red nun.'))) if lit or 'Lighted' not in r['name'] else looks(r, dict(color=''))
    if pic == 'can-yellow': print('left out, no drawing of a yellow can:', r['number'], r['name']); continue
    out_, away, instead = season(r); private = 'Private' in r['remarks']
    tag = re.search(r' ([A-Z]{0,3}\d+[A-Z]{0,3}|[A-Z]{1,3}|Mh)$', r['name'])
    b = dict(id=r['number'], name=r['name'], latitude=la, longitude=lo, looks=pic)
    if tag and not ('CDIP' in r['name']): b['tag'] = tag[1].upper()
    if lit: b['lamp'] = lit
    s = next((k for k in ['Bell', 'Gong', 'Whistle', 'Horn'] if f' {k} ' in r['name']), None)
    if s: b['sound'] = s.lower()
    if out_: b['out'] = out_
    if away: b['away'] = away; b['instead'] = {'unlit': 'nun' if 'red' in pic else 'can'}.get(instead, instead)
    b['fetch'] = fetch(cx, cy) if near(cx, cy) else [.5] * 12; b['_'] = (x, y, (0 if lit and not private else 1 if not private else 2, {'R': 0, 'G': 0}.get((lit or {}).get('color'), 1)))
    done.append(b)
# The zoom each shows from: the weightiest first, and then whoever has room beside those already there. Lettering needs more room than the mark.
done.sort(key=lambda b: (b['_'][2], b['id'])); placed = []
for b in done:
    x, y, w = b['_']; least = 1.4 if max(b['fetch']) < 8 else [.35, .7, 1.4][w[0]]        # those deep in a harbor wait until the harbor has room for them
    gap = min((math.hypot(x - p[0], y - p[1]) for p in placed), default=1e9)
    b['zoom'] = round(min(max(15 / max(gap, .01), least), 20 if coast == 'ludington' else 4), 2); placed.append((x, y))
boxes = []
for b in done:
    if not (b.get('tag') or b.get('lamp')): continue
    x, y, _ = b['_']; best = None
    for side in (1, -1):
        z = max(b['zoom'], .9)
        while z < 24:
            l, t, r_, f = (x * z + 8, y * z - 12, x * z + 62, y * z + 14) if side > 0 else (x * z - 62, y * z - 12, x * z - 8, y * z + 14)
            hit = any(o is not b and l - 5 < o['_'][0] * z < r_ + 5 and t - 5 < o['_'][1] * z < f + 5 for o in done if abs(o['_'][0] - x) * z < 70 and abs(o['_'][1] - y) * z < 24)
            if not hit and not any(abs(o[0] - x) * z < 130 and abs(o[1] - y) * z < 28 and l < (o[0] * z + o[2] * 8 + (54 if o[2] > 0 else 0)) and r_ > (o[0] * z + o[2] * 8 - (0 if o[2] > 0 else 54)) for o in boxes): break
            z *= 1.15
        if best is None or z < best[0] * .87: best = (z, side)
    b['letters'] = round(best[0], 2)
    if best[1] < 0: b['side'] = 'left'
    boxes.append((x, y, best[1]))
for b in done: del b['_']
done.sort(key=lambda b: float(b['id']))
vol = re.search(r'v(\d)d', os.path.basename(pdf))
note = "Written by tools/chart/make_buoys.py; change that, not this. id is the number in the Light List. looks: which picture. out: the dates it is in the water, as month and day twice. away: the dates something else stands in for it, which instead names (can, nun, or dark for the same buoy without its light). fetch: kilometres of open water every 30 degrees from north. zoom and letters: where the mark and its lettering show from."
with open(out, 'w') as f:
    f.write('{\n "note": %s,\n "source": %s,\n "buoys": [\n' % (json.dumps(note), json.dumps(f'Light List, volume {dict(littlecreek=2, sanjuan=3).get(coast, 7)}, {date}, published by the Navigation Center (navcen.uscg.gov)')))
    f.write(',\n'.join('  ' + json.dumps(b) for b in done)); f.write('\n ]\n}\n')
print(coast, date, len(done), 'buoys,', len(dry), 'left out because the chart shows no water there'); [print('  dry', *d) for d in dry]
if '--look' in sys.argv:
    from collections import Counter
    print(Counter(b['looks'] for b in done)); print(Counter((b.get('lamp') or {}).get('kind') for b in done)); print('zoom', np.percentile([b['zoom'] for b in done], [5, 25, 50, 75, 95]), 'letters', np.percentile([b.get('letters', 0) for b in done], [5, 25, 50, 75, 95]))
