"""The chart's other pieces as vector art, made and drawn like the boats in `fleet.py`. Heather: "All map/chart markers should be vector graphics."
29500, the empty kayak, the two boats that get towed and the aircraft are in meters. The station's house and the lighthouses are in points of the screen,
with the sizes of the pictures they stand in for (`render.py`, `jayhawk.py`, `towed.py`), where their sources are."""
import math
from fleet import *
from lights import LIGHTS, WHITE, RED, BLACK, GRAY
import towers

class Boat(Boat): night = (.76, .68, .66)        # lit warmer and brighter at night than other boats, like the pictures, so the ones that matter stand out

def response29():
    """29500: a 29-foot rescue boat with an orange collar, a white cabin and two outboards, after its approved picture. No emblem, no stripe."""
    b = Boat(8.9, 2.75, 1.05); h = bow(1.20, .45, 2.6, .62, .94); z = lambda t: 1.0 + .42 * max(0, t - .35) ** 1.6 / .5; S = side(h, -3.75, 4.35, 26); hullshape(b, S, z, .86, .98, 'metal', .3)
    b.loft('#454d51', [ring(side(h, -3.75, 4.35, 24, .01, .965, .12), lambda t: z(t) + .005)], '#454d51')
    L = [(x + .03, y, z(t) + .03) for x, y, t in S[:-3]] + [(.16, 4.42, z(1) + .06)]
    P = [(-x, y, q) for x, y, q in L] + [(0, 4.47, z(1) + .07)] + [(x, y, q) for x, y, q in L[::-1]]; b.line('#c24a17', P, .44); b.line('#d9571c', [(x * .985, y, q + .07) for x, y, q in P], .30)
    b.both(lambda s: [b.line('#5a2a17', [(s * (S[i][0] - .16), S[i][1], z(S[i][2]) + .18), (s * (S[i][0] + .02), S[i][1], z(S[i][2]) + .28), (s * (S[i][0] + .22), S[i][1], z(S[i][2]) + .12)], .035) for i in range(1, 22, 3)])
    top = wheelhouse(b, .76, -1.3, 1.3, 1.05, 2.0, .42, .5); b.box('glass', 0, -.28, .40, .44, top, top + .03)
    # the number on the roof, in strokes
    for G in ([(-.27, .42), (-.24, .50), (-.10, .50), (-.07, .40), (-.27, .14), (-.06, .14)], [(.26, .34), (.10, .30), (.07, .44), (.14, .51), (.24, .49), (.27, .38), (.23, .18), (.10, .14)]): b.line('#2b3034', [(x, y, top + .01) for x, y in G], .06)
    b.box('dark', 0, .72, .84, .15, top, top + .08, shade=top); b.both(lambda s: (b.box('blue', s * .27, .72, .28, .13, top + .03, top + .14), b.ball('blue', s * .27, .72, top + .14, .05, glow=.9)))
    b.both(lambda s: b.line('metal', [(s * .6, -1.25, top - .1), (s * .56, -1.05, top + .30), (s * .25, -.95, top + .5)], .07, shade=top)); b.box('metal', 0, -.95, .7, .28, top + .46, top + .52, shade=top)
    for r, q in ((.28, .56), (.27, .72), (.18, .80)): b.ball('pale', 0, -.95, top + q, r, shade=top if q < .6 else None)
    b.both(lambda s: b.line('dark', [(s * .66, -1.1, top), (s * .72, -1.4, top + 1.4)], .025)); b.ball('lamp', 0, -1.05, top + 1.05, .05, glow=.7)
    b.both(lambda s: b.box('#8b979d', s * .42, -2.0, .62, .70, 1.05, 1.12, 'metal', shade=1.05)); b.box('pale', -.80, -2.5, .22, .34, 1.05, 1.3, shade=1.05); b.line('metal', [(-.25, -2.75, 1.5), (.25, -2.75, 1.5)], .06, shade=1.05); drum(b, 'metal', 0, -2.75, .06, 1.05, 1.6, shade=1.05)
    b.line('#d9571c', [*circle(.62, -2.85, 1.1, .2), (.82, -2.85, 1.1)], .1, shade=1.05); b.box('metal', 0, 2.05, .6, .6, 1.12, 1.17, shade=1.1); b.line('rope', [*circle(0, 2.85, 1.22, .17, 12), (.17, 2.85, 1.22)], .08, shade=1.15); drum(b, 'metal', .0, 3.45, .05, 1.25, 1.6, shade=1.25); b.line('metal', [(-.16, 3.45, 1.5), (.16, 3.45, 1.5)], .05)
    bowrail(b, S, z, 1.0, .5, .045, .26); b.both(lambda s: b.line('metal', [(s * .92, -1.5, 1.05), (s * .92, -1.5, 1.5), (s * .92, -3.3, 1.5), (s * .92, -3.3, 1.05)], .045, shade=1.05))
    lights(b, .78, .6, 1.95); b.both(lambda s: outboard(b, s * .42, -4.1)); return b

