"""Draws the ship of the yearly screen, and its 40 flags, in Blender (`pip install bpy`).

The ship is a large white cutter after the published size of the 418-foot class: 127.4 m long, 16.5 m wide, 6.9 m deep, a flight
deck of 15 by 24 m with the hangar ahead of it, one 57 mm gun, one close-in gun and one mast. SOURCE: the class's page on Wikipedia, checked
December 30, 2026. Heights above the water and the shape of the deckhouse are GUESSES. It has no name, number, stripe or emblem, on purpose.

Every line, flag and mast is one model, so they meet by construction. Run: python3 make_year.py OUT [scale] [samples]
"""
import bpy, math, sys, os, json
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1]; SCALE = float(sys.argv[2]) if len(sys.argv) > 2 else 1; SAMPLES = int(sys.argv[3]) if len(sys.argv) > 3 else 48
FLAGART = sys.argv[4] if len(sys.argv) > 4 else ''       # folder of flag pictures from make_flags.js, 40 PNGs
os.makedirs(OUT, exist_ok=True)
W, H = 1600, 736             # the whole screen. The window beside the radio is the left 1046.

bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
def lin(h): h = h.lstrip('#'); f = lambda c: c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4; return tuple(f(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4))
def mat(c, rough=.5, metal=0, streak=0):
    m = bpy.data.materials.new('m'); m.use_nodes = True; nt = m.node_tree; p = nt.nodes['Principled BSDF']; p.inputs['Base Color'].default_value = (*lin(c), 1); p.inputs['Roughness'].default_value = rough; p.inputs['Metallic'].default_value = metal
    if streak:       # faint weather streaks, long downward
        tc = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (.55, .55, .07); n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Detail'].default_value = 6
        r = nt.nodes.new('ShaderNodeMapRange'); r.inputs[1].default_value = .3; r.inputs[2].default_value = .75; r.inputs[3].default_value = 1; r.inputs[4].default_value = 1 - streak
        h = nt.nodes.new('ShaderNodeHueSaturation'); h.inputs['Color'].default_value = (*lin(c), 1); L = nt.links.new
        L(tc.outputs['Object'], mp.inputs[0]); L(mp.outputs[0], n.inputs['Vector']); L(n.outputs[0], r.inputs[0]); L(r.outputs[0], h.inputs['Value']); L(h.outputs[0], p.inputs['Base Color'])
    return m
WHITE, HOUSE, BUFF, BLACK = mat('#f0f0ec', .38, streak=.13), mat('#eeeeea', .45, streak=.08), mat('#c9a063', .5, streak=.08), mat('#17191b', .55)
RED, DECK, GLASS, STEEL = mat('#7a2a22', .6), mat('#5b6266', .9), mat('#0d161c', .08), mat('#8d9498', .4, .6)
ORANGE, DOME, LINE, MARK = mat('#d4571c', .5), mat('#f4f4f1', .35), mat('#3a3630', .8), mat('#d8d8d2', .7)

def mesh(v, f, m, smooth=False, bevel=0):
    d = bpy.data.meshes.new('o'); d.from_pydata(v, [], f); d.update(); o = bpy.data.objects.new('o', d); S.collection.objects.link(o); d.materials.append(m)
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT'); o.select_set(False)
    if smooth: d.polygons.foreach_set('use_smooth', [True] * len(d.polygons))
    if bevel: b = o.modifiers.new('b', 'BEVEL'); b.width = bevel; b.segments = 2; b.limit_method = 'ANGLE'
    return o
def block(x0, x1, z0, z1, h0, h1, m, fore=0, aft=0, y=0, bevel=.08, nose=0):
    """A deckhouse with leaning sides: h0 is its half width at the foot and h1 at the top; fore and aft lean the ends in, and nose narrows the front."""
    n0, n1 = h0 - nose, h1 - nose; a = [(x0, y - h0, z0), (x1, y - n0, z0), (x1, y + n0, z0), (x0, y + h0, z0)]; b = [(x0 + aft, y - h1, z1), (x1 - fore, y - n1, z1), (x1 - fore, y + n1, z1), (x0 + aft, y + h1, z1)]
    return mesh(a + b, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], m, bevel=bevel)
