"""Grade the renders like the approved pictures, and clean sprite edges.
Usage: finish.py RENDER_DIR ART_DIR. Pictures that were not rendered are left as they are."""
import sys, os, glob, numpy as np
from PIL import Image
src, out = sys.argv[1:3]; os.makedirs(out, exist_ok=True)
for m, (k, s) in dict(day=(1.17, 1.16), night=(1.12, 1.04)).items():
    for n in ['panel', 'boat', 'kayak', 'station'] + sorted(os.path.basename(p)[:-len(m) - 5] for p in [q for k in ('*-light', 'pole-*', 'post-*', 'tower-*') for q in glob.glob(f'{src}/{k}-{m}.png')]):
        if not os.path.exists(f'{src}/{n}-{m}.png'): continue
        im = Image.open(f'{src}/{n}-{m}.png').convert('RGBA'); a = np.asarray(im).astype(np.float32); c, al = a[..., :3], a[..., 3]
        l = c.mean(-1, keepdims=True); c = (l + (c - l) * s) * k; c = np.where(c > 205, 205 + 50 * (1 - np.exp(-(c - 205) / 50)), c)
        if n == 'panel': Image.fromarray(np.clip(c, 0, 255).astype('u1')).save(f'{out}/{n}-{m}.jpg', quality=92); continue
        cols, rows = {'boat': (6, 4), 'kayak': (4, 2)}.get(n, (1, 1)); w, h = im.width // cols, im.height // rows
        yy, xx = np.mgrid[0:h, 0:w]; e = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)); f = np.tile(np.clip(e / (w * .12), 0, 1), (rows, cols))
        al = np.where(al > 235, al, np.clip((al - 5) * 1.02, 0, 255) * f)
        Image.fromarray(np.dstack([np.clip(c, 0, 255), al]).astype('u1')).quantize(256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.FLOYDSTEINBERG).save(f'{out}/{n}-{m}.png')