def kayak():
    """The empty kayak: 17 feet, yellow, two hatches and an open seat."""
    b = Boat(5.2, .62, .3); h = lambda t: .30 * max(0, math.sin(math.pi * min(max(t, .001), .999))) ** .85 * (1 - .12 * abs(t - .5)); z = lambda t: .26 + .16 * abs(2 * t - 1) ** 2.4; S = [(max(h(i / 24), .012), -2.6 + 5.2 * i / 24, i / 24) for i in range(25)]
    b.loft('#8f6a1c', [ring(S, lambda t: 0, .7), ring(S, lambda t: .14, .97)]); b.loft('#c8932a', [ring(S, lambda t: .14, .97), ring(S, z)], '#d9a538'); b.loft('#d9a538', [ring(S, z, .86), ring(S, lambda t: z(t) + .05, .30)], '#e8bd58')
    O = lambda y, w, l, q: [(w * math.cos(a), y + l * math.sin(a), q) for a in [i * math.tau / 16 for i in range(16)]]; b.loft('#1b1d20', [O(-.1, .235, .46, .32), O(-.1, .225, .44, .36)], '#1b1d20'); b.loft('#0d0f11', [O(-.1, .17, .36, .362)], '#0d0f11'); b.box('#3a4045', 0, -.3, .24, .2, .33, .40)
    for y, r in ((1.15, .115), (-1.35, .125)): b.loft('#1b1d20', [O(y, r, r, .34), O(y, r * .9, r * .9, .37)], '#2b2f33')
    for y in (1.5, 1.72, 1.94): b.line('#8a6a24', [(-.13, y, .37), (.13, y - .05, .37)], .03)
    b.line('#b98a2a', [(0, 2.56, .43), (0, 2.3, .41)], .06); return b

def lazydaze():
    """Lazy Daze: a 20-foot open motorboat with its engine tilted up and the cover off (`towed.py`)."""
    b = Boat(6.6, 2.35, .8); h = bow(1.17, .45, 2.4, .72, .93); z = lambda t: .70 + .28 * max(0, t - .3) ** 1.5; S = side(h, -2.75, 3.05, 22); hullshape(b, S, z, .82, .97, 'pale', .2); b.both(lambda s: b.line('#8e2722', [(s * x, y, z(t) + .03) for x, y, t in S], .09))
    b.loft('#8f9290', [ring(side(h, -2.75, 3.05, 18, .10, .90, .24), lambda t: z(t) + .01)], '#8f9290'); b.both(lambda s: b.line('pale', [(s * x, y, z(t) + .05) for x, y, t in side(h, -2.75, 3.05, 18, .10, .90, .24)], .06, shade=.72))
    b.box('cabin', .38, .10, .62, .46, .72, 1.2, shade=.72); b.box('dark', .38, .04, .44, .2, 1.2, 1.24); b.sheet('glass', [(.08, .36, 1.2), (.68, .36, 1.2), (.64, .18, 1.5), (.12, .18, 1.5)]); b.line('dark', [*circle(.38, -.2, 1.25, .15, 12), (.53, -.2, 1.25)], .035)
    for x in (.38, -.42): b.box('cushion', x, -.72, .56, .42, .72, 1.05, shade=.72, ch=.1); b.box('cushion', x, -.94, .56, .1, 1.0, 1.3, shade=1.05)
    b.box('cushion', 0, -2.05, 1.62, .4, .72, 1.02, shade=.72, ch=.1); b.both(lambda s: b.loft('cushion', [[(s * x, y, q) for x, y in ((.12, 2.05), (.60, 1.42), (.74, .95), (.40, .95), (.06, 1.72))] for q in (.8, .96)], shade=.75)); b.box('#35608a', -.45, .35, .44, .3, .72, 1.02, 'pale', shade=.72); b.line('#d9571c', [*circle(-.52, -1.45, .84, .2), (-.32, -1.45, .84)], .11, shade=.72)
    b.box('metal', 0, 2.4, .3, .3, .92, .97, shade=.9); b.box('#6b7073', 0, -3.02, .38, .5, .85, 1.2, 'dark', shade=.7, ch=.1); b.box('dark', 0, -3.4, .12, .6, .75, 1.0); b.box('metal', 0, -3.68, .34, .08, .7, .95); b.box('dark', -.42, -2.05, .5, .36, 1.02, 1.3, shade=1.02, ch=.12, rz=.4); b.line('rope', [(0, 2.62, 1.06), (0, 3.1, 1.0)], .06); return b

