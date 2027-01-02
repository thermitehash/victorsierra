"""The MH-60T Jayhawk: body, rotor and shadow for the chart, and the side view for its card. Modelled here from numbers; nothing is traced.
Usage: VS_FONTS=dir/ python jayhawk.py WORK_DIR ART_DIR [samples]      (Blender as a module: `pip install bpy numpy pillow scipy`)
Writes jayhawk-{body,rotor}-{day,night}.png, jayhawk-shadow.png, jayhawk.json and card-aircraft.png.

Chart pictures are 720 x 720 for 24 x 24 meters, seen from straight above, nose up, with the rotor mast at the exact center.
Turn the body to the heading, spin the rotor about the same center (counterclockwise from above), and put the shadow under both.
No emblem, no diagonal stripe and no service lettering (33 CFR 23.12). The number is plain.

Sizes, in the order they were looked up:
- Rotor 53 ft 8 in, blade chord 0.53 m, tail rotor 11 ft, fuselage 7 ft 9 in wide and 50 ft long, 64 ft 10 in with rotors turning:
  globalsecurity.org/military/systems/aircraft/uh-60a-specs.htm, aerospaceweb.org/aircraft/helicopter-m/sh60
- Stabilator span 14.38 ft, tail rotor cant 20 degrees, wheel tread 8.88 ft: NASA, UH-60A Engineering Simulation Program,
  ntrs.nasa.gov/api/citations/19840020737/downloads/19840020737.pdf
- Three 120 gal tanks, two to port and one to starboard, hoist above the starboard door, radar in the nose: en.wikipedia.org/wiki/MH-60T
- GUESS: outlines between those numbers, tank size (0.54 x 3.0 m), where each window sits, and the exact edges of the orange paint."""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from real import *
import numpy as np
from PIL import Image, ImageFilter
from scipy.interpolate import PchipInterpolator

WHITE, ORANGE, BLACK, GLASS = '#dedcd3', '#cf4a16', '#191b1d', '#0b141b'
SIDE, PX, SCALE, AT = 24.0, 720, .06, (3.0, -2.0, .0)                # meters across, pixels across, scene units per meter
NUMBER = os.environ.get('VS_NUMBER', '6059')                            # Ludington's. Little Creek's card, littlecreek-card-aircraft.png, was drawn with 6033
HUB = 2.77                                                          # meters above the belly
R = 8.18

# ---- painted surfaces: the color is worked out for every point of a fine mesh, so edges of paint and glass are sharp
def skin():
    m = bpy.data.materials.new('skin'); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; l = nt.links.new; p = N['Principled BSDF']
    a = N.new('ShaderNodeAttribute'); a.attribute_name = 'Col'; tc = N.new('ShaderNodeTexCoord'); n = N.new('ShaderNodeTexNoise')
    n.inputs['Scale'].default_value = 1.1; n.inputs['Detail'].default_value = 7; l(tc.outputs['Object'], n.inputs['Vector'])
    r = N.new('ShaderNodeMapRange'); r.inputs[1].default_value = .3; r.inputs[2].default_value = .7; r.inputs[3].default_value = .92; r.inputs[4].default_value = 1.05; l(n.outputs[0], r.inputs[0])
    h = N.new('ShaderNodeHueSaturation'); l(a.outputs['Color'], h.inputs['Color']); l(r.outputs[0], h.inputs['Value']); l(h.outputs[0], p.inputs['Base Color']); l(a.outputs['Alpha'], p.inputs['Roughness'])
    return m
def grid(P, cols, m, closed=True):
    """P is rows x around x 3. `cols(x, y, z)` gives color and roughness."""
    a, b = P.shape[:2]; i = np.arange(a - 1)[:, None]; j = np.arange(b if closed else b - 1)[None]; k = (j + 1) % b
    F = np.stack(np.broadcast_arrays(i * b + j, i * b + k, (i + 1) * b + k, (i + 1) * b + j), -1).reshape(-1, 4)
    d = bpy.data.meshes.new('g'); v = P.reshape(-1, 3); d.from_pydata(v.tolist(), [], F.tolist()); d.update()
    c = d.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); c.data.foreach_set('color', cols(*v.T).astype(np.float32).ravel())
    d.polygons.foreach_set('use_smooth', np.ones(len(d.polygons), bool)); return link(bpy.data.objects.new('g', d), m)
