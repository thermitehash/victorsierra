"""The named lighthouses, each modeled after photographs of the real one. Heather: "match lighthouses to actual pictures for better design and color match".
In points of the screen, the lamp straight above the foot at (0, 0): x east, y north, z up. They are drawn back to front, so the order of the parts matters.
SOURCE: photographs of every one of them at ibiblio.org/lighthouse (pages miwl, minwl, miwu, wi, widp and va) and on Wikimedia Commons, looked at only and not
copied, January 1, 2027. GUESS: which way each building faces, what its far side looks like, and sizes beside each other (tall ones are drawn shorter than they are)."""
import math
WHITE, RED, BLACK, GLASS, PANE, CONCRETE = '#e6e4dc', '#b5242a', '#23262a', '#dfe3d6', '#39434c', '#a19d92'
Q, O = math.pi / 4, math.pi / 8
def turned(x, y, z, r, n=28, a=0): return [(x + r * math.cos(a + i * math.tau / n), y + r * math.sin(a + i * math.tau / n), z) for i in range(n)]
def drum(b, c, r0, r1, z0, z1, n=28, a=0, top=None, x=0, y=0): b.loft(c, [turned(x, y, z0, r0, n, a), turned(x, y, z1, r1, n, a)], top)
def square(b, c, w0, w1, z0, z1, top=None, x=0, y=0): drum(b, c, w0 * 2 ** .5, w1 * 2 ** .5, z0, z1, 4, Q, top, x, y)        # half widths
def block(b, c, x0, x1, y0, y1, z0, z1, top=None): b.loft(c, [[(x, y, z) for x, y in ((x0, y0), (x0, y1), (x1, y1), (x1, y0))] for z in (z0, z1)], top)
def roof(b, c, x0, x1, y0, y1, z, rise, along='x', hip=0, over=1, wall=None):
    """A ridge running east and west ('x') or north and south ('y'). `hip` slopes the ends. `wall` is the color of the gable that faces the eye."""
    a, e, s, n = x0 - over, x1 + over, y0 - over, y1 + over; mx, my = (x0 + x1) / 2, (y0 + y1) / 2
    top = [(a + hip, my - .01), (a + hip, my + .01), (e - hip, my + .01), (e - hip, my - .01)] if along == 'x' else [(mx - .01, s + hip), (mx - .01, n - hip), (mx + .01, n - hip), (mx + .01, s + hip)]
    b.loft(c, [[(x, y, z) for x, y in ((a, s), (a, n), (e, n), (e, s))], [(x, y, z + rise) for x, y in top]])
    if wall: b.sheet(wall, [(x0, s - .02, z), (x1, s - .02, z), (mx, s - .02, z + rise * (x1 - x0) / (e - a))])
def windows(b, y, z, xs, w=1.3, h=3.4, c=PANE, k=0):
    for x in xs: b.sheet(c, [(x - w / 2, y - .03 + k * z, z), (x + w / 2, y - .03 + k * z, z), (x + w / 2, y - .03 + k * (z + h), z + h), (x - w / 2, y - .03 + k * (z + h), z + h)])
def chimney(b, x, y, z0, z1, c='#9a4a34', w=1.1): block(b, c, x - w, x + w, y - w, y + w, z0, z1)
def lantern(b, z, r, deck=BLACK, cap=BLACK, post=None, glass=GLASS, room=2.4, high=8, rail=None, knob=True, under=0):
    """A gallery with its rail, the glass with its posts, and a pointed roof with a ball on top."""
    if under: drum(b, deck, r - 1.6, r, z, z + under); z += under
    drum(b, deck, r, r, z, z + 1.3); drum(b, deck, room + .1, room + .1, z + 1.3, z + 2.6); g = z + 2.6; drum(b, glass, room, room, g, g + high - 1.3)
    for i in range(6): a = -math.pi * (i + .5) / 6; b.line(post or cap, [(room * math.cos(a), room * math.sin(a), g), (room * math.cos(a), room * math.sin(a), g + high - 1.3)], .28)
    R = [(r * .97 * math.cos(a), r * .97 * math.sin(a), z + 3.1) for a in [i * math.tau / 24 for i in range(25)]]; b.line(rail or deck, R, .3)
    for p in R[13:24:2]: b.line(rail or deck, [(p[0], p[1], z + 1.3), p], .2)
    t = g + high - 1.3; b.loft(cap, [turned(0, 0, t, room + .25, 20), turned(0, 0, t + 1.5, room * .6, 20), turned(0, 0, t + 2.8, .35, 20)])
    if knob: b.ball(cap, 0, 0, t + 3.3, .6)
    b.lamp = g + high / 2 - .6

def bigsable(b):
    """Black and white bands, and the keepers' white house with its red roof at the foot."""
    block(b, WHITE, 3, 21, -6, 5, 0, 11); roof(b, '#9c3a34', 3, 21, -6, 5, 11, 6, hip=5); chimney(b, 13, 1, 14, 21)
    drum(b, WHITE, 5, 4.5, 0, 15); drum(b, BLACK, 4.5, 4.0, 15, 31); drum(b, WHITE, 4.0, 3.5, 31, 47); [b.line('#b9b8b2', [(r * math.cos(a), r * math.sin(a), z) for a in [-math.pi * i / 10 for i in range(11)]], .2) for z, r in ((5, 4.85), (10, 4.7), (36, 3.85), (41, 3.7))]
    block(b, WHITE, 4, 10, -10, -5, 0, 9); roof(b, '#9c3a34', 4, 10, -10, -5, 9, 5, 'y', wall=WHITE); windows(b, -10, 2.5, (5.6, 8.4)); windows(b, -6, 5, (12.5, 15, 17.5, 19.8)); windows(b, -6, 1, (12.5, 17.5, 19.8), h=3)
    lantern(b, 47, 4.9, under=2)