def windrose():
    """Windrose: a 30-foot sailboat whose mast has come down, its sail tied along the boom under a blue cover (`towed.py`)."""
    b = Boat(9.3, 3.0, 1.1); h = lambda t: 1.5 * max(0, 1 - max(0, (t - .42) / .58) ** 2.1) ** .82 * (.70 + .30 * min(1, t / .40) ** .8); z = lambda t: .98 + .22 * abs(t - .3) ** 1.7 * 1.6; S = side(h, -4.45, 4.65, 24); hullshape(b, S, z, .80, .96, 'cabin')
    b.both(lambda s: (b.line('#31588f', [(s * x, y, z(t) - .12) for x, y, t in S], .06), b.line('teak', [(s * (x - .04), y, z(t) + .03) for x, y, t in S], .07))); R = lambda k: [(x * k, y) for x, y in ((-.92, -1.15), (-.98, -.4), (-.90, .9), (-.62, 1.9), (-.3, 2.45), (.3, 2.45), (.62, 1.9), (.90, .9), (.98, -.4), (.92, -1.15))]
    b.loft('pale', [[(x, y, 1.0) for x, y in R(1)], [(x, y, 1.30) for x, y in R(.96)], [(x, y, 1.40) for x, y in R(.8)]], '#b9b19c', shade=1.0); b.both(lambda s: [b.sheet('glass', [(s * .96, y, 1.1), (s * .96, y + .7, 1.1), (s * .93, y + .7, 1.27), (s * .93, y, 1.27)], s) for y in (-.85, .1)]); b.box('pale', 0, 1.25, .5, .5, 1.4, 1.46); b.box('glass', 0, 1.25, .38, .38, 1.46, 1.47); b.box('pale', 0, 3.0, .46, .46, 1.05, 1.12, shade=1.05); b.box('glass', 0, 3.0, .34, .34, 1.12, 1.13)
    b.box('sole', 0, -2.6, .72, 2.2, 1.02, 1.04); b.both(lambda s: b.box('teak', s * .62, -2.55, .42, 2.2, 1.04, 1.2, shade=1.03)); b.box('dark', 0, -1.2, .56, .06, 1.0, 1.4)
    b.both(lambda s: b.line('metal', [(s * (x - .08), y, z(t) + .5) for x, y, t in S[2:22]], .018) if s > 0 else b.line('metal', [(-(x - .08), y, z(t) + .5) for x, y, t in S[2:12]], .018)); bowrail(b, S, z, 3.9, .55)
    b.line('#a9aeb0', [(-1.0, -3.6, 1.45), (-.6, 3.25, 1.5)], .15, shade=1.0); b.line('#a9aeb0', [(1.08, -4.6, 1.45), (.78, 2.1, 1.5)], .13, shade=1.0); [b.line('#a9aeb0', [(1.3 - .05 * y, y, 1.52), (.7 - .05 * y, y, 1.52)], .05) for y in (-1.4, .9)]
    b.line('#1f4f94', [(.14, .45, 1.66), (.16, -.5, 1.68), (.16, -3.3, 1.66)], .46, shade=1.2); b.line('#3a6bb0', [(.10, .2, 1.8), (.12, -3.1, 1.8)], .14); [b.line('rope', [(-.07, y, 1.84), (.39, y, 1.84)], .05) for y in (-.1, -.9, -1.7, -2.5)]
    b.line('sail', [(0, 2.4, 1.3), (-.1, 3.1, 1.34), (.06, 3.9, 1.34)], .42, shade=1.1); b.line('metal', [(-.6, 3.2, 1.55), (.1, 2.5, 1.5), (.8, 2.1, 1.55)], .025); b.line('metal', [(1.0, -1.4, 1.6), (1.38, 0, 1.1), (.9, .9, 1.6)], .025); [b.box('#d9571c', x, y, .22, .08, 1.5, 1.62) for x, y in ((-.95, -2.9), (-.82, -.6), (-.70, 1.6), (1.04, -3.4), (.94, -.9), (.84, 1.3))]
    b.line('#d9571c', [*circle(-.8, -4.15, 1.35, .22), (-.58, -4.15, 1.35)], .12, shade=1.05); b.line('rope', [(0, 4.1, 1.3), (0, 4.7, 1.24)], .06); return b