def stations(S, n=900, around=360, x0=0, z0=0):
    """Smooth body through sections (y, half width, bottom, top, squareness, [sideways shift])."""
    S = np.array([list(s) + [0] * (6 - len(s)) for s in sorted(S)], float); y = np.linspace(S[0, 0], S[-1, 0], n)
    w, lo, hi, e, sh = (PchipInterpolator(S[:, 0], S[:, k])(y)[:, None] for k in range(1, 6)); t = np.linspace(0, 2 * np.pi, around, endpoint=False)[None]
    f = lambda q: np.sign(q) * np.abs(q) ** (2 / e)
    return np.stack([x0 + sh + w * f(np.cos(t)), np.broadcast_to(y[:, None], (n, around)), z0 + (lo + hi) / 2 + (hi - lo) / 2 * f(np.sin(t))], -1)
def paint(base, *layers):
    """Layers are (mask function, color, roughness), the last on top."""
    def cols(x, y, z):
        o = np.empty((len(x), 4)); o[:, :3] = hexc(base); o[:, 3] = .5
        for f, c, r in layers: q = f(x, y, z); o[q, :3] = hexc(c); o[q, 3] = r
        return o
    return cols
def rnd(a, b, a0, a1, b0, b1, r=.08):
    """Inside a rounded rectangle."""
    qx, qy = np.abs(a - (a0 + a1) / 2) - (a1 - a0) / 2 + r, np.abs(b - (b0 + b1) / 2) - (b1 - b0) / 2 + r
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) < r

BODY = [(4.56, .06, .52, .66, 2), (4.50, .42, .38, .80, 2.2), (4.30, .69, .25, .95, 2.4), (3.9, .90, .13, 1.07, 2.6), (3.42, 1.02, .05, 1.16, 2.8), (3.22, 1.05, .03, 1.24, 2.9),
        (2.55, 1.10, 0, 1.76, 3.0), (2.25, 1.13, 0, 1.86, 3.2), (1.6, 1.18, 0, 1.90, 3.7), (.5, 1.18, 0, 1.90, 3.9), (-2.1, 1.18, 0, 1.90, 3.9), (-2.7, 1.10, .06, 1.89, 3.4), (-3.4, .84, .22, 1.82, 2.8),
        (-4.2, .56, .38, 1.70, 2.5), (-5.2, .45, .50, 1.60, 2.4), (-7.0, .37, .68, 1.50, 2.3), (-8.6, .27, .84, 1.42, 2.2), (-9.5, .13, 1.0, 1.36, 2)]