def rod(a, b, r, m, r2=None, n=10):
    a, b = Vector(a), Vector(b); d = b - a; bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r if r2 is None else r2, depth=d.length, location=(a + b) / 2, rotation=d.to_track_quat('Z', 'Y').to_euler())
    o = bpy.context.object; o.data.materials.append(m); o.data.polygons.foreach_set('use_smooth', [len(p.vertices) == 4 for p in o.data.polygons]); return o
def ball(x, y, z, r, m, foot=True):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=32, ring_count=20, location=(x, y, z)); o = bpy.context.object; o.data.materials.append(m); bpy.ops.object.shade_smooth()
    if foot: rod((x, y, z - r * 1.5), (x, y, z - r * .5), r * .72, m, n=24)
    return o

# MARK: the hull. x runs from the stern at 0 to the bow at 127.4, y to port, z up from the water.
LOA = 127.4
def sheer(x): t = x / LOA; return 6.6 + 4.6 * max(0, (t - .42) / .58) ** 1.7
def stem(k): return LOA - 10.5 * (1 - max(k, 0)) ** 1.2 - 6 * max(0, -k)          # the bow leans forward, and the foot is cut back
def half(u, k):
    """Half the ship's width at a share u of the way to the stem and a share k of the way up to the deck."""
    c = max(k, 0); full = 8.25 - .75 * (1 - min(1, u / .22)) ** 2; entry = max(0, (u - .48) / .52)
    return full * (1 - entry ** (1.7 + 1.1 * c)) * (.95 + .05 * c) * (1 - .10 * max(0, -k))
def breadth(x, z): k = max(0, min(1, z / sheer(x))); return half(x / stem(k), k) if x < stem(k) else 0
def hull():
    xs = [LOA * i / 150 for i in range(151)]; us = [1 - (1 - i / 170) ** 1.25 for i in range(171)]; ks = [-.3, 0, .07, .2, .35, .5, .65, .8, .92, 1]; n = len(ks)
    for s in (-1, 1):
        v, f, kind = [], [], []
        for u in us:
            for k in ks: x = u * stem(k); v.append((x, s * half(u, k), k * sheer(x)))
        for i in range(len(us) - 1):
            for j in range(n - 1): f.append((i * n + j, (i + 1) * n + j, (i + 1) * n + j + 1, i * n + j + 1)); kind.append([RED, BLACK][j] if j < 2 else WHITE)
        o = mesh(v, f, WHITE, smooth=True); o.data.materials.append(BLACK); o.data.materials.append(RED)
        for p, m in zip(o.data.polygons, kind): p.material_index = {WHITE: 0, BLACK: 1, RED: 2}[m]
    # deck, stern and a low bulwark at the bow
    v = [];
    for x in xs: b = breadth(x, sheer(x)); v += [(x, -b, sheer(x) - .02), (x, b, sheer(x) - .02)]
    mesh(v, [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(len(xs) - 1)], DECK)
    st = [(0, s * breadth(0, k * 6.6), k * 6.6 if k >= 0 else -2) for s in (-1, 1) for k in (-.3, 0, .5, 1)]; mesh(st, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6)], WHITE)
    for s in (-1, 1):
        q = [LOA * .80 + (LOA * .2 - .05) * i / 40 for i in range(41)]; v = []
        for i, x in enumerate(q): b = breadth(x, sheer(x)); r = min(1, i / 6) * 1.05; v += [(x, s * b, sheer(x) - .05), (x + (.35 if i == 40 else 0), s * b * 1.02, sheer(x) + r)]
        mesh(v, [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(40)], WHITE, smooth=True).modifiers.new('s', 'SOLIDIFY').thickness = .12
        # hull openings: anchor pocket, vents, a boat deck door
        x = 114.5; b = breadth(x, 6.4); mesh([(x - 1.0, s * (breadth(x - 1.0, 5.6) + .05), 5.6), (x + .9, s * (breadth(x + .9, 5.6) + .05), 5.6), (x + 1.1, s * (breadth(x + 1.1, 7.3) + .05), 7.3), (x - .9, s * (breadth(x - .9, 7.3) + .05), 7.3)], [(0, 1, 2, 3)], BLACK)
        rod((x, s * (b + .15), 7.0), (x + .15, s * (b + .12), 5.2), .16, STEEL); rod((x - .8, s * (b + .22), 5.6), (x + 1.0, s * (b - .02), 5.6), .17, STEEL)
        for x in (18, 24, 57, 61.5, 66, 96, 100): mesh([(x + a, s * (breadth(x + a, zz) + .04), zz) for a, zz in ((-.32, 4.4), (.32, 4.4), (.32, 5.0), (-.32, 5.0))], [(0, 1, 2, 3)], GLASS)
        # the rub rail along the deck edge
        for i in range(len(xs) - 32): rod((xs[i], s * (breadth(xs[i], sheer(xs[i]) - .15) + .02), sheer(xs[i]) - .15), (xs[i + 1], s * (breadth(xs[i + 1], sheer(xs[i + 1]) - .15) + .02), sheer(xs[i + 1]) - .15), .09, WHITE, n=6)