def ferrydock():
    """The car ferry's berth in Pere Marquette Lake, at its real size in meters, north up, with the middle at 43.94945 N, 86.45156 W. Traced from an aerial photo
    (NAIP, USDA, August 17, 2022, 0.6 m a pixel, read January 1, 2027), good to about a meter: the long wall the ship lies against with its timber fenders, the braces
    behind it, the walkway from shore, the ramp its cars drive over, and the round posts. GUESS: every height, the lamps and what each part is made of."""
    b = Boat(130, 60, 0); b.ground = True; at = lambda p: (p[0] - 3.5, p[1] - 39)
    wall = [(-45.8, 82.3), (-39.8, 75.1), (-33.0, 66.4), (-24.9, 61.0), (-14.9, 55.6), (-3.7, 48.6), (9.5, 40.0), (18.8, 34.0), (26.3, 29.9), (32.5, 24.7), (38.8, 17.6)]
    fenders = [[(-34.9, 64.9), (-30.5, 61.7), (-26.4, 59.3)], [(-18.7, 54.3), (-12.4, 50.8)], [(-4.6, 46.2), (3.8, 41.1), (12.6, 35.6)], [(13.8, 35.0), (26.3, 27.8), (31.9, 22.8), (36.2, 17.6)]]
    braces = [[(-24.9, 75.1), (-31.5, 67.7)], [(-22.0, 73.7), (-29.5, 66.0)], [(-19.2, 71.3), (-24.9, 62.9)], [(-10.3, 65.8), (-14.9, 57.4)], [(-7.5, 64.1), (-12.4, 55.8)], [(-4.8, 62.9), (-9.9, 53.9)], [(5.0, 56.8), (-0.3, 48.3)], [(7.5, 55.2), (2.6, 46.7)], [(10.3, 53.6), (5.0, 45.0)], [(13.1, 52.3), (7.8, 43.3)], [(15.7, 50.6), (10.3, 41.9)], [(21.3, 47.7), (15.7, 38.3)], [(23.6, 46.1), (18.4, 37.1)], [(25.9, 43.0), (21.3, 35.0)], [(34.4, 32.8), (30.6, 29.7)], [(36.2, 30.7), (32.3, 27.6)], [(38.4, 28.8), (34.4, 25.6)], [(40.6, 25.6), (37.1, 22.8)], [(43.4, 23.0), (39.1, 20.0)]]
    gangway, ramp, plate = [(31.9, 47.7), (36.2, 45.2), (26.9, 31.8), (22.8, 34.7)], [(36.5, 16.0), (43.1, 11.6), (58.1, 3.1), (53.5, -4.9), (39.4, 5.1), (36.2, 9.7), (34.8, 6.9), (31.3, 8.4)], [(60.2, 6.3), (62.8, 4.3), (55.6, -5.6), (53.5, -4.9), (58.1, 3.1)]
    def strip(side, top, P, wide, z0, z1, edge=None):
        """A beam of one width along a line, its corners mitered."""
        P = [at(q) for q in P]; L, R = [], []
        for i, (x, y) in enumerate(P):
            (ax, ay), (bx, by) = P[max(i - 1, 0)], P[min(i + 1, len(P) - 1)]; n = math.hypot(bx - ax, by - ay); u, v = (bx - ax) / n * wide / 2, (by - ay) / n * wide / 2
            L.append((x - v, y + u)); R.append((x + v, y - u))
        for i in range(len(P) - 1): Q = [L[i], L[i + 1], R[i + 1], R[i]]; b.loft(side, [[(*q, z0) for q in Q], [(*q, z1) for q in Q]], top, shade=0 if z0 < 1 else None)
        if edge: [b.line(edge, [(*q, z1 + .05) for q in S], .3) for S in (L, R)]
    def slab(P, top, side, z0, z1): P = [at(q) for q in P]; b.loft(side, [[(*q, z0) for q in P], [(*q, z1) for q in P]], top, shade=0)
    for P in braces: strip('#5b3a28', '#8a5a3e', P, .9, 0, 1.3)
    slab(gangway, '#c9c2b2', '#8b8577', 1.6, 2.3)
    for k in range(1, 8): t = k / 8; A, B, C, D = map(at, gangway); b.line('#a39c8c', [(A[0] + (D[0] - A[0]) * t, A[1] + (D[1] - A[1]) * t, 2.35), (B[0] + (C[0] - B[0]) * t, B[1] + (C[1] - B[1]) * t, 2.35)], .18)
    for P in fenders: strip('#2c231d', '#4a3a2f', P, 1.2, 0, 2.2)
    strip('#77756f', '#a9a8a1', wall, 2.4, 0, 2.6, '#86847d')
    for (x, y), r in (((-47.4, 83.2), 3.4), ((23.4, 5.3), 1.7), ((36.0, -11.8), 1.2)):
        x, y = at((x, y)); O = lambda k, z: [(x + r * k * math.cos(i * math.tau / 20), y + r * k * math.sin(i * math.tau / 20), z) for i in range(20)]
        b.loft('#5a4334', [O(1, 0), O(1, 3.0)], '#7d6250', shade=0); b.line('#5f4a3b', [*[(q[0], q[1], 3.05) for q in O(.84, 0)], (x + r * .84, y, 3.05)], .25)
    for x, y in (wall[2], wall[5], wall[8]): x, y = at((x, y)); b.line('#4b4f52', [(x, y, 2.6), (x, y, 6.4)], .22, shade=2.6); b.ball('lamp', x, y, 6.5, .42, glow=.8)
    # the ramp, a steel bridge from the yard down to the ship's stern, and the two towers that lift it
    slab(plate, '#7e868a', '#5c6468', 0, 2.2); slab(ramp, '#a3abad', '#5c6468', 1.4, 2.4)
    near, far = [at((38.5, 12.6)), at((57.0, 2.4))], [at((39.6, 6.6)), at((53.6, -3.6))]
    L = lambda s, t, z=2.5: tuple((near[0][k] * (1 - s) + near[1][k] * s) * (1 - t) + (far[0][k] * (1 - s) + far[1][k] * s) * t for k in (0, 1)) + (z,)
    for t in (.02, .98): b.line('#5a6266', [L(0, t, 3.0), L(1, t, 3.0)], .5)
    b.line('#d8d2bf', [L(.04, .5), L(.96, .5)], .22)
    for i in range(1, 10): b.line('#8b9396', [L(i / 10, .06), L(i / 10, .94)], .14)
    for x, y in ((49.4, 11.6), (41.8, -.9)): x, y = at((x, y)); b.box('#9a917f', x, y, 3.5, 3.5, 0, 7.0, '#c9bfa9', shade=0, rz=-.55); b.box('#6a6458', x, y, 1.4, 1.4, 7.0, 7.6, '#8b8475', rz=-.55)
    return b