BAND, TAIL = 1.42, -7.35            # orange ahead of the first and behind the second, both cut square
def hull(x, y, z):
    ax = np.abs(x); L = []
    L.append((lambda *_: (y > BAND) | (y < TAIL), ORANGE, .5))
    L.append((lambda *_: (y > 3.2) & (ax < .60 - .10 * (y - 3.2)) & (z > .85) & (y < 4.36), BLACK, .85))                   # anti-glare deck ahead of the glass
    for s in (BAND, TAIL): L.append((lambda *_, s=s: np.abs(y - s) < .02, '#3b2a22', .7))
    seams = [2.02, -.98, -2.35, -4.6, -6.0]
    for s in seams: L.append((lambda *_, s=s: np.abs(y - s) < .013, '#77756e', .7))
    # windshield of three panes, a frame round it, roof windows over the seats
    L.append((lambda *_: (y > 2.33) & (y < 3.36) & (z > 1.13) & (ax < 1.0), BLACK, .6))
    L.append((lambda *_: (y > 2.42) & (y < 3.27) & (z > 1.13) & (ax < .90) & (np.abs(ax - .19) > .035), GLASS, .06))
    L.append((lambda *_: (z > 1.5) & rnd(ax, y, .20, .82, 1.52, 2.18, .10), BLACK, .6)); L.append((lambda *_: (z > 1.5) & rnd(ax, y, .25, .77, 1.58, 2.12, .08), '#12262a', .08))
    side = ax > .72
    def slant(d): return (z > .84 + d) & (z < 1.60 - d) & (z < 1.62 - d * 1.4 - (y - 2.45) * .62) & (y > 1.60 + d) & (y < 3.18 - d)
    L.append((lambda *_: side & slant(0) & (ax > .9), BLACK, .6)); L.append((lambda *_: side & slant(.055) & (ax > .9) & (np.abs(y - 2.42) > .03), GLASS, .06))
    L.append((lambda *_: (ax > .30) & (z < .62) & rnd(y, z, 3.42, 4.16, .10, .56, .12), GLASS, .06))                        # chin windows
    # cabin: sliding door to starboard with two windows, the same windows to port
    door = lambda a, b, c, d: rnd(y, z, a, b, c, d, .06)
    L.append((lambda *_: (x > .9) & door(-1.02, 1.02, .16, 1.70) & ~door(-.99, .99, .19, 1.67), '#5d5b55', .8))
    for a, b in ((-.80, -.12), (.10, .78)): L.append((lambda *_, a=a, b=b: side & (ax > .9) & door(a, b, .86, 1.50), BLACK, .6)); L.append((lambda *_, a=a, b=b: side & (ax > .9) & door(a + .05, b - .05, .91, 1.45), GLASS, .06))
    L.append((lambda *_: (x > .9) & (np.abs(z - 1.74) < .02) & (y > -2.2) & (y < 1.0), '#5d5b55', .7))
    L.append((lambda *_: (z < .035), '#8d8b84', .8))
    o = paint(WHITE, *[(lambda X, Y, Z, f=f: f(), c, r) for f, c, r in L])(x, y, z)
    soot = np.exp(-((ax - .72 - .10 * (y + 2.6)) / .30) ** 2) * np.clip((-2.3 - y) / .4, 0, 1) * np.clip((y + 6.6) / 3.4, 0, 1) * np.clip((z - .9) / .5, 0, 1) * .62
    o[:, :3] = o[:, :3] * (1 - soot[:, None]) + np.array(hexc('#4a443c')) * soot[:, None]; return o

