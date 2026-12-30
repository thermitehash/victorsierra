"""Grade the renders like the approved pictures, clean sprite edges, and draw the app icon.
Usage: finish.py RENDER_DIR CHART.jpg ART_DIR ICON.png. Pictures that were not rendered are left as they are."""
import sys, os, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter
src, chart, out, icon = sys.argv[1:5]; os.makedirs(out, exist_ok=True)
for m, (k, s) in dict(day=(1.17, 1.16), night=(1.12, 1.04)).items():
    for n in ('panel', 'boat', 'kayak', 'station', 'light', 'marquette-light'):
        if not os.path.exists(f'{src}/{n}-{m}.png'): continue
        im = Image.open(f'{src}/{n}-{m}.png').convert('RGBA'); a = np.asarray(im).astype(np.float32); c, al = a[..., :3], a[..., 3]
        l = c.mean(-1, keepdims=True); c = (l + (c - l) * s) * k; c = np.where(c > 205, 205 + 50 * (1 - np.exp(-(c - 205) / 50)), c)
        if n == 'panel': Image.fromarray(np.clip(c, 0, 255).astype('u1')).save(f'{out}/{n}-{m}.jpg', quality=92); continue
        cols, rows = {'boat': (6, 4), 'kayak': (4, 2)}.get(n, (1, 1)); w, h = im.width // cols, im.height // rows
        yy, xx = np.mgrid[0:h, 0:w]; e = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)); f = np.tile(np.clip(e / (w * .12), 0, 1), (rows, cols))
        al = np.where(al > 235, al, np.clip((al - 5) * 1.02, 0, 255) * f)
        Image.fromarray(np.dstack([np.clip(c, 0, 255), al]).astype('u1')).quantize(256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.FLOYDSTEINBERG).save(f'{out}/{n}-{m}.png')
if not os.path.exists(f'{src}/boat-day.png'): sys.exit()
# icon: the Victor Sierra pattern plotted on the chart, with the rescue boat on its last leg
S = 2048; c = Image.open(chart).convert('RGB').crop((1500, 1500, 2300, 2300)).resize((S, S), Image.LANCZOS)
c = Image.blend(c, Image.new('RGB', (S, S), '#efe5cd'), .45); d = ImageDraw.Draw(c, 'RGBA'); O = S / 2; R = S * .365; H = 330
P = lambda a, r=R: (O + r * math.sin(math.radians(a)), O - r * math.cos(math.radians(a)))
d.ellipse([O - R * 1.16] * 2 + [O + R * 1.16] * 2, outline='#8c1f3a', width=9)
for a in range(0, 360, 5): d.line([P(a, R * 1.16), P(a, R * (1.09 if a % 30 else 1.04))], fill='#8c1f3a', width=5 if a % 30 else 11)
def seg(p, q, w, col):
    d.line([p, q], fill=col, width=w)
    for x, y in (p, q): d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=col)
pts = [(O, O), P(H), P(H + 60), (O, O), P(H + 240), P(H + 300), (O, O), P(H + 120), P(H + 180), (O, O)]
for col, w in (('#efe5cd', 84), ('#17346f', 54)):
    for p, q in zip(pts, pts[1:]): seg(p, q, w, col)
d.rectangle([O - 62, O - 62, O + 62, O + 62], fill='#efe5cd', outline='#17181b', width=18); d.ellipse([O - 18, O - 18, O + 18, O + 18], fill='#17181b')
b = Image.open(f'{src}/boat-day.png').convert('RGBA'); w = b.width // 6; brg = (H + 180) % 360; i = round(((brg + 180) % 360) / 15) % 24
b = b.crop((i % 6 * w, i // 6 * w, i % 6 * w + w, i // 6 * w + w)).resize((S * 58 // 100,) * 2, Image.LANCZOS); x, y = P(H + 180, R * .60); c.paste(b, (int(x - b.width / 2), int(y - b.height / 2)), b)
os.makedirs(os.path.dirname(icon), exist_ok=True); c.resize((1024, 1024), Image.LANCZOS).save(icon)
