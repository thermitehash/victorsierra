"""Draw the metal rank insignia the career pages show as each rank is earned.
Usage: python insignia.py App/Resources/Art [SHEET.png]
SOURCE for which device goes with which rank: Uniform Regulations COMDTINST M1020.6 and the matching descriptions in
Navy Uniform Regulations article 4103. The shapes are drawn here from scratch after the pictures there, not traced. No service emblem or
anchor is in them, which is why these are the plain metal devices and not the shoulder boards."""
import sys, math, numpy as np
from PIL import Image, ImageFilter
from scipy.ndimage import gaussian_filter as blur, distance_transform_edt as depth
N = 1600; yy, xx = np.mgrid[0:N, 0:N].astype(np.float32); X, Y = (xx - N / 2) / (N / 2), (N / 2 - yy) / (N / 2)      # -1...1, y up

def limb(a, b, r0, r1, z=0., tall=1., ridge=0.):
    """A rounded limb from a to b. Returns its height, and nothing outside it."""
    (ax, ay), (bx, by) = a, b; dx, dy = bx - ax, by - ay; q = dx * dx + dy * dy
    t = np.clip(((X - ax) * dx + (Y - ay) * dy) / q, 0, 1) if q else np.zeros_like(X); r = r0 + (r1 - r0) * t
    d = np.hypot(X - ax - t * dx, Y - ay - t * dy) / r
    h = z + tall * r * np.sqrt(np.clip(1 - d ** 2, 0, 1)); h -= ridge * np.exp(-(d / .13) ** 2) * (t > .06) * (t < .9)
    return np.where(d < 1, h, -9)
def groove(h, a, b, w, deep):
    (ax, ay), (bx, by) = a, b; dx, dy = bx - ax, by - ay; t = np.clip(((X - ax) * dx + (Y - ay) * dy) / (dx * dx + dy * dy), 0, 1)
    return h - deep * np.exp(-(np.hypot(X - ax - t * dx, Y - ay - t * dy) / (w * (1.25 - t * .8))) ** 2) * (h > -5)
def slab(x0, y0, x1, y1, z, edge):
    d = np.minimum(np.minimum(X - x0, x1 - X), np.minimum(Y - y0, y1 - Y)); return np.where(d > 0, z - edge * (1 - np.clip(d / edge, 0, 1)) ** 2, -9)
top = lambda parts: np.maximum.reduce(parts)
def bars(n):
    w, hh, gap = .235, .80, .40; xs = [0] if n == 1 else [-gap, gap]; p = [slab(x - w, -hh, x + w, hh, .13, .085) for x in xs]
    if n == 2: p += [slab(-gap, s * .52 - .055, gap, s * .52 + .055, .05, .04) for s in (-1, 1)]
    return top(p)
def blade(root, tip, W, wide=.52, base=0., tall=.15, z=.05, wave=0.):
    """A pointed lobe with two sloping faces that meet at a sharp middle rib. The veins are pressed into both faces."""
    (ax, ay), (bx, by) = root, tip; L = math.hypot(bx - ax, by - ay); ux, uy = (bx - ax) / L, (by - ay) / L; t = ((X - ax) * ux + (Y - ay) * uy) / L; d = (Y - ay) * ux - (X - ax) * uy
    q = np.clip(t, 0, 1); w = np.where(q < wide, base + (W - base) * np.sin(np.clip(q / wide, 0, 1) * math.pi / 2) ** .9, W * np.clip(1 - np.clip((q - wide) / (1 - wide), 0, 1) ** 1.75, 0, 1))
    w = w * (1 + wave * np.sin(q * 26 + 1)) + 1e-6; e = np.abs(d) / w; h = z + tall * (1 - e) * (.55 + .45 * np.sin(np.clip(q, .08, .95) * math.pi))
    h = h - .030 * np.exp(-(((q * L - np.abs(d) * .85) % .115 - .0575) / .010) ** 2) * (e > .10) * np.clip((1 - e) * 4, 0, 1) * (q > .16) + .020 * np.exp(-(d / .016) ** 2)
    return np.where((t > 0) & (t < 1) & (e < 1), h * np.clip((1 - e) / .05, .35, 1), -9)
def leaf():
    """SOURCE for the shape: the oak leaf pictured in COMDTINST M1020.6E, 3.D.1: seven pointed lobes from one center, and a short straight stem."""
    c = (0, -.10); p = [limb((0, -.10), (0, -.80), .050, .046, .05, .9), limb(c, c, .13, .13, .06, .35)]
    for deg, l, W in ((90, 1.02, .262), (43, .98, .235), (137, .98, .235), (-3, .84, .215), (183, .84, .215), (-49, .86, .205), (229, .86, .205)):
        r = math.radians(deg); p.append(blade((c[0], c[1]), (c[0] + l * math.cos(r), c[1] + l * math.sin(r)), W, base=.03, wave=.035))
    return top(p)
