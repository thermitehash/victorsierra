"""Draw the metal rank insignia the career pages show as each rank is earned.
Usage: python insignia.py App/Resources/Art [SHEET.png]
SOURCE for which device goes with which rank: Uniform Regulations COMDTINST M1020.6 and the matching descriptions in
Navy Uniform Regulations article 4103. The shapes are drawn here from scratch, not traced. No service emblem, shield or
anchor is in them, which is why these are the plain metal devices and not the shoulder boards."""
import sys, math, numpy as np
from PIL import Image, ImageFilter
from scipy.ndimage import gaussian_filter as blur, distance_transform_edt as depth
N = 1024; yy, xx = np.mgrid[0:N, 0:N].astype(np.float32); X, Y = (xx - N / 2) / (N / 2), (N / 2 - yy) / (N / 2)      # -1...1, y up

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
def leaf():
    """One gently domed leaf with rounded lobes, and its veins pressed in."""
    mid = lambda t: (.05 * math.sin(t * 2.6), -.62 + 1.44 * t); p = [limb(mid(.05), mid(.45), .10, .30), limb(mid(.45), mid(.85), .30, .17), limb(mid(.8), mid(.95), .17, .155)]; veins = []
    for t, l, r, up in ((.10, .24, .10, .17), (.27, .44, .135, .22), (.47, .53, .15, .27), (.68, .41, .135, .29)):
        for s in (-1, 1):
            a = mid(t); b = (a[0] + s * l, a[1] + up * (1.0 if s > 0 else .9)); p.append(limb(a, b, .13, r)); veins.append((a, b))
    d = blur(depth(top(p) > -5) * 2 / N, 5.); h = np.where(top(p) > -5, .15 * (1 - np.exp(-d / .06)) + .10 * d, -9)
    for a, b in veins: h = groove(h, a, b, .019, .045)
    for i in range(12): h = groove(h, mid(i / 13), mid((i + 1) / 13), .024, .05)
    return top([h, limb(mid(.06), (-.02, -.80), .040, .040, .04), limb((-.02, -.80), (-.07, -.93), .040, .052, .04)])
def eagle():
    p = []
    for s in (-1, 1):
        P = lambda x, y: (s * x, y)
        arm = [(.13, .20), (.36, .40), (.62, .52)]
        # Long flight feathers fan out from the wrist, shorter ones hang from the arm.
        for i in range(8):
            a = math.radians(68 - i * 17.5); l = (.40, .43, .44, .43, .41, .39, .37, .35)[i]; o = (.62 - .035 * i, .50 - .018 * i)
            p.append(limb(P(*o), P(min(o[0] + l * math.cos(a), .95), o[1] + l * math.sin(a)), .05, .042, .02 + .006 * (8 - i), .8, .012))
        for i in range(6):
            o = (.42 - .055 * i, .36 - .045 * i); p.append(limb(P(*o), P(o[0] + .13 - .012 * i, o[1] - .40 + .025 * i), .05, .040, .015 + .004 * i, .8, .012))
        for i in range(8):
            t = i / 7; o = (.17 + .42 * t, .20 + .29 * t); p.append(limb(P(*o), P(o[0] + .07, o[1] - .13), .045, .034, .07, .8))
        p += [limb(P(*arm[0]), P(*arm[1]), .085, .070, .07), limb(P(*arm[1]), P(*arm[2]), .070, .055, .07)]
        p.append(limb(P(.07, -.22), P(.22, -.42), .062, .035, .03)); foot = P(.24, -.46); p.append(limb(foot, foot, .05, .05, .06))
    for i in range(5): a = math.radians(-90 + (i - 2) * 15); p.append(limb((0, -.30), (.46 * math.cos(a), -.30 + .50 * math.sin(a)), .045, .058, .03 - .008 * abs(i - 2), .7, .012))
    p += [limb((0, .16), (0, -.24), .17, .10, .02, .8), limb((0, .22), (-.01, .40), .105, .085, .05), limb((-.02, .44), (-.05, .455), .092, .085, .06),
          limb((-.11, .455), (-.185, .425), .045, .018, .07), limb((-.185, .425), (-.195, .385), .018, .010, .06)]
    # The olive branch and the arrows.
    p.append(limb((-.18, -.44), (-.56, -.52), .016, .012, .05))
    for i in range(5):
        x = -.29 - i * .066; y = -.463 - i * .014
        for d in (-1, 1): p.append(limb((x, y), (x - .055, y + d * .085), .024, .013, .05))
    for i in range(4): b = (.60, -.60 + i * .055); p += [limb((.15, -.42 - .010 * i), b, .012, .012, .05), limb(b, (b[0] + .055, b[1] - .008), .030, .006, .055)]
    h = top(p); eye = np.hypot(X + .075, Y - .475); h = h - .03 * np.exp(-(eye / .014) ** 2) * (h > -5)
    return h