def ludington(b):
    """A white steel pyramid on a dark concrete base shaped like a ship's bow, pointing at the lake."""
    P = lambda k, z: [(x * k, y * k, z) for x, y in ((-12, 0), (-7, 6.6), (7.5, 6.6), (7.5, -6.6), (-7, -6.6))]; b.loft('#37424f', [P(.88, 0), P(.92, 6), P(1.02, 9)], '#8f8d86'); block(b, WHITE, 2, 7, -5.6, -.5, 9, 14); block(b, WHITE, 1.6, 7.4, -6, -.3, 14, 14.8)
    square(b, WHITE, 5.2, 2.9, 9, 39); windows(b, -5.9, 12, (-2.6, .2), 1, 1, k=.07); windows(b, -5.9, 21, (-1.6, 1.6), 1, 1, k=.075); windows(b, -5.9, 31, (0,), 1, 1, k=.077); windows(b, -5.63, 9.6, (4.6,), 1.5, 3)
    square(b, WHITE, 3.6, 3.6, 39, 40); lantern(b, 40, 3.9, room=2.3); b.line(BLACK, [(1.6, -2.1, 41), (1.6, -2.1, 50)], .9)
def littlesable(b):
    """Natural brick, alone on the sand."""
    drum(b, '#8f8a7e', 5.5, 5.5, 0, 1.5); drum(b, '#a9583a', 4.9, 3.4, 1.5, 49); windows(b, -4.6, 20, (0,), 1, 2.6, k=.03); windows(b, -4.6, 35, (0,), 1, 2.6, k=.03); drum(b, '#b56446', 3.4, 4.2, 45.5, 48); lantern(b, 48, 4.9, under=1.6)
def manistee(b):
    drum(b, CONCRETE, 6.3, 6.3, 0, 1.5); drum(b, WHITE, 4.7, 4.1, 1.5, 28); [b.line('#bcbbb5', [(r * math.cos(a), r * math.sin(a), z) for a in [-math.pi * i / 10 for i in range(11)]], .22) for z, r in ((8, 4.6), (14, 4.45), (20, 4.3))]; windows(b, -4.6, 9, (-.8,), 1, 1); windows(b, -4.3, 22, (.9,), 1, 1); lantern(b, 28, 5.2, under=1.4)
def manitowoc(b):
    """White blocks set one on the other, a black roof over the door, and a short round tower."""
    block(b, '#cfc9ba', -9, 10, -8.5, 8.5, 0, 6); block(b, WHITE, -7.5, 7.5, -6.5, 7, 6, 18); block(b, WHITE, -8.8, -7, -5, 5, 6, 15); drum(b, WHITE, 3.9, 3.9, 18, 27); R = [(-7.2, -6.3), (7.2, -6.3), (7.2, 6.7), (-7.2, 6.7), (-7.2, -6.3)]; b.line(BLACK, [(x, y, 20.5) for x, y in R], .3)
    block(b, WHITE, -5, 6, -9, -6.5, 6, 13); roof(b, '#2f3336', -5, 6, -9, -4, 13, 2.5, hip=3); windows(b, -9, 6.4, (.5, 2), 1.3, 5); windows(b, -6.5, 15.5, (-5.5, -2, 2, 5.5), 1.2, 2); lantern(b, 27, 4.4, room=2.5)
def muskegon(b):
    """A slim red pyramid standing on a red machinery room."""
    block(b, CONCRETE, -8.5, 8.5, -8, 8, 0, 2); square(b, '#a92430', 6, 6, 2, 12); windows(b, -6, 4, (3.4,), 1.4, 5, '#5c1219'); square(b, '#a92430', 4.1, 2.2, 12, 42); windows(b, -4.9, 20, (0,), 1, 1.6, k=.063); windows(b, -4.9, 31, (0,), 1, 1.6, k=.063); lantern(b, 42, 3.9, '#a92430', '#a92430', room=2)
def pointbetsie(b):
    """A stout white tower and a white house with a red roof that bends partway down."""
    X0, X1 = 3, 23; block(b, WHITE, X0, X1, -6, 7, 0, 9); R = '#9a3b34'; b.loft(R, [[(x, y, 9) for x, y in ((X0 - .6, -7), (X0 - .6, 8), (X1 + .6, 8), (X1 + .6, -7))], [(x, y, 16) for x, y in ((X0 - .6, -4), (X0 - .6, 5), (X1 + .6, 5), (X1 + .6, -4))], [(x, y, 20) for x, y in ((X0 - .6, .4), (X0 - .6, .6), (X1 + .6, .6), (X1 + .6, .4))]])
    for x in (10, 16): block(b, '#4c6a5c', x - 1.9, x + 1.9, -6.6, -4, 10, 14.5); roof(b, R, x - 1.9, x + 1.9, -6.6, -3.5, 14.5, 1.4, hip=.8, over=.5); windows(b, -6.6, 10.8, (x - .9, x + .9), 1.2, 3)
    chimney(b, 13, 1, 18, 25); chimney(b, 20, 1, 18, 25); windows(b, -6, 2.5, (8, 12, 16, 20), 1.5, 4, '#3c5a4c'); drum(b, WHITE, 4.9, 4.4, 0, 23); [windows(b, -4.75, z, (x,), 1.1, 2.8) for z, x in ((4, 1), (11, 1), (17, 1))]; lantern(b, 23, 5, room=2.8)
def frankfort(b):
    """A tall white steel pyramid, its two lowest floors straight-sided, with rust showing at the seams."""
    block(b, '#5d5b55', -9, 9, -7.5, 7.5, 0, 3); square(b, WHITE, 5.1, 5, 3, 16); windows(b, -5.1, 5, (-3, .4, 3), 1.2, 2.6); windows(b, -5.05, 11, (-3, .4, 3), 1.2, 2.6); b.line('#b79a7c', [(-5, -5, 16), (5, -5, 16)], .4); square(b, WHITE, 4.8, 3.1, 16, 41); windows(b, -5.9, 22, (0,), 1, 1.2, k=.065); windows(b, -5.9, 33, (0,), 1, 1.2, k=.065); b.line('#c4a98a', [(3.6, -4.55, 20), (3.2, -3.9, 30)], .35)
    square(b, '#d2d0c8', 4.1, 4.1, 41, 42.4); R = [(-4, -4), (4, -4), (4, 4), (-4, 4), (-4, -4)]; b.line('#6a6d6e', [(x, y, 45) for x, y in R], .3); lantern(b, 42, 3.3, '#d2d0c8', BLACK, room=2.3, post=BLACK)
