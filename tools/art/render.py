"""Render the game's art layers from the approved A1 scene (Blender as a module, `pip install bpy`).
Usage: VS_FONTS=dir/ python render.py {panel|boat|kayak|station|light|marquette-light|littlecreek-light} {day|night} OUT_DIR [samples]
The boat is drawn at 24 headings so its light and shadow stay right as it turns."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from real import *
what, night, out = sys.argv[1], sys.argv[2] == 'night', sys.argv[3]
samples = int(sys.argv[4]) if len(sys.argv) > 4 else 48
os.makedirs(out, exist_ok=True); name = lambda n: f'{out}/{n}-{sys.argv[2]}.png'
reset()
def lights():
    if not night: world((.78, .86, 1), .62); light('AREA', (-1.5, 3.5, 5), (3.5, -2, 0), 560, '#fff2de', 1.3)
    else:
        world((.09, .16, .34), .45); light('SPOT', (1.2, 1.6, 4.2), (3.0, -2.2, 0), 700, '#ffc58a', .22, 54, 1); light('AREA', (5.6, 3.0, 4.2), (6.9, -2.2, .2), 165, '#f0e2d0', 2.4)
def shot(path, x0, y0, x1, y1, px=3, clear=False):
    s = bpy.context.scene; s.render.film_transparent = clear; s.render.image_settings.color_mode = 'RGBA' if clear else 'RGB'
    s.render.use_border = s.render.use_crop_to_border = True
    s.render.border_min_x, s.render.border_max_x = x0 / 852, x1 / 852; s.render.border_min_y, s.render.border_max_y = 1 - y1 / 393, 1 - y0 / 393
    render(path, 852 * px, samples, .95)
if what == 'panel':
    leg_ = mat('#c9c6bb', .7, emit=.45 if night else .04)
    blk = worn('#17191b', .62, 0, .08, dirtamt=.08); steel = worn('#8d9294', .45, 1, .08, dirtamt=.12)
    def rbox(x0, y0, x1, y1, z, h, m, r=.05, bev=.01):
        w, hh = X(x1 - x0) / 2 - bev, (y1 - y0) / 200 / C - bev; P = []
        for cx, cy_, a0 in ((w - r, hh - r, 0), (-w + r, hh - r, 90), (-w + r, -hh + r, 180), (w - r, -hh + r, 270)):
            for k in range(9):
                a = math.radians(a0 + k * 11.25); P.append((cx + r * math.cos(a), cy_ + r * math.sin(a)))
        o = poly(P, z + h / 2, max(h - 2 * bev, .002), m, bev); o.location = ((X(x0) + X(x1)) / 2, (Y(y0) + Y(y1)) / 2, z + h / 2); return o
    def hexbolt(x, y, z, r=4.2):
        cyl(x, y, r * 1.35, z, .008, steel, .002); cyl(x, y, r, z + .008, .030, steel, .004, verts=6); cyl(x, y, r * .48, z + .0375, .002, mat('#0c0d0e', .9), 0, verts=6)
    def knob(x, y, z, r, m, h=.15):
        cyl(x, y, r * 1.22, z, .012, blk, .003); cyl(x, y, r, z + .012, h, m, .014)
        for i in range(26):
            q = i * math.tau / 26; cyl(x + r * math.cos(q), y - r * math.sin(q), r * .075, z + .02, h - .04, m, 0, verts=6)
    hous = worn('#2b2b2a', .68, 0, .025, '#57534a', .03, scale=3, bump=.30, bscale=420, rv=.06); bez = worn('#141618', .72, 0, .05, dirtamt=.05, bump=.15, bscale=300)
    rub = worn('#3a3b3a', .82, 0, .025, '#5d5a52', .03, scale=3, bump=.10, bscale=420, rv=.05); rubo = worn('#96421f', .80, 0, .025, '#4a2616', .04, scale=3, bump=.10, bscale=420, rv=.05, emit=.10 if night else 0)
    box(-80, -80, 940, 480, -.3, .29, mat('#23292e', .7), 0)
    rbox(557, -40, 960, 460, .0, .18, hous, .05, .02); rbox(561.5, 4, 800.5, 252, .165, .025, bez, .05, .010)
    sheet(567, 9.5, 795, 243.5, .193, mat('#0c1012' if not night else '#070605', .95), sub=1)
    for x in (605, 681, 757): rbox(x - 35, 258, x + 35, 286, .165, .055, rub, .05, .013)
    for a, b, c in ((563, 679, rubo), (684, 799, rub)): rbox(a, 297, b, 360, .170, .014, bez, .07, .005); rbox(a + 3, 300, b - 3, 357, .170, .070, c, .06, .020)
    for y, t in ((46, 'VOL'), (112, 'SQL')): knob(827, y, .18, 14.5, worn('#1b1d1f', .6, 0, .06, bump=.1)); text(t, 827, y + 30, .183, 11, 'BSCSemiBold.ttf', leg_, .001)
    for i in range(9): rbox(812, 166 + i * 11, 846, 170.5 + i * 11, .1785, .004, mat('#050606', .95), .018, .001)
    cyl(820, 290, 3, .18, .012, mat('#4a1d14', .5), .003); text('TX', 835, 290, .183, 11, 'BSCSemiBold.ttf', leg_, .001)
    for y in (322, 350): hexbolt(829, y, .18)
    lights(); shot(name('panel'), 555, 0, 852, 393)
else:
    bpy.ops.mesh.primitive_plane_add(size=30, location=(X(300), Y(200), .012)); bpy.context.object.is_shadow_catcher = True
    cx, cy_ = 300, 200
    if what in ('boat', 'kayak'):
        lights()
        n = 24 if what == 'boat' else 8; h = 55 if what == 'boat' else 34
        obj = rescue(night) if what == 'boat' else rkayak(night); base = None
        from PIL import Image
        cols = 6 if n == 24 else 4; S = h * 2 * 3; atlas = None
        e = place(obj, cx, cy_, 0, .80 if what == 'boat' else .66, .02)
        root = e if e is not None else obj
        for i in range(n):
            root.rotation_euler[2] = -math.radians(i * 360 / n); p = f'{out}/_{what}{i}.png'
            for c_ in [o for o in bpy.data.objects if o.type == 'CAMERA']: bpy.data.objects.remove(c_)
            shot(p, cx - h, cy_ - h, cx + h, cy_ + h, clear=True); im = Image.open(p).convert('RGBA')
            if atlas is None: S = im.width; atlas = Image.new('RGBA', (cols * S, (n // cols) * S))
            atlas.paste(im.resize((S, S)) if im.size != (S, S) else im, (i % cols * S, i // cols * S)); os.remove(p)
        atlas.save(name(what)); print(atlas.size)
    elif what == 'station':
        wall = worn('#d6d3c8', .7, 0, .06, '#7d7566', .2, scale=18); roof = worn('#6b3a2e', .75, 0, .12, '#2e2a27', .35, scale=20); wd = worn('#7d7364', .85, 0, .15)
        dx, dy = 300 - 503, 200 - 347; b = lambda x0, y0, x1, y1, *a: box(x0 + dx, y0 + dy, x1 + dx, y1 + dy, *a); q = lambda x, y, z: (X(x + dx), Y(y + dy), z)
        b(493, 338, 519, 355, .02, .11, wall, .004); z = .13
        mesh([q(491.5, 356.5, z), q(520.5, 356.5, z), q(520.5, 336.5, z), q(491.5, 336.5, z), q(491.5, 346.5, z + .075), q(520.5, 346.5, z + .075)], [(0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4)], roof)
        for i in range(11):
            x = 492 + i * 2.8
            for y in (356.5, 336.5): tube([q(x, y, z + .002), q(x, 346.5, z + .077)], .0032, roof, smooth=False)
        tube([q(491.5, 346.5, z + .078), q(520.5, 346.5, z + .078)], .007, roof, smooth=False); b(500, 345, 503.5, 348.5, z + .06, .05, wall, .002)
        b(484, 342, 493, 345, .018, .018, wd, 0); b(484, 349, 493, 352, .018, .018, wd, 0)
        lights(); shot(name('station'), 260, 160, 340, 240, clear=True)
    elif what == 'light':
        wall = worn('#d6d3c8', .7, 0, .06, '#7d7566', .2, scale=18); lb = worn('#24272a', .65, 0, .1); x, y = cx, cy_
        cyl(x, y, 6.2, .015, .02, worn('#9a968c', .85), .003)
        for i in range(3): cyl(x, y, 4.6 - i * .45, .02 + i * .14, .14, lb if i == 1 else wall, 0, r2=4.15 - i * .45)
        cyl(x, y, 4.1, .44, .012, lb, 0); cyl(x, y, 2.2, .452, .06, mat('#e8cf8c', .4, emit=8 if night else .3), 0); cyl(x, y, 2.7, .512, .045, lb, 0, r2=.4)
        lights(); shot(name('light'), 260, 160, 340, 240, clear=True)
    elif what == 'littlecreek-light':
        # SOURCE: Cape Henry Light, a tower of eight sides, "upper and lower half of each face alternately black and white" (Light List; Coast Pilot 3, chapter 9), 1881.
        pale = worn('#dedbd0', .65, 0, .06, '#7d7566', .2, scale=18); dark = worn('#24272a', .65, 0, .1); x, y = cx, cy_
        cyl(x, y, 7.4, .015, .02, worn('#9a968c', .85), .003, verts=8)
        ring = lambda r, z: [(X(x + r * math.cos((k + .5) * math.pi / 4)), Y(y + r * math.sin((k + .5) * math.pi / 4)), z) for k in range(8)]
        for lo, hi, z0, z1, odd in ((5.4, 4.5, .03, .27, 0), (4.5, 3.6, .27, .51, 1)):
            p = ring(lo, z0) + ring(hi, z1)
            for m_, w_ in ((pale, 0), (dark, 1)): mesh(p, [(k, (k + 1) % 8, 8 + (k + 1) % 8, 8 + k) for k in range(8) if (k + odd) % 2 == w_], m_)
        cyl(x, y, 4.3, .51, .014, dark, 0, verts=8); cyl(x, y, 2.2, .524, .07, mat('#e8cf8c', .4, emit=8 if night else .3), 0, verts=8); cyl(x, y, 2.9, .594, .05, dark, 0, verts=8, r2=.4)
        lights(); shot(name('littlecreek-light'), 260, 160, 340, 240, clear=True)
    elif what == 'marquette-light':
        # SOURCE: Marquette Harbor Light, a square red brick tower 40 feet tall with a white lantern, on a two-story dwelling (history.uscg.mil; Wikipedia).
        # The gray roof and which side the tower stands on are guesses.
        red = worn('#a5281f', .7, 0, .08, '#5a1c17', .25, scale=18); roof = worn('#4a4c4e', .75, 0, .1, dirtamt=.2); white = worn('#dedbd0', .65, 0, .05); x, y = cx, cy_; q = lambda a, b, z: (X(x + a), Y(y + b), z)
        box(x - 15, y - 8, x + 3, y + 7, .015, .02, worn('#9a968c', .85), .003); box(x - 14, y - 7, x + 1, y + 6, .03, .20, red, .003); z = .23
        mesh([q(-15, 7, z), q(2, 7, z), q(2, -8, z), q(-15, -8, z), q(-15, -.5, z + .09), q(2, -.5, z + .09)], [(0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4)], roof)
        box(x - 10, y - 2, x - 7.4, y + .6, z + .05, .08, red, .002)
        box(x - .5, y - 4.4, x + 7, y + 3.4, .03, .40, red, .003); box(x - 1.3, y - 5.2, x + 7.8, y + 4.2, .43, .018, white, .002); X0, Y0 = x + 3.25, y - .5
        cyl(X0, Y0, 2.6, .448, .03, white, 0, verts=10); cyl(X0, Y0, 2.2, .478, .055, mat('#e8cf8c', .4, emit=8 if night else .3), 0, verts=10); cyl(X0, Y0, 2.8, .533, .045, white, 0, verts=10, r2=.4)
        lights(); shot(name('marquette-light'), 260, 160, 340, 240, clear=True)