def body(night=False, card=False):
    # The card lies on a dark page, so its blades are paler than the real ones.
    sk = skin(); dk = worn(BLACK, .7, 0, .08, scale=1); wh = worn(WHITE, .5, 0, .05, '#8b8371', .16, scale=1.6, bump=0); gy = worn('#6d7274', .5, .5, .1, scale=2); og = worn(ORANGE, .5, 0, .06, '#5a2a17', .15, scale=1.4, bump=0)
    met = worn('#8f9699', .35, .9, .1, scale=3); hot = worn('#2a2623', .75, .4, .2, '#5a4a3a', .3, scale=4)
    lampm = lambda c, e: mat(c, .3, emit=e if night else .25)
    def b():
        P = stations(BODY); grid(P, hull, sk)
        if night:                                                    # instruments glow a little through the windshield
            bx(0, 3.02, 1.50, 1.1, .10, .02, mat('#3a2a14', .5, emit=1.6, emcol='#ffb060'), 0)
        # radome, a dark cap low on the nose, and the camera ball under it
        rd = [(4.93, .02, .53, .57, 2), (4.90, .13, .43, .67, 2), (4.80, .25, .32, .79, 2), (4.62, .345, .24, .89, 2), (4.40, .39, .20, .94, 2), (4.15, .39, .2, .94, 2)]
        grid(stations(rd, 120, 160, x0=-.10), paint('#2b2d2f', (lambda x, y, z: y < 4.36, '#3a3a38', .8)), sk)
        cy(.36, 4.26, .13, .15, .20, gy, .02); bpy.ops.mesh.primitive_uv_sphere_add(radius=.18, location=(.36, 4.26, .0), segments=40, ring_count=20); bpy.context.object.data.materials.append(dk); bpy.ops.object.shade_smooth()
        # gearbox housing on the roof: rises behind the cockpit, runs back between the engines and down to the boom
        top = [(1.62, .28, 1.70, 1.86, 2.6), (1.35, .44, 1.70, 2.05, 2.8), (.85, .52, 1.70, 2.30, 3), (.3, .54, 1.70, 2.38, 3.2), (-1.2, .54, 1.70, 2.38, 3.2), (-2.2, .52, 1.70, 2.32, 3), (-3.1, .40, 1.65, 2.10, 2.6), (-3.9, .24, 1.55, 1.84, 2.4), (-5.0, .13, 1.45, 1.70, 2.4), (-7.4, .11, 1.36, 1.58, 2.4), (-8.4, .09, 1.3, 1.50, 2.2)]
        seams = (.62, -.55, -1.6, -2.55)
        def dog(x, y, z):
            c = paint(WHITE, (lambda x, y, z: y < TAIL, ORANGE, .5), *[(lambda x, y, z, s=s: np.abs(y - s) < .014, '#6c6a63', .8) for s in seams],
                      (lambda x, y, z: rnd(np.abs(x), y, .10, .36, 1.02, 1.30, .05) & (z > 1.9), '#2b2c2c', .9), (lambda x, y, z: rnd(np.abs(x), y, .12, .38, -2.98, -2.70, .04) & (z > 1.85), '#2b2c2c', .9), (lambda x, y, z: (np.abs(x) < .015) & (y < 1.0) & (y > .5), '#6c6a63', .8))
            return c(x, y, z)
        grid(stations(top, 700, 200), dog, sk)
        # engines, one each side, with a dark intake ahead and a pipe turned outward behind
        for s in (-1, 1):
            e = [(.34, .23, 2.02 - .20, 2.02 + .20, 2), (.28, .30, 2.02 - .28, 2.02 + .28, 2.1), (.05, .36, 1.68, 2.38, 2.3), (-.6, .39, 1.66, 2.42, 2.4), (-1.6, .39, 1.66, 2.42, 2.4), (-2.05, .34, 1.72, 2.36, 2.2), (-2.3, .28, 1.78, 2.30, 2)]
            grid(stations(e, 400, 160, x0=s * .83), paint(WHITE, (lambda x, y, z: y > .20, BLACK, .8), (lambda x, y, z: y < -2.02, '#4a4540', .6), *[(lambda x, y, z, q=q: np.abs(y - q) < .013, '#6c6a63', .8) for q in (-.35, -1.25)]), sk)
            cy(s * .83, .345, 2.02, .17, .03, mat('#050505', .9), 0, rot=(math.pi / 2, 0, 0)); cy(s * .83, .40, 2.02, .09, .20, gy, .01, r2=.02, rot=(-math.pi / 2, 0, 0))
            o = cy(s * .98, -2.50, 2.06, .27, .62, hot, .01, r2=.24, rot=(math.pi / 2, 0, s * math.radians(26))); o = cy(s * 1.117, -2.782, 2.06, .19, .02, mat('#020202', 1), 0, rot=(math.pi / 2, 0, s * math.radians(26)))
        # fin, swept back, with the tail rotor's gearbox at the top
        Z = np.linspace(0, 1, 260); t = np.linspace(0, 2 * np.pi, 120, endpoint=False); q = PchipInterpolator([0, .25, .92, 1], [[1.05, -7.55, -9.55, .20], [1.55, -8.15, -9.75, .15], [3.02, -9.42, -10.42, .12], [3.14, -9.60, -10.36, .04]])(Z)
        u = (1 - np.cos(t)) / 2; th = np.sign(np.sin(t)) * (1.485 * np.sqrt(u) - .63 * u - 1.758 * u ** 2 + 1.4215 * u ** 3 - .5075 * u ** 4) / .5
        Pf = np.stack([th[None] * q[:, 3:4], q[:, 1:2] + (q[:, 2:3] - q[:, 1:2]) * u[None], np.repeat(q[:, :1], len(t), 1)], -1)
        grid(Pf, paint(ORANGE, (lambda x, y, z: z > 3.09, WHITE, .5), (lambda x, y, z: np.abs(y - (-8.95 - (z - 1.55) * .72)) < .014, '#6b2a12', .8)), sk); bx(0, -9.98, 3.135, .10, .72, .03, og, .012)
        # stabilator, 14.38 ft across, nearly flat
        def wing(span, y0, y1, th, z):
            uu = np.linspace(-1, 1, 500); c = (1 - np.cos(t)) / 2; tip = np.sqrt(np.clip(1 - np.abs(uu) ** 40, 0, 1))[:, None]
            return np.stack([np.repeat(uu[:, None] * span / 2, len(t), 1), np.repeat((y0 + (y1 - y0) * c)[None], 500, 0) , z + np.sin(t)[None] * th * (1 - .5 * c)[None] * tip], -1)
        grid(wing(4.38, -8.86, -9.98, .075, 1.03), paint(WHITE, (lambda x, y, z: np.abs(x) > 1.62, ORANGE, .5), (lambda x, y, z: np.abs(np.abs(x) - .95) < .014, '#6c6a63', .8), (lambda x, y, z: (np.abs(y + 9.66) < .012) & (np.abs(x) > .3), '#7c7a73', .8)), sk)
        # tanks: two to port, one to starboard, on racks from the cabin wall
        T = [(-.92 + a, w, -w, w, 2) for a, w in ((1.5, .01), (1.44, .07), (1.25, .16), (.9, .235), (.45, .27), (-.45, .27), (-.95, .215), (-1.3, .12), (-1.5, .02))]
        for x in (-1.72, -2.38, 1.72):
            grid(stations(T, 300, 100, x0=x, z0=.60), paint('#bfc1bd', *[(lambda X, y, z, q=q: np.abs(y - q) < .014, '#6c6a63', .8) for q in (-.35, -1.5)]), sk)
            for a in (-.55, -1.30): bx(x, a, .90, .10, .10, .14, gy, .01)
            for r_ in (0, 90): bx(x, -2.22, .60, *((.44, .22, .018) if r_ else (.018, .22, .44)), wh, .004)
        bx(-1.78, -.92, 1.02, 1.40, .95, .11, wh, .03); bx(1.46, -.92, 1.02, .72, .95, .11, wh, .03)
        for s in (-1, 1): tube([(s * 1.16, -.92, .35), (s * 1.66, -.92, .97)], .035, gy, smooth=False)
        # hoist above the starboard door, its arm and hook
        cy(1.44, .42, 1.86, .15, .62, wh, .03, rot=(math.pi / 2, 0, 0)); cy(1.44, .76, 1.86, .13, .10, dk, .01, rot=(math.pi / 2, 0, 0)); bx(1.24, .42, 1.86, .30, .22, .16, gy, .02); bx(1.46, .34, 1.68, .10, .14, .16, dk, .02)
        tube([(1.46, .34, 1.62), (1.46, .34, 1.36)], .009, met, smooth=False); bx(1.46, .34, 1.31, .05, .05, .10, met, .01)
        # wheels: mains under the doors, the tail wheel under the boom's root
        for s in (-1, 1):
            cy(s * 1.38, 1.88, -.02, .33, .24, dk, .05, rot=(0, math.pi / 2, 0)); cy(s * 1.505, 1.88, -.02, .15, .03, wh, .005, rot=(0, math.pi / 2, 0))
            tube([(s * 1.12, 2.75, .28), (s * 1.24, 1.88, -.02)], .07, wh, smooth=False); tube([(s * 1.24, 1.88, -.02), (s * 1.17, 1.72, .95)], .065, wh, smooth=False)
        for s in (-1, 1): cy(s * .13, -4.35, -.12, .20, .12, dk, .03, rot=(0, math.pi / 2, 0))
        tube([(0, -4.35, -.12), (0, -3.95, .50)], .07, wh, smooth=False)
        # small things that make it read: pitot tubes, wipers, blade aerials, steps, swashplate and mast
        for s in (-1, 1):
            tube([(s * .55, 2.30, 1.84), (s * .55, 2.34, 2.02), (s * .55, 2.72, 2.04)], .022, dk, smooth=False); tube([(s * .25, 3.24, 1.24), (s * .55, 2.72, 1.66)], .012, dk, smooth=False)
        bx(0, -4.9, 1.80, .03, .30, .26, wh, .01); bx(.0, 1.95, 1.99, .03, .22, .18, dk, .01); cy(-.02, -6.4, 1.60, .10, .06, wh, .02); bx(0, -5.4, .30, .03, .34, .24, wh, .01)
        for s in (-1, 1): tube([(s * .46, -4.4, 1.28), (s * .60, -4.6, 1.30), (s * .55, -6.9, 1.24), (s * .38, -7.1, 1.22)], .013, met, smooth=False)
        cy(0, 0, 2.42, .34, .16, gy, .02); cy(0, 0, 2.55, .15, .40, met, .01)
        # lights: red to port, green to starboard, white on the tail, beacons on the fin and under the belly
        for x, c, e in ((-1.20, '#ff2a1a', 26), (1.20, '#19d46a', 26)): bx(x, -1.75, 1.35, .10, .16, .09, lampm(c, e), .03)
        cy(0, -10.05, 3.20, .055, .09, lampm('#ff3a22', 26), .02); bx(0, -10.44, 2.9, .07, .06, .09, lampm('#fff2d0', 26), .02)
        # tail rotor: 11 ft, on the starboard side, its shaft tipped 20 degrees up. A faint disc stands for the turning blades.
        c = math.radians(20); ax = Vector((math.cos(c), 0, math.sin(c))); O = Vector((.50, -9.93, 3.01)); fw = Vector((0, 1, 0)); up = ax.cross(fw)
        cy(*(O - ax * .24), .13, .42, og, .02, rot=(0, math.pi / 2 - c, 0)); cy(*O, .16, .10, dk, .01, rot=(0, math.pi / 2 - c, 0))
        dm = mat('#c9cdcf' if card else '#3a3d40', .7); dm.node_tree.nodes['Principled BSDF'].inputs['Alpha'].default_value = .16; bld = mat('#7d8386' if card else '#24272a', .6); tip = mat('#c9c5b8', .6)
        w = [O + (fw * math.cos(a) + up * math.sin(a)) * 1.68 for a in np.linspace(0, 2 * math.pi, 96, endpoint=False)]; mesh([tuple(p) for p in w], [tuple(range(96))], dm)
        for k in range(4):
            a = math.radians(22 + 90 * k); d = fw * math.cos(a) + up * math.sin(a); n = -fw * math.sin(a) + up * math.cos(a)
            for r0, r1, m in ((.14, 1.55, bld), (1.55, 1.675, tip)): mesh([tuple(O + d * r + n * h_ + ax * .012) for r, h_ in ((r0, -.12), (r1, -.12), (r1, .12), (r0, .12))], [(0, 1, 2, 3)], m)
        for s in (-1, 1):                                            # the plain number on the boom
            f = bpy.data.curves.new('t', 'FONT'); f.body = NUMBER; f.font = bpy.data.fonts.load(F + 'BSCBold.ttf', check_existing=True); f.size = .52; f.extrude = .004; f.align_x = f.align_y = 'CENTER'
            o = link(bpy.data.objects.new('t', f), mat('#1d2226', .6)); o.location = (s * .452, -5.72, 1.09); o.rotation_euler = (math.pi / 2, 0, s * math.pi / 2 + s * .040)
    return collect(b)