def grandhaven(b):
    """The red fog signal house with a gray metal roof, on a white concrete base with a prow."""
    P = lambda k, z: [(x, y * k, z) for x, y in ((-10 - 2 * (k - 1), 0), (-6, 7.4), (21, 7.4), (21, -7.4), (-6, -7.4))]; b.loft('#d5d6d2', [P(1.05, 0), P(1, 8)], '#8f928f'); windows(b, -7.5, 3, (-1, 4, 9), 1.5, 1.5); windows(b, -7.6, .6, (14,), 3.4, 6, '#2b4660')
    b.line('#4a4f52', [(-9.5, 0, 11), (-5.8, -7, 11), (20.6, -7, 11)], .3); block(b, RED, -3.4, 19, -5.4, 5.4, 8, 20); roof(b, '#a5aea8', -1, 19, -5.4, 5.4, 20, 9, over=1); [b.line('#8b948f', [(x, -6.3, 20.2), (x, 0, 29.1)], .25) for x in range(2, 20, 3)]; windows(b, -5.4, 11.5, (0, 7, 11.5, 16), 1.5, 4, '#243b50')
    square(b, RED, 3.5, 3.5, 19, 27); drum(b, RED, 2.9, 2.9, 27, 29.5); lantern(b, 29.5, 3.8, RED, RED, room=2.5)
def holland(b):
    """Big Red: a red house with twin gables toward the channel and a square red tower rising through its roof."""
    R, G = '#b92f2c', '#686a66'; block(b, CONCRETE, -9.5, 14, -7.5, 8, 0, 1.5); block(b, R, -8, 12.5, -6, 6.5, 1.5, 17); roof(b, G, -8, 12.5, -6, 6.5, 17, 7.5, hip=3.5); square(b, R, 3.4, 3.4, 20, 37); windows(b, -3.4, 30, (0,), 1.3, 2)
    for x0, x1 in ((-8, -.5), (5, 12.5)): roof(b, G, x0, x1, -6, 3, 17, 6, 'y', over=.7, wall=R); windows(b, -6.75, 17.2, ((x0 + x1) / 2,), 2.2, 2.8)
    windows(b, -6, 11.5, (-4, -.5, 3, 6.5), 1.1, 1.3); windows(b, -6, 2, (10,), 1.8, 5, '#7c1c1c'); square(b, R, 4, 4, 37, 38); lantern(b, 38, 4, R, R, room=2.5); b.line('#3c3f42', [(6, 2, 22), (6, 2, 40)], .55)
def whiteriver(b):
    """Yellow-gray stone and brick under an orange-red roof."""
    W, K, R = '#c9b184', '#8f7f5f', '#b0542f'; block(b, K, 3, 20, -5.5, 6, 0, 10); roof(b, R, 3, 20, -5.5, 6, 10, 8.5); chimney(b, 16, .5, 16, 24, '#a98a6a'); block(b, W, 13, 20, -9, -5.5, 0, 9); roof(b, R, 13, 20, -9, -1, 9, 6.5, 'y', wall=W); windows(b, -5.5, 2.5, (6.5, 10), 1.5, 4.2); windows(b, -9, 2.2, (15, 18), 1.4, 4)
    drum(b, W, 5.2, 4.4, 0, 10, 8, O); drum(b, W, 4.2, 3.8, 10, 24, 8, O); windows(b, -4.7, 3, (0,), 1.3, 3.6); windows(b, -3.8, 14, (0,), 1.1, 2.6); lantern(b, 24, 4.9, under=1.2)
def southmanitou(b):
    """A tall white tower, a low white passage, and the empty keepers' house in cream brick."""
    C, R = '#d3c49b', '#7f8280'; block(b, C, 14, 26, -5, 8, 0, 11); roof(b, R, 14, 26, -5, 8, 11, 6); chimney(b, 23, 1.5, 15, 20, '#c9b070'); block(b, WHITE, 3, 14, -2, 2, 0, 7); roof(b, R, 3, 14, -2, 2, 7, 1.8, over=.3); windows(b, -5, 2, (16.5, 20, 23.5), 1.5, 3, '#b4a578'); windows(b, -5, 7, (16.5, 20, 23.5), 1.5, 2.6, '#b4a578')
    drum(b, WHITE, 5, 3.4, 0, 46); windows(b, -4.9, 5, (1,), 1, 2.6, k=.03); windows(b, -4.9, 24, (0,), 1, 2.4, k=.033); drum(b, WHITE, 3.4, 4, 43.5, 46); lantern(b, 46, 4.9, under=1.8)
def missionpoint(b):
    """A white clapboard house with a gray roof, and a small square tower standing on its front."""
    R = '#87877d'; block(b, '#8a5a48', -5, 19, -6, 6, 0, 1); block(b, WHITE, -4.6, 15, -5.6, 5.6, 1, 11); block(b, WHITE, 15, 19, -4, 4, 1, 8); roof(b, R, 15, 19, -4, 4, 8, 1.5, over=.3); roof(b, R, -4.6, 15, -5.6, 5.6, 11, 9); chimney(b, 11, 1, 17, 25, '#a8553c'); windows(b, -5.6, 4, (2, 7.5, 12), 1.4, 4, PANE); [windows(b, -5.6, 4, (x - 1.3, x + 1.3), .8, 4, '#3f5348') for x in (2, 7.5, 12)]
    block(b, WHITE, -8, -4.6, -2.6, 2.6, 1, 7); roof(b, R, -8, -4.6, -2.6, 2.6, 7, 2.6, over=.4); square(b, WHITE, 3, 2.9, 12, 24); windows(b, -3, 17.5, (0,), 1.3, 2.4); square(b, WHITE, 4.2, 4.2, 24, 25); lantern(b, 25, 4.2, WHITE, BLACK, room=2.5, rail=BLACK)
def milwaukee(b):
    """Weathered white steel in square steps on a brown concrete pier."""
    W = '#d9d6cb'; block(b, '#85745f', -14, 15, -9, 9, 0, 6); windows(b, -9, 2, (-10, -6, -2, 2, 6, 10), 1.3, 2); b.line('#6d6a62', [(-13.6, -8.6, 9), (14.6, -8.6, 9)], .3); block(b, W, 3, 12, -5.5, 6, 6, 21); block(b, W, -9, -3, -4, 5, 6, 20); block(b, W, 3, 12, -5.5, 6, 21, 22, '#bdb9ad'); square(b, W, 4.2, 4, 6, 33); square(b, W, 4.4, 4.4, 33, 34.4)
    for x in (-2, 0, 2): b.line('#aaa698', [(x, -4.25, 18), (x, -4.1, 33)], .35)
    windows(b, -4.2, 27, (-1, 1), 1, 3.5); windows(b, -5.5, 15, (7.5,), 1.2, 2.5); windows(b, -4, 13, (-6,), 1.2, 2.5); lantern(b, 34, 3.5, '#3a3d3f', '#3a3d3f', room=2.2)
