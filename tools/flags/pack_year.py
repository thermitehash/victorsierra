"""Cuts the flags out of make_year.py's layers and packs the app's pictures.  python3 pack_year.py LAYERS FLAGS ../../App/Resources/Art"""
import json, os, sys
from PIL import Image
from flags import ORDER
layers, flat, out = sys.argv[1:4]; ship = Image.open(f'{layers}/ship.png').convert('RGB'); k = ship.width / 1600
ship.save(f'{out}/year-ship.jpg', quality=88, optimize=True, subsampling=0)
two = [Image.open(f'{layers}/flags{t}.png').convert('RGBA') for t in (0, 1)]; W = 1024; x = y = tall = 0; cut = []
for i, (a, b, c, d) in enumerate(json.load(open(f'{layers}/boxes.json'))):
    box = [max(0, int(a * k) - 3), max(0, int(b * k) - 3), min(ship.width, int(c * k) + 4), min(ship.height, int(d * k) + 4)]; p = two[i % 2].crop(box)
    if x + p.width + 2 > W: x = 0; y += tall + 2; tall = 0
    cut.append((p, x, y, box)); x += p.width + 2; tall = max(tall, p.height)
sheet = Image.new('RGBA', (W, y + tall)); rows = []
for p, x, y, box in cut: sheet.paste(p, (x, y)); rows.append([round(box[0] / k, 2), round(box[1] / k, 2), round(p.width / k, 2), round(p.height / k, 2), x, y, p.width, p.height])
sheet.save(f'{out}/year-flags.png', optimize=True); json.dump(rows, open(f'{out}/year-flags.json', 'w'))
w, h = 204, 120; s = Image.new('RGBA', (w * 10, h * 4))
for i, n in enumerate(ORDER): f = Image.open(f'{flat}/{n}.png').convert('RGBA'); s.paste(f.resize((round(f.width * h / f.height), h), 3), (i % 10 * w, i // 10 * h))
s.save(f'{out}/signal-flags.png', optimize=True)