hull()

def rails(pts, h=1.1, gap=2.2, m=MARK):
    """Stanchions with three wires along a line of deck points."""
    for a, b in zip(pts, pts[1:]):
        a, b = Vector(a), Vector(b); n = max(1, round((b - a).length / gap))
        for i in range(n + 1): p = a.lerp(b, i / n); rod(p, p + Vector((0, 0, h)), .045, m, n=6)
        for k in (.35, .7, 1): rod(a + Vector((0, 0, h * k)), b + Vector((0, 0, h * k)), .03, m, n=5)
def windows(x0, x1, z0, z1, side, n, y0, y1, gap=.22, m=GLASS):
    """Panes along a leaning wall, from (x0, y0) to (x1, y1), on the side given."""
    for i in range(n):
        a, b = (i + gap / 2) / n, (i + 1 - gap / 2) / n; X = lambda t: x0 + (x1 - x0) * t
        mesh([(X(a), side * y0, z0), (X(b), side * y0, z0), (X(b), side * y1, z1), (X(a), side * y1, z1)], [(0, 1, 2, 3)], m)
def door(x, z, side, y, w=.85, h=1.95):
    mesh([(x - w / 2, side * (y + .05), z), (x + w / 2, side * (y + .05), z), (x + w / 2, side * (y + .03), z + h), (x - w / 2, side * (y + .03), z + h)], [(0, 1, 2, 3)], mat('#c3c6c4', .6)); rod((x + w * .3, side * (y + .1), z + h * .5), (x + w * .3, side * (y + .1), z + h * .62), .04, STEEL, n=6)

# MARK: deckhouse, from aft: hangar, stack, mast and bridge
z = 6.6
block(27, 72, z - .1, 12.6, 7.75, 7.1, HOUSE); block(71.9, 90.5, z - .1, 12.6, 7.75, 7.1, HOUSE, fore=2.4, nose=1.5)
block(27, 48, 12.5, 14.6, 7.0, 6.6, HOUSE, fore=.6, aft=.2)
for y in (-3.6, 3.6): mesh([(26.96, y - 2.7, z), (26.96, y + 2.7, z), (27.0, y + 2.7, 12.4), (27.0, y - 2.7, 12.4)], [(0, 1, 2, 3)], mat('#b9bdbc', .6))
block(64, 89, 12.5, 15.8, 6.4, 6.1, HOUSE, fore=1.5, aft=.4, nose=.7)
block(66, 88.2, 15.7, 18.6, 6.9, 7.1, HOUSE, fore=-.5, aft=.4)               # the bridge deck, with its windows leaning out
block(65.7, 88.9, 18.55, 18.95, 7.45, 7.45, HOUSE)
for s in (-1, 1): windows(70.2, 87.7, 16.95, 18.25, s, 11, 7.03, 7.13); block(80, 84.8, 15.7, 17.0, .55, .55, HOUSE, y=s * 7.5)
for i in range(9): y0 = -6.7 + i * 13.4 / 9 + .12; y1 = y0 + 13.4 / 9 - .24; mesh([(88.45, y0, 16.95), (88.45, y1, 16.95), (88.68, y1, 18.25), (88.68, y0, 18.25)], [(0, 1, 2, 3)], GLASS)
block(67, 80, 18.9, 21.6, 3.9, 3.5, HOUSE, fore=.9, aft=.5)
# stack
block(51.5, 63.5, 12.5, 20.6, 3.9, 3.2, BUFF, fore=2.4, aft=1.0); block(52.6, 61.0, 20.5, 21.9, 3.22, 3.05, BLACK, fore=.3, aft=.15)
for y in (-1.5, 1.5):
    for x in (54.8, 58.4): rod((x, y, 21.5), (x - .5, y, 23.0), .72, BLACK, n=20)