def rotor(night=False, card=False):
    """Four blades with swept tips and the hub, flat, first blade forward."""
    dk = worn('#8b9194' if card else '#34383b', .62, 0, .08, scale=1); hub = worn('#5a5f62', .45, .7, .12, scale=4); ye = mat('#c79a1e', .6); bl = worn('#1c1e20', .6)
    def b():
        for k in range(4):
            c, s = math.cos(k * math.pi / 2), math.sin(k * math.pi / 2); T = lambda P: [(x * c - y * s, x * s + y * c, z) for x, y, z in P]
            def slab(sec, m, h=.035): n = len(sec); lo = T([(x, y, HUB + .12) for x, y in sec]); hi = T([(x, y, HUB + .12 + h) for x, y in sec]); mesh(lo + hi, [tuple(range(n, 2 * n))] + [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)], m)
            # turning counterclockwise from above, so the leading edge is on the port side of a blade that points ahead
            slab([(-.14, 1.25), (.10, 1.25), (.33, 1.65), (.33, 7.55), (-.20, 7.55), (-.20, 1.65)], dk); slab([(-.20, 7.55), (.33, 7.55), (.36, 7.70), (-.195, 7.70)], ye); slab([(-.195, 7.70), (.36, 7.70), (.54, R), (.10, R)], dk)
            slab([(-.215, 1.9), (-.175, 1.9), (-.175, 7.5), (-.215, 7.5)], hub, .038)
            slab([(-.13, .25), (.13, .25), (.11, 1.32), (-.11, 1.32)], hub, .12); slab([(-.19, .72), (.19, .72), (.17, .98), (-.17, .98)], bl, .15); mesh(T([(-.24, .30, HUB + .1), (-.19, .30, HUB + .1), (-.19, 1.02, HUB + .16), (-.24, 1.02, HUB + .16)]), [(0, 1, 2, 3)], bl)
            # vibration absorber arms, between the blades
            e = math.pi / 4; c, s = math.cos(k * math.pi / 2 + e), math.sin(k * math.pi / 2 + e); slab([(-.05, 0), (.05, 0), (.04, .66), (-.04, .66)], hub, .24); bx(-s * .68, c * .68, HUB + .32, .18, .18, .10, bl, .02, rz=k * math.pi / 2 + e)
        cy(0, 0, HUB + .12, .36, .22, hub, .03); cy(0, 0, HUB + .32, .20, .20, bl, .03)
    return collect(b)