def portwashington(b):
    """White and square with cut corners, flaring at the foot, on a sand-colored base with arches. It has no lantern any more, only a rail."""
    block(b, '#c4ae80', -7.5, 7.5, -7.5, 7.5, 0, 8); b.loft('#4b4435', [[(4.3 * math.cos(a), -7.55, 5.4 * max(math.sin(a), 0)) for a in [i * math.pi / 10 for i in range(11)]]]); b.line('#b6a173', [(-7.3, -7.3, 10.5), (7.3, -7.3, 10.5)], .35)
    o = lambda w, z, c: [(x * w, y * w, z) for x, y in ((-1, -1 + c), (-1, 1 - c), (-1 + c, 1), (1 - c, 1), (1, 1 - c), (1, -1 + c), (1 - c, -1), (-1 + c, -1))]; b.loft(WHITE, [o(6, 8, .35), o(5.8, 15, .35), o(3.3, 21, .35), o(2.9, 42, .35)]); windows(b, -6, 10.5, (-2, 2), 1.1, 1.1); windows(b, -4.6, 17.5, (0,), 1.3, 1.3); windows(b, -3.05, 31, (0,), 1.1, 1.1)
    b.loft(WHITE, [o(3.5, 42, .35), o(3.5, 43.2, .35)]); [b.line(WHITE, [(x * 3.3, y * 3.3, z) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))], .3) for z in (45, 47)]; [b.line(WHITE, [(x, y, 43), (x, y, 47)], .3) for x in (-3.3, 3.3) for y in (-3.3, 3.3)]; drum(b, GLASS, .9, .9, 43.2, 46.5); b.lamp = 46
def sheboygan(b):
    """Red iron rings on a concrete block. Its lantern is gone: a rail and a small lamp on a post."""
    R = '#b73a33'; block(b, '#827c70', -7, 11, -7, 7, 0, 5); drum(b, R, 4.9, 4.4, 5, 32); [b.line('#8d2a26', [(r * math.cos(a), r * math.sin(a), z) for a in [-math.pi * i / 10 for i in range(11)]], .3) for z, r in ((10.5, 4.85), (16, 4.75), (21.5, 4.65), (27, 4.55))]; windows(b, -4.7, 17, (-.6,), 1, 1); drum(b, '#6d4038', 5.3, 5.3, 32, 33.2)
    P = [(5.2 * math.cos(a), 5.2 * math.sin(a), 36) for a in [i * math.tau / 20 for i in range(21)]]; b.line('#6d4038', P, .35); [b.line('#6d4038', [(x, y, 33.2), (x, y, z)], .3) for x, y, z in P[::3]]; b.line('#8b8d8c', [(-2, 1, 33), (-2, 1, 43)], .35); b.line('#8b8d8c', [(-3.2, 1, 42), (-.8, 1, 42)], .35); drum(b, GLASS, 1.1, 1.1, 33.2, 37); b.lamp = 36
def kewaunee(b):
    """A white house with a bright red roof of many gables, and a square white tower at its end."""
    R = '#a8242c'; block(b, CONCRETE, -7, 20, -8, 8, 0, 1.5); block(b, '#7f968c', -4.5, 17, -6, 6, 1.5, 5); block(b, WHITE, -4.5, 17, -6, 6, 5, 16); roof(b, R, -4.5, 17, -6, 6, 16, 8)
    square(b, WHITE, 3.2, 3.1, 16, 33); windows(b, -3.2, 28, (0,), 1.2, 2.2)
    for x0, x1 in ((-4.5, 1.8), (10.5, 17)): roof(b, R, x0, x1, -6, 2, 16, 6.2, 'y', over=.6, wall=WHITE); windows(b, -6.65, 15.6, ((x0 + x1) / 2 - .8, (x0 + x1) / 2 + .8), 1.2, 3)
    block(b, WHITE, 5.2, 7.2, -5.4, -2, 17, 20.5); roof(b, R, 5.2, 7.2, -5.4, -1, 20.5, 1.6, 'y', over=.4, wall=WHITE); windows(b, -5.4, 17.6, (6.2,), 1, 2.4); windows(b, -6, 8.5, (3.5, 5.8, 8.1, 10.4), 1, 2.4); square(b, WHITE, 3.9, 3.9, 33, 34); lantern(b, 34, 3.9, WHITE, R, room=2.3, rail='#3a3d3f')
def algoma(b):
    """Red iron, wide at the foot and slimmer above."""
    drum(b, CONCRETE, 6.3, 6.3, 0, 1.5); drum(b, RED, 4.7, 4.5, 1.5, 17); drum(b, '#8f1c22', 5.1, 5.1, 17, 18); drum(b, RED, 3.5, 3.2, 18, 32); windows(b, -3.5, 23, (0,), 1, 1.8); lantern(b, 32, 4.2, RED, RED, room=2.3)
def sturgeonbay(b):
    """All red: a square house under a tall pointed roof, with a round tower coming out of it."""
    R, D = '#ae2327', '#b8403d'; block(b, '#958d7f', -12, 12, -10, 10, 0, 2.5); block(b, R, -9.5, 9.5, -7.5, 8, 2.5, 15); roof(b, D, -9.5, 9.5, -7.5, 8, 15, 12, hip=8); windows(b, -7.5, 9.5, (-1, 1.5, 4, 6.5), 1.2, 2, '#9fb4bd'); block(b, R, -8, -4.4, -6, -1, 15, 22); roof(b, D, -8, -4.4, -6, -1, 22, 2, hip=1.5, over=.5); drum(b, R, .6, .6, 23, 27, x=-6.2, y=-3.5)
    drum(b, R, 3, 3, 19, 32); lantern(b, 32, 4.3, R, R, room=2.5); b.line(R, [(-3.2, 1.5, 26), (-3.2, 1.5, 35)], .8)
