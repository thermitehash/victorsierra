"""The two boats that get towed, floating on the chart like the rescue boat: Windrose, a white 30-foot sailboat whose mast has come down,
and Lazy Daze, a 20-foot open motorboat with a dead outboard. Modelled here; nothing is traced and nothing is lettered.
Usage: VS_FONTS=dir/ python towed.py render {windrose|lazydaze} {day|night} WORK_DIR part parts      (Blender: `pip install bpy numpy pillow`)
       python towed.py sheets WORK_DIR ART_DIR
Makes {windrose,lazydaze}-sea-{day,night}.png, laid out just as boat-sea-*.png: 24 headings from north, clockwise, 4 across, each with five rolls
(-6, -3, 0, 3, 6), 120 pixels to a frame. Load with frames(name, 20, 6) and draw with floating(headings: 24, across: 4, size: SeaLook.boatFrame).
One frame is 11.3 meters across, the scale of the rescue boat's sheet if that boat is about 9 meters with its engines.
GUESS: all proportions but the lengths. Usual figures for the type: beam 3.0 m on 9.14 m, and 2.35 m on 6.1 m."""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import math, numpy as np
from PIL import Image
PER_METER = .085                                                     # scene units

def deck(half, L0, L1, z, n=40, inset=0, a=0, b=1):
    """Outline points down one side of a hull, stern to bow."""
    return [(max(half(a + (b - a) * i / n) - inset, .01), L0 + (L1 - L0) * (a + (b - a) * i / n), z(a + (b - a) * i / n)) for i in range(n + 1)]