# ---- pictures
def scene(night, chart):
    reset()
    if not night:
        world((.78, .86, 1), .50)
        # The boats' lamp. Over the chart the one picture is turned to every heading, so the lamp stands a little higher there.
        light('AREA', (AT[0] - 3.2, AT[1] + 4.0, 6.6) if chart else (AT[0] + 4.6, AT[1] + 3.4, 6.4), AT, 560, '#fff2de', 1.5 if chart else 1.6)
    else: world((.09, .16, .34), .50); light('AREA', (AT[0] - 1.8, AT[1] + 2.2, 6.0), AT, 100, '#ffb878', 2.0); light('AREA', (AT[0] + 2.6, AT[1] - .4, 4.6), AT, 36, '#f0e2d0', 2.4)
def shoot(path, w, h, meters, target, view, samples, exposure=.95):
    """`view` is where the camera stands, seen from the target. `meters` is the picture's width."""
    s = bpy.context.scene
    for o in [o for o in bpy.data.objects if o.type == 'CAMERA']: bpy.data.objects.remove(o)
    cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = meters * SCALE * max(w, h) / w; o = bpy.data.objects.new('c', cam); bpy.context.collection.objects.link(o); s.camera = o
    t = Vector(AT) + Vector(target) * SCALE; v = Vector(view).normalized(); o.location = t + v * 20; o.rotation_euler = (0, 0, 0) if v.z > .999 else v.to_track_quat('Z', 'Y').to_euler()
    s.render.engine = 'CYCLES'; s.cycles.samples = samples; s.cycles.use_denoising = True; s.cycles.denoiser = 'OPENIMAGEDENOISE'; s.cycles.max_bounces = 6; s.cycles.sample_clamp_indirect = 4
    s.render.film_transparent = True; s.render.image_settings.color_mode = 'RGBA'; s.render.resolution_x, s.render.resolution_y = w, h; s.render.filepath = path; s.view_settings.view_transform = 'AgX'; s.view_settings.look = 'AgX - Punchy'; s.view_settings.exposure = exposure
    bpy.ops.render.render(write_still=True); a = np.asarray(Image.open(path).convert('RGBA')).astype(np.float32) / 255; a = a.copy(); a[..., :3] *= a[..., 3:]; return a       # premultiplied from here on