for s in (-1, 1):
    for i in range(6): block(53.8, 58.8, 14.3 + i * .55, 14.6 + i * .55, .03, .03, BLACK, y=s * (3.82 - i * .045), bevel=0)
# mast: a closed tower, then a pole. MASTHEAD is where the lines of flags meet.
MASTHEAD = Vector((73.2, 0, 43.0))
block(69.2, 78.0, 21.5, 33.2, 2.5, 1.05, BUFF, fore=3.3, aft=2.9)
block(70.6, 76.2, 27.0, 27.25, 3.0, 3.0, BUFF); block(71.2, 75.8, 33.1, 33.45, 1.9, 1.9, BUFF)
for zz, l in ((28.4, 6.4), (31.0, 4.6)):
    rod((73.4, -l, zz), (73.4, l, zz), .15, BUFF)
    for s in (-1, 1):
        for k in (.55, .8, 1): rod((73.4, s * l * k, zz), (73.4, s * l * k, zz + 1.5), .06, STEEL, n=6)
block(72.0, 75.0, 33.4, 35.2, 1.7, 1.55, DOME, fore=.3, aft=.3)              # the big radar
rod((73.2, 0, 35.1), (73.2, 0, 39.2), .24, BUFF, .17); rod((73.2, 0, 39.2), MASTHEAD, .15, BUFF, .1); rod((73.2, -1.7, 38.8), (73.2, 1.7, 38.8), .08, BUFF); rod(MASTHEAD - Vector((0, 0, .16)), MASTHEAD + Vector((0, 0, .14)), .24, BUFF, n=16)
ball(77.4, 0, 28.9, 1.05, DOME); ball(84.6, 0, 21.0, 1.25, DOME); rod((81.8, 0, 18.9), (81.8, 0, 22.2), .16, BUFF); rod((81.8, -1.6, 22.3), (81.8, 1.6, 22.3), .13, DOME)
for s in (-1, 1): ball(64.8, s * 4.4, 17.9, 1.35, DOME); rod((67.5, s * 6.2, 18.9), (66.9, s * 6.4, 27.0), .05, STEEL, .025, n=6); rod((50.5, s * 6.0, 14.6), (50.0, s * 6.2, 22), .05, STEEL, .025, n=6)
# close-in gun on the hangar, the 57 mm on the foredeck
block(38, 42, 14.5, 15.6, 1.6, 1.5, HOUSE); rod((40, 0, 15.6), (40, 0, 16.4), .95, DOME, n=24); block(39.0, 41.0, 16.3, 18.0, .8, .75, DOME); rod((40, 0, 18.0), (40, 0, 19.1), .72, DOME, n=24); ball(40, 0, 19.1, .72, DOME, foot=False); rod((38.9, 0, 17.0), (36.9, 0, 17.05), .13, BLACK)
gx = 103.0; gz = sheer(gx); rod((gx, 0, gz - .1), (gx, 0, gz + .55), 2.0, HOUSE, n=36); block(gx - 2.5, gx + 2.3, gz + .5, gz + 3.0, 1.55, .95, HOUSE, fore=1.9, aft=.7, bevel=.14); rod((gx + .9, 0, gz + 1.9), (gx + 5.6, 0, gz + 2.5), .15, STEEL, .11)
# ground tackle and a wave breaker ahead of the gun
for s in (-1, 1): rod((114.6, s * 1.1, sheer(114.6)), (114.6, s * 1.1, sheer(114.6) + .95), .42, STEEL, n=18); mesh([(108.4, s * 4.4, sheer(108.4)), (111.4, 0, sheer(111.4)), (111.4, 0, sheer(111.4) + 1.0), (108.4, s * 4.4, sheer(108.4) + 1.0)], [(0, 1, 2, 3)], HOUSE)
# sides: doors, raft canisters, rails
for s in (-1, 1):
    for x in (32, 51, 68): door(x, z + .15, s, 7.70)
    door(67, 12.7, s, 6.42)
    for x, y, zz, a, b in ((29.5, 7.45, 9.4, 1.5, 1.7), (54.5, 7.47, 9.3, 2.2, 1.1), (58.5, 7.47, 9.3, 2.2, 1.1), (63, 7.47, 9.2, 1.2, 1.6)):       # louvers
        for k in range(5): w = zz + b * k / 5; mesh([(x - a / 2, s * (y + .06 - k * .01), w), (x + a / 2, s * (y + .06 - k * .01), w), (x + a / 2, s * (y + .05 - k * .01), w + b * .13), (x - a / 2, s * (y + .05 - k * .01), w + b * .13)], [(0, 1, 2, 3)], STEEL)
    for i in range(5): x = 65.4 + i * 1.75; rod((x - .7, s * 6.75, 13.4), (x + .7, s * 6.75, 13.4), .42, DOME, n=18)
    windows(36, 47, 10.0, 10.55, s, 6, 7.42, 7.36, gap=.7); windows(66, 71.5, 10.0, 10.55, s, 3, 7.42, 7.36, gap=.7)
    rails([(27.3, s * 6.6, 14.6), (47.0, s * 6.5, 14.6)]); rails([(48.6, s * 6.9, 12.6), (72, s * 6.9, 12.6), (87.2, s * 5.6, 12.6)])
    rails([(LOA * k, s * (breadth(LOA * k, sheer(LOA * k)) - .15), sheer(LOA * k)) for k in (.72, .76, .80)])
    # the safety net round the flight deck, folded out
    for i in range(12):
        x = .6 + i * 2.2; b = breadth(x, 6.6); rod((x, s * b, 6.5), (x, s * (b + 1.05), 6.75), .05, STEEL, n=6)
    rod((.6, s * (breadth(.6, 6.6) + 1.05), 6.75), (24.8, s * (breadth(24.8, 6.6) + 1.05), 6.75), .05, STEEL, n=6)