def windrose(night):
    from real import worn, mat, loft, tube, bx, cy, collect, hexc, mesh, bpy
    W = lambda c, r=.5, me=0, v=.06, d=.14, sc=1.6: worn(c, r, me, v, '#7d7566', d, scale=sc, bump=0)
    wh, dk_, tan = W('#e4e2da', .35), W('#cfccc0', .9), W('#b9b19c', .95); blue = W('#1f4f94', .85, 0, .14, .06, 5); al, st = W('#a9aeb0', .35, .9), W('#c2c6c8', .3, 1); gl = mat('#10202a', .1, emit=.35 if night else 0, emcol='#ffb060')
    teak = W('#8a6238', .8, 0, .2); rope = W('#d9d2bb', .9); orange = W('#d9571c', .7); blk = W('#1b1d20', .7); sail = W('#eceae2', .85, 0, .1, .1, 4)
    half = lambda t: 1.5 * (1 - max(0, (t - .42) / .58) ** 2.1) ** .82 * (.70 + .30 * min(1, t / .40) ** .8); sh = lambda t: .98 + .22 * abs(t - .3) ** 1.7 * 1.6; L0, L1 = -4.45, 4.65
    def b():
        D = deck(half, L0, L1, sh, 48, b=.998)
        loft([[(-x, y, z), (-x * .93, y, .35), (-x * .7, y, -.25), (x * .7, y, -.25), (x * .93, y, .35), (x, y, z)] for x, y, z in D], wh)
        loft([[(-x, y, z + .015), (0, y, z + .05), (x, y, z + .015)] for x, y, z in deck(half, L0, L1, sh, 48, .07, .005, .985)], dk_, cap=False, close=False)
        for s in (-1, 1): tube([(s * (x - .03), y, z + .05) for x, y, z in D[::2]], .035, teak); tube([(s * (x * .985 + .01), y, z - .13) for x, y, z in D[::2]], .022, blue)
        # coachroof with rounded sides, dark windows, hatches, handrails
        R = [(-1.15, .92, .32), (-.4, .98, .38), (.9, .90, .37), (1.9, .62, .28), (2.45, .34, .10)]
        loft([[(-w, y, 1.0), (-w * .96, y, 1.0 + h * .7), (-w * .80, y, 1.0 + h), (0, y, 1.06 + h), (w * .80, y, 1.0 + h), (w * .96, y, 1.0 + h * .7), (w, y, 1.0)] for y, w, h in R], wh, bev=.02)
        loft([[(-w * .70, y, 1.03 + h), (0, y, 1.075 + h), (w * .70, y, 1.03 + h)] for y, w, h in R[:4]], tan, cap=False, close=False)
        for s in (-1, 1):
            for y0, y1, w0, w1 in ((-.85, -.15, .955, .985), (.10, .85, .975, .915)): mesh([(s * (w0 + .012), y0, 1.10), (s * (w1 + .012), y1, 1.10), (s * (w1 * .955 + .012), y1, 1.27), (s * (w0 * .955 + .012), y0, 1.27)], [(0, 1, 2, 3)], gl)
            tube([(s * .62, -.9, 1.46), (s * .60, .9, 1.46), (s * .44, 1.7, 1.38)], .022, teak)
        bx(0, 1.25, 1.44, .50, .50, .07, wh, .03); bx(0, 1.25, 1.485, .40, .40, .02, gl, .01); bx(0, -.80, 1.45, .62, .80, .06, W('#3a4348', .4), .02); bx(0, 3.02, 1.14, .46, .46, .08, wh, .03); bx(0, 3.02, 1.19, .36, .36, .02, gl, .01)
        # cockpit: well, benches, tiller, winches
        bx(0, -2.55, 1.06, 1.72, 2.45, .16, wh, .05); bx(0, -2.60, 1.13, .72, 2.10, .04, W('#6f6a5e', .95), .02)
        for s in (-1, 1): bx(s * .60, -2.55, 1.145, .40, 2.15, .03, teak, .01); cy(s * .98, -2.2, 1.18, .10, .18, st, .02); cy(s * .98, -1.75, 1.16, .075, .14, st, .02)
        tube([(0, -3.95, 1.30), (.10, -3.2, 1.36), (.22, -2.7, 1.38)], .035, teak); bx(0, -4.40, .8, .06, .30, 1.0, wh, .02); bx(0, -1.16, 1.22, .56, .04, .40, blk, .01)
        bpy.ops.mesh.primitive_torus_add(major_radius=.24, minor_radius=.07, location=(-.80, -4.22, 1.42), rotation=(1.1, 0, 0)); bpy.context.object.data.materials.append(orange)
        # pulpit, pushpit, lifelines. Two posts to port were carried away.
        E = [(x - .06, y, z) for x, y, z in D]
        tube([(-E[42][0], E[42][1], 1.55), (0, 4.62, 1.72), (E[42][0], E[42][1], 1.55)], .026, st); tube([(-E[2][0], -2.95, 1.55), (-E[1][0], -4.35, 1.6), (E[1][0], -4.35, 1.6), (E[2][0], -2.95, 1.55)], .026, st, smooth=False)
        for s in (-1, 1):
            for i in (8, 16, 24, 32, 42):
                if s < 0 and i in (24, 32): continue
                x, y, z = E[i]; tube([(s * x, y, z), (s * x, y, 1.58)], .018, st, smooth=False)
            if s > 0: tube([(s * E[i][0], E[i][1], 1.56) for i in (8, 16, 24, 32, 42)], .010, st, smooth=False)
            else: tube([(-E[8][0], E[8][1], 1.56), (-E[16][0], E[16][1], 1.56), (-1.62, .2, .9), (-1.45, 1.6, .75)], .010, st)
        # the mast, broken: a stump on the roof, the lower part lashed along the port deck, the top half to starboard, boom and blue cover down the middle
        cy(0, .62, 1.62, .085, .42, al, .01); mesh([(-.09, .55, 1.80), (.10, .56, 1.80), (.03, .70, 2.02)], [(0, 1, 2)], al)
        tube([(-1.02, -3.55, 1.50), (-.62, 3.25, 1.52)], .085, al, smooth=False); tube([(1.10, -4.6, 1.52), (.78, 2.1, 1.54)], .075, al, smooth=False)
        for y in (-1.4, .9): bx(1.02 - (y + 1.4) * .047, y, 1.56, .62, .045, .035, al, .01)                     # spreaders
        loft([[(.16 + w * math.cos(a * math.pi / 8) * (1 + .10 * math.sin(i * 2.3 + a)), y, 1.66 + w * .85 * math.sin(a * math.pi / 8)) for a in range(16)] for i, (y, w) in enumerate([(.45, .08), (.2, .20), (-.5, .25), (-1.3, .26), (-2.1, .24), (-2.9, .20), (-3.5, .15), (-3.75, .06)])], blue)
        for y in (-.1, -.9, -1.7, -2.5, -3.2): bx(.16, y, 1.69, .47 - abs(y + 1) * .05, .03, .40 - abs(y + 1) * .05, rope, .01)
        # what is left of the jib, bundled forward, and slack rigging wire
        loft([[(-.18 + .10 * i + w * math.cos(a * math.pi / 6) * (1 + .22 * math.sin(3 * a + i)), y, 1.24 + w * .6 * math.sin(a * math.pi / 6)) for a in range(12)] for i, (y, w) in enumerate([(2.35, .06), (2.6, .30), (3.1, .22), (3.6, .26), (4.0, .10)])], sail)
        for P in ([(-.62, 3.2, 1.55), (-.3, 2.7, 1.45), (.5, 2.4, 1.45), (.8, 2.1, 1.55)], [(1.0, -1.4, 1.62), (1.4, -.6, 1.1), (1.38, .5, 1.05), (.9, .9, 1.6)], [(-1.0, -1.0, 1.6), (-.5, .1, 1.5), (0, .6, 1.7)], [(1.1, -4.5, 1.55), (1.0, -5.0, .6), (.7, -4.9, .1)]): tube(P, .014, blk)
        for x, y in ((-.98, -2.9), (-.85, -.6), (-.72, 1.6), (1.06, -3.4), (.95, -.9), (.84, 1.3)): bx(x, y, 1.53, .23, .07, .20, orange, .02)       # lashings
        # tow line made fast over the bow
        cy(0, 4.10, 1.24, .05, .12, st, .01); bx(0, 4.10, 1.30, .26, .05, .05, st, .01); tube([(0, 4.10, 1.29), (.05, 4.4, 1.27), (0, 4.72, 1.24)], .032, rope)
    return collect(b)