def over(a, b): return a + b * (1 - a[..., 3:])
def grade(a, night):
    """The same grade as the boats' sheets."""
    k, s = (1.12, 1.04) if night else (1.17, 1.16); al = a[..., 3:]; c = a[..., :3] / np.maximum(al, .02) * 255; l = c.mean(-1, keepdims=True); c = (l + (c - l) * s) * k; c = np.where(c > 205, 205 + 50 * (1 - np.exp(-(c - 205) / 50)), c)
    return Image.fromarray(np.clip(np.concatenate([c, np.where(al < .012, 0, al) * 255], -1), 0, 255).round().astype('u1'))
def half(a): h, w = a.shape[0] // 2, a.shape[1] // 2; return a.reshape(h, 2, w, 2, 4).mean((1, 3))
def spun(a, sweep=5.0, n=21):
    """Smear a centered picture round its center, strongest at the leading end."""
    ch = [Image.fromarray(a[..., k]) for k in range(4)]; t = np.zeros_like(a); W = 0
    for i in range(n):
        d = (i / (n - 1) - .5) * sweep; g = math.exp(-(d / (sweep * .42)) ** 2); t += g * np.stack([np.asarray(c.rotate(d, Image.BICUBIC)) for c in ch], -1); W += g
    return np.clip(t / W, 0, 1)