# a rigid boat in its cradle on the starboard side of the boat deck, and its crane
for s in (-1, 1):
    v = []; n = 14
    for i in range(n + 1):
        t = i / n; w = 1.05 * (1 - max(0, (t - .55) / .45) ** 2.2) + .02; lift = .7 * max(0, (t - .6) / .4) ** 2
        for a in range(9): q = math.pi * a / 8; v.append((55.0 + 7.6 * t, s * 5.4 + w * math.cos(q), 13.4 + lift + .8 - .85 * math.sin(q)))
    mesh(v, [(i * 9 + j, (i + 1) * 9 + j, (i + 1) * 9 + j + 1, i * 9 + j + 1) for i in range(n) for j in range(8)], ORANGE, smooth=True).modifiers.new('s', 'SOLIDIFY').thickness = .18
    block(57.2, 59.4, 13.9, 15.2, .5, .42, HOUSE, y=s * 5.4)
# staffs: the ensign's at the stern, the jackstaff at the bow
STERN = Vector((1.0, 0, 8.4)); BOW = Vector((LOA - 1.2, 0, sheer(LOA) + 3.0))
rod((1.0, 0, 6.6), (.3, 0, 12.2), .09, DOME, .05); rod((LOA - 1.2, 0, sheer(LOA)), BOW + Vector((0, 0, .15)), .09, DOME, .06)
rod((1.0, 0, 6.6), STERN, .1, STEEL)