def lazydaze(night):
    from real import worn, mat, loft, tube, bx, cy, collect, mesh, bpy
    W = lambda c, r=.5, me=0, v=.06, d=.14, sc=1.6: worn(c, r, me, v, '#7d7566', d, scale=sc, bump=0)
    wh, floor, red, st = W('#e2e0d8', .35), W('#8f9290', .95, 0, .1), W('#8e2722', .45), W('#c2c6c8', .3, 1); blk, seat, gl, rope = W('#1c1e21', .5), W('#c9bfa6', .8), mat('#1a2f3a', .08), W('#d9d2bb', .9); met, orange, blu = W('#6b7073', .5, .7, .15), W('#d9571c', .7), W('#33648c', .8)
    half = lambda t: 1.17 * (1 - max(0, (t - .45) / .55) ** 2.4) ** .72 * (.93 + .07 * min(1, t * 4)); sh = lambda t: .70 + .28 * max(0, t - .3) ** 1.5; L0, L1 = -2.75, 3.05
    def b():
        D = deck(half, L0, L1, sh, 40, b=.997)
        loft([[(-x, y, z), (-x * .90, y, .1), (-x * .5, y, -.2), (x * .5, y, -.2), (x * .90, y, .1), (x, y, z)] for x, y, z in D], wh)
        loft([[(-x, y, z + .02), (x, y, z + .02)] for x, y, z in deck(half, L0, L1, sh, 40, .03, .01, .985)], wh, cap=False, close=False)
        loft([[(-x, y, z + .035), (x, y, z + .035)] for x, y, z in deck(half, L0, L1, sh, 40, .24, .10, .90)], floor, cap=False, close=False)   # the open inside
        G = deck(half, L0, L1, sh, 40, .24, .10, .90)
        for s in (-1, 1): tube([(s * x, y, z + .05) for x, y, z in D[::2]], .045, red); tube([(s * x, y, z + .045) for x, y, z in G[::2]], .035, wh)
        # console, wheel and low windscreen, to starboard; seats
        bx(.38, .10, .98, .62, .46, .50, wh, .06); mesh([(.10, .34, 1.20), (.66, .34, 1.20), (.62, .16, 1.52), (.14, .16, 1.52)], [(0, 1, 2, 3)], gl); tube([(.10, .34, 1.20), (.14, .16, 1.53), (.62, .16, 1.53), (.66, .34, 1.20)], .018, st, smooth=False)
        bx(.38, -.08, 1.24, .46, .12, .05, blk, .02); bpy.ops.mesh.primitive_torus_add(major_radius=.17, minor_radius=.020, location=(.38, -.22, 1.24), rotation=(1.0, 0, 0)); bpy.context.object.data.materials.append(blk)
        bx(.38, -.72, .95, .56, .42, .34, seat, .07); bx(.38, -.94, 1.16, .56, .09, .30, seat, .04); bx(-.42, -.72, .95, .56, .42, .34, seat, .07); bx(-.42, -.94, 1.16, .56, .09, .30, seat, .04)
        bx(0, -2.02, .92, 1.62, .40, .26, seat, .06)
        for s in (-1, 1): mesh([(s * .12, 2.05, 1.0), (s * .60, 1.42, 1.0), (s * .74, .95, 1.0), (s * .40, .95, 1.0), (s * .06, 1.72, 1.0)], [(0, 1, 2, 3, 4)], seat)
        # a cooler, an anchor locker, a life ring; an oar over the side deck
        bx(-.45, .35, .90, .44, .30, .30, blu, .04); bx(-.45, .35, 1.06, .46, .32, .05, wh, .02); bpy.ops.mesh.primitive_torus_add(major_radius=.20, minor_radius=.06, location=(-.52, -1.45, .84)); bpy.context.object.data.materials.append(orange); bx(0, 2.35, 1.03, .34, .34, .04, wh, .02)
        # outboard tilted up out of the water with its cover off and lying on the stern bench
        cy(0, -2.96, .95, .13, .42, blk, .03, rot=(-.75, 0, 0)); bx(0, -3.02, 1.10, .38, .50, .26, met, .05, rx=-.55); bx(0, -3.02, 1.24, .22, .30, .10, blk, .02, rx=-.55)
        for s in (-1, 1): cy(s * .10, -3.08, 1.28, .035, .12, W('#c7a53a', .5, .5), .01, rot=(-.55, 0, 0))
        bx(0, -3.38, .92, .10, .62, .30, blk, .03, rx=-.35); cy(0, -3.66, .80, .17, .06, met, .01, rot=(1.2, 0, 0)); bx(-.42, -2.02, 1.18, .50, .36, .28, blk, .09, rz=.4)
        for s in (-1, 1): cy(s * .98, -2.45, .80, .03, .10, st, .005); bx(s * .98, -2.45, .84, .05, .20, .03, st, .01)
        cy(0, 2.62, 1.04, .04, .10, st, .01); tube([(0, 2.62, 1.08), (.03, 2.85, 1.06), (0, 3.12, 1.00)], .030, rope)
        if night: cy(-.70, -2.62, 1.45, .012, 1.2, st, 0); cy(-.70, -2.62, 2.08, .05, .08, mat('#fff2d0', .3, emit=14), .01)
    return collect(b)