def greenbay(b):
    """A great round iron caisson out in the bay, with a white drum and a slim white tower."""
    drum(b, '#5f6a70', 13.5, 13.5, 0, 3); drum(b, '#8f9aa0', 13.3, 13.3, 3, 11, top='#a4a8a6'); P = [(13 * math.cos(a), 13 * math.sin(a), 13.5) for a in [i * math.tau / 28 for i in range(29)]]; b.line('#7b868b', P, .35); drum(b, WHITE, 7, 6.8, 11, 19); drum(b, '#d3d4d0', 7.3, 7.3, 19, 20); windows(b, -6.9, 13, (0,), 1.5, 4); drum(b, WHITE, 3.4, 2.7, 20, 44); windows(b, -3.1, 27, (0,), .9, 1); windows(b, -2.9, 36, (0,), .9, 1)
    lantern(b, 44, 3.2, '#55606a', '#55606a', room=2.1); b.line('#8b8d8c', [(0, 0, 54), (0, 0, 62)], .35); b.line('#7a4a42', [(10, -6, 11), (10, -6, 20)], .4)
def pentwatersouth(b):
    """A red skeleton tower on four stout legs, its board a red triangle."""
    R = '#b8302d'; at = lambda i, t: ((5.6 - 3.5 * t) * math.cos(i * math.pi / 2 + Q), (5.6 - 3.5 * t) * math.sin(i * math.pi / 2 + Q), 6 + 26 * t); [drum(b, R, 1.5, 1.4, 0, 9, 14, x=at(i, 0)[0], y=at(i, 0)[1]) for i in (0, 1, 2, 3)]
    for i in (0, 1, 2, 3): b.line(R, [at(i, 0), at(i, 1)], .8); [(b.line(R, [at(i, j / 5), at(i + 1, (j + 1) / 5)], .35), b.line(R, [at(i + 1, j / 5), at(i, (j + 1) / 5)], .35), b.line(R, [at(i, j / 5), at(i + 1, j / 5)], .4)) for j in range(5)]
    drum(b, R, .6, .6, 6, 32, 10)
    b.sheet(R, [(*at(2, .2)[:2], 11), (*at(3, .2)[:2], 11), (*at(3, .42)[:2], 17), (*at(2, .42)[:2], 17)]); square(b, '#4b4f52', 2.9, 2.9, 32, 33); b.line('#4b4f52', [(-2.8, -2.8, 35.5), (2.8, -2.8, 35.5)], .3); b.sheet('#e0603a', [(-2.3, -2.95, 33.2), (2.3, -2.95, 33.2), (0, -2.95, 39)]); drum(b, GLASS, .9, .9, 33, 40); b.lamp = 39
def rawleypoint(b):
    """A tall white iron tower with a stair tube inside eight legs, and the big white house with its red roof and round corner."""
    W, R = WHITE, '#9a3230'; block(b, W, 3.5, 24, -3.5, 8, 0, 12); roof(b, R, 3.5, 24, -3.5, 8, 12, 8, hip=3); chimney(b, 21, 2, 17, 24); at = lambda i, t: ((6.6 - 3.9 * t) * math.cos(i * Q + O), (6.6 - 3.9 * t) * math.sin(i * Q + O), 42 * t)
    back, front = (1, 0, 2, 3), (7, 4, 6, 5)
    for i in back: b.line(W, [at(i, 0), at(i, 1)], .55)
    drum(b, W, 1.6, 1.6, 0, 42)
    for i in front: b.line(W, [at(i, 0), at(i, 1)], .6)
    for j in range(1, 5): b.line(W, [at(i, j / 5) for i in range(3, 9)], .35); [b.line(W, [at(i, (j - 1) / 5), at(i + 1, j / 5)], .22) for i in range(4, 8)]
    for x in (11, 17): block(b, R, x - 2, x + 2, -3.3, 0, 13, 17); windows(b, -3.3, 13.8, (x - 1, x + 1), 1.2, 2.4)
    windows(b, -3.5, 7, (11, 14, 17, 20.5), 1.2, 3); windows(b, -3.5, 1.5, (11, 14, 17, 20.5), 1.2, 3); drum(b, W, 3.1, 3.1, 0, 15, x=7, y=-4); windows(b, -7.1, 7, (7,), 1.2, 3); b.loft(R, [turned(7, -4, 15, 3.7), turned(7, -4, 21, .1)])
    drum(b, W, 3.6, 3.6, 42, 43); drum(b, W, 2.3, 2.3, 43, 47); drum(b, W, 3.2, 3.2, 47, 48); drum(b, W, 2, 2, 48, 50); lantern(b, 49, 2.9, W, '#b0282c', room=2, post='#3a3d3f')
def presqueisle(b):
    """White with a red band, on a white block and a brown concrete pier."""
    block(b, '#8b7355', -11, 11, -8, 8, 0, 3.5); block(b, WHITE, -8.5, 8.5, -6, 6, 3.5, 15); windows(b, -6, 6, (5,), 2, 5, '#cfcdc4'); drum(b, WHITE, 3.9, 3.8, 15, 22); drum(b, '#b02a30', 3.95, 3.85, 22, 31); drum(b, WHITE, 3.5, 3.3, 31, 38); [b.ball('#b02a30', x, -4, 15.6, .7) for x in (-5, 5)]; windows(b, -3.9, 18, (0,), 1, 1); windows(b, -3.9, 26, (0,), 1, 1); windows(b, -3.5, 33.5, (0,), 1, 1)
    P = [(3.3 * math.cos(a), 3.3 * math.sin(a), 41) for a in [i * math.tau / 16 for i in range(17)]]; b.line('#c9c9c4', P, .3); [b.line('#c9c9c4', [(x, y, 38), (x, y, z)], .25) for x, y, z in P[::2]]; drum(b, GLASS, 1, 1, 38, 41.5); b.lamp = 41