if __name__ == '__main__':
    work, art = sys.argv[1], sys.argv[2]; n = int(sys.argv[3]) if len(sys.argv) > 3 else 96; os.makedirs(work, exist_ok=True); only = sys.argv[4] if len(sys.argv) > 4 else ''
    up, flat = (0, 0, 1), (0, 0, 0)
    for m in ('day', 'night'):
        if only and only != m: continue
        night = m == 'night'
        scene(night, True); place_ = group(body(night), AT, 0, SCALE); b = half(shoot(f'{work}/b.png', PX * 2, PX * 2, SIDE, flat, up, n)); grade(b, night).save(f'{art}/jayhawk-body-{m}.png')
        scene(night, True); group(rotor(night), AT, 0, SCALE); r = half(spun(shoot(f'{work}/r.png', PX * 2, PX * 2, SIDE, flat, up, n))); grade(r, night).save(f'{art}/jayhawk-rotor-{m}.png')
        if m == 'day':
            # As the boats' shadow: the piece itself in black, blurred, half as strong. The turning blades leave only a faint disc.
            yy, xx = np.mgrid[0:PX, 0:PX]; d = np.hypot(xx - PX / 2 + .5, yy - PX / 2 + .5) * SIDE / PX; al = np.maximum(b[..., 3], .10 * np.clip((R - d) / .3, 0, 1)) * .5
            g = Image.fromarray((al * 255).round().astype('u1')).filter(ImageFilter.GaussianBlur(9)); z = Image.new('L', g.size, 0); Image.merge('LA', [z, g]).save(f'{art}/jayhawk-shadow.png')
    if only in ('', 'card'):
        # The card: from starboard and a little ahead, nose to the right, so the door, the hoist and the tail rotor show
        w, h, wide = 1560, 1000, 21.0; az, el = math.radians(32), math.radians(18); v = (math.cos(el) * math.cos(az), math.cos(el) * math.sin(az), math.sin(el)); at = (0, -1.3, 1.5)
        scene(False, False); group(body(card=True), AT, 0, SCALE); b = shoot(f'{work}/cb.png', w, h, wide, at, v, n); t = 0; K = 9
        scene(False, False); e = group(rotor(card=True), AT, 0, SCALE)
        for i in range(K): e.rotation_euler[2] = math.radians(-6 + (i / (K - 1) - .5) * 4.5); t = t + shoot(f'{work}/cr.png', w, h, wide, at, v, max(16, n // 4)) / K
        a = over(t, b); q = a[..., 3] > .02; y, x = np.where(q.any(1))[0], np.where(q.any(0))[0]; a = a[y[0]:y[-1] + 1, x[0]:x[-1] + 1]
        W = 520; H = round(a.shape[0] * W / a.shape[1]); a = np.stack([np.asarray(Image.fromarray(a[..., k]).resize((W, H), Image.LANCZOS)) for k in range(4)], -1); grade(np.clip(a, 0, 1), False).save(f'{art}/card-aircraft.png'); print('card', W, H)
    json.dump(dict(pixels=PX, metersPerPixel=SIDE / PX, anchorX=.5, anchorY=.5, points='up', rotorRadius=R, rotorTurns='counterclockwise', nose=4.93, tail=-11.61), open(f'{art}/jayhawk.json', 'w'), indent=1)