def render_(what, m, work, part, parts):
    from real import bpy, reset, world, light, group, mat, render, X, Y
    night = m == 'night'; reset(); s = bpy.context.scene; out = f'{work}/{what}-{m}'; os.makedirs(out, exist_ok=True)
    # The rest is the boats' own setup, from sea_frames.py: the hull cut at the waterline, no shadow, the same lamps
    bpy.ops.mesh.primitive_plane_add(size=40, location=(X(300), Y(200), .012)); pl = bpy.context.object; pl.is_holdout = True; pl.data.materials.append(mat('#d8cfb4', .9))
    o = group({'windrose': windrose, 'lazydaze': lazydaze}[what](night), (X(300), Y(200), .012), 0, PER_METER)
    for q in bpy.data.objects:
        if q.type == 'MESH' and q != pl: q.visible_glossy = False
    if not night: world((.78, .86, 1), .62); light('AREA', (-1.5, 3.5, 5), (3.5, -2, 0), 560, '#fff2de', 1.3)
    else: world((.09, .16, .34), .45); light('SPOT', (1.2, 1.6, 4.2), (3.0, -2.2, 0), 700, '#ffc58a', .22, 54, 1); light('AREA', (5.6, 3.0, 4.2), (6.9, -2.2, .2), 165, '#f0e2d0', 2.4)
    s.render.film_transparent = True; s.render.use_border = s.render.use_crop_to_border = True; s.render.image_settings.color_mode = 'RGBA'; h = 48
    s.render.border_min_x, s.render.border_max_x = (300 - h) / 852, (300 + h) / 852; s.render.border_min_y, s.render.border_max_y = 1 - (200 + h) / 393, 1 - (200 - h) / 393
    for i, j in [(i, j) for i in range(24) for j in range(5)][part::parts]:
        p = f'{out}/{i:02d}{j}.png'
        o.rotation_euler[2] = -math.radians(i * 15); o.rotation_euler[1] = math.radians((-6, -3, 0, 3, 6)[j])
        for c in [c for c in bpy.data.objects if c.type == 'CAMERA']: bpy.data.objects.remove(c)
        render(p, 852 * 3, 24, .95)
def sheets(work, art):
    S = 120
    for what in ('windrose', 'lazydaze'):
        for m, (k, s) in dict(day=(1.17, 1.16), night=(1.12, 1.04)).items():
            at = Image.new('RGBA', (20 * S, 6 * S))
            for i in range(24):
                for j in range(5):
                    a = np.asarray(Image.open(f'{work}/{what}-{m}/{i:02d}{j}.png').convert('RGBA')).astype(np.float32); al = a[..., 3:] / 255; a = np.concatenate([a[..., :3] * al, al * 255], -1)
                    a = np.stack([np.asarray(Image.fromarray(a[..., c]).resize((S, S), 1)) for c in range(4)], -1); al = a[..., 3:]; c = a[..., :3] / np.maximum(al / 255, .02)
                    l = c.mean(-1, keepdims=True); c = (l + (c - l) * s) * k; c = np.where(c > 205, 205 + 50 * (1 - np.exp(-(c - 205) / 50)), c); al = np.where(al < 4, 0, al)
                    at.paste(Image.fromarray(np.clip(np.concatenate([c, al], -1), 0, 255).astype('u1')), (((i % 4) * 5 + j) * S, i // 4 * S))
            at.save(f'{art}/{what}-sea-{m}.png'); print(what, m, at.size)
if __name__ == '__main__':
    if sys.argv[1] == 'sheets': sheets(*sys.argv[2:4])
    else: render_(sys.argv[2], sys.argv[3], sys.argv[4], int(sys.argv[5]), int(sys.argv[6]))
