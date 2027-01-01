"""Render the buoys that float on the charts, side by side in one sheet for each light (Blender as a module, `pip install bpy`).
Usage: python buoys.py {day|night} SAMPLES ART_DIR
One unit is one point on the chart. Each has a square of 32 points, with the middle of its waterline 16 across and 23 down, and goes on below the water so
it can rise. `Buoys.swift` has the same order and numbers. Seen from 50 degrees above the water, lower than the boats, or a can and a nun would both be dots.
What they look like: 33 CFR 62.25 to 62.43 for shapes and colors. GUESS: the proportions, by eye from the usual steel buoys, and far larger than life."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from real import *
import numpy as np
from PIL import Image
RED, GREEN, YELLOW, WHITE, ORANGE, BLUE, STEEL, BLACK = '#b3261c', '#157a4a', '#d9a514', '#dcdad0', '#d65f17', '#27539b', '#8d9193', '#1d1f21'
LIST = ['pillar-red', 'pillar-green', 'pillar-yellow', 'pillar-safe', 'pillar-red-green', 'pillar-green-red', 'nun-red', 'nun-yellow', 'nun-red-green', 'can-green', 'notice', 'notice-lit', 'mooring', 'data']
night, samples, out = sys.argv[1] == 'night', int(sys.argv[2]), sys.argv[3]
SIDE, DOWN, VIEW = 32, 23, math.radians(40)      # the camera stands this far from straight up
kept = {}
def paint(c): kept[c] = kept.get(c) or worn(c, .55, 0, .10, '#6a6458', .16, scale=.25, bump=0); return kept[c]
def ring(x, r, z, h, c, r2=None, v=48):
    bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r if r2 is None else r2, depth=h, vertices=v, location=(x, 0, z + h / 2)); o = bpy.context.object
    for f in o.data.polygons: f.use_smooth = len(f.vertices) == 4 or len(f.vertices) == 3
    b = o.modifiers.new('b', 'BEVEL'); b.width = .12; b.segments = 2; b.limit_method = 'ANGLE'; o.data.materials.append(paint(c)); return o
def ball(x, z, r, c):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=(x, 0, z), segments=32, ring_count=16); o = bpy.context.object; o.data.materials.append(paint(c))
    for f in o.data.polygons: f.use_smooth = True
def rod(a, b, r, c): tube([a, b], r, paint(c), smooth=False)
def lantern(x, z, c):
    ring(x, .75, z, .35, BLACK); ring(x, .55, z + .35, 1.2, c); ring(x, .7, z + 1.55, .3, BLACK)
def stripes(x, r, z, h, a, b, n=8, r2=None):
    r2 = r if r2 is None else r2
    for k in range(n):
        q = [k * 2 * math.pi / n + i * 2 * math.pi / n / 6 for i in range(7)]
        v = [(x + r * math.cos(t), r * math.sin(t), z) for t in q] + [(x + r2 * math.cos(t), r2 * math.sin(t), z + h) for t in q] + [(x, 0, z + h)]
        mesh(v, [(i, i + 1, i + 8, i + 7) for i in range(6)] + [(i + 7, i + 8, 14) for i in range(6)], paint(a if k % 2 else b))
def pillar(x, hull, low, high, lamp, striped=False):
    if striped: stripes(x, 4.1, -6, 8, RED, WHITE)
    else: ring(x, 4.1, -6, 8, hull)
    ring(x, 3.0, 2, .5, STEEL); H = 11
    at = lambda k, t: (x + (2.7 - 1.3 * t) * math.cos(k * math.pi / 2 + .6), (2.7 - 1.3 * t) * math.sin(k * math.pi / 2 + .6), 2.3 + H * t)
    for k in range(4):
        col = lambda t: (RED if k % 2 else WHITE) if striped else low if t < .5 else high
        for t in (0, .5): rod(at(k, t), at(k, t + .5), .30, col(t)); rod(at(k, t), at(k + 1, t + .5), .17, col(t)); rod(at(k, t + .5), at(k + 1, t + .5), .2, col(t))
    # The plates at the top of the tower are what gives it its color from far off.
    if striped: stripes(x, 1.9, 8.6, 4.4, RED, WHITE, 8, 1.6); ball(x, 17.2, 1.35, RED); rod((x, 0, 14), (x, 0, 16), .2, BLACK)
    else: ring(x, 1.95, 8.6, 4.4, high, 1.6, v=24)
    lantern(x, 13.2, lamp)
def nun(x, a, b=None):
    b = b or a; ring(x, 2.9, -6, 9.2, b); ring(x, 2.9, 3.2, 2.9, a, 2.05); ring(x, 2.05, 6.1, 2.4, b, 1.3); ring(x, 1.3, 8.5, 2.2, a, .55)
    bpy.ops.mesh.primitive_torus_add(major_radius=.55, minor_radius=.14, location=(x, 0, 11), rotation=(math.pi / 2, 0, 0)); bpy.context.object.data.materials.append(paint(STEEL))
def can(x, c):
    ring(x, 2.9, -6, 14.2, c)
    for z in (2.2, 7.7): ring(x, 3.02, z, .3, c)
    bpy.ops.mesh.primitive_torus_add(major_radius=.6, minor_radius=.15, location=(x, 0, 8.5), rotation=(math.pi / 2, 0, 0)); bpy.context.object.data.materials.append(paint(STEEL))
def notice(x, lit):
    can(x, WHITE); ring(x, 3.0, 6.6, .9, ORANGE); ring(x, 3.0, .9, .9, ORANGE)
    # An open diamond, bent round the front.
    q = [(0, 6.1), (1.5, 4.2), (0, 2.3), (-1.5, 4.2)]; p = lambda u, z: (x + 3.0 * math.sin(u / 3), -3.0 * math.cos(u / 3) - .06, z)
    for i in range(4):
        a, b = q[i], q[(i + 1) % 4]; tube([p(a[0] + (b[0] - a[0]) * t / 4, a[1] + (b[1] - a[1]) * t / 4) for t in range(5)], .3, paint(ORANGE), smooth=False)
    if lit: rod((x, 0, 8), (x, 0, 10), .35, STEEL); lantern(x, 9.8, '#f2ead2')
def make(n, x):
    if n == 'pillar-safe': return pillar(x, WHITE, RED, RED, '#f2ead2', True)
    if n.startswith('pillar'):
        c = [dict(red=RED, green=GREEN, yellow=YELLOW)[w] for w in n.split('-')[1:]]
        return pillar(x, c[0], c[-1], c[0], {RED: '#ff5a48', GREEN: '#6fe3a0', YELLOW: '#ffd75e'}[c[0]])
    if n.startswith('nun'): return nun(x, *[dict(red=RED, green=GREEN, yellow=YELLOW)[w] for w in n.split('-')[1:]])
    if n == 'can-green': return can(x, GREEN)
    if n.startswith('notice'): return notice(x, n.endswith('lit'))
    if n == 'mooring': ring(x, 3.9, -4, 7.4, WHITE); ring(x, 3.98, 1.2, 1.1, BLUE); ring(x, 1.0, 3.4, .5, STEEL); return
    ring(x, 5.2, -3, 4.6, YELLOW); ring(x, 2.3, 1.6, 2.2, YELLOW, 1.7)          # a weather buoy: a wide hull, a mast with its instruments
    for k in range(3): a = k * 2.094 + .5; rod((x + 3.4 * math.cos(a), 3.4 * math.sin(a), 1.6), (x, 0, 9.5), .22, YELLOW)
    rod((x, 0, 3), (x, 0, 12.5), .28, STEEL); rod((x - 1.9, 0, 11.6), (x + 1.9, 0, 11.6), .18, STEEL); ball(x - 1.9, 12, .5, WHITE); ring(x + 1.9, .45, 11.6, .9, BLACK); ring(x, 1.3, 7.6, 1.5, WHITE); lantern(x, 12.3, '#ffd75e')
reset(); W = SIDE * len(LIST)
for i, n in enumerate(LIST): make(n, SIDE * (i + .5))
if not night: world((.78, .86, 1), .75); light('SUN', (-40, 45, 70), (0, 0, 0), 3.4, '#fff2de', 4)
else: world((.20, .27, .42), 1.1); light('SUN', (30, 20, 60), (0, 0, 0), 1.1, '#c9d6ff', 6)
s = bpy.context.scene; cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = W; cam.clip_end = 2000; o = bpy.data.objects.new('c', cam); bpy.context.collection.objects.link(o); s.camera = o
up = Vector((0, math.cos(VIEW), math.sin(VIEW))); back = Vector((0, -math.sin(VIEW), math.cos(VIEW)))
o.location = Vector((W / 2, 0, 0)) + up * (DOWN - SIDE / 2) + back * 300; o.rotation_euler = (VIEW, 0, 0)
s.render.engine = 'CYCLES'; s.cycles.samples = samples; s.cycles.use_denoising = True; s.cycles.max_bounces = 4; s.render.film_transparent = True; s.render.image_settings.color_mode = 'RGBA'
s.render.resolution_x, s.render.resolution_y = W * 6, SIDE * 6; s.view_settings.view_transform = 'AgX'; s.view_settings.look = 'AgX - Punchy'; s.view_settings.exposure = .55
s.render.filepath = f'/tmp/buoys-{sys.argv[1]}.png'; bpy.ops.render.render(write_still=True)
im = Image.open(s.render.filepath).convert('RGBa').resize((W * 3, SIDE * 3), Image.LANCZOS).convert('RGBA'); a = np.asarray(im).astype('f4'); c = a[..., :3]
l = c.mean(-1, keepdims=True); c = np.clip((l + (c - l) * (1.12 if not night else 1.0)) * (1.08 if not night else 1), 0, 255)
Image.fromarray(np.dstack([c, a[..., 3]]).astype('u1')).quantize(256, method=Image.Quantize.FASTOCTREE).save(f'{out}/buoys-{sys.argv[1]}.png', optimize=True)
print('HIGH', round(13.55 * math.sin(VIEW), 1), 'from the water to the lantern of a tall one; flat', round(math.cos(VIEW), 3))