def bigbaypoint(b):
    """Red brick, with a white lantern room under a red roof, and a tall two-family house."""
    K, R = '#98402f', '#70747a'; block(b, K, -20, -2, -6, 7, 0, 17); roof(b, R, -20, -2, -6, 7, 17, 8); chimney(b, -15, 1, 21, 29, '#8d3a2b'); roof(b, R, -16, -8, -6.2, 3, 17, 7.5, 'y', over=.7, wall=K); [windows(b, -6, z, (-18, -13.5, -10.5, -5.5), 1.4, 3.4, '#cfd6d8') for z in (3, 10.5)]
    square(b, '#a04634', 4, 3.9, 0, 34); windows(b, -4, 8, (0,), 1.3, 3, '#cfd6d8'); windows(b, -4, 20, (0,), 1.3, 3, '#cfd6d8'); square(b, '#a04634', 4.5, 4.7, 32, 35); square(b, '#33424f', 4.9, 4.9, 35, 35.8); b.line('#33424f', [(x * 4.7, y * 4.7, 38.5) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))], .3); drum(b, WHITE, 2.9, 2.9, 35.8, 41, 10); windows(b, -2.85, 37, (0,), .9, 2); lantern(b, 41, 3.5, '#33424f', '#b0262c', room=2.3)
def graniteisland(b):
    """Rough brown and gray stone under a gray roof."""
    K, R = '#a08a6c', '#8c8e8e'; block(b, '#7d6c56', -17, 5, -7.5, 8, 0, 1.5); block(b, K, -16, 2, -6, 6.5, 1.5, 13); roof(b, R, -16, 2, -6, 6.5, 13, 8); chimney(b, -12, .2, 18, 25, '#a55a42'); [windows(b, -6, z, (-13, -8.5, -5), 1.3, 3.2, PANE) for z in (3.5,)]; [windows(b, -6, 3, (x - 1, x + 1), .5, 4, '#d8d2c2') for x in (-13, -8.5, -5)]
    import random; r = random.Random(3); [b.line('#7f6b52' if i % 2 else '#bba887', [(x, -6.03, z), (x + 1.1, -6.03, z)], .45) for i, (x, z) in enumerate((r.uniform(-15.6, .6), r.uniform(2, 12.5)) for _ in range(34))]
    square(b, K, 3.6, 3.5, 1.5, 28); [b.line('#7f6b52' if i % 2 else '#bba887', [(x, -3.62, z), (x + 1, -3.62, z)], .45) for i, (x, z) in enumerate((r.uniform(-3.2, 2.2), r.uniform(3, 27)) for _ in range(26))]; windows(b, -3.6, 9, (0,), 1.2, 3); windows(b, -3.6, 19, (0,), 1.2, 3); square(b, '#55504a', 4.1, 4.1, 28, 29); lantern(b, 29, 4, '#4b2f2c', '#4b2f2c', room=2.4)
def grandisland(b):
    """Bare boards weathered brown-gray, under an old shingle roof. Nobody has painted it in a century."""
    K, D, R = '#85766b', '#6c5f56', '#8c8173'; block(b, '#7d4f46', -5.6, 5.6, -5, 12, 0, 2.5); block(b, K, -5.3, 5.3, -4.5, 12, 2.5, 12); roof(b, R, -5.3, 5.3, -4.5, 12, 12, 7, 'y', over=.8, wall=K); windows(b, -4.53, 5, (-3.9, 3.9), 1.5, 4, '#33241f')
    block(b, K, -2.6, 2.6, -6.5, -1.5, 2.5, 31); [b.line(D, [(x, -6.53, 3), (x, -6.53, 31)], .15) for x in (-1.6, -.5, .6, 1.7)]; windows(b, -6.55, 2.6, (0,), 1.5, 5, '#33241f'); [windows(b, -6.55, z, (0,), 1.5, 3.4, '#33241f') for z in (12, 20)]
    block(b, D, -3.6, 3.6, -7.5, -.5, 31, 32.2); M = type(b)(); lantern(M, 32.2, 3.3, '#8a7c70', '#77746f', room=2.3); b.parts += [moved(p, 0, -4) for p in M.parts]; b.lamp = M.lamp
    b.parts = [moved(p, 0, 4) for p in b.parts]
def moved(p, x, y):
    g = p['g']; m = lambda v: [round(v[0] + x, 3), round(v[1] + y, 3), v[2]]
    return {**p, 'g': m(g) if p['k'] == 'ball' else [[m(v) for v in q] for q in g] if p['k'] == 'loft' else [m(v) for v in g]}
def thimbleshoal(b):
    """A rusty iron caisson flaring out to a gallery, and a round iron house with a small lantern on top."""
    K, D = '#8e4b35', '#6f3626'; b.loft(D, [turned(0, 0, 0, 7.6), turned(0, 0, 9, 7.8), turned(0, 0, 13, 9.8)], '#7c5243'); P = [(9.6 * math.cos(a), 9.6 * math.sin(a), 17) for a in [i * math.tau / 28 for i in range(29)]]; b.line('#9a7264', P[:15], .35)
    b.loft(K, [turned(0, 0, 13, 6.8), turned(0, 0, 32, 6)], '#85503d'); b.line('#b27a62', [(6.5 * math.cos(a), 6.5 * math.sin(a), 20) for a in [-math.pi * i / 12 for i in range(13)]], .3); windows(b, -6.7, 14, (-2.5,), 1.7, 4.2, '#2c2a2b'); windows(b, -6.4, 22.5, (-2.4, 2.4), 1.3, 1.3, k=-0); windows(b, -6.2, 27, (-2.4, 2.4), 1.3, 1.3)
    b.line('#9a7264', P[14:], .35); [b.line('#9a7264', [(x, y, 13), (x, y, z)], .25) for x, y, z in P[14::2]]; drum(b, K, 6.6, 6.6, 32, 33); T = [(6.4 * math.cos(a), 6.4 * math.sin(a), 35.5) for a in [i * math.tau / 24 for i in range(25)]]; b.line('#5a3a30', T, .3); [b.line('#5a3a30', [(x, y, 33), (x, y, z)], .2) for x, y, z in T[13::2]]; lantern(b, 32.5, 2.6, '#8a8175', '#9b948a', room=2, high=4.5); b.line('#7d7f7e', [(-3.5, 2, 33), (-3.5, 2, 44)], .35)
def oldpointcomfort(b):
    """White stone with eight sides, a green gallery and a red lantern."""
    G = '#3fae90'; drum(b, '#3d5a34', 7.6, 7, 0, 2, 20); drum(b, WHITE, 5.4, 3.7, 1, 36, 8, O); windows(b, -4.8, 7, (.3,), 1.4, 3.6, '#2f7f6c'); windows(b, -4.25, 20, (.3,), 1.4, 3.4, '#2f7f6c'); drum(b, WHITE, 3.9, 4.5, 34.5, 36.5, 8, O); drum(b, G, 4.7, 4.7, 36.5, 37.8, 20); drum(b, G, 2.9, 2.9, 37.8, 39, 20); M = type(b)(); lantern(M, 36.5, 4.7, G, '#9d2229', room=2.5, glass='#b9898a'); b.parts += M.parts; b.lamp = M.lamp
