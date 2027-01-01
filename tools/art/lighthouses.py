"""Render the lighthouses that stand on the charts (Blender as a module, `pip install bpy`).
Usage, then finish.py: python lighthouses.py {day|night} OUT_DIR SAMPLES [id ...]
What each tower looks like comes from the directory of lighthouses at ibiblio.org/lighthouse (pages miwl, minwl, miwu, wi, widp and va), read December 31, 2026.
Heights are drawn to rank, not to scale: a true pierhead light would be a dot beside Big Sable Point. GUESS: roofs, doors and which way each house faces."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from real import *
WHITE, RED, BLACK, BRICK, STONE, GRAY, GREEN, BROWN = '#d6d3c8', '#a5281f', '#24272a', '#93492f', '#8f8a7e', '#5a5c5e', '#2f7a55', '#6b3527'      # the Coast Pilot calls Thimble Shoal Light brown
# shape, height (1 is Big Sable Point), colors from the ground up, the lantern (none on a plain post), and the walls and roof of a dwelling beside it or a round base under it
LIGHTS = {
    # Lake Michigan
    'big-sable-light': dict(shape='round', h=1, wall=[WHITE, BLACK, WHITE], lantern=BLACK),
    'ludington-light': dict(shape='pyramid', h=.62, wall=[WHITE], lantern=BLACK),
    'little-sable-light': dict(shape='round', h=.98, wall=[BRICK], lantern=BLACK),
    'manistee-light': dict(shape='round', h=.5, wall=[WHITE], lantern=BLACK),
    'manitowoc-light': dict(shape='round', h=.5, wall=[WHITE], lantern=BLACK, base=(WHITE, WHITE)),
    'muskegon-light': dict(shape='pyramid', h=.6, wall=[RED], lantern=RED),
    'point-betsie-light': dict(shape='round', h=.48, wall=[WHITE], lantern=BLACK, house=(WHITE, RED)),
    'frankfort-light': dict(shape='pyramid', h=.68, wall=[WHITE], lantern=BLACK, base=(WHITE, WHITE)),
    'grand-haven-light': dict(shape='square', h=.42, wall=[RED], lantern=RED, house=(RED, RED)),
    'holland-light': dict(shape='square', h=.5, wall=[RED], lantern=RED, house=(RED, RED)),
    'white-river-light': dict(shape='eight', h=.45, wall=[STONE], lantern=BLACK, house=(STONE, GRAY)),
    'south-manitou-light': dict(shape='round', h=.95, wall=[WHITE], lantern=BLACK, house=(WHITE, GRAY)),
    'mission-point-light': dict(shape='square', h=.4, wall=[WHITE], lantern=BLACK, house=(WHITE, GRAY)),
    'milwaukee-light': dict(shape='square', h=.6, wall=[WHITE], lantern=BLACK, base=(WHITE, WHITE)),
    'port-washington-light': dict(shape='square', h=.62, wall=[WHITE], lantern=None, base=(WHITE, WHITE)),
    'sheboygan-light': dict(shape='round', h=.55, wall=[RED], lantern=None),
    'kewaunee-light': dict(shape='square', h=.5, wall=[WHITE], lantern=RED, house=(WHITE, RED)),
    'sturgeon-bay-light': dict(shape='round', h=.48, wall=[RED], lantern=RED, base=(RED, RED)),
    'green-bay-light': dict(shape='round', h=.6, wall=[WHITE], lantern=RED, base=(WHITE, WHITE)),
    'pentwater-north-light': dict(shape='pole', h=.42, wall=[WHITE, GREEN, WHITE], lantern=None),
    'rawley-point-light': dict(shape='frame', h=1, wall=[WHITE], lantern=WHITE),
    # Small lights that look alike share a picture. A board on a post is red and three-sided, or green and square
    'pole-red': dict(shape='pole', h=.34, wall=[WHITE, RED, WHITE], lantern=None),
    'pole-green': dict(shape='pole', h=.34, wall=[WHITE, GREEN, WHITE], lantern=None),
    'tower-red': dict(shape='round', h=.42, wall=[RED], lantern=RED),
    'post-red': dict(shape='post', h=.26, wall=[RED], lantern=None),
    'post-green': dict(shape='post', h=.26, wall=[GREEN], lantern=None),
    # Lake Superior. Marquette Harbor Light has a model of its own in render.py
    'marquette-breakwater-light': dict(shape='pole', h=.4, wall=[WHITE, RED, WHITE], lantern=None),
    'presque-isle-light': dict(shape='pole', h=.48, wall=[WHITE, RED, WHITE], lantern=None, base=(WHITE, WHITE)),
    'big-bay-point-light': dict(shape='square', h=.65, wall=[BRICK], lantern=WHITE, house=(BRICK, GRAY)),
    'granite-island-light': dict(shape='square', h=.48, wall=[STONE], lantern=BLACK, house=(STONE, GRAY)),
    'grand-island-light': dict(shape='square', h=.48, wall=[WHITE], lantern=BLACK, house=('#d8cfa4', GRAY)),
    # The mouth of Chesapeake Bay. Cape Henry Light has a model of its own in render.py
    'thimble-shoal-light': dict(shape='round', h=.45, wall=[BROWN], lantern=BLACK, base=(BROWN, BROWN)),
    'old-point-comfort-light': dict(shape='eight', h=.6, wall=[WHITE], lantern='#3d6b4f'),
}
night, out, samples = sys.argv[1] == 'night', sys.argv[2], int(sys.argv[3])
os.makedirs(out, exist_ok=True)
def paint(c): return worn(c, .7, 0, .07, '#7d7566' if c != RED else '#5a1c17', .2, scale=18)
def build(d, x, y):
    shape, H, n = d['shape'], .47 * d['h'] + .03, len(d['wall']); foot, z0 = worn('#9a968c', .85), .03
    v = dict(pyramid=4, square=4, eight=8).get(shape, 64); r0, r1 = dict(pyramid=(6.6, 3.9), square=(5.2, 4.8), eight=(5.2, 3.8), pole=(3.0, 2.7), frame=(6.6, 2.6)).get(shape, (4.9, 3.3))
    if d.get('house'):
        w, roof = paint(d['house'][0]), paint(d['house'][1]); q = lambda a, b, z: (X(x + a), Y(y + b), z)
        box(x - 17, y - 6, x - 2, y + 6, .02, .13, w, .003); z = .15
        mesh([q(-18, 7, z), q(-1, 7, z), q(-1, -7, z), q(-18, -7, z), q(-18, 0, z + .08), q(-1, 0, z + .08)], [(0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4)], roof)
    def turned(o):
        if v == 4: o.rotation_euler[2] = math.pi / 4
    if d.get('base'):
        turned(cyl(x, y, 8.6, .012, .025, foot, .003, verts=v)); turned(cyl(x, y, 7.4, .037, .10, paint(d['base'][0]), .003, verts=v)); z0 = .137; H -= .08
    elif v == 4: box(x - 6.5, y - 6.5, x + 6.5, y + 6.5, .012, .022, foot, .003)
    else: cyl(x, y, 6.4, .012, .022, foot, .003)
    if shape == 'post':
        m = worn('#b9b6ac', .7); cyl(x, y, 1.1, z0, H, m, 0); z = z0 + H; up = lambda a, b, c: (X(x + a), Y(y) + (b * math.cos(TILT) - c * math.sin(TILT)) / 100, z + (b * math.sin(TILT) + c * math.cos(TILT)) / 100)        # a board that faces the eye
        sides = [(-4.6, -3), (4.6, -3), (0, 4.6)] if d['wall'][0] == RED else [(-3.7, -3.7), (3.7, -3.7), (3.7, 3.7), (-3.7, 3.7)]
        for s, c, lift in ((1, paint(WHITE), .5), (.74, paint(d['wall'][0]), .8)): mesh([up(a * s, b * s, lift) for a, b in sides], [tuple(range(len(sides)))], c)
        at = up(0, 5.6, 0); cyl(x, y - 5.6 * math.cos(TILT) * C, 1.3, at[2] - .02, .035, mat('#e8cf8c', .4, emit=.3), .003); return round(100 * z * math.sin(TILT) + 5.6, 1)
    if shape == 'frame':
        m = paint(d['wall'][0]); at = lambda k, t: (X(x + (r0 + (r1 - r0) * t) * math.cos(k * math.pi / 2 + math.pi / 4)), Y(y + (r0 + (r1 - r0) * t) * math.sin(k * math.pi / 2 + math.pi / 4)), z0 + H * t)
        for k in range(4):
            tube([at(k, 0), at(k, 1)], .006, m, smooth=False)
            for j in range(4): tube([at(k, j / 4), at(k + 1, (j + 1) / 4)], .003, m, smooth=False); tube([at(k, j / 4), at(k + 1, j / 4)], .003, m, smooth=False)
        if d['h'] > .8: cyl(x, y, 1.5, z0, H, m, 0)
    else:
        for i, c in enumerate(d['wall']):
            a, b = r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n
            turned(cyl(x, y, a, z0 + H * i / n, H / n, paint(c), 0, verts=v, r2=b))
    z = z0 + H; glass = mat('#e8cf8c', .4, emit=.3)
    if d['lantern']:
        top = paint(d['lantern']); cyl(x, y, max(r1, 2.6) + .7, z, .014, top, 0); cyl(x, y, 2.2, z + .014, .06, glass, 0); cyl(x, y, 2.8, z + .074, .045, top, 0, r2=.4); z += .044
    else: cyl(x, y, r1 + .8, z, .012, paint(d['wall'][-1]), 0); cyl(x, y, 1.3, z + .012, .035, glass, .003); z += .03
    return round(100 * z * math.sin(TILT) , 1)        # how far above its foot the light is in the picture, in points
heights = {}
for k in sys.argv[4:] or LIGHTS:
    reset()
    bpy.ops.mesh.primitive_plane_add(size=30, location=(X(300), Y(200), .012)); bpy.context.object.is_shadow_catcher = True
    heights[k] = build(LIGHTS[k], 300, 200)
    if not night: world((.78, .86, 1), .62); light('AREA', (-1.5, 3.5, 5), (3.5, -2, 0), 560, '#fff2de', 1.3)
    else: world((.09, .16, .34), .45); light('SPOT', (1.2, 1.6, 4.2), (3.0, -2.2, 0), 700, '#ffc58a', .22, 54, 1); light('AREA', (5.6, 3.0, 4.2), (6.9, -2.2, .2), 165, '#f0e2d0', 2.4)
    s = bpy.context.scene; s.render.film_transparent = True; s.render.image_settings.color_mode = 'RGBA'; s.render.use_border = s.render.use_crop_to_border = True
    s.render.border_min_x, s.render.border_max_x = 260 / 852, 340 / 852; s.render.border_min_y, s.render.border_max_y = 1 - 240 / 393, 1 - 160 / 393
    render(f'{out}/{k}-{sys.argv[1]}.png', 852 * 3, samples, .95)
print('LAMPS', heights)