def path(points, r0, r1, z, tall=.8, ridge=.010):
    """A feather along a curve."""
    n = len(points) - 1; best = np.full_like(X, 9); r = np.full_like(X, r0); along = np.zeros_like(X)
    for i in range(n):
        (ax, ay), (bx, by) = points[i], points[i + 1]; dx, dy = bx - ax, by - ay; t = np.clip(((X - ax) * dx + (Y - ay) * dy) / (dx * dx + dy * dy), 0, 1); w = r0 + (r1 - r0) * (i + t) / n
        d = np.hypot(X - ax - t * dx, Y - ay - t * dy) / w; near = d < best; best = np.where(near, d, best); r = np.where(near, w, r); along = np.where(near, (i + t) / n, along)
    return np.where(best < 1, z + tall * r * np.sqrt(np.clip(1 - best ** 2, 0, 1)) - ridge * np.exp(-(best / .16) ** 2) * np.clip(along * 3, 0, 1) * np.clip((1 - along) * 3, 0, 1), -9)
def bend(a, m, b, n=7): return [tuple((1 - t) ** 2 * a[k] + 2 * t * (1 - t) * m[k] + t * t * b[k] for k in (0, 1)) for t in (i / n for i in range(n + 1))]
def eagle():
    """SOURCE for the pose: the captain's right collar device pictured in COMDTINST M1020.6E, 3.D.1: wings level along the top, a striped
    shield on the breast, the head turned to the olive branch, and arrows in the other foot."""
    p = []
    for s in (-1, 1):
        P = lambda pts: [(s * x, y) for x, y in pts]
        # Flight feathers lie one under another and end along a slant from the wing tip down to the body.
        for i in range(12):
            f = i / 11; y = .455 - .50 * f; tip = (.965 - .74 * f ** .93, y + .018 * (1 - f)); root = (.31 - .12 * f, y - .015 - .055 * (1 - f))
            p.append(path(P(bend(root, ((root[0] + tip[0]) / 2, y - .035 * (1 - f)), tip)), .031, .015, .020 + .0045 * (11 - i), .9))
        # Two shorter rows cover their roots, then small scales on the shoulder.
        for i in range(9):
            f = i / 8; y = .425 - .36 * f; p.append(path(P(bend((.27 - .06 * f, y), (.40 - .08 * f, y + .005), (.60 - .27 * f, y + .010))), .031, .021, .062, .9))
        for i in range(7):
            f = i / 6; y = .425 - .28 * f; p.append(path(P(bend((.24 - .04 * f, y - .01), (.32 - .04 * f, y), (.425 - .13 * f, y))), .033, .024, .088, .9, .006))
        p.append(path(P([(.185, .16), (.215, .27), (.255, .37), (.32, .435), (.42, .468), (.62, .480), (.962, .478)]), .050, .012, .075, .75, 0))
        # Thighs, with short feathers, and the feet round the stems.
        for i in range(5):
            f = i / 4; p.append(path(P(bend((.045 + .085 * f, -.10), (.09 + .13 * f, -.21), (.075 + .165 * f, -.335 + .03 * f))), .034, .026, .05 + .008 * f, .85, .007))
        for i in range(3): p.append(path(P([(.150 + .040 * i, -.325), (.158 + .044 * i, -.39), (.150 + .044 * i, -.445)]), .019, .013, .085, .9, 0))
    for i in range(5):
        k = i - 2; p.append(path(bend((k * .018, -.12), (k * .03, -.25), (k * .045, -.365 + .008 * abs(k))), .030, .030, .040 - .004 * abs(k), .8))
    # Neck and head, turned to the right, with feathers down the neck.
    p += [limb((0, .20), (0, .34), .115, .088, .055, .75), limb((.0, .36), (.006, .425), .086, .080, .062, .8), limb((.01, .445), (.045, .447), .070, .058, .068, .8)]
    p += [limb((.085, .452), (.142, .440), .034, .021, .078, .9), limb((.142, .440), (.158, .404), .021, .007, .076, .9), limb((.085, .425), (.128, .417), .018, .010, .066, .9)]
    h = top(p)
    for k in range(6):
        x = -.075 + k * .030; h = groove(h, (x * .8, .385), (x * 1.25, .245), .008, .020)
    h = groove(h, (.080, .435), (.140, .425), .006, .025); h = groove(h, (.030, .474), (.080, .468), .007, .014)
    eye = np.hypot(X - .058, Y - .456); h = h + (.016 * np.exp(-(eye / .008) ** 2) - .024 * np.exp(-((eye - .017) / .006) ** 2)) * (h > -5)
    # The striped shield.
    half = np.where(Y > .0, .165 + .012 * np.clip((Y - .16) / .08, 0, 1), .165 * (1 - np.clip(-Y / .175, 0, 1) ** 2.3)); d = np.minimum(half - np.abs(X), .235 + .012 * np.cos(X * 38) - Y)
    sh = .165 + .04 * np.sqrt(np.clip(1 - (X / .24) ** 2, 0, 1)) - .05 * (1 - np.clip(d / .018, 0, 1)) ** 2
    sh = sh - .016 * (.5 + .5 * np.cos(X / .165 * math.pi * 6.5)) * (Y < .135) * (d > .018) - .022 * np.exp(-((Y - .145) / .008) ** 2) * (d > .012); h = np.maximum(h, np.where((d > 0) & (Y > -.175), sh, -9))
    # Arrows on the left, olive on the right, both level.
    q = []; y0 = -.405
    for i in (-1, 0, 1):
        q.append(limb((.30, y0 + i * .010), (-.60, y0 + i * .036), .013, .013, .045 + .012 * (i == 0), 1.)); x = -.60 - .035 * (i == 0); y = y0 + i * .042; q.append(blade((x + .035, y), (x - .135, y + i * .006), .034, .30, .012, .05, .055))
    q.append(path([(-.25, y0), (.45, y0), (.74, y0 + .008)], .017, .012, .06, .9, 0))
    for i, x in enumerate((.33, .44, .55, .66)):
        # Leaves in pairs with gaps between them, or the branch looks like another arrow.
        for d_ in (-1, 1): q.append(blade((x + .02 * d_, y0 + .004), (x + .105 + .02 * d_, y0 + .006 + d_ * .088), .031, .5, .006, .05, .055 + .004 * i))
    q.append(blade((.74, y0 + .008), (.90, y0 + .012), .028, .5, .008, .05, .07))
    for x, y in ((.375, -.052), (.485, .058), (.595, -.050)): q.append(limb((x, y0 + y), (x, y0 + y), .017, .017, .085))
    return top([h] + q)