def jayhawk():
    """The MH-60T from above without its blades, its rotor mast at the middle. Sizes from `jayhawk.py`. No emblem, no stripe, no lettering."""
    b = Boat(17.76, 4.4, 0); orange, white, glass = '#cf4a16', '#dedcd3', '#12202a'
    B = [(4.50, .42), (4.30, .69), (3.9, .90), (3.42, 1.02), (2.55, 1.10), (1.6, 1.18), (1.42, 1.18), (.5, 1.18), (-2.1, 1.18), (-2.7, 1.10), (-3.4, .84), (-4.2, .56), (-5.2, .45), (-7.0, .37), (-7.35, .35), (-8.6, .27), (-9.5, .13)]
    b.both(lambda s: b.box('dark', s * 1.38, 1.88, .24, .66, 0, .5, ch=.08))
    def body(role, a, c, top=1.9, low=.2):
        P = [(w, y) for y, w in B if c - .01 <= y <= a + .01]; R = lambda k, q: [(-w * k, y, q) for w, y in P] + [(w * k, y, q) for w, y in P[::-1]]; b.loft(role, [R(.7, low), R(1, low + .5), R(1, top - .5), R(.72, top)], role)
    for a, c, role, top in ((-7.0, -9.5, orange, 1.45), (-4.2, -7.0, white, 1.62), (1.42, -4.2, white, 1.9), (3.42, 1.42, orange, 1.86), (4.5, 3.42, orange, 1.15)): body(role, a, c, top)
    for y, r in ((4.5, .34), (4.72, .28)): b.ball('#2b2d2f', -.05, y, .75, r)
    b.loft('dark', [[(-.48, 4.25, 1.17), (.48, 4.25, 1.17), (.62, 3.25, 1.3), (-.62, 3.25, 1.3)]]); b.loft('dark', [[(-.72, 3.3, 1.3), (.72, 3.3, 1.3), (.95, 3.0, 1.45), (.98, 2.35, 1.88), (-.98, 2.35, 1.88), (-.95, 3.0, 1.45)]])
    for x0, x1 in ((-.88, -.27), (-.19, .19), (.27, .88)): b.loft(glass, [[(x0 * .9, 3.2, 1.34), (x1 * .9, 3.2, 1.34), (x1, 2.43, 1.87), (x0, 2.43, 1.87)]])
    b.both(lambda s: b.loft('#1c3538', [[(s * x, y, 1.9) for x, y in ((.25, 1.58), (.77, 1.58), (.77, 2.12), (.25, 2.12))]]))
    # fuel tanks on their racks: two to port, one to starboard
    b.box(white, -1.78, -.92, 1.4, .95, .9, 1.05, ch=.05); b.box(white, 1.46, -.92, .72, .95, .9, 1.05, ch=.05)
    for x in (-1.72, -2.38, 1.72): T = lambda k, q: [(x + w * k, y, q) for y, w in ((-2.4, -.05), (-1.87, -.21), (-1.37, -.27), (-.47, -.27), (-.02, -.23), (.33, -.16), (.58, -.02), (.58, .02), (.33, .16), (-.02, .23), (-.47, .27), (-1.37, .27), (-1.87, .21), (-2.4, .05))]; b.loft('#bfc1bd', [T(.6, .35), T(1, .6), T(.55, .84)]); b.box(white, x, -2.25, .44, .22, .55, .6, ch=.02)
    # engines with dark intakes and pipes turned outward, and the gearbox housing between them
    for s in (-1, 1): b.box(white, s * .83, -.9, .78, 2.3, 1.7, 2.35, ch=.12, taper=.06); b.box('dark', s * .83, .28, .6, .16, 1.75, 2.3); b.box('#4a4540', s * .83, -2.15, .6, .3, 1.75, 2.28); b.line('#2a2623', [(s * .88, -2.3, 2.1), (s * 1.08, -2.8, 2.1)], .5); [b.line('#77756e', [(s * .83 - .38, y, 2.37), (s * .83 + .38, y, 2.37)], .03) for y in (-.35, -1.25)]
    G = lambda k, q: [(x * k, y, q) for x, y in ((-.24, -3.9), (-.40, -3.1), (-.52, -2.2), (-.54, .3), (-.52, .85), (-.28, 1.6), (.28, 1.6), (.52, .85), (.54, .3), (.52, -2.2), (.40, -3.1), (.24, -3.9))]; b.loft(white, [G(1, 1.75), G(.96, 2.3), G(.8, 2.42)], shade=1.9); [b.line('#77756e', [(-.5, y, 2.43), (.5, y, 2.43)], .03) for y in (.62, -.55, -1.6, -2.55)]; b.both(lambda s: [b.box('#2b2c2c', s * .23, y, .24, .26, 2.42, 2.43, ch=.03) for y in (1.1, -2.7)])
    b.box(white, 1.44, .45, .28, .66, 1.7, 2.0, shade=None); b.box('dark', 1.44, .8, .24, .08, 1.7, 1.98)
    # tail: the stabilator, the swept fin and the small rotor on its starboard side
    W = lambda a, c, q: [(a, -9.98, q), (a, -8.86, q), (c, -8.86, q), (c, -9.98, q)]; b.loft(white, [W(-1.62, 1.62, 1.0), W(-1.62, 1.62, 1.1)]); b.both(lambda s: b.loft(orange, [W(min(s * 1.62, s * 2.19), max(s * 1.62, s * 2.19), q) for q in (1.0, 1.1)])); b.loft(orange, [[(-.17, -7.6, 1.2), (.17, -7.6, 1.2), (.14, -9.6, 1.2), (-.14, -9.6, 1.2)], [(-.07, -9.3, 3.0), (.07, -9.3, 3.0), (.06, -10.36, 3.0), (-.06, -10.36, 3.0)]])
    for k in range(4): a = math.radians(22 + 90 * k); b.line('#24272a', [(.5, -9.93, 3.0), (.5 - .34 * 1.6 * math.sin(a), -9.93 + 1.6 * math.cos(a), 3.0 + 1.5 * math.sin(a))], .16)
    drum(b, '#6d7274', 0, 0, .36, 2.42, 2.62, shade=2.42); b.ball('red', -1.2, -1.75, 1.4, .09, glow=1.3); b.ball('green', 1.2, -1.75, 1.4, .09, glow=1.3); b.ball('lamp', 0, -10.4, 2.9, .08, glow=1.3); return b