# the national ensign, on its staff at the stern, as every dressed ship flies it. Made from the published proportions, stars as dots.
def ensign():
    import numpy as np
    w, h = 494, 260; px = np.ones((h, w, 4), 'f'); red, blue = lin('#b22234'), lin('#3c3b6e')
    for i in range(13): px[i * 20:(i + 1) * 20, :, :3] = red if i % 2 == 0 else (.92, .92, .9)
    px[h - 140:, :198, :3] = blue; Y, X = np.mgrid[0:h, 0:w]
    for r in range(9):
        for c in range(6 if r % 2 == 0 else 5): cx, cy = 16.5 * (2 * c + (1 if r % 2 == 0 else 2)), h - 14 * (r + 1); px[(X - cx) ** 2 + (Y - cy) ** 2 < 30, :3] = .92
    im = bpy.data.images.new('ensign', w, h, float_buffer=True); im.colorspace_settings.name = 'Linear Rec.709'; im.pixels.foreach_set(px.ravel()); m = mat('#ffffff', .85); nt = m.node_tree; t = nt.nodes.new('ShaderNodeTexImage'); t.image = im; nt.links.new(t.outputs[0], nt.nodes['Principled BSDF'].inputs['Base Color'])
    nu, nv = 30, 10; v = [(.38 - 4.2 * u / nu * .93, .5 * (u / nu) ** .8 * math.sin(7 * u / nu + .4 * w_ / nv), 11.9 - 2.2 * w_ / nv - 1.1 * (u / nu) ** 1.4) for u in range(nu + 1) for w_ in range(nv + 1)]
    o = mesh(v, [(a * (nv + 1) + b, (a + 1) * (nv + 1) + b, (a + 1) * (nv + 1) + b + 1, a * (nv + 1) + b + 1) for a in range(nu) for b in range(nv)], m, smooth=True); l = o.data.uv_layers.new()
    for x in o.data.loops: a, b = divmod(x.vertex_index, nv + 1); l.data[x.index].uv = (a / nu, 1 - b / nv)
ensign()