def env(nx, ny, nz):
    """What the metal mirrors: a dark room with a big soft light above, a strip at the side and a warm table below."""
    ry, rx = 2 * nz * ny, 2 * nz * nx; g = lambda v, c, w: np.exp(-((v - c) / w) ** 2)
    return .30 + .20 * ry + .85 * g(ry - .35 * rx, .55, .34) + .40 * g(rx + .2 * ry, -.72, .20) + .20 * g(ry, -.78, .22) - .10 * g(ry, -.25, .22)
METAL = dict(gold=((.20, .105, .02), (.86, .60, .17), (1., .93, .66)), silver=((.13, .14, .155), (.68, .70, .73), (1., 1., 1.)))
def draw(h, metal, size=320):
    on = h > -5; a = on.astype(np.float32); f = blur(np.where(on, h, 0), 2.2)
    gy, gx = np.gradient(f, 2 / N); nx, ny = -gx, gy; k = np.sqrt(nx * nx + ny * ny + 1); L = env(nx / k, ny / k, 1 / k) + (.24 + .30 * np.exp(-((Y - .25 + X * .5) / .32) ** 2)) * np.clip((1 / k - .97) / .03, 0, 1)
    wide = blur(f, 20); L = L * np.clip(1 + (f - wide) * 5, .45, 1.15)       # dirt and shade in the creases
    L = np.clip(L, 0, 1.15)[..., None]; lo, m, hi = (np.array(c) for c in METAL[metal]); c = np.where(L < .55, lo + (m - lo) * L / .55, m + (hi - m) * np.clip((L - .55) / .5, 0, 1))
    rgb = Image.fromarray((np.clip(c, 0, 1) * 255).astype('u1')); al = Image.fromarray((a * 255).astype('u1'))
    # A thin dark edge, so silver shows on a light screen and gold on an amber one.
    rim = al.filter(ImageFilter.MaxFilter(17)); base = Image.new('RGB', (N, N), tuple(int(v * 200) for v in lo)); base.paste(rgb, (0, 0), al)
    base.putalpha(rim); base = base.crop(rim.getbbox()); k = size / max(base.size); return base.resize((round(base.width * k), round(base.height * k)), Image.LANCZOS)
RANKS = [('ensign', bars(1), 'gold'), ('juniorLieutenant', bars(1), 'silver'), ('lieutenant', bars(2), 'silver'), ('lieutenantCommander', leaf(), 'gold'), ('commander', leaf(), 'silver'), ('captain', eagle(), 'silver')]
if __name__ == '__main__':
    out = sys.argv[1]; ims = []
    for n, h, m in RANKS: im = draw(h, m); im.save(f'{out}/insignia-{n}.png', optimize=True); ims.append(im)
    if len(sys.argv) > 2:
        s = Image.new('RGB', (6 * 340, 720), '#e9e1cd'); s.paste('#14181a', (0, 360, 2040, 720))
        for i, im in enumerate(ims):
            for y in (180, 540): s.paste(im, (i * 340 + 170 - im.width // 2, y - im.height // 2), im)
        s.save(sys.argv[2])