def env(nx, ny, nz):
    """What the metal mirrors: a dark room with a big soft light above, a strip at the side and a warm table below."""
    ry, rx = 2 * nz * ny, 2 * nz * nx; g = lambda v, c, w: np.exp(-((v - c) / w) ** 2)
    return .30 + .20 * ry + .85 * g(ry - .35 * rx, .55, .34) + .40 * g(rx + .2 * ry, -.72, .20) + .20 * g(ry, -.78, .22) - .10 * g(ry, -.25, .22)
METAL = dict(gold=((.20, .105, .02), (.86, .60, .17), (1., .93, .66)), silver=((.13, .14, .155), (.68, .70, .73), (1., 1., 1.)))
def draw(h, metal, size=288):
    on = h > -5; a = on.astype(np.float32); f = blur(np.where(on, h, 0), 2.)
    gy, gx = np.gradient(f, 2 / N); nx, ny = -gx, gy; k = np.sqrt(nx * nx + ny * ny + 1); L = env(nx / k, ny / k, 1 / k) + (.24 + .30 * np.exp(-((Y - .25 + X * .5) / .32) ** 2)) * np.clip((1 / k - .97) / .03, 0, 1)
    wide = blur(f, 14); L = L * np.clip(1 + (f - wide) * 5, .45, 1.15)       # dirt and shade in the creases
    L = np.clip(L, 0, 1.15)[..., None]; lo, m, hi = (np.array(c) for c in METAL[metal]); c = np.where(L < .55, lo + (m - lo) * L / .55, m + (hi - m) * np.clip((L - .55) / .5, 0, 1))
    rgb = Image.fromarray((np.clip(c, 0, 1) * 255).astype('u1')); al = Image.fromarray((a * 255).astype('u1'))
    # A thin dark edge, so silver shows on a light screen and gold on an amber one.
    rim = al.filter(ImageFilter.MaxFilter(13)); base = Image.new('RGB', (N, N), tuple(int(v * 200) for v in lo)); base.paste(rgb, (0, 0), al)
    base.putalpha(rim); return base.resize((size, size), Image.LANCZOS)
RANKS = [('ensign', bars(1), 'gold'), ('juniorLieutenant', bars(1), 'silver'), ('lieutenant', bars(2), 'silver'), ('lieutenantCommander', leaf(), 'gold'), ('commander', leaf(), 'silver'), ('captain', eagle(), 'silver')]
if __name__ == '__main__':
    out = sys.argv[1]; ims = []
    for n, h, m in RANKS: im = draw(h, m); im.save(f'{out}/insignia-{n}.png', optimize=True); ims.append(im)
    if len(sys.argv) > 2:
        s = Image.new('RGB', (6 * 300, 620), '#e9e1cd'); s.paste('#14181a', (0, 310, 1800, 620))
        for i, im in enumerate(ims):
            for y in (10, 320): s.paste(im, (i * 300 + 6, y), im)
        s.save(sys.argv[2])