# ---- on land. In points, with the foot of the tower or the middle of the house where the chart puts it. The pictures are 80 points across.
class Mark(Boat):
    ground = True
    def __init__(s): super().__init__(80 * .74, 20, 0)
def gable(b, x0, x1, y0, y1, z0, z1, rise, wall, roof, over=1.2, ribs=0):
    """A house with its ridge running east and west: walls, two slopes and a gable at each end."""
    b.loft(wall, [[(x, y, z) for x, y in ((x0, y0), (x0, y1), (x1, y1), (x1, y0))] for z in (z0, z1)], wall); m = (y0 + y1) / 2; a, c, d, e = x0 - over, x1 + over, y0 - over, y1 + over
    b.loft(roof, [[(a, d, z1), (a, e, z1), (c, e, z1), (c, d, z1)], [(a, m - .01, z1 + rise), (a, m + .01, z1 + rise), (c, m + .01, z1 + rise), (c, m - .01, z1 + rise)]], roof)
    for i in range(ribs): x = a + (c - a) * i / (ribs - 1); b.line(roof, [(x, d, z1 + .2), (x, m, z1 + rise + .2), (x, e, z1 + .2)], .5)
def turned(x, y, z, r, n, a=0): return [(x + r * math.cos(a + i * math.tau / n), y + r * math.sin(a + i * math.tau / n), z) for i in range(n)]
def station():
    """The station: a white house with a red-brown metal roof, and two short docks."""
    b = Mark(); [b.loft('#8b7f6c', [[(x, y, z) for x, y in ((-19, c), (-19, c + 3), (-9, c + 3), (-9, c))] for z in (1.8, 3.6)]) for c in (-5, 2)]
    gable(b, -10, 16, -8, 9, 2, 13, 7.5, WHITE, '#6b3a2e', 1.5, 11); b.line('#7d4636', [(-11.5, .5, 20.9), (17.5, .5, 20.9)], .9); b.box(WHITE, -1.2, .3, 3.5, 3.5, 17, 24, ch=.3); b.box('#3a3530', -1.2, .3, 2, 2, 24, 24.1, ch=.2); return b