def capehenry(b):
    """Cape Henry Light: eight sides, the upper and lower half of each black and white by turns, standing on a black iron foot."""
    drum(b, CONCRETE, 7.4, 7.4, 0, 1.2, 8, O); drum(b, '#2e3134', 6.6, 5.4, 1.2, 6, 8, O)
    for lo, hi, z0, z1, odd in ((5.3, 4.5, 6, 27, 0), (4.5, 3.7, 27, 47, 1)):
        A, B = turned(0, 0, z0, lo, 8, O), turned(0, 0, z1, hi, 8, O); b.loft(WHITE, [A, B])
        for k in range(8):
            if (k + odd) % 2 and -math.sin((k + 1) * Q) * .94 + .03 > 0: b.sheet('#2e3134', [A[k], A[(k + 1) % 8], B[(k + 1) % 8], B[k]])        # only the faces toward the eye
    drum(b, '#2e3134', 3.7, 3.5, 47, 50, 8, O); lantern(b, 50, 4.8, '#2e3134', '#2e3134', under=1.6)
def marquette(b):
    """Marquette Harbor Light: bright red brick with white trim, a square tower in front, and a white lantern with a red top."""
    R, W = '#b3262f', '#e4e2dc'; block(b, CONCRETE, -11.5, 7.5, -4, 14, 0, 2); block(b, R, -10.5, 6.5, -1, 13, 2, 22); roof(b, '#565a5e', -10.5, 6.5, -1, 13, 22, 7.5, 'y', over=1, wall=R); b.line(W, [(-11.5, -2.05, 22), (-2, -2.05, 29.5), (7.5, -2.05, 22)], .7); chimney(b, -5, 9, 25, 32, R)
    for z in (5, 13.5): windows(b, -1.02, z, (-7.5, -4.6), 1.9, 5, W); windows(b, -1.05, z + .5, (-7.5, -4.6), 1.2, 4)
    M = type(b)(); square(M, R, 3.9, 3.7, 2, 36); [(windows(M, -3.9, z, (0,), 2, 4.6, W), windows(M, -3.95, z + .5, (0,), 1.2, 3.6)) for z in (14, 25)]; windows(M, -3.95, 2.5, (0,), 1.8, 6, '#5d5a55'); square(M, R, 4.2, 4.5, 34.5, 36.5); square(M, W, 4.9, 4.9, 36.5, 37.6); M.line(W, [(x * 4.7, y * 4.7, 41) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))], .3); [M.line(W, [(x, -4.7, 37.6), (x, -4.7, 41)], .25) for x in (-4.7, -2.3, 0, 2.3, 4.7)]
    drum(M, W, 3, 3, 37.6, 40, 10); drum(M, PANE, 2.9, 2.9, 40, 43.4, 10); [M.line(W, [(3 * math.cos(a), 3 * math.sin(a), 40), (3 * math.cos(a), 3 * math.sin(a), 43.4)], .4) for a in [-math.pi * i / 5 for i in range(6)]]; M.loft(W, [turned(0, 0, 43.4, 3.5, 10), turned(0, 0, 45.2, 1.4, 10)], '#b3262f'); M.ball('#b3262f', 0, 0, 46, 1.3); b.parts += [moved(p, 0, 0) for p in M.parts]; b.lamp = 41.7
def sanjuan(b):
    """Port San Juan: a square buff tower with a parapet on an eight-sided base, on the gray wall of the old fort."""
    W, K = '#c9ab7c', '#8d8271'; block(b, K, -17, 17, -9, 9, 0, 9, '#a39a86'); [block(b, K, x - 1.6, x + 1.6, -9, -7.4, 9, 11) for x in (-14, -7, 7, 14)]; windows(b, -9, 2, (-11, 11), 2, 3.4, '#4d463c')
    drum(b, '#b99b6e', 6.8, 6.6, 9, 17, 8, O); square(b, W, 4, 3.8, 17, 35); windows(b, -4, 20, (0,), 1.6, 3.6); windows(b, -4, 28, (0,), 1.4, 2.8); square(b, '#d8c096', 4.6, 4.6, 35, 36.6); [block(b, '#d8c096', x - .8, x + .8, -4.6, -3.4, 36.6, 38) for x in (-3.8, 0, 3.8)]; lantern(b, 36.6, 3.4, '#2f4a46', '#2f4a46', room=2.2)
def stanthony(b):
    """St Anthony Head: a white tower with eight sides, low by the water, and a white building behind it."""
    block(b, '#8b8779', -8, 17, -6.5, 8, 0, 2.5); block(b, WHITE, 2, 15, -2, 6.5, 2.5, 12); roof(b, '#5c6266', 2, 15, -2, 6.5, 12, 4.5, hip=3); windows(b, -2, 5, (7.5, 11.5), 1.4, 3.6)
    drum(b, WHITE, 5.2, 4.3, 2.5, 27, 8, O); windows(b, -4.6, 9, (0,), 1.3, 3); windows(b, -4.2, 18, (0,), 1.2, 2.8); drum(b, WHITE, 4.4, 5, 26, 28, 8, O); lantern(b, 28, 4.9, WHITE, BLACK, room=2.7, rail=BLACK)
def blackrock(b):
    """Black Rock Beacon: a rough stone cone in the harbor entrance with a black and red mast on it."""
    b.loft('#77746b', [turned(0, 0, 0, 7.5, 9), turned(0, 0, 7, 5.6, 9), turned(0, 0, 14, 2.2, 9)], '#8a877c'); drum(b, BLACK, .9, .9, 14, 19); drum(b, RED, .9, .9, 19, 24); drum(b, BLACK, .9, .9, 24, 28); b.ball(BLACK, 0, 0, 29.4, 1.1); b.ball(BLACK, 0, 0, 32, 1.1); b.lamp = 34; b.ball(GLASS, 0, 0, 34, .8)