# MARK: the lines, each sagging a little, and the flags along them
def curve(a, b, sag, n=120): return [a.lerp(b, i / n) - Vector((0, 0, sag * 4 * (i / n) * (1 - i / n))) for i in range(n + 1)]
LINES = [curve(BOW, MASTHEAD, 1.5), curve(MASTHEAD, STERN, 2.2)]
for c in LINES:
    cu = bpy.data.curves.new('l', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = .055; sp = cu.splines.new('POLY'); sp.points.add(len(c) - 1)
    for p, q in zip(sp.points, c): p.co = (*q, 1)
    o = bpy.data.objects.new('l', cu); S.collection.objects.link(o); cu.materials.append(LINE)
path = LINES[0] + LINES[1][1:]; dist = [0]
for a, b in zip(path, path[1:]): dist.append(dist[-1] + (b - a).length)
mastAt = dist[len(LINES[0]) - 1]; total = dist[-1]
def at(s):
    for i in range(1, len(path)):
        if dist[i] >= s: return path[i - 1].lerp(path[i], (s - dist[i - 1]) / (dist[i] - dist[i - 1]))
    return path[-1]
from flags import ORDER, LETTERS, flag
ends = 1.6; N1 = round(40 * mastAt / total); HOIST = 2.75; flags = []
def spots(a, b, n): g = (b - a - 2 * ends) / n; return [a + ends + g * (i + .5) for i in range(n)]
places = spots(0, mastAt, N1) + spots(mastAt, total, 40 - N1)
def cloth(k, s, name):
    """A flag laced along the line by its hoist, hanging in a light wind from ahead."""
    p, q = at(s - HOIST / 2), at(s + HOIST / 2); ln = flag(name)[2] / 100; fly = HOIST * 1.12 * ln ** .72
    if (q - p).z > 0 and s < mastAt: p, q = q, p          # the top of the flag is its higher end
    along = q - p; down = Vector((-.26 if s < mastAt else .10, -.12, -.95)).normalized(); side = along.cross(down).normalized(); nu, nv = 26, 10; v, uv, f = [], [], []
    for i in range(nu + 1):
        u = i / nu; wave = .20 * u ** .8 * math.sin(6.0 * u + k * 1.9) + .10 * u * math.sin(12 * u + k * 3.1)
        for j in range(nv + 1):
            w = j / nv; v.append(p + along * w + down * (fly * u) + side * (wave + .06 * u * math.sin(5 * w + k)) + Vector((-.25 * u * u, 0, 0))); uv.append((u, 1 - w))
    for i in range(nu):
        for j in range(nv): a = i * (nv + 1) + j; f.append((a, a + nv + 1, a + nv + 2, a + 1))
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = .85
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(os.path.join(FLAGART, f'{name}.png')); L = nt.links.new; out = nt.nodes['Material Output']
    tr = nt.nodes.new('ShaderNodeBsdfTranslucent'); mx = nt.nodes.new('ShaderNodeMixShader'); mx.inputs[0].default_value = .35; al = nt.nodes.new('ShaderNodeMixShader'); cl = nt.nodes.new('ShaderNodeBsdfTransparent')
    L(t.outputs[0], b.inputs['Base Color']); L(t.outputs[0], tr.inputs[0]); L(b.outputs[0], mx.inputs[1]); L(tr.outputs[0], mx.inputs[2]); L(t.outputs[1], al.inputs[0]); L(cl.outputs[0], al.inputs[1]); L(mx.outputs[0], al.inputs[2]); L(al.outputs[0], out.inputs['Surface'])
    d = bpy.data.meshes.new(name); d.from_pydata(v, [], f); l = d.uv_layers.new()
    for x in d.loops: l.data[x.index].uv = uv[x.vertex_index]
    d.polygons.foreach_set('use_smooth', [True] * len(d.polygons)); d.materials.append(m); o = bpy.data.objects.new('flag', d); S.collection.objects.link(o); return o
if FLAGART: flags = [cloth(k, s, n) for k, (s, n) in enumerate(zip(places, ORDER))]
def reach(x): return sum(1 for s in places if (at(s).x > x))
print('GOALS', {'gun': reach(gx), 'masthead': N1, 'hangar': reach(40), 'stern': 40})

# MARK: water, light and camera
bpy.ops.mesh.primitive_plane_add(size=6000, location=(60, 1500, 0)); sea = bpy.context.object; m = mat('#24474f', .07); nt = m.node_tree; p = nt.nodes['Principled BSDF']; L = nt.links.new; p.inputs['IOR'].default_value = 1.33
tc = nt.nodes.new('ShaderNodeTexCoord'); last = None
for sc, st, di, r in ((.055, .55, 1.6, (1, .45, 1)), (.30, .5, .45, (1, .55, 1)), (1.3, .35, .12, (1, .7, 1))):
    mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = r; n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = sc; n.inputs['Detail'].default_value = 5; b = nt.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value = st; b.inputs['Distance'].default_value = di
    L(tc.outputs['Object'], mp.inputs[0]); L(mp.outputs[0], n.inputs['Vector']); L(n.outputs[0], b.inputs['Height'])
    if last: L(last.outputs[0], b.inputs['Normal'])
    last = b
L(last.outputs[0], p.inputs['Normal']); sea.data.materials.append(m)
# a low wooded shore far off
import random; random.seed(3); v, f = [], []; hh = 0
for i in range(400):
    x = -1700 + i * 9.5; hh = 11 + 6 * math.sin(i * .021) + 5 * math.sin(i * .057 + 1) + random.uniform(-.8, .8); v += [(x, 1500, -1), (x, 1500, max(2, hh))]
mesh(v, [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(399)], mat('#7f9488', 1))
w = bpy.data.worlds.new('w'); S.world = w; w.use_nodes = True; nt = w.node_tree; bg = nt.nodes['Background']; g = nt.nodes.new('ShaderNodeValToRGB'); tc = nt.nodes.new('ShaderNodeTexCoord'); sx = nt.nodes.new('ShaderNodeSeparateXYZ')
L = nt.links.new; L(tc.outputs['Generated'], sx.inputs[0]); L(sx.outputs[2], g.inputs[0]); L(g.outputs[0], bg.inputs[0]); e = g.color_ramp.elements; e[0].position = 0; e[0].color = (*lin('#f6ead2'), 1); e[1].position = .5; e[1].color = (*lin('#6fa5cd'), 1); q = g.color_ramp.elements.new(.14); q.color = (*lin('#bfdae6'), 1); lp = nt.nodes.new('ShaderNodeLightPath'); mr = nt.nodes.new('ShaderNodeMapRange'); mr.inputs[3].default_value = 1.0; mr.inputs[4].default_value = .5; L(lp.outputs['Is Diffuse Ray'], mr.inputs[0]); L(mr.outputs[0], bg.inputs[1])       # what lights the ship is dimmer than the sky seen
su = bpy.data.lights.new('s', 'SUN'); su.energy = 4.6; su.angle = .02; su.color = (1, .93, .82); so = bpy.data.objects.new('s', su); so.rotation_euler = Vector((-.18, .80, -.52)).to_track_quat('-Z', 'Y').to_euler(); S.collection.objects.link(so)
cd = bpy.data.cameras.new('c'); cam = bpy.data.objects.new('c', cd); S.collection.objects.link(cam); S.camera = cam; a = math.radians(35); D = 330
mid = Vector((62, 0, 17)); cam.location = mid + Vector((math.sin(a) * D, -math.cos(a) * D, 0)); cam.location.z = 11; cam.rotation_euler = (mid - cam.location).to_track_quat('-Z', 'Y').to_euler(); cd.clip_end = 9000; cd.sensor_width = 36
S.render.resolution_x, S.render.resolution_y = round(W * SCALE), round(H * SCALE); S.render.resolution_percentage = 100
def screen(q): bpy.context.view_layer.update(); c = world_to_camera_view(S, cam, q); return c.x * W, (1 - c.y) * H
# Fit: the stern and the bow land at these places in the window beside the radio.
LEFT, RIGHT, WATER = 104, 984, 575
for _ in range(12):
    x0, x1 = screen(Vector((0, 0, 7)))[0], screen(BOW)[0]; cd.lens = 60 if cd.lens == 50 else cd.lens * (RIGHT - LEFT) / (x1 - x0)
    x0, y = screen(Vector((0, 0, 7)))[0], screen(Vector((62, 0, 0)))[1]; cd.shift_x += (x0 - LEFT) / W; cd.shift_y += (WATER - y) / W
S.render.engine = 'CYCLES'; S.cycles.samples = SAMPLES; S.cycles.use_denoising = True; S.cycles.device = 'CPU'; S.view_settings.view_transform = 'Khronos PBR Neutral'; S.view_settings.exposure = -.12
S.render.image_settings.file_format = 'PNG'; S.render.image_settings.color_mode = 'RGBA'
def shoot(name): S.render.filepath = os.path.join(OUT, name + '.png'); bpy.ops.render.render(write_still=True)
if '--layers' not in sys.argv: shoot('all')
else:
    for o in flags: o.hide_render = True
    shoot('ship')
    # Flags in two turns, so none touches its neighbor and each can be cut out on its own.
    S.render.film_transparent = True
    for o in S.objects:
        if o.type in ('MESH', 'CURVE') and o not in flags: o.is_holdout = o is not sea; o.visible_camera = o is not sea
    boxes = []
    for t in (0, 1):
        for k, o in enumerate(flags): o.hide_render = k % 2 != t
        shoot(f'flags{t}')
    for o in flags:
        c = [screen(o.matrix_world @ x.co) for x in o.data.vertices]; boxes.append([min(p[0] for p in c), min(p[1] for p in c), max(p[0] for p in c), max(p[1] for p in c)])
    json.dump(boxes, open(os.path.join(OUT, 'boxes.json'), 'w'))