def lantern(b, x, y, z, r, color, gallery=True):
    if gallery: b.loft(color, [turned(x, y, z, r, 24), turned(x, y, z + 1.4, r, 24)]); z += 1.4
    b.loft('#e8cf8c', [turned(x, y, z, 2.2, 16), turned(x, y, z + 6, 2.2, 16)]); b.loft(color, [turned(x, y, z + 6, 2.8, 16), turned(x, y, z + 10.5, .4, 16)])
def tower(d):
    """A small light from the numbers in `lights.py`."""
    b = Mark(); shape, H, W = d['shape'], 47 * d['h'] + 3, d['wall']; z0 = 3; v = dict(pyramid=4, square=4, eight=8).get(shape, 28); r0, r1 = dict(pyramid=(6.6, 3.9), square=(5.2, 4.8), eight=(5.2, 3.8), pole=(3.0, 2.7), frame=(6.6, 2.6)).get(shape, (4.9, 3.3)); q = math.pi / 4 if v == 4 else math.pi / 8 if v == 8 else 0; foot = '#9a968c'
    if d.get('house') and not d.get('base'): b.loft(foot, [turned(0, 0, 1.2, 6.4 if v != 4 else 9.1, v, q), turned(0, 0, 3.4, 6.4 if v != 4 else 9.1, v, q)]); gable(b, -17, -2, -6, 6, 2, 15, 8, *d['house'], 1)
    elif d.get('base'): b.loft(foot, [turned(0, 0, 1.2, 8.6, v, q), turned(0, 0, 3.7, 8.6, v, q)]); b.loft(d['base'][0], [turned(0, 0, 3.7, 7.4, v, q), turned(0, 0, 13.7, 7.4, v, q)]); z0 = 13.7; H -= 8
    else: b.loft(foot, [turned(0, 0, 1.2, 6.4 if v != 4 else 9.1, v, q), turned(0, 0, 3.4, 6.4 if v != 4 else 9.1, v, q)])
    if shape == 'post':
        b.line('#b9b6ac', [(0, 0, z0), (0, 0, z0 + H)], 2.2); b.loft('#b9b6ac', [turned(0, 0, z0, 1.1, 8), turned(0, 0, z0 + H, 1.1, 8)]); T = math.radians(20); up = lambda a, c, e: (a, c * math.cos(T) - e * math.sin(T), z0 + H + c * math.sin(T) + e * math.cos(T)); sides = [(-4.6, -3), (4.6, -3), (0, 4.6)] if W[0] == RED else [(-3.7, -3.7), (3.7, -3.7), (3.7, 3.7), (-3.7, 3.7)]
        for s, c, lift in ((1, WHITE, .5), (.74, W[0], .8)): b.sheet(c, [up(a * s, e * s, lift) for a, e in sides])
        b.ball('#e8cf8c', *up(0, 5.6, 0), 1.3); return b
    if shape == 'frame':
        at = lambda k, t: ((r0 + (r1 - r0) * t) * math.cos(k * math.pi / 2 + math.pi / 4), (r0 + (r1 - r0) * t) * math.sin(k * math.pi / 2 + math.pi / 4), z0 + H * t); b.loft(W[0], [turned(0, 0, z0, 1.5, 12), turned(0, 0, z0 + H, 1.5, 12)])
        for k in (1, 0, 2, 3): b.line(W[0], [at(k, 0), at(k, 1)], 1.2); [(b.line(W[0], [at(k, j / 4), at(k + 1, (j + 1) / 4)], .6), b.line(W[0], [at(k, j / 4), at(k + 1, j / 4)], .6)) for j in range(4)]
    else:
        n = len(W)
        for i, c in enumerate(W): b.loft(c, [turned(0, 0, z0 + H * i / n, r0 + (r1 - r0) * i / n, v, q), turned(0, 0, z0 + H * (i + 1) / n, r0 + (r1 - r0) * (i + 1) / n, v, q)])
    if d['lantern']: lantern(b, 0, 0, z0 + H, max(r1, 2.6) + .7, d['lantern'])
    else: b.loft(W[-1], [turned(0, 0, z0 + H, r1 + .8, v, q), turned(0, 0, z0 + H + 1.2, r1 + .8, v, q)]); b.loft('#e8cf8c', [turned(0, 0, z0 + H + 1.2, 1.3, 12), turned(0, 0, z0 + H + 4.7, 1.3, 12)])
    return b
def real(f):
    b = Mark(); f(b); return b
MARKERS = {**dict(response29=response29, ferrydock=ferrydock, kayak=kayak, lazydaze=lazydaze, windrose=windrose, jayhawk=jayhawk, station=station), **{k: (lambda d=d: tower(d)) for k, d in LIGHTS.items() if k not in towers.TOWERS}, **{k: (lambda f=f: real(f)) for k, f in towers.TOWERS.items()}}
