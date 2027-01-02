"""Draws the world map behind the postings, in the style of the chart.

Source: Natural Earth, 1:50m land and lakes, public domain (naturalearthdata.com).
Run: python3 make_world.py [folder for downloads] [world] [world-paper]. Needs Playwright for Python or node, see `render`.
The window here must match `WorldMap` in App/Career/WorldMap.swift.
"""
import json, math, os, subprocess, sys, urllib.request
here = os.path.dirname(os.path.abspath(__file__)); cache = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else '/tmp/world'; os.makedirs(cache, exist_ok=True)
W, H = 4412, 2800                # over 2,048 tall, for iPad
WEST, EAST, NORTH = 131, 379, 71
base = 'https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/'
def load(n):
    p = f'{cache}/{n}.geojson'
    if not os.path.exists(p): urllib.request.urlretrieve(base + n + '.geojson', p)
    return json.load(open(p))
k = W / (EAST - WEST)
def m(lat): return math.degrees(math.log(math.tan(math.pi / 4 + math.radians(max(-80, min(83, lat))) / 2)))
def y(lat): return (m(NORTH) - m(lat)) * k
def shape(n):
    d, ink = [], []
    for f in load(n)['features']:
        g = f['geometry']
        for poly in (g['coordinates'] if g['type'] == 'MultiPolygon' else [g['coordinates']]):
            for ring in poly:
                for turn in (0, 360):
                    p = [((a + turn - WEST) * k, y(b)) for a, b in ring]
                    if max(q[0] for q in p) < -60 or min(q[0] for q in p) > W + 60: continue
                    d.append('M' + 'L'.join(f'{a:.1f} {b:.1f}' for a, b in p) + 'Z')
                    # The data is cut at 180 degrees. That edge is no coast, so it gets no ink.
                    cut = [abs(a) > 179.98 for a, _ in ring]
                    ink.append(''.join(('M' if i == 0 or cut[i] and cut[i - 1] else 'L') + f'{a:.1f} {b:.1f}' for i, (a, b) in enumerate(p)))
    return ''.join(d), ''.join(ink)
(land, coast), (lakes, _) = shape('ne_50m_land'), shape('ne_50m_lakes')
grid = ''.join(f'<line x1="{(a - WEST) * k}" x2="{(a - WEST) * k}" y1="0" y2="{H}"/>' for a in range(140, 380, 20)) + ''.join(f'<line y1="{y(a)}" y2="{y(a)}" x1="0" x2="{W}"/>' for a in range(-40, 80, 20))
font = os.path.join(here, '../../App/Resources/Fonts/IMFellEnglish-Roman.ttf')
html = f'''<style>@font-face{{font-family:F;src:url(file://{os.path.abspath(font)})}}body{{margin:0}}path{{stroke-linejoin:round;stroke-linecap:round}}</style>
<svg width="{W}" height="{H}"><defs><radialGradient id="v" cx=".5" cy=".45" r=".8"><stop offset=".5" stop-color="#e9dfc6"/><stop offset="1" stop-color="#d6c9a9"/></radialGradient>
<filter id="t"><feTurbulence baseFrequency=".006" numOctaves="5" seed="4"/><feColorMatrix values="0 0 0 0 .45  0 0 0 0 .36  0 0 0 0 .2  0 0 0 .55 -.2"/></filter></defs>
<rect width="{W}" height="{H}" fill="url(#v)"/><g stroke="#a99b78" stroke-width="2" opacity=".7">{grid}</g>
<path d="{coast}" fill="none" stroke="#a9c0bd" stroke-width="32" opacity=".5"/><path d="{coast}" fill="none" stroke="#6f7f7b" stroke-width="12" opacity=".35"/>
<path d="{land}" fill="#f4eddd" stroke="#f4eddd" stroke-width="1.5"/><path d="{coast}" fill="none" stroke="#3b3a33" stroke-width="3.4"/><path d="{lakes}" fill="#c9d6d0" stroke="#3b3a33" stroke-width="2"/>
<rect width="{W}" height="{H}" filter="url(#t)" opacity=".35"/>
<text x="760" y="1390" style="font:italic 104px F;letter-spacing:12px" fill="#4b4636" opacity=".85">Pacific Ocean</text>
<text x="3150" y="1010" style="font:italic 64px F;letter-spacing:7px" fill="#4b4636" opacity=".85">Atlantic Ocean</text></svg>'''
# The same paper with nothing on it lies behind the coastline that the app draws when the map is zoomed in (`make_coast.py`).
paper = html[:html.index('<g stroke="#a99b78"')] + f'<rect width="{W}" height="{H}" filter="url(#t)" opacity=".35"/></svg>'
art = os.path.abspath(os.path.join(here, '../../App/Resources/Art'))
for name, page, scale, quality in (('world', html, 1, 82), ('world-paper', paper, .25, 80)):
    if name in sys.argv[2:] or len(sys.argv) < 3:
        open(f'{cache}/{name}.html', 'w').write(page.replace('<style>', f'<style>svg{{zoom:{scale}}}'))
        subprocess.run(['node', '-e', f"const{{chromium}}=require('playwright');(async()=>{{const b=await chromium.launch(),p=await b.newPage({{viewport:{{width:{round(W * scale)},height:{round(H * scale)}}}}});await p.goto('file://{cache}/{name}.html');await p.waitForTimeout(500);await p.screenshot({{path:{json.dumps(f'{art}/{name}.jpg')},type:'jpeg',quality:{quality}}});await b.close()}})()"], check=True)
        print(name, os.path.getsize(f'{art}/{name}.jpg') // 1024, 'KB')