def lizard(b):
    """The Lizard: two white towers with eight sides, joined by a long white building. The east one has the lamp."""
    G = '#6b7074'; block(b, WHITE, -35, 0, -3.5, 5, 0, 10); roof(b, G, -35, 0, -3.5, 5, 10, 4.5, over=.4); windows(b, -3.5, 3, (-29, -25, -21, -17, -13, -9), 1.4, 3.6); chimney(b, -25, 1, 13, 18, WHITE); chimney(b, -13, 1, 13, 18, WHITE)
    drum(b, WHITE, 5, 4.2, 0, 25, 8, O, x=-36); drum(b, WHITE, 4.8, 4.8, 25, 26.4, 8, O, x=-36); windows(b, -4.7, 8, (-36,), 1.3, 3); windows(b, -4.4, 17, (-36,), 1.2, 2.8)
    drum(b, WHITE, 5, 4.2, 0, 26, 8, O); windows(b, -4.7, 8, (0,), 1.3, 3); windows(b, -4.4, 17, (0,), 1.2, 2.8); lantern(b, 26, 4.9, WHITE, BLACK, room=2.9, rail=BLACK, under=1.4)
def tiritiri(b):
    """Tiritiri Matangi: a round white iron tower, alone on the grass."""
    drum(b, CONCRETE, 6, 6, 0, 1.2); drum(b, WHITE, 4.7, 3.7, 1.2, 36); [b.line('#bcbbb5', [(r * math.cos(a), r * math.sin(a), z) for a in [-math.pi * i / 10 for i in range(11)]], .22) for z, r in ((9, 4.5), (18, 4.25), (27, 3.98))]
    windows(b, -4.75, 2, (0,), 1.8, 5); windows(b, -4.3, 15, (0,), 1.1, 2.6); windows(b, -4, 25, (0,), 1.1, 2.6); lantern(b, 36, 4.8, WHITE, WHITE, room=2.7, rail='#8f9396', post='#8f9396', under=1.6)
def rangitoto(b):
    """Rangitoto: a round white concrete tower with narrow red bands, standing in the water."""
    drum(b, CONCRETE, 6.6, 6.2, 0, 4); z = 4
    for k, h in enumerate((7, 2.6) * 3 + (4,)): drum(b, RED if k % 2 else WHITE, 4.3 - .035 * (z - 4), 4.3 - .035 * (z + h - 4), z, z + h); z += h
    windows(b, -4.35, 5, (0,), 1.6, 4.4); lantern(b, z, 4.3, WHITE, RED, room=2.3, rail='#8f9396')
def beanrock(b):
    """Bean Rock: a white wooden house with six sides on braced iron legs."""
    K = '#4a4038'; P = [(7.4 * math.cos(i * math.tau / 6), 7.4 * math.sin(i * math.tau / 6)) for i in range(6)]; drum(b, '#6f6a5f', 9.5, 8.5, 0, 1.2, 12)
    for x, y in sorted(P, key=lambda p: -p[1]): b.line(K, [(x * 1.12, y * 1.12, 1), (x * .88, y * .88, 15)], .9)
    for i in (3, 4, 5): (x, y), (u, v) = P[i], P[(i + 1) % 6]; b.line(K, [(x * 1.1, y * 1.1, 2), (u * .9, v * .9, 14)], .35); b.line(K, [(u * 1.1, v * 1.1, 2), (x * .9, y * .9, 14)], .35)
    drum(b, '#8b8477', 8.6, 8.6, 15, 16.2, 6); drum(b, WHITE, 6.5, 6.5, 16.2, 25, 6); windows(b, -5.63, 18.6, (-1.5, 1.5), 1.3, 3.6); R = [(8.4 * math.cos(i * math.tau / 6), 8.4 * math.sin(i * math.tau / 6), 19.2) for i in range(7)]; b.line('#e6e4dc', R[3:], .35)
    [b.line('#e6e4dc', [(x, y, 16.2), (x, y, 19.2)], .3) for x, y, z in R[3:]]; b.loft('#8c3b34', [turned(0, 0, 25, 7.4, 6), turned(0, 0, 29, 2.8, 6)], '#8c3b34'); drum(b, WHITE, 2.9, 2.7, 28.6, 32, 12); drum(b, GLASS, 2.4, 2.4, 32, 38, 12); [b.line('#7c8083', [(2.4 * math.cos(a), 2.4 * math.sin(a), 32), (2.4 * math.cos(a), 2.4 * math.sin(a), 38)], .28) for a in [-math.pi * (i + .5) / 5 for i in range(5)]]; b.loft('#8c3b34', [turned(0, 0, 38, 2.9, 12), turned(0, 0, 40.2, .4, 12)]); b.lamp = 35
# The places of the weekly events abroad and San Juan. SOURCE: the descriptions in `looks` in each `<coast>-marks.json`, from the Lighthouse Directory (ibiblio.org/lighthouse) and, for San Juan, Coast Pilot 5,
# January 2, 2027. GUESS: everything those words don't say, such as the sizes of the houses, where windows are and the color of a roof.
TOWERS = {'big-sable-light': bigsable, 'ludington-light': ludington, 'little-sable-light': littlesable, 'manistee-light': manistee, 'manitowoc-light': manitowoc, 'muskegon-light': muskegon, 'point-betsie-light': pointbetsie, 'frankfort-light': frankfort, 'grand-haven-light': grandhaven,
    'holland-light': holland, 'white-river-light': whiteriver, 'south-manitou-light': southmanitou, 'mission-point-light': missionpoint, 'milwaukee-light': milwaukee, 'port-washington-light': portwashington, 'sheboygan-light': sheboygan, 'kewaunee-light': kewaunee, 'algoma-light': algoma,
    'sturgeon-bay-light': sturgeonbay, 'green-bay-light': greenbay, 'pentwater-south-pierhead-light': pentwatersouth, 'rawley-point-light': rawleypoint, 'presque-isle-light': presqueisle, 'big-bay-point-light': bigbaypoint, 'granite-island-light': graniteisland, 'grand-island-light': grandisland,
    'thimble-shoal-light': thimbleshoal, 'old-point-comfort-light': oldpointcomfort, 'cape-henry-light': capehenry, 'marquette-light': marquette,
    'puerto-san-juan-light': sanjuan, 'st-anthony-light': stanthony, 'black-rock-light': blackrock, 'lizard-light': lizard, 'tiritiri-light': tiritiri, 'rangitoto-light': rangitoto, 'bean-rock-light': beanrock}
