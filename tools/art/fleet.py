"""Boats as vector art. Each is a small model in meters: x to starboard, y toward the bow, z up. The game projects, shades and colors it in code.
A part is a loft (rings of points, bottom to top, with a lid), a sheet (a flat piece seen from both sides, like a sail), a line, or a ball. Its color is a role (hull, cabin, trim, canvas...) that a livery fills in.
Modelled here from published lengths and kinds; nothing is traced, and nothing carries an emblem. GUESS: all proportions but the lengths.
Usage: python fleet.py ../../App/Resources/fleet.json      pictures without a Mac: fleet_preview.py"""
import json, math, sys
r2 = lambda v: round(v, 3)
class Boat:
    ground = False            # True for what stands on land: one shadow, on the ground
    aloft = False             # True for a plane: more light from below
    night = None              # how much of each color is left after dark, where it isn't as dark as other people's boats
    def __init__(s, length, beam, deck): s.length, s.beam, s.deck, s.parts = length, beam, deck, []
    def loft(s, role, rings, top=None, shade=None, flat=False):
        """`shade`: the height its shadow falls on. None casts none."""
        s.parts.append(dict(k='loft', r=role, t=top or role, g=[[[r2(c) for c in p] for p in q] for q in rings], **({'s': shade} if shade is not None else {}), **({'f': 1} if flat else {})))
    def line(s, role, pts, w, shade=None): s.parts.append(dict(k='line', r=role, g=[[r2(c) for c in p] for p in pts], w=w, **({'s': shade} if shade is not None else {})))
    def ball(s, role, x, y, z, r, shade=None, glow=0): s.parts.append(dict(k='ball', r=role, g=[r2(x), r2(y), r2(z)], w=r, **({'s': shade} if shade is not None else {}), **({'glow': glow} if glow else {})))
    def sheet(s, role, pts, out=0):
        """`out`: -1 or 1 for a window in the port or starboard side, which is hidden when that side is turned away."""
        s.parts.append(dict(k='sheet', r=role, g=[[r2(c) for c in p] for p in pts], **({'o': out} if out else {})))
    def box(s, role, x, y, w, l, z0, z1, top=None, shade=None, ch=.06, taper=0, rz=0):
        a, b = w / 2, l / 2; c = min(ch, a * .8, b * .8)
        def ring(k, z):
            P = [(-a + k, -b + k + c), (-a + k, b - k - c), (-a + k + c, b - k), (a - k - c, b - k), (a - k, b - k - c), (a - k, -b + k + c), (a - k - c, -b + k), (-a + k + c, -b + k)]
            return [(x + p * math.cos(rz) - q * math.sin(rz), y + p * math.sin(rz) + q * math.cos(rz), z) for p, q in P]
        s.loft(role, [ring(0, z0), ring(taper, z1)], top, shade)
    def both(s, f): f(-1); f(1)
def side(half, y0, y1, n=18, a=0, b=1, inset=0):
    """One side of a plan, stern to bow. `half` gives the half width from 0 at the stern to 1 at the bow."""
    T = [a + (b - a) * i / n for i in range(n + 1)]
    if b > .97: w = T[-1] - T[-2]; T[-1:-1] = [b - w * .5, b - w * .2, b - w * .06]            # a round stem needs more points than a straight side
    return [(max(half(t) - inset, .02), y0 + (y1 - y0) * t, t) for t in T]
def ring(S, z, k=1): return [(-x * k, y, z(t)) for x, y, t in S] + [(x * k, y, z(t)) for x, y, t in S[::-1]]
def bow(half, start=.45, p=2.4, q=.75, stern=.94): return lambda t: half * max(0, 1 - max(0, (t - start) / (1 - start)) ** p) ** q * (stern + (1 - stern) * min(1, t * 4))
def house(b, pts0, pts1, z0, z1, role='glass', top=None, shade=None, flat=True): b.loft(role, [[(x, y, z0) for x, y in pts0], [(x, y, z1) for x, y in pts1]], top, shade, flat)
def plan(w, y0, y1, c, k=.62): return [(-w, y0), (-w, y1 - c), (-w + c * k, y1), (w - c * k, y1), (w, y1 - c), (w, y0)]
def outboard(b, x, y, role='engine', s=1):
    E = lambda w, l, z, dy=0: [(x + w * s * math.copysign(abs(math.cos(a)) ** .6, math.cos(a)), y + dy + l * s * math.copysign(abs(math.sin(a)) ** .6, math.sin(a)), z) for a in [i * math.pi / 8 for i in range(16)]]
    b.box('dark', x, y + .33 * s, .3 * s, .4 * s, .3, .75, ch=.04); b.loft(role, [E(.20, .34, .35), E(.25, .42, .85), E(.24, .40, 1.15), E(.15, .28, 1.27, .02)], shade=.3)
    b.box('pale', x, y + .02, .07, .42 * s, 1.27, 1.28, ch=.02)
def rail(b, P, z0, z1, w=.035, every=1):
    b.line('metal', [(x, y, z1) for x, y in P], w, shade=b.deck)
    for x, y in P[::every]: b.line('metal', [(x, y, z0), (x, y, z1)], w * .8)

def cruiser():
    """Blue Heron: a family's 30-foot express cruiser with a canvas top over the helm and an open cockpit."""
    b = Boat(9.1, 3.1, 1.25); h = bow(1.52, .40, 2.2, .72, .93); z = lambda t: 1.02 + .42 * t ** 1.5; S = side(h, -4.1, 4.75, 22)
    b.loft('bottom', [ring(S, lambda t: 0, .86), ring(S, lambda t: .28, .93)]); b.loft('hull', [ring(S, lambda t: .26, .925), ring(S, lambda t: z(t) * .72, .985), ring(S, z)], 'deck')
    b.loft('deckshade', [ring(side(h, -4.1, 4.75, 18, .02, .985, .10), lambda t: z(t) + .005)], 'deck')
    b.both(lambda s: (b.line('stripe', [(s * x * 1.0, y, z(t) - .12) for x, y, t in S], .11), b.line('pale', [(s * (x - .05), y, z(t) + .02) for x, y, t in S], .05)))
    # cockpit: sunk teak sole, seats round it, a wet bar
    b.box('teak', 0, -2.35, 2.25, 2.8, 1.06, 1.07, ch=.12); b.box('deckshade', 0, -3.88, 2.6, .18, 1.05, 1.25, 'deck', shade=1.07)
    b.box('cushion', -.05, -3.5, 1.9, .55, 1.07, 1.36, shade=1.07, ch=.12); b.box('cushion', -.95, -2.5, .48, 1.5, 1.07, 1.36, shade=1.07, ch=.12); b.box('deck', .92, -2.75, .48, .95, 1.07, 1.55, shade=1.07); b.box('dark', .92, -2.75, .30, .34, 1.55, 1.56)
    b.box('deck', 0, -4.33, 2.5, .55, .45, .52, ch=.15); [b.line('teak', [(-1.05, y, .53), (1.05, y, .53)], .045) for y in (-4.48, -4.38, -4.28, -4.18)]
    b.both(lambda s: b.box('deckshade', s * 1.27, -2.4, .2, 3.0, 1.1, 1.3, 'deck', shade=1.07))
    # low trunk cabin forward, with hatches and a sun pad
    T = lambda k, y1: [(x, y) for x, y in [(-.98 * k, -.4), (-.98 * k, .9), (-.74 * k, 2.1), (-.34 * k, y1), (.34 * k, y1), (.74 * k, 2.1), (.98 * k, .9), (.98 * k, -.4)]]
    b.loft('cabin', [[(x, y, 1.2) for x, y in T(1, 3.15)], [(x, y, 1.50) for x, y in T(.93, 3.0)], [(x, y, 1.60) for x, y in T(.78, 2.8)]], shade=1.28)
    b.both(lambda s: b.loft('glass', [[(s * .985, -.1, 1.28), (s * .985, .85, 1.28), (s * .80, 1.8, 1.30)], [(s * .955, -.05, 1.44), (s * .955, .8, 1.44), (s * .80, 1.65, 1.43)]], flat=True))
    b.box('cushion', -.31, 1.15, .54, 1.5, 1.60, 1.67, shade=1.6, ch=.1); b.box('cushion', .31, 1.15, .54, 1.5, 1.60, 1.67, shade=1.6, ch=.1); b.box('metal', 0, 2.27, .52, .46, 1.58, 1.62); b.box('glass', 0, 2.27, .40, .34, 1.62, 1.635)
    # wraparound windshield, then the canvas top on its frame
    W0 = [(-1.22, -1.35), (-1.16, -.45), (-.72, .18), (.72, .18), (1.16, -.45), (1.22, -1.35)]; W1 = [(-1.12, -1.35), (-1.04, -.68), (-.64, -.18), (.64, -.18), (1.04, -.68), (1.12, -1.35)]
    b.loft('dark', [[(x, y, 1.3) for x, y in W0]], 'dark'); house(b, W0, W1, 1.32, 1.92, 'glass', 'helm', 1.3); b.line('metal', [(x, y, 1.93) for x, y in W1], .06); b.line('metal', [(x, y, 1.33) for x, y in W0], .05)
    for i in (2, 3): b.line('metal', [(*W0[i], 1.33), (*W1[i], 1.93)], .05)
    b.loft('canvas', [[(x, y, 2.32) for x, y in plan(1.16, -2.0, -.42, .28)], [(x, y, 2.42) for x, y in plan(1.12, -1.96, -.46, .28)], [(x, y, 2.50) for x, y in plan(.72, -1.86, -.56, .2)]], shade=1.3)
    for y in (-1.6, -1.2, -.8): b.line('canvasdark', [(-1.1, y, 2.43), (-.7, y, 2.505), (.7, y, 2.505), (1.1, y, 2.43)], .035)
    b.both(lambda s: b.line('metal', [(s * 1.2, -2.0, 1.3), (s * 1.12, -1.9, 2.34)], .05))
    # bow rail, cleats, anchor, lines and fenders
    R = [(x - .12, y, t) for x, y, t in S if y > .3]; b.line('metal', [(-x, y, z(t) + .55) for x, y, t in R] + [(x, y, z(t) + .55) for x, y, t in R[::-1]], .045, shade=1.3)
    b.both(lambda s: [b.line('metal', [(s * x, y, z(t)), (s * x, y, z(t) + .55)], .035) for x, y, t in R[::2]]); b.both(lambda s: [b.box('metal', s * x, y, .06, .26, q, q + .07) for x, y, q in ((1.34, -3.6, 1.06), (1.28, 1.4, 1.25), (.25, 4.05, 1.42))])
    b.box('metal', 0, 4.55, .14, .62, 1.44, 1.52); b.box('deckshade', 0, 3.72, .42, .4, 1.38, 1.41); b.both(lambda s: b.ball('pale', s * 1.5, -1.5, .95, .13))
    b.ball('red', -.5, 3.6, 1.5, .05, glow=.5); b.ball('green', .5, 3.6, 1.5, .05, glow=.5); b.line('metal', [(.55, -3.95, 1.2), (.55, -3.95, 2.5)], .03); b.ball('lamp', .55, -3.95, 2.5, .06, glow=.8)
    return b

def patrolhull(b, L0, L1, half, collar=None):
    h = bow(half, .46, 2.5, .68, .95); z = lambda t: .95 + .40 * max(0, t - .25) ** 1.5; S = side(h, L0, L1, 22)
    b.loft('bottom', [ring(S, lambda t: 0, .84), ring(S, lambda t: .3, .93)]); b.loft('hull', [ring(S, lambda t: .28, .925), ring(S, lambda t: z(t) * .7, .985), ring(S, z)], 'gunwale')
    b.loft('nonskid', [ring(side(h, L0, L1, 20, .015, .975, .17), lambda t: z(t) - .03 if t < .9 else z(t))], 'nonskid')
    b.both(lambda s: (b.line('trim', [(s * (x + .01), y, z(t) - .05) for x, y, t in S], .13), b.line('metal', [(s * (x - .17), y, z(t) + .01) for x, y, t in S[:-1]], .03)))
    return h, z, S
def wheelhouse(b, w, y0, y1, z0, z1, rake=.45, c=.5, roof='cabin'):
    """Pilothouse: painted sides, a band of windows with pillars, and a roof with an overhang."""
    m = z0 + (z1 - z0) * .48; A, B, T = plan(w, y0, y1, c), plan(w * .98, y0 + .02, y1 - .12, c * .97), plan(w * .90, y0 + .06, y1 - .12 - rake, c * .8)
    b.loft('cabin', [[(x, y, z0) for x, y in A], [(x, y, m) for x, y in B]], shade=z0, flat=True); house(b, B, T, m, z1)
    for i in range(6): b.line('cabin', [(*B[i], m), (*T[i], z1)], .09)
    b.both(lambda s: [b.line('cabin', [(s * w * .985, y, m), (s * w * .905, y - .04, z1)], .08) for y in (y0 + (y1 - y0) * .33, y0 + (y1 - y0) * .6)]); b.line('cabin', [(0, y1 - .12, m), (0, y1 - .12 - rake, z1)], .07)
    R = lambda k: plan(w * .97 - k, y0 - .12 + k, y1 - .02 - rake - k, c * .8); b.loft(roof, [[(x, y, z1) for x, y in R(0)], [(x, y, z1 + .10) for x, y in R(.02)], [(x, y, z1 + .14) for x, y in R(.12)]], shade=z0)
    return z1 + .14
def roofkit(b, z, yb, ym, w, bar='blue'):
    b.box('dark', 0, yb, w * 1.25, .16, z, z + .08, shade=z); b.both(lambda s: b.box('blue' if bar == 'blue' or s > 0 else 'redlamp', s * w * .36, yb, w * .46, .14, z + .03, z + .15)); b.both(lambda s: b.ball('blue' if bar == 'blue' or s > 0 else 'redlamp', s * w * .36, yb, z + .15, .05, glow=.9))
    b.both(lambda s: b.line('metal', [(s * w * .7, ym - .3, z), (s * w * .62, ym, z + .55), (s * w * .2, ym + .1, z + .62)], .07, shade=z)); b.box('metal', 0, ym + .1, w * .9, .28, z + .58, z + .64, shade=z)
    for r, q in ((.30, .66), (.29, .84), (.20, .92)): b.ball('pale', 0, ym + .1, z + q, r, shade=z if q < .7 else None)
    b.both(lambda s: b.line('dark', [(s * w * .78, ym, z), (s * w * .84, ym - .5, z + 1.6)], .025)); b.ball('lamp', 0, ym - .1, z + 1.25, .05, glow=.7)
def fireboat26():
    """Harbor One: a 26-foot fire and police boat with twin outboards, a fire monitor, an inboard for the pump, and dive doors on both sides (ludington.mi.us/235)."""
    b = Boat(8.6, 2.75, 1.0); h, z, S = patrolhull(b, -3.55, 4.15, 1.36)
    b.both(lambda s: (b.box('metal', s * 1.25, -1.5, .07, 2.4, .9, 1.0), b.line('dark', [(s * 1.30, -2.7, 1.02), (s * 1.30, -.3, 1.02)], .04)))      # dive doors
    top = wheelhouse(b, .92, -1.05, 1.55, .97, 2.35); b.box('roofmark', 0, .15, 1.0, .75, top, top + .01); b.box('metal', 0, -.55, .5, .4, top, top + .05, shade=top); roofkit(b, top, .72, -.75, .85, 'both')
    # pump box with its hoses and valves, in the cockpit
    b.box('red', 0, -2.15, 1.15, 1.15, .95, 1.55, shade=.95, ch=.1, taper=.04); b.both(lambda s: b.box('metal', s * .28, -2.15, .42, .9, 1.55, 1.59)); b.both(lambda s: [b.ball('brass', s * .74, y, 1.15, .11, shade=.95) for y in (-2.45, -1.95)])
    for k, r in enumerate((.34, .25, .16)): b.line('hose', [(.72 + r * math.cos(a), -3.05 + r * math.sin(a), 1.02 + .02 * k) for a in [i * math.pi / 8 for i in range(17)]], .085, shade=.95)
    b.both(lambda s: b.line('metal', [(s * 1.16, -3.45, .95), (s * 1.16, -3.45, 1.55), (s * 1.16, -2.8, 1.55), (s * 1.16, -2.8, .95)], .05)); b.box('deckshade', -.72, -3.05, .55, .5, .95, 1.2, shade=.95)
    # the fire monitor on the foredeck
    b.loft('red', [[(.30 * math.cos(a), 2.45 + .30 * math.sin(a), q) for a in [i * math.pi / 6 for i in range(12)]] for q in (1.05, 1.28)], shade=1.05); b.ball('red', 0, 2.45, 1.45, .2, shade=1.05); b.line('red', [(0, 2.35, 1.5), (0, 2.8, 1.66), (0, 3.25, 1.74)], .17, shade=1.1); b.line('brass', [(0, 3.2, 1.735), (0, 3.42, 1.76)], .21)
    b.line('red', [(0, 1.5, 1.08), (0, 2.2, 1.08)], .13, shade=1.02); b.box('metal', 0, 3.85, .28, .4, 1.2, 1.28)
    R = [(x - .2, y, t) for x, y, t in S if 1.3 < y < 3.9]; b.both(lambda s: (b.line('metal', [(s * x, y, z(t) + .5) for x, y, t in R], .05, shade=1.05), [b.line('metal', [(s * x, y, z(t)), (s * x, y, z(t) + .5)], .04) for x, y, t in R[::2]]))
    b.ball('red', -.86, .9, 2.35, .05, glow=.5); b.ball('green', .86, .9, 2.35, .05, glow=.5); b.both(lambda s: outboard(b, s * .42, -3.95)); return b
def patrol25():
    """Marine Patrol: the sheriff's 25-foot boat (masoncountypress.com). Its maker and shape are not published: a pilothouse patrol boat is a GUESS."""
    b = Boat(8.2, 2.6, 1.0); h, z, S = patrolhull(b, -3.35, 4.0, 1.28)
    top = wheelhouse(b, .80, -.75, 1.35, .97, 2.3, .5, .5); roofkit(b, top, .5, -.5, .72); b.box('glass', 0, .05, .42, .36, top, top + .03)
    b.both(lambda s: b.box('cushion', s * .38, -1.35, .5, .42, .95, 1.35, shade=.95)); b.box('deckshade', 0, -2.9, 1.7, .5, .95, 1.3, 'gunwale', shade=.95); b.box('metal', -.5, -2.15, .7, .6, .95, .98); b.box('metal', .5, -2.15, .7, .6, .95, .98)
    b.line('metal', [(-.3, -2.62, .95), (-.3, -2.62, 1.75), (.3, -2.62, 1.75), (.3, -2.62, .95)], .06, shade=.95)
    for i in range(1): b.line('ring', [(.86 + .2 * math.cos(a), -1.75 + .2 * math.sin(a), 1.02) for a in [i * math.pi / 8 for i in range(17)]], .1, shade=.95)
    b.box('metal', 0, 2.15, .7, .7, 1.05, 1.09, shade=1.05); b.box('metal', 0, 3.65, .25, .45, 1.2, 1.28); b.line('rope', [(.15 * math.cos(a), 2.95 + .15 * math.sin(a), 1.16) for a in [i * math.pi / 6 for i in range(13)]], .07)
    R = [(x - .2, y, t) for x, y, t in S if 1.2 < y]; b.line('metal', [(-x, y, z(t) + .5) for x, y, t in R] + [(x, y, z(t) + .5) for x, y, t in R[::-1]], .05, shade=1.05); b.both(lambda s: [b.line('metal', [(s * x, y, z(t)), (s * x, y, z(t) + .5)], .04) for x, y, t in R[::2]])
    b.ball('red', -.78, .7, 2.3, .05, glow=.5); b.ball('green', .78, .7, 2.3, .05, glow=.5); b.both(lambda s: outboard(b, s * .40, -3.72)); return b

def circle(x, y, z, r, n=16): return [(x + r * math.cos(a), y + r * math.sin(a), z) for a in [i * math.tau / n for i in range(n)]]
def drum(b, role, x, y, r, z0, z1, top=None, shade=None, r1=None, n=16): b.loft(role, [circle(x, y, z0, r, n), circle(x, y, z1, r if r1 is None else r1, n)], top, shade)
def coil(b, role, x, y, z, R, w): [b.line(role, [*circle(x, y, z + .01 * k, r), (x + r, y, z)], w, shade=z - .05 if not k else None) for k, r in enumerate(R)]
def person(b, x, y, z, vest='vest', head='dark'):
    b.box(vest, x, y, .48, .34, z, z + .55, shade=z, ch=.12, taper=.05); b.both(lambda s: b.line(vest, [(x + s * .24, y, z + .45), (x + s * .26, y + .38, z + .3)], .13)); b.ball(head, x, y + .03, z + .72, .15)
def lights(b, x, y, z, stern=None, glow=.5, r=.05):
    b.ball('red', -x, y, z, r, glow=glow); b.ball('green', x, y, z, r, glow=glow)
    if stern: b.ball('lamp', *stern, r * 1.2, glow=glow * 1.6)
def hullshape(b, S, z, low=.9, mid=.97, top='deck', bilge=.25):
    b.loft('bottom', [ring(S, lambda t: 0, low), ring(S, lambda t: bilge, (low + mid) / 2)]); b.loft('hull', [ring(S, lambda t: bilge, (low + mid) / 2), ring(S, lambda t: z(t) * .7, mid), ring(S, z)], top)
def bowrail(b, S, z, y0, h, w=.045, inset=.14, every=2, both=True):
    R = [(max(x - inset, .05), y, t) for x, y, t in S if y > y0]; b.line('metal', [(-x, y, z(t) + h) for x, y, t in R] + [(x, y, z(t) + h) for x, y, t in R[::-1]], w, shade=b.deck)
    b.both(lambda s: [b.line('metal', [(s * x, y, z(t)), (s * x, y, z(t) + h)], w * .8) for x, y, t in R[::every]])

def burned():
    """A cruiser after a fire: charred deck, the top gone to its frame, the cabin roof fallen in. For what is left of the Stardust."""
    b = Boat(9.1, 3.1, 1.25); h = bow(1.52, .40, 2.2, .72, .93); z = lambda t: .92 + .40 * t ** 1.5; S = side(h, -4.1, 4.75, 22); hullshape(b, S, z, .86, .985, 'char')
    b.both(lambda s: b.line('stripe', [(s * x, y, z(t) - .14) for x, y, t in S[12:]], .10)); b.loft('char', [ring(side(h, -4.1, 4.75, 18, .02, .985, .12), lambda t: z(t) + .005)], 'char')
    b.loft('soot', [ring(side(h, -4.1, 4.75, 8, .60, .96, .10), lambda t: z(t) + .012)], 'scorched')
    b.loft('ember', [[(-1.1, -3.6, .96), (-1.2, -1.2, .96), (-.8, .3, .96), (-.2, 1.1, .96), (.5, .7, .96), (1.05, -.2, .96), (1.15, -2.2, .96), (.9, -3.7, .96)]], 'soot')
    for x, y, w, l, a in ((-.5, -2.9, .9, .35, .3), (.45, -2.2, .7, .3, -.5), (-.7, -1.5, .5, .7, .1), (.3, -.9, .8, .22, .9), (.75, -3.2, .35, .5, .2)): b.box('char', x, y, w, l, .96, 1.16, 'ash', shade=.96, rz=a, ch=.08)
    for A in ([(-1.0, .2, 1.15), (-.98, 1.0, 1.42), (-.74, 2.0, 1.40), (-.3, 2.9, 1.30)], [(.95, .1, 1.15), (.95, .9, 1.36), (.72, 1.9, 1.38), (.3, 2.9, 1.30)], [(-.9, .9, 1.40), (-.1, 1.05, 1.1), (.9, .8, 1.36)], [(-.72, 1.9, 1.38), (.0, 1.8, 1.3), (.72, 1.8, 1.38)]): b.line('ash', A, .08, shade=1.0)
    for A in ([(-1.15, -1.9, 1.1), (-1.1, -1.8, 2.1), (-.2, -1.5, 1.7), (.6, -1.2, 1.2)], [(1.15, -.6, 1.1), (1.0, -.8, 1.9), (.3, -.5, 1.5)], [(-1.2, -.5, 1.1), (-.9, -.3, 1.6), (-.3, .2, 1.3)]): b.line('rust', A, .05, shade=1.0)
    bowrail(b, S, z, 1.8, .45); b.box('soot', 0, -4.33, 2.5, .5, .45, .52, ch=.15); return b

def charter():
    """A 34-foot charter fishing boat: a tall cabin forward with a flying bridge, a big open cockpit, rods and outriggers. Common on the lakes and the bay."""
    b = Boat(10.4, 3.7, 1.15); h = bow(1.82, .42, 2.1, .74, .90); z = lambda t: .95 + .85 * max(0, t - .1) ** 1.7; S = side(h, -4.9, 5.35, 22); hullshape(b, S, z, .84, .97)
    b.both(lambda s: (b.line('stripe', [(s * (x + .01), y, z(t) - .12) for x, y, t in S], .12), b.line('pale', [(s * (x - .07), y, z(t) + .02) for x, y, t in S], .07)))
    b.loft('deckshade', [ring(side(h, -4.9, 5.35, 18, .42, .98, .14), lambda t: z(t) + .005)], 'deck'); b.box('sole', 0, -3.25, 2.9, 2.9, .96, .97, ch=.1)
    b.box('deck', 0, -4.55, 2.6, .34, .97, 1.35, shade=.97); b.box('deckshade', -.55, -3.1, .9, .9, .97, 1.25, 'deck', shade=.97, ch=.1); b.box('cushion', .85, -2.3, .55, .55, .97, 1.4, shade=.97); b.box('deckshade', 1.15, -3.4, .45, 1.1, .97, 1.35, 'deck', shade=.97)
    b.box('deckshade', 0, -5.15, 2.9, .5, .4, .48, ch=.14)
    # cabin: sides, dark windows, a house roof that carries the bridge
    A = lambda w, k: [(x * w, y) for x, y in [(-1.38, -1.75), (-1.38, 1.3), (-1.0, 2.3), (-.45, 2.9 - k), (.45, 2.9 - k), (1.0, 2.3), (1.38, 1.3), (1.38, -1.75)]]
    b.loft('cabin', [[(x, y, 1.0) for x, y in A(1, 0)], [(x, y, 1.75) for x, y in A(.97, .1)]], shade=1.2); B, T = plan(1.30, -1.72, 1.9, .5), plan(1.18, -1.66, 1.25, .4); house(b, B, T, 1.75, 2.45)
    for i in range(6): b.line('cabin', [(*B[i], 1.75), (*T[i], 2.45)], .11)
    b.both(lambda s: b.line('cabin', [(s * 1.29, .1, 1.75), (s * 1.17, .05, 2.45)], .12)); b.line('cabin', [(0, 1.9, 1.75), (0, 1.25, 2.45)], .08)
    b.loft('cabin', [[(x, y, 2.45) for x, y in plan(1.28, -2.3, 1.35, .4)], [(x, y, 2.58) for x, y in plan(1.24, -2.26, 1.31, .4)]], 'deck', shade=1.1)
    # flying bridge: coaming, seats, console and a canvas top on legs
    b.loft('cabin', [[(x, y, 2.58) for x, y in plan(1.05, -.9, 1.05, .35)], [(x, y, 2.98) for x, y in plan(1.0, -.85, .95, .32)]], 'deck', shade=2.58); b.box('sole', 0, -.05, 1.7, 1.3, 2.985, 2.99, ch=.15); b.box('dark', 0, .55, 1.1, .2, 2.99, 3.15); b.both(lambda s: b.box('cushion', s * .42, -.2, .5, .45, 2.99, 3.3, shade=2.99, ch=.1))
    b.loft('canvas', [[(x, y, 4.05) for x, y in plan(1.05, -1.0, .75, .22)], [(x, y, 4.15) for x, y in plan(1.0, -.95, .70, .2)], [(x, y, 4.2) for x, y in plan(.7, -.8, .55, .2)]], shade=2.6)
    b.both(lambda s: [b.line('metal', [(s * 1.0, y, 2.9), (s * .98, y + .05, 4.06)], .05) for y in (-.85, .6)]); b.line('metal', [(-.97, -.9, 4.2), (-.97, -.9, 4.3), (.97, -.9, 4.3), (.97, -.9, 4.2)], .05)
    for i in range(5): b.line('dark', [(-.8 + .4 * i, -.92, 4.25), (-.95 + .475 * i, -1.9, 4.9)], .03)                                    # rods in their rack
    b.both(lambda s: (b.line('metal', [(s * 1.3, .1, 2.5), (s * 2.1, -2.3, 3.8), (s * 2.55, -4.3, 4.6)], .045), [b.line('dark', [(s * 1.62, y, 1.0), (s * 1.95, y - .6, 2.1)], .035) for y in (-2.6, -3.5)]))
    b.ball('pale', .35, -.1, 4.35, .28); b.line('dark', [(-.5, -.3, 4.2), (-.55, -.7, 6.2)], .03); bowrail(b, S, z, .6, .6); b.box('metal', 0, 5.1, .16, .7, 1.66, 1.75); b.box('glass', 0, 3.35, .5, .45, 1.5, 1.54); lights(b, .95, 1.0, 2.62, (0, -1.0, 4.45)); return b

def sailboat():
    """A 36-foot sloop under sail, the boom out to one side. Its mast is drawn short, or it would lie across the chart. GUESS."""
    b = Boat(11.0, 3.5, 1.2); h = lambda t: 1.75 * max(0, 1 - max(0, (t - .42) / .58) ** 2.0) ** .85 * (.66 + .34 * min(1, t / .42) ** .8); z = lambda t: 1.0 + .25 * abs(t - .3) ** 1.7 * 1.6; S = side(h, -5.3, 5.6, 24); hullshape(b, S, z, .80, .96)
    b.both(lambda s: (b.line('stripe', [(s * x, y, z(t) - .13) for x, y, t in S], .07), b.line('teak', [(s * (x - .05), y, z(t) + .03) for x, y, t in S], .06))); b.loft('deckshade', [ring(side(h, -5.3, 5.6, 20, .02, .985, .1), lambda t: z(t) + .01)], 'deck')
    R = lambda k: [(x * k, y) for x, y in [(-1.02, -1.5), (-1.1, .3), (-.95, 1.6), (-.45, 2.8), (.45, 2.8), (.95, 1.6), (1.1, .3), (1.02, -1.5)]]; b.loft('cabin', [[(x, y, 1.05) for x, y in R(1)], [(x, y, 1.42) for x, y in R(.95)], [(x, y, 1.52) for x, y in R(.78)]], shade=1.05)
    b.both(lambda s: (b.sheet('glass', [(s * 1.06, -1.0, 1.16), (s * 1.09, .2, 1.16), (s * 1.04, .2, 1.36), (s * 1.01, -1.0, 1.36)], s), b.line('teak', [(s * .7, -1.2, 1.56), (s * .74, .6, 1.56), (s * .55, 1.9, 1.52)], .05))); b.box('glass', 0, 1.75, .5, .5, 1.5, 1.56); b.box('canvasdark', 0, -1.3, 1.5, .8, 1.5, 1.75, 'canvas', shade=1.1, ch=.15)
    b.box('sole', 0, -3.3, 1.0, 2.6, 1.05, 1.07, ch=.1); b.both(lambda s: b.box('teak', s * .8, -3.2, .5, 2.4, 1.07, 1.3, shade=1.06, ch=.08)); b.line('metal', [*circle(0, -4.1, 1.6, .42), (.42, -4.1, 1.6)], .05, shade=1.07); b.box('pale', 0, -3.9, .25, .25, 1.07, 1.6); person(b, .45, -4.1, 1.1, 'vest'); person(b, -.7, -2.7, 1.3, 'canvas')
    bowrail(b, S, z, 4.0, .6); b.both(lambda s: b.line('metal', [(s * (x - .08), y, z(t) + .55) for x, y, t in S[2:22]], .018))
    M, H = (0, 1.35), 9.0
    def patch(tack, clew, top, belly, n=6):
        """A sail from its foot to its head, curved away from the wind."""
        P = lambda u, v: tuple((tack[i] + (clew[i] - tack[i]) * u) * (1 - v) + top[i] * v + belly[i] * math.sin(math.pi * u) * (1 - v) for i in range(3))
        for i in range(n):
            for j in range(4): a, c, d, e = i / n, (i + 1) / n, j / 4, (j + 1) / 4; b.sheet('sail', [P(a, d), P(c, d), P(c, e), P(a, e)])
    b.line('sailshade', [(0, 1.2, 1.55), (1.2, -.6, 1.55), (1.75, -2.5, 1.1)], .5, shade=1.1); patch((0, 5.35, 1.5), (1.45, .55, 1.9), (0, 1.5, H - .8), (.55, .1, 0)); b.line('metal', [(*M, 1.5), (*M, H)], .13); b.line('metal', [(0, 1.3, 1.95), (1.95, -2.75, 1.95)], .13); patch((0, 1.25, 2.0), (1.9, -2.7, 2.0), (.1, 1.0, H), (.45, .25, 0)); b.line('metal', [(0, 5.4, 1.5), (*M, H - .7)], .025)
    lights(b, .3, 5.0, 1.75, (0, -5.1, 1.5)); return b

def towboat():
    """A commercial tow boat of 27 feet: a working collar, a pilothouse, a tow post and big cleats (the kinds of boat in boatingmag.com, "The Boat Choices of TowBoatUS Captains")."""
    b = Boat(8.5, 3.0, 1.0); h, z, S = patrolhull(b, -3.5, 4.1, 1.30); b.both(lambda s: b.line('collar', [(s * (x + .05), y, z(t) - .03) for x, y, t in S[:-1]] + [(s * .06, 4.15, 1.28)], .34)); b.both(lambda s: [b.line('dark', [(s * (S[i][0] - .06), S[i][1], z(S[i][2]) + .12), (s * (S[i][0] + .2), S[i][1], z(S[i][2]) + .05)], .05) for i in range(1, 20, 3)])
    top = wheelhouse(b, .85, -.35, 1.75, .97, 2.35, .25, .4); b.box('roofmark', 0, .55, 1.0, 1.0, top, top + .01); b.box('amber', 0, 1.1, .9, .15, top, top + .13, shade=top); b.ball('amber', 0, 1.1, top + .15, .06, glow=.9); b.ball('pale', 0, .1, top + .2, .26, shade=top); b.line('metal', [(-.6, -.2, top), (-.55, -.2, top + .8), (.55, -.2, top + .8), (.6, -.2, top)], .06, shade=top)
    b.both(lambda s: b.line('dark', [(s * .7, -.1, top), (s * .74, -.5, top + 1.7)], .025)); b.line('metal', [(-.5, -1.75, .95), (-.5, -1.75, 1.75), (.5, -1.75, 1.75), (.5, -1.75, .95)], .10, shade=.95); b.line('metal', [(0, -1.75, 1.75), (0, -1.15, .97)], .08); drum(b, 'metal', 0, -1.75, .1, 1.0, 1.9, shade=.95)
    coil(b, 'rope', .62, -2.55, 1.0, (.34, .25, .16), .085); coil(b, 'hose', -.65, -2.6, 1.0, (.30, .2), .09); b.box('red', -.85, -1.1, .42, .5, .95, 1.35, shade=.95); b.both(lambda s: [b.box('metal', s * 1.02, y, .1, .34, 1.0, 1.12) for y in (-3.0, 2.4)]); b.box('metal', 0, 2.5, .6, .6, 1.05, 1.09); drum(b, 'metal', 0, 3.3, .09, 1.1, 1.5, shade=1.1); lights(b, .84, 1.0, 2.35); b.both(lambda s: outboard(b, s * .42, -3.88)); return b

def tug():
    """A harbor tug of about 75 feet: rounded all over, tires and fenders, a tall house forward, one stack, a winch aft."""
    b = Boat(23, 7.6, 2.3); h = lambda t: 3.7 * max(0, 1 - max(0, (t - .55) / .45) ** 2.6) ** .6 * (1 - .32 * max(0, 1 - t / .14) ** 2.2); z = lambda t: 2.0 + 1.5 * max(0, t - .35) ** 1.6; S = side(h, -11.3, 11.3, 26); hullshape(b, S, z, .84, .97, 'sole', .4)
    b.both(lambda s: (b.line('dark', [(s * x, y, z(t) - .25) for x, y, t in S], .5), b.line('hull', [(s * (x - .25), y, z(t) + .45) for x, y, t in S[1:]], .22))); b.both(lambda s: [b.line('tire', [*circle(s * (S[i][0] + .1), S[i][1], z(S[i][2]) - .35, .42, 10)], .28) for i in range(3, 21, 3)]); b.line('tire', [(-1.5, 11.0, 2.7), (0, 11.5, 2.75), (1.5, 11.0, 2.7)], .9)
    A = lambda w, y0, y1: [(-w, y0), (-w, y1 - 1.8), (-w * .55, y1), (w * .55, y1), (w, y1 - 1.8), (w, y0)]
    b.loft('cabin', [[(x, y, 2.2) for x, y in A(2.35, -3.2, 6.0)], [(x, y, 4.7) for x, y in A(2.3, -3.15, 5.9)]], 'deck', shade=2.2); [b.both(lambda s: b.sheet('glass', [(s * 2.34, y, 3.3), (s * 2.34, y + .7, 3.3), (s * 2.32, y + .7, 3.95), (s * 2.32, y, 3.95)], s)) for y in (-1.8, -.2, 1.4, 2.9)]
    b.loft('trim', [[(x, y, 4.7) for x, y in A(1.75, 1.2, 5.2)], [(x, y, 5.6) for x, y in A(1.75, 1.2, 5.2)]], shade=4.7); P, Q = A(1.72, 1.25, 5.1), A(1.62, 1.35, 4.9); house(b, P, Q, 5.6, 6.5)
    for i in range(6): b.line('cabin', [(*P[i], 5.6), (*Q[i], 6.5)], .16)
    b.loft('roof', [[(x, y, 6.5) for x, y in A(1.9, 1.0, 5.3)], [(x, y, 6.7) for x, y in A(1.8, 1.1, 5.2)]], shade=4.7); b.line('metal', [(0, 1.6, 6.7), (0, 1.5, 9.5)], .16); b.line('metal', [(-.9, 1.55, 8.3), (.9, 1.55, 8.3)], .1); b.box('pale', 0, 2.4, 1.5, .25, 6.95, 7.15, shade=6.7); b.ball('lamp', 0, 1.5, 9.5, .16, glow=1.6); b.box('dark', 0, 4.4, .6, .3, 6.7, 7.0, shade=6.7)
    b.loft('stack', [circle(0, -.9, 4.7, .85, 14), circle(0, -1.05, 7.1, .75, 14)], 'dark', shade=4.7); b.line('trim', [*circle(0, -1.02, 6.6, .79, 14), (.79, -1.02, 6.6)], .28); b.both(lambda s: b.box('metal', s * 1.5, -1.6, .7, 1.0, 4.7, 5.3, shade=4.7));
    drum(b, 'metal', 0, -4.8, .5, 2.1, 3.1, shade=2.1); b.line('rope', [(-.85, -4.9, 2.9), (.85, -4.9, 2.9)], .95, shade=2.1); b.both(lambda s: b.box('dark', s * 1.05, -4.9, .25, 1.4, 2.1, 3.4, shade=2.1)); b.box('dark', 0, -7.0, 1.8, .4, 2.1, 3.0, shade=2.1); b.line('rope', [(0, -5.4, 3.0), (0, -10.8, 2.5)], .14); coil(b, 'rope', -1.6, -8.3, 2.1, (.7, .5, .3), .2); coil(b, 'rope', 1.5, 8.0, 2.8, (.6, .4), .2); b.both(lambda s: b.box('dark', s * .5, 8.4, .25, .9, 2.8, 3.6, shade=2.7)); lights(b, 1.9, 3.5, 5.9, glow=1.3, r=.15); return b

def fishtug():
    """A Great Lakes fish tug of about 45 feet: decked over from bow to stern, with the pilothouse set aft (Wikipedia, "Fish tug")."""
    b = Boat(13.7, 4.3, 2.0); h = bow(2.1, .50, 2.3, .72, .86); z = lambda t: 1.5 + .5 * max(0, t - .3) ** 1.5; S = side(h, -6.6, 6.9, 24); hullshape(b, S, z, .86, .97, 'deckshade', .3); b.both(lambda s: b.line('dark', [(s * x, y, z(t) - .15) for x, y, t in S], .18))
    H = side(h, -6.6, 6.9, 22, .03, .95, .12); b.loft('cabin', [ring(H, lambda t: z(t)), ring(H, lambda t: z(t) + 1.35, .94), ring(H, lambda t: z(t) + 1.62, .70)], 'roof', shade=1.5); b.line('pale', [(0, -6.0, 3.25), (0, 5.4, 3.6)], .07)
    b.both(lambda s: [b.sheet('glass', [(s * 2.02, y, 2.15), (s * 2.02, y + .55, 2.15), (s * 1.98, y + .55, 2.6), (s * 1.98, y, 2.6)], s) for y in (-4.6, -2.9, .2, 1.6)]); b.both(lambda s: b.sheet('sole', [(s * 2.03, -1.6, 1.6), (s * 2.03, -.4, 1.6), (s * 1.97, -.4, 2.8), (s * 1.97, -1.6, 2.8)], s))
    P, Q = plan(1.15, -4.3, -1.9, .4), plan(1.08, -4.25, -2.05, .38); b.loft('cabin', [[(x, y, 3.0) for x, y in P], [(x, y, 3.65) for x, y in P]], shade=3.1); house(b, P, Q, 3.65, 4.25)
    for i in range(6): b.line('cabin', [(*P[i], 3.65), (*Q[i], 4.25)], .12)
    b.loft('roof', [[(x, y, 4.25) for x, y in plan(1.25, -4.45, -1.8, .4)], [(x, y, 4.38) for x, y in plan(1.2, -4.4, -1.85, .4)]], shade=3.2); b.line('metal', [(0, -3.9, 4.38), (0, -3.95, 6.6)], .09); b.ball('pale', .4, -3.0, 4.6, .32, shade=4.38); b.ball('lamp', 0, -3.95, 6.6, .1, glow=1)
    drum(b, 'dark', .5, -5.2, .18, 3.1, 4.5, shade=3.2); b.box('dark', -.2, -.6, .9, .9, 3.25, 3.34, shade=3.2); b.box('canvas', 0, 1.7, 1.1, 1.6, 3.35, 3.7, shade=3.3, ch=.2); b.box('metal', 0, 6.3, .25, .9, 2.0, 2.2); lights(b, 1.2, -2.3, 4.0, glow=.8, r=.08); return b

def airboat():
    """The county's airboat, about 24 feet by 7 and a half: a flat hull, raised seats, and a caged propeller with its rudders behind."""
    b = Boat(7.3, 2.35, .65); h = lambda t: 1.15 * (1 - max(0, (t - .72) / .28) ** 2.4 * .42); z = lambda t: .55 + .35 * max(0, t - .7) ** 1.3 * 2; S = side(h, -3.3, 3.6, 16); hullshape(b, S, z, .93, .99, 'nonskid', .2); b.both(lambda s: (b.line('trim', [(s * x, y, z(t)) for x, y, t in S], .09), b.line('metal', [(s * 1.05, 2.0, .6), (s * 1.05, 1.9, 1.25), (s * 1.05, -.6, 1.25), (s * 1.05, -.7, .6)], .05, shade=.6)))
    b.box('metal', 0, 2.5, 1.5, .9, .62, .66); b.box('ring', 0, 1.5, .9, .5, .6, .85, shade=.6, ch=.12); b.box('cabin', 0, .55, 1.7, .6, .6, .95, 'cushion', shade=.6); b.both(lambda s: b.box('cushion', s * .42, -.35, .6, .5, .95, 1.55, shade=.6, ch=.1)); person(b, -.42, -.35, 1.5, 'vest', 'pale'); b.line('metal', [(-.75, -.6, .6), (-.7, -.6, 2.5), (.7, -.6, 2.5), (.75, -.6, .6)], .06, shade=.6); b.both(lambda s: b.ball('blue', s * .4, -.6, 2.58, .09, glow=.8))
    b.box('dark', 0, -1.35, .8, 1.0, .8, 1.5, shade=.6); b.both(lambda s: b.box('metal', s * .28, -1.35, .18, .85, 1.5, 1.62)); b.box('red', 0, -1.35, .2, .7, 1.5, 1.6)
    # the cage stands on edge across the boat: two hoops with wires, the propeller between
    hoop = lambda y, r: [(r * math.cos(a), y, 1.75 + r * math.sin(a)) for a in [i * math.tau / 24 for i in range(25)]]
    b.line('metal', hoop(-2.45, 1.05), .07, shade=.6); b.line('dark', [(-.9, -2.2, 1.5), (.9, -2.2, 2.0)], .16); b.line('dark', [(.25, -2.2, .9), (-.25, -2.2, 2.6)], .14); b.ball('metal', 0, -2.15, 1.75, .14); b.line('metal', hoop(-1.9, 1.05), .07)
    for a in range(12): q = a * math.tau / 12; b.line('metal', [(1.05 * math.cos(q), -1.9, 1.75 + 1.05 * math.sin(q)), (1.05 * math.cos(q), -2.45, 1.75 + 1.05 * math.sin(q))], .035)
    b.both(lambda s: b.loft('hull', [[(s * .5 - .04, -3.2, 1.0), (s * .5 - .04, -2.6, 1.0), (s * .5 + .04, -2.6, 1.0), (s * .5 + .04, -3.2, 1.0)], [(s * .5 - .04, -3.15, 2.6), (s * .5 - .04, -2.65, 2.6), (s * .5 + .04, -2.65, 2.6), (s * .5 + .04, -3.15, 2.6)]], 'trim', shade=.6)); lights(b, 1.05, 2.3, .95, (0, -.6, 2.75)); return b

def jetski():
    """The fire department's jet ski with two aboard and a rescue sled behind."""
    b = Boat(4.9, 1.3, .55); SL = side(lambda t: .58 * max(0, 1 - max(0, (t - .6) / .4) ** 2.4) ** .6, -2.5, -.95, 10); b.loft('sled', [ring(SL, lambda t: .05), ring(SL, lambda t: .28)], shade=None); b.line('dark', [(-.3, -2.3, .3), (-.3, -1.4, .3)], .05); b.line('dark', [(.3, -2.3, .3), (.3, -1.4, .3)], .05)
    S = side(lambda t: .58 * max(0, 1 - max(0, (t - .45) / .55) ** 2.2) ** .7 * (.85 + .15 * min(1, 5 * t)), -1.0, 2.35, 16); z = lambda t: .42 + .18 * t; b.loft('hull', [ring(S, lambda t: 0, .8), ring(S, z)], 'deck'); b.both(lambda s: b.line('trim', [(s * x, y, z(t)) for x, y, t in S], .09)); b.both(lambda s: b.box('nonskid', s * .38, .05, .2, 1.7, .46, .47, ch=.05))
    b.loft('hull', [[(x, y, .55) for x, y in [(-.34, .8), (-.3, 1.7), (-.1, 2.1), (.1, 2.1), (.3, 1.7), (.34, .8)]], [(x, y, .85) for x, y in [(-.26, .85), (-.2, 1.4), (-.07, 1.75), (.07, 1.75), (.2, 1.4), (.26, .85)]]], shade=.5); b.box('seat', 0, .0, .38, 1.5, .5, .85, shade=.5, ch=.12, taper=.04); b.line('dark', [(-.4, .78, 1.02), (0, .9, 1.0), (.4, .78, 1.02)], .08, shade=.5); person(b, 0, .3, .85, 'vest', 'red'); person(b, 0, -.35, .85, 'vest', 'red'); b.ball('blue', 0, 1.3, .9, .05, glow=.5); return b

def fireboat38():
    """Fire Boat 12: a 38-foot boat with three outboards and two fire monitors (wavy.com)."""
    b = Boat(12.2, 3.7, 1.15); h, z, S = patrolhull(b, -5.0, 6.0, 1.8); b.both(lambda s: b.line('dark', [(s * 1.72, -2.9, 1.0), (s * 1.72, -1.7, 1.0)], .08)); top = wheelhouse(b, 1.25, -1.9, 2.3, .97, 2.75, .2, .55); b.box('roofmark', 0, .0, 1.5, 1.2, top, top + .01); b.box('glass', 0, 1.1, .8, .4, top, top + .03); roofkit(b, top, 1.65, -1.35, 1.15, 'both')
    def monitor(x, y, q, f=1): drum(b, 'metal', x, y, .32, q, q + .3, shade=q, n=12); b.ball('red', x, y, q + .45, .24, shade=q); b.line('red', [(x, y - .1, q + .5), (x, y + .55, q + .7), (x, y + 1.15, q + .8)], .2, shade=q); b.line('brass', [(x, y + 1.1, q + .8), (x, y + 1.35, q + .84)], .25)
    monitor(0, 3.5, 1.15); monitor(0, -.55, top); b.box('red', 0, -3.1, 1.5, 1.2, .95, 1.6, 'metal', shade=.95, ch=.1); b.both(lambda s: [b.ball('brass', s * .92, y, 1.2, .13, shade=.95) for y in (-3.5, -3.1, -2.7)]); coil(b, 'hose', -1.1, -4.25, 1.02, (.38, .28, .18), .1); coil(b, 'hose', 1.1, -4.25, 1.02, (.38, .28, .18), .1); b.box('metal', 0, 5.5, .3, .6, 1.3, 1.4); bowrail(b, S, z, 2.6, .55, inset=.25)
    lights(b, 1.2, 1.5, 2.75); [outboard(b, x, -5.42, s=1.1) for x in (-.72, 0, .72)]; return b

def response45():
    """The 45-foot response boat at Marquette and Little Creek: 44 ft 9 in by 14 ft 8 in, two waterjets, so no engines show at the stern (Wikipedia). GUESS: its deck gear and colors. No emblem, no stripe, no number."""
    b = Boat(13.64, 4.46, 1.45); h = bow(2.12, .50, 2.5, .68, .95); z = lambda t: 1.35 + .6 * max(0, t - .25) ** 1.5; S = side(h, -6.5, 6.7, 24); hullshape(b, S, z, .84, .98, 'gunwale', .35)
    b.loft('nonskid', [ring(side(h, -6.5, 6.7, 22, .015, .975, .22), lambda t: z(t) + .005)], 'nonskid'); b.both(lambda s: b.line('collar', [(s * (x + .04), y, z(t) - .08) for x, y, t in S[:-1]] + [(s * .08, 6.78, z(1) - .06)], .40)); b.both(lambda s: [b.line('dark', [(s * (S[i][0] - .1), S[i][1], z(S[i][2]) + .13), (s * (S[i][0] + .2), S[i][1], z(S[i][2]) + .02)], .05) for i in range(1, 22, 3)])
    b.box('metal', 0, -6.72, 3.0, .6, .5, .6, ch=.1); b.both(lambda s: b.box('dark', s * .75, -6.75, .7, .5, .6, .68)); top = wheelhouse(b, 1.45, -2.3, 2.6, 1.4, 3.3, .7, .75); b.both(lambda s: b.box('nonskid', s * .75, -.2, .5, 1.8, top, top + .01)); b.box('glass', 0, 1.0, .6, .5, top, top + .03)
    b.both(lambda s: b.line('metal', [(s * 1.25, -2.0, top), (s * .95, -1.7, top + 1.3), (s * .3, -1.6, top + 1.5)], .11, shade=top)); b.box('metal', 0, -1.6, 1.3, .4, top + 1.42, top + 1.5, shade=top); [b.ball('pale', 0, -1.6, top + q, r, shade=top if q < 1.6 else None) for r, q in ((.42, 1.58), (.40, 1.78), (.26, 1.9))]; b.box('dark', 0, 1.45, 1.5, .2, top, top + .1, shade=top); b.both(lambda s: (b.box('blue', s * .45, 1.45, .6, .18, top + .04, top + .2), b.ball('blue', s * .45, 1.45, top + .2, .07, glow=1.2), b.line('dark', [(s * 1.15, -1.9, top), (s * 1.25, -2.6, top + 2.6)], .03)))
    b.box('deckshade', 0, -3.6, 1.6, 1.5, 1.4, 1.65, 'metal', shade=1.4); drum(b, 'metal', 0, -5.0, .12, 1.4, 2.5, shade=1.4); b.line('metal', [(-.55, -5.0, 2.2), (.55, -5.0, 2.2)], .1, shade=1.4); coil(b, 'rope', -1.3, -5.5, 1.43, (.36, .25), .1); b.line('ring', [*circle(1.35, -5.3, 1.45, .3), (1.65, -5.3, 1.45)], .13, shade=1.4); b.both(lambda s: b.line('metal', [(s * 1.8, -2.6, 1.4), (s * 1.8, -2.6, 2.3), (s * 1.8, -6.1, 2.3), (s * 1.8, -6.1, 1.4)], .05, shade=1.4))
    b.box('metal', 0, 4.1, .9, .9, 1.55, 1.6, shade=1.5); drum(b, 'metal', 0, 5.4, .1, 1.7, 2.2, shade=1.6); bowrail(b, S, z, 2.6, .75, .06, .3); lights(b, 1.42, 1.6, 3.2, (0, -1.9, top + 2.2), .9, .08); return b

def lifeboat47():
    """The 47-foot motor lifeboat from Station Manistee: 47 ft 11 in by 14 ft, a high bow, a pilothouse amidships with an open bridge on its roof, and a low recess in each side for lifting people aboard. GUESS: its deck gear, proportions and colors. No emblem, no stripe, no number."""
    b = Boat(14.6, 4.27, 1.5); h = bow(2.10, .42, 2.2, .74, .93); z = lambda t: 1.25 + 1.0 * max(0, t - .35) ** 1.4; S = side(h, -7.1, 7.15, 26); hullshape(b, S, z, .82, .97, 'gunwale', .35)
    b.loft('nonskid', [ring(side(h, -7.1, 7.15, 24, .015, .975, .16), lambda t: z(t) + .005)], 'nonskid'); b.both(lambda s: b.line('dark', [(s * (x + .02), y, z(t) - .16) for x, y, t in S[:-1]] + [(s * .06, 7.2, z(1) - .14)], .13))
    # the recesses in the sides, the engine hatches, the towing bitt and its reel
    b.both(lambda s: (b.box('deckshade', s * 1.72, -2.9, .62, 1.9, 1.02, 1.27, 'dark', shade=1.25), b.line('metal', [(s * 1.38, -3.8, 1.3), (s * 1.38, -3.8, 2.05), (s * 1.38, -2.0, 2.05), (s * 1.38, -2.0, 1.3)], .05, shade=1.3)))
    b.both(lambda s: b.box('deckshade', s * .62, -4.0, 1.0, 1.5, 1.26, 1.42, 'metal', shade=1.26)); b.line('metal', [(0, -5.35, 1.3), (0, -5.35, 2.1)], .22, shade=1.3); b.line('metal', [(-.45, -5.35, 1.95), (.45, -5.35, 1.95)], .12, shade=1.3)
    b.box('dark', 0, -6.35, 1.1, .5, 1.3, 1.75, shade=1.3); b.line('rope', [(-.42, -6.35, 1.78), (.42, -6.35, 1.78)], .34); coil(b, 'rope', 1.2, -6.1, 1.28, (.34, .22), .1); b.line('ring', [*circle(-1.3, -5.9, 1.3, .3), (-1.0, -5.9, 1.3)], .13, shade=1.3)
    b.both(lambda s: b.line('metal', [(s * 1.72, -4.1, 1.3), (s * 1.72, -4.1, 2.1), (s * 1.66, -6.9, 2.1), (s * 1.66, -6.9, 1.3)], .05, shade=1.3)); b.line('metal', [(-1.66, -6.95, 2.1), (1.66, -6.95, 2.1)], .05, shade=1.3)
    top = wheelhouse(b, 1.42, -1.95, 2.35, 1.4, 3.05, .75, .7)
    # the open bridge: a low wall, a windscreen, two seats and a console
    W = [(-1.05, -1.5), (-1.05, .55), (-.7, 1.0), (.7, 1.0), (1.05, .55), (1.05, -1.5)]; b.loft('nonskid', [[(x * .96, y, top + .01) for x, y in W]], 'nonskid')
    b.line('cabin', [(x, y, top + .32) for x, y in W], .15, shade=top); b.line('glass', [(x * .97, y - .06, top + .58) for x, y in W[1:5]], .17); b.box('helm', 0, .55, 1.3, .36, top, top + .55, shade=top); b.both(lambda s: b.box('dark', s * .5, -.35, .48, .5, top, top + .6, shade=top))
    # the mast aft of it, with the radar and the blue light
    b.both(lambda s: b.line('metal', [(s * .8, -1.85, top), (s * .22, -1.6, top + 1.9)], .11, shade=top)); b.box('metal', 0, -1.6, .8, .36, top + 1.45, top + 1.53, shade=top); [b.ball('pale', 0, -1.55, top + q, r, shade=top if q < 1.7 else None) for r, q in ((.36, 1.66), (.33, 1.82), (.2, 1.92))]; b.ball('blue', 0, -1.95, top + 2.0, .09, glow=1.2)
    b.both(lambda s: b.line('dark', [(s * .95, -1.7, top + .3), (s * 1.05, -2.3, top + 2.5)], .03))
    b.box('metal', 0, 3.6, .8, .8, 1.66, 1.74, shade=1.6); drum(b, 'metal', 0, 5.4, .11, 1.95, 2.4, shade=1.9); b.box('dark', 0, 6.3, .16, .8, 2.1, 2.2); bowrail(b, S, z, 2.3, .8, .06, .22); lights(b, 1.38, 1.5, 2.9, (0, -1.6, top + 2.15), .9, .08); return b

def cutter():
    """A 154-foot patrol cutter, 25 feet wide (uscg.mil, article 1822563). GUESS: where things stand on deck. White, with no stripe and no number."""
    b = Boat(46.9, 7.7, 3.6); h = bow(3.8, .42, 2.0, .78, .88); z = lambda t: 2.9 + 2.0 * max(0, t - .3) ** 1.6; S = side(h, -23.2, 23.5, 28); hullshape(b, S, z, .78, .95, 'nonskid', .5); b.both(lambda s: b.line('pale', [(s * (x - .08), y, z(t) + .05) for x, y, t in S], .18))
    b.box('dark', 0, -20.9, 3.0, 4.4, 2.2, 2.95, 'bottom', ch=.3); b.loft('collar', [[(x, y, 3.0) for x, y in plan(1.05, -22.6, -17.2, 1.4)], [(x, y, 3.7) for x, y in plan(1.0, -22.5, -17.3, 1.3)]], 'nonskid', shade=2.95); b.box('dark', 0, -20.0, .7, 1.2, 3.7, 4.4, shade=3.7)           # the small boat in its notch at the stern
    b.both(lambda s: b.box('pale', s * 2.7, -20.5, 1.2, 4.6, 2.9, 3.4, 'gunwale', shade=2.9)); b.loft('cabin', [[(x, y, 3.2) for x, y in plan(2.7, -15.5, 7.0, 2.2)], [(x, y, 5.9) for x, y in plan(2.6, -15.3, 6.6, 2.1)]], 'gunwale', shade=3.2)
    b.both(lambda s: [b.sheet('glass', [(s * 2.68, y, 4.4), (s * 2.68, y + .7, 4.4), (s * 2.65, y + .7, 5.0), (s * 2.65, y, 5.0)], s) for y in (-12, -9, -6, -3, 0, 3)]); b.loft('cabin', [[(x, y, 5.9) for x, y in plan(2.3, -5.0, 5.2, 1.7)], [(x, y, 6.9) for x, y in plan(2.3, -5.0, 5.2, 1.7)]], shade=5.9); P, Q = plan(2.28, -3.0, 5.1, 1.7), plan(2.15, -2.8, 4.6, 1.6); house(b, P, Q, 6.9, 8.0)
    for i in range(6): b.line('cabin', [(*P[i], 6.9), (*Q[i], 8.0)], .2)
    b.loft('roof', [[(x, y, 8.0) for x, y in plan(2.4, -3.4, 5.0, 1.7)], [(x, y, 8.25) for x, y in plan(2.3, -3.3, 4.9, 1.6)]], shade=5.9); b.both(lambda s: b.line('metal', [(s * 1.3, -2.4, 8.2), (s * .3, -2.8, 12.4)], .25, shade=8.25)); b.line('metal', [(-1.7, -2.7, 11.2), (1.7, -2.7, 11.2)], .2, shade=8.25); b.ball('pale', 0, -2.7, 12.6, .7, shade=8.25); b.ball('pale', -1.2, .6, 8.8, .65, shade=8.25); b.ball('pale', 1.2, 1.4, 8.7, .5, shade=8.25); b.ball('lamp', 0, -2.7, 13.5, .25, glow=3)
    b.box('dark', 0, -10.0, 2.6, 3.0, 5.9, 7.2, shade=5.9); b.both(lambda s: b.loft('ring', [circle(s * 1.9, -13.6, 5.9, .55, 10), circle(s * 1.9, -13.6, 6.8, .5, 10)], 'pale', shade=5.9)); drum(b, 'cabin', 0, 11.2, 1.1, 3.6, 4.6, shade=3.5); b.box('cabin', 0, 11.1, 1.5, 2.0, 4.6, 5.6, shade=3.6, ch=.3); b.line('dark', [(0, 12.0, 5.2), (0, 14.6, 5.4)], .2, shade=3.7)
    b.box('metal', 0, 17.5, 1.4, 1.4, 4.1, 4.5, shade=4.1); b.both(lambda s: b.box('dark', s * .6, 20.3, .3, 1.2, 4.6, 5.0)); bowrail(b, S, z, 8, 1.0, .1, .3); lights(b, 2.35, 2.5, 7.3, glow=2, r=.2); return b

def laker():
    """A lake freighter of 630 feet, self-unloading: hatches the length of the deck, the boom over them, the house at the stern (Wikipedia, "Lake freighter"). GUESS: 68 feet wide."""
    b = Boat(192, 20.7, 12); h = lambda t: 10.3 * max(0, 1 - max(0, (t - .90) / .10) ** 2.4) ** .55 * (1 - .25 * max(0, 1 - t / .05) ** 2); z = lambda t: 10 + 2.5 * max(0, t - .93) * 14; S = side(h, -95.5, 96, 40); hullshape(b, S, z, .95, 1, 'maindeck', 1.5); b.both(lambda s: b.line('pale', [(s * (x - .3), y, z(t) + .8) for x, y, t in S[3:]], .35))
    for i in range(20): b.box('hatch', 0, -52 + 6.3 * i, 13.6, 4.3, 10, 11.5, shade=10, ch=.3)
    b.both(lambda s: b.line('deckline', [(s * 8.2, -60, 10.1), (s * 8.2, 74, 10.1)], .5)); drum(b, 'cabin', 0, -56, 2.6, 10, 16, shade=10); b.both(lambda s: b.line('boom', [(s * 1.5, -56, 17), (s * 1.1, 24, 16)], .6, shade=11)); [b.line('boom', [((-1) ** i * 1.4, -54 + 5 * i, 16.9), (-(-1) ** i * 1.4, -49 + 5 * i, 16.8)], .35) for i in range(15)]; b.line('metal', [(0, -57, 27), (0, 14, 17)], .3)
    b.loft('cabin', [[(x, y, 10) for x, y in plan(8.6, -92, -64, 2)], [(x, y, 19) for x, y in plan(8.6, -92, -64, 2)]], 'deckgreen', shade=10); b.loft('cabin', [[(x, y, 19) for x, y in plan(7.4, -84, -66, 2)], [(x, y, 25) for x, y in plan(7.4, -84, -66, 2)]], 'deckgreen', shade=19); P, Q = plan(9.6, -73, -66.5, 1.5), plan(9.4, -72.8, -67.2, 1.5); b.loft('cabin', [[(x, y, 25) for x, y in P], [(x, y, 26.5) for x, y in P]], shade=19); house(b, P, Q, 26.5, 28.2); b.loft('roof', [[(x, y, 28.2) for x, y in plan(9.9, -73.4, -66.2, 1.5)], [(x, y, 28.8) for x, y in plan(9.7, -73.2, -66.4, 1.5)]], shade=19)
    b.line('metal', [(0, -70.5, 28.8), (0, -70.5, 37)], .6); b.line('metal', [(-3, -70.5, 32), (3, -70.5, 32)], .4); b.loft('stack', [[(x, y, 19) for x, y in plan(2.6, -89, -82.5, 1.5)], [(x, y, 31) for x, y in plan(2.3, -88.8, -83.2, 1.4)]], 'dark', shade=19); b.both(lambda s: b.loft('ring', [[(x + s * 6.3, y, 19) for x, y in plan(1.1, -82, -75.5, .9)], [(x + s * 6.3, y, 21) for x, y in plan(1.0, -81.8, -75.7, .9)]], shade=19))
    b.box('metal', 0, 82, 5, 3, 11.5, 13.5, shade=11); b.line('metal', [(0, 87, 12.5), (0, 87, 24)], .5); b.ball('lamp', 0, 87, 24, .9, glow=8); b.ball('lamp', 0, -70.5, 37, .9, glow=8); lights(b, 9.9, -69, 27, glow=8, r=.9); return b

def bulker():
    """An ocean-going cargo ship of 630 feet: five wide hatches, four deck cranes, the house and funnel at the stern."""
    b = Boat(192, 30, 13); h = lambda t: 15 * max(0, 1 - max(0, (t - .84) / .16) ** 2.0) ** .7 * (1 - .22 * max(0, 1 - t / .08) ** 2); z = lambda t: 12 + 3 * (1 if t > .93 else max(0, (t - .9) / .03)); S = side(h, -95.5, 96, 44); hullshape(b, S, z, .93, 1, 'maindeck', 2)
    for i in range(5): y = -42 + 25.5 * i; b.box('hatch', 0, y, 17, 17.5, 12, 14.5, shade=12, ch=.5); b.line('deckline', [(0, y - 8.5, 14.6), (0, y + 8.5, 14.6)], .5); [b.line('deckline', [(-8.3, y + d, 14.6), (8.3, y + d, 14.6)], .35) for d in (-4.4, 0, 4.4)]
    for i in range(4): y = -29.3 + 25.5 * i; drum(b, 'crane', 0, y, 1.8, 12, 23, shade=12); b.box('crane', 0, y, 4.6, 4.6, 23, 27, shade=14, ch=.6); b.both(lambda s: b.line('crane', [(s * 1.4, y + 2, 25), (s * .5, y + 21, 20)], .8, shade=14))
    b.loft('cabin', [[(x, y, 12) for x, y in plan(13, -88, -60, 2)], [(x, y, 17) for x, y in plan(13, -88, -60, 2)]], 'deckgreen', shade=12); b.loft('cabin', [[(x, y, 17) for x, y in plan(10, -78, -61, 1.5)], [(x, y, 29) for x, y in plan(10, -78, -61, 1.5)]], 'deckgreen', shade=17); P, Q = plan(14.6, -68, -60.5, 1.5), plan(14.4, -67.8, -61.2, 1.5); b.loft('cabin', [[(x, y, 29) for x, y in P], [(x, y, 30.5) for x, y in P]], shade=17); house(b, P, Q, 30.5, 32.3); b.loft('roof', [[(x, y, 32.3) for x, y in plan(14.8, -68.4, -60.3, 1.5)], [(x, y, 33) for x, y in plan(14.6, -68.2, -60.5, 1.5)]], shade=17)
    b.loft('stack', [[(x, y, 17) for x, y in plan(3.2, -87, -80, 1.8)], [(x, y, 34) for x, y in plan(2.9, -86.8, -80.6, 1.7)]], 'dark', shade=17); b.line('metal', [(0, -64, 33), (0, -64, 43)], .7); b.line('metal', [(-4, -64, 37), (4, -64, 37)], .4); b.loft('ring', [[(x, y, 18) for x, y in plan(1.6, -95, -88.5, 1.3)], [(x, y, 21) for x, y in plan(1.5, -94.8, -88.7, 1.3)]], shade=12); b.box('metal', 0, 84, 7, 3.5, 15, 17, shade=15); b.line('metal', [(0, 88, 15), (0, 88, 28)], .6); b.ball('lamp', 0, 88, 28, .9, glow=8); b.ball('lamp', 0, -64, 43, .9, glow=8); lights(b, 14.8, -64, 31.5, glow=8, r=.9); return b

def tugbarge():
    """A tug pushing a tank barge, 325 feet together: the tug stands in a notch in the barge's stern."""
    b = Boat(100, 19, 5); h = lambda t: 9.3 * (1 - max(0, (t - .90) / .10) ** 2.2 * .55); z = lambda t: 4.5 + 1.2 * max(0, t - .9) * 8; S = side(h, -28, 49.5, 30)
    P = ring(S, lambda t: 1); notch = [(4.2, -28), (4.0, -21), (2.2, -17.5), (-2.2, -17.5), (-4.0, -21), (-4.2, -28)]; L = lambda q, k=1: [(x * k, y, q(t) if callable(q) else q) for x, y, t in [(-x, y, t) for x, y, t in S] + [(x, y, t) for x, y, t in S[::-1]]] + [(x, y, q(0) if callable(q) else q) for x, y in notch]
    b.loft('hull', [L(.5), L(z)], 'maindeck'); b.both(lambda s: (b.line('pale', [(s * 8.7, -27, 5.4), (s * 8.7, 41, 5.4)], .18), b.line('metal', [(s * 2.2, -15, 5.3), (s * 2.2, 38, 5.3)], .5, shade=4.6), b.line('metal', [(s * .8, -15, 5.3), (s * .8, 38, 5.3)], .5, shade=4.6)))
    for i in range(6): y = -12 + 9.5 * i; b.both(lambda s: (b.box('hatch', s * 5.7, y, 2.4, 2.4, 4.6, 5.5, shade=4.6, ch=.6), b.ball('metal', s * 7.5, y + 3, 5.1, .45, shade=4.6)))
    b.line('metal', [(-7.6, 13, 5.7), (7.6, 13, 5.7)], .7, shade=4.6); b.both(lambda s: b.box('dark', s * 7.0, 13, 1.6, 2.6, 4.6, 5.3, shade=4.6)); drum(b, 'crane', 0, 16.5, .8, 4.6, 9, shade=4.6); b.line('crane', [(0, 16.5, 8.8), (5, 9, 9.6)], .6, shade=5); b.box('cabin', 4.5, -20.5, 3.6, 3.4, 4.6, 7.2, 'deckgreen', shade=4.6) if False else b.box('crane', -6.2, -19, 3.4, 4.4, 4.6, 7.0, shade=4.6)
    b.box('metal', 0, 44, 3.4, 2, 5, 6.4, shade=5)
    # the tug
    T = side(lambda t: 4.0 * max(0, 1 - max(0, (t - .6) / .4) ** 2.4) ** .62 * (1 - .2 * max(0, 1 - t / .12) ** 2), -50, -18.2, 22); b.parts.append(dict(k='deck')); b.loft('tughull', [ring(T, lambda t: .4), ring(T, lambda t: 3.6 + 1.3 * max(0, t - .4))], 'sole'); b.both(lambda s: b.line('tire', [(s * x, y, 3.3 + 1.3 * max(0, t - .4)) for x, y, t in T], .6))
    b.loft('cabin', [[(x, y, 3.8) for x, y in plan(3.0, -38, -23.5, 1.8)], [(x, y, 7) for x, y in plan(3.0, -38, -23.5, 1.8)]], 'deckgreen', shade=3.8); b.loft('trim', [[(x, y, 7) for x, y in plan(2.5, -32, -25, 1.4)], [(x, y, 11.5) for x, y in plan(2.4, -31.8, -25.3, 1.4)]], shade=7); P, Q = plan(2.6, -31, -25, 1.3), plan(2.5, -30.8, -25.5, 1.3); house(b, P, Q, 11.5, 13); b.loft('roof', [[(x, y, 13) for x, y in plan(2.9, -31.5, -24.7, 1.4)], [(x, y, 13.4) for x, y in plan(2.8, -31.4, -24.8, 1.4)]], shade=7)
    b.both(lambda s: b.loft('stack', [circle(s * 1.9, -35.5, 7, .8, 12), circle(s * 1.9, -35.7, 10.5, .7, 12)], 'dark', shade=7)); b.line('rope', [(-1.2, -42, 4.7), (1.2, -42, 4.7)], 1.5, shade=3.8); b.both(lambda s: b.box('dark', s * 1.5, -42, .4, 2, 3.8, 5.4, shade=3.8)); b.line('metal', [(0, -30, 13.4), (0, -30, 18)], .35); b.ball('lamp', 0, -30, 18, .5, glow=5); b.both(lambda s: b.line('rope', [(s * 3.7, -32, 4.3), (s * 7.5, -26, 5.1)], .25)); lights(b, 2.9, -27.5, 12.5, glow=4, r=.5); return b

def liner():
    """A cruise ship: decks of balconies nearly from bow to stern, two pools, lifeboats down both sides, the funnel well aft."""
    b = Boat(192, 27, 22); h = lambda t: 13.5 * max(0, 1 - max(0, (t - .68) / .32) ** 2.0) ** .8 * (1 - .15 * max(0, 1 - t / .06) ** 2); z = lambda t: 13 + 4 * max(0, t - .7); S = side(h, -95, 96, 44); hullshape(b, S, z, .88, 1, 'teak', 2); b.both(lambda s: b.line('stripe', [(s * x, y, z(t) - 2) for x, y, t in S], 1.1)); U = side(h, -95, 96, 40, .02, .84, .8)
    for i in range(5): b.loft('cabin', [ring(side(h, -95, 96, 36, .02 + .008 * i, .84 - .012 * i, .8), lambda t: 14 + 3 * i), ring(side(h, -95, 96, 36, .02 + .008 * i, .84 - .012 * i, .8), lambda t: 16.6 + 3 * i)], 'deckshade', shade=14 if not i else None)
    b.both(lambda s: [b.loft('ring', [[(x + s * 13.2, y, 15) for x, y in plan(1.5, -58 + 13 * i, -49 + 13 * i, 1.2)], [(x + s * 13.2, y, 17.5) for x, y in plan(1.2, -57.8 + 13 * i, -49.2 + 13 * i, 1.2)]], 'pale') for i in range(7)]); b.loft('teak', [ring(side(h, -95, 96, 30, .07, .76, 2.5), lambda t: 28.8)], 'teak')
    for y in (8, -24): b.box('pale', 0, y, 11, 15, 28.9, 29.3, shade=28.9, ch=2); b.box('pool', 0, y, 7.5, 10, 29.3, 29.35, ch=2); b.both(lambda s: [b.box('cushion', s * 8.4, y - 7 + 2 * i, 2, .8, 28.9, 29.5, shade=28.9, ch=.1) for i in range(8)])
    b.loft('cabin', [[(x, y, 28.8) for x, y in plan(9, 28, 52, 4)], [(x, y, 32.5) for x, y in plan(8.6, 28.4, 51, 4)]], shade=28.9); b.line('glass', [(-12, 47, 31), (-8, 52.5, 31), (8, 52.5, 31), (12, 47, 31)], 1.3); b.box('cabin', 0, 38, 28.5, 4, 29, 31, shade=28.9, ch=.4); b.loft('cabin', [[(x, y, 28.8) for x, y in plan(8, -70, -42, 3)], [(x, y, 33) for x, y in plan(7.6, -69.5, -42.5, 3)]], shade=28.9)
    b.loft('stack', [[(x, y, 33) for x, y in plan(3.8, -64, -50, 3)], [(x, y, 42) for x, y in plan(3.2, -64.5, -54, 2.6)]], 'dark', shade=33); b.ball('pale', -4, 36, 35, 1.8, shade=32.5); b.ball('pale', 4, 36, 35, 1.8, shade=32.5); b.line('metal', [(0, 42, 32.5), (0, 41, 44)], .7); b.ball('lamp', 0, 41, 44, .9, glow=8); drum(b, 'metal', 0, 78, 5, 14.1, 14.2); lights(b, 14, 38, 31, glow=8, r=.9)
    for y in range(-80, 50, 13): b.both(lambda s: b.ball('lamp', s * 10.5, y, 29.2, .35, glow=4))
    return b

def ferry():
    """The Wolverine, 410 feet 6 inches by 59 feet 6 inches and seven stories tall, like Ludington's real car ferry (ssbadger.com/about).
    SOURCES: photographs on ssbadger.com and Wikimedia Commons (SS_Badger_2025.jpg) for the flush gray passenger deck from bow to stern, the white band with its
    red line, the wide forward pilothouse, two white lifeboats a side behind it, the stack aft of them and both masts; pilothouses at both ends, the captain backing in from the one aft (masoncountypress.com, September 19, 2025); passengers on the open bow
    (professionalmariner.com); one smokestack with a red disc (ssbadger.com/blog, "Stacks and Stories"), left plain here; a gate across the stern.
    GUESS: what stands on the roof, and the after pilothouse's size and place; no picture from above was found."""
    b = Boat(125, 18.1, 9); h = lambda t: 9.05 * max(0, 1 - max(0, (t - .74) / .26) ** 2.1) ** .75 * (1 - .10 * max(0, 1 - t / .06) ** 2); z = lambda t: 8.5 + 2.6 * max(0, t - .7); S = side(h, -62, 62.5, 40); hullshape(b, S, z, .90, 1, 'maindeck', 1.5)
    K = lambda a, c, q, e: ring(side(h, -62, 62.5, 32, a, c, q), lambda t: e)
    def strip(y0, y1, x, q, step, w=1.3): b.both(lambda s: [b.sheet('glass', [(s * x, y, q), (s * x, y + w, q), (s * x, y + w, q + 1), (s * x, y, q + 1)], s) for y in [y0 + step * i for i in range(int((y1 - y0) / step) + 1)]])
    # the white band of staterooms, full width from stern to bow, and the open gray passenger deck on top of it, rising toward the bow
    u = lambda t: 11.6 + 1.9 * max(0, (t - .72) / .28) ** 1.4
    b.loft('cabin', [ring(S, z), ring(S, u)], 'deck', shade=8.5); strip(-54, 24, 9.02, 9.5, 3.1, 1.7)
    b.both(lambda s: (b.line('deckshade', [(s * x, y, u(t) - .1) for x, y, t in S], .5), b.line('stripe', [(s * (x + .02), y, u(t) - .75) for x, y, t in S], .34), b.line('pale', [(s * (x - .25), y, u(t) + 1.0) for x, y, t in S], .2, shade=11.6)))
    b.loft('cabin', [K(.14, .72, 2.3, 11.6), K(.14, .72, 2.3, 14.4)], 'roof', shade=11.6); strip(-42, 18, 6.73, 12.6, 3.4)
    def pilothouse(y, f, w, l):
        """One at each end, each with its windows toward its own end, and a bridge wing out to each side."""
        P = [(x, y + f * v) for x, v in [(-w, -l), (-w, l - 1.5), (-w * .55, l), (w * .55, l), (w, l - 1.5), (w, -l)]]; Q = [(x * .97, y + f * v) for x, v in [(-w, -l + .1), (-w, l - 1.7), (-w * .55, l - .5), (w * .55, l - .5), (w, l - 1.7), (w, -l + .1)]]
        b.box('cabin', 0, y + f * (l - 2.2), 17.4, 2.2, 14.6, 15.0, 'deck', shade=14.4, ch=.3); b.both(lambda s: b.box('cabin', s * 8.1, y + f * (l - 2.2), 1.2, 2.2, 15.0, 16.0, 'pale', shade=15.0, ch=.2)); b.loft('cabin', [[(x, v, 14.4) for x, v in P], [(x, v, 16.1) for x, v in P]], shade=14.4); house(b, P, Q, 16.1, 17.4)
        for i in range(6): b.line('cabin', [(*P[i], 16.1), (*Q[i], 17.4)], .28)
        for x in (-w * .28, 0, w * .28): b.line('cabin', [(x, y + f * l, 16.1), (x, y + f * (l - .5), 17.4)], .2)
        b.loft('roof', [[(x * 1.06, y + f * v, 17.4) for x, v in [(-w, -l - .2), (-w, l - 1.3), (-w * .55, l + .1), (w * .55, l + .1), (w, l - 1.3), (w, -l - .2)]], [(x * 1.02, y + f * v, 17.9) for x, v in [(-w, -l), (-w, l - 1.5), (-w * .55, l - .1), (w * .55, l - .1), (w, l - 1.5), (w, -l)]]], shade=14.4)
    b.loft('cabin', [[(x, y, q) for x, y in ((-8.2, 20), (-8.2, 27.5), (-6.4, 30.6), (-3.2, 32.2), (0, 32.7), (3.2, 32.2), (6.4, 30.6), (8.2, 27.5), (8.2, 20))] for q in (11.6, 14.5)], 'roof', shade=11.6); pilothouse(26.2, 1, 6.9, 4.4); pilothouse(-43, -1, 3.4, 2.7); b.box('pale', -2.2, 25.5, 3.2, .5, 19.3, 19.8, shade=17.9); b.line('metal', [(-2.2, 25.5, 17.9), (-2.2, 25.5, 19.5)], .3); b.ball('pale', 2.6, 25.3, 18.5, .7, shade=17.9)
    # the stack amidships, and what stands on the roof around it
    O = lambda x, y, r, l, q, n=20: [(x + r * math.cos(a), y + l * math.sin(a), q) for a in [i * math.tau / n for i in range(n)]]
    b.box('cabin', 0, -12, 7.4, 13, 14.4, 16.4, 'deckshade', shade=14.4, ch=.5); b.loft('stack', [O(0, -11.5, 2.5, 4.1, 16.4), O(0, -12.5, 2.35, 3.9, 27)], 'dark', shade=14.4); b.line('stack', [*O(0, -12.5, 2.3, 3.85, 27), O(0, -12.5, 2.3, 3.85, 27)[0]], .35); b.both(lambda s: b.loft('stripe', [[(s * (2.44 + .08) , -12 + 1.9 * math.cos(a), 22.3 + 1.9 * math.sin(a)) for a in [i * math.tau / 14 for i in range(14)]], [(s * (2.44 + .2), -12 + 1.8 * math.cos(a), 22.3 + 1.8 * math.sin(a)) for a in [i * math.tau / 14 for i in range(14)]]]))
    for x, y in ((-2.6, -1.5), (2.6, -1.5), (-2.4, 5.5), (2.4, 5.5), (-2.5, -21.5), (2.5, -21.5), (-2.4, -29), (2.4, -29)): drum(b, 'pale', x, y, .55, 14.4, 16.0, shade=14.4, n=10); b.ball('pale', x, y + .25, 16.2, .75, shade=None)
    for y, w, l in ((2, 2.6, 3.4), (10.5, 3.4, 4.2), (-25, 2.8, 3.2), (-33, 3.2, 4.0)): b.box('deckshade', 0, y, w, l, 14.4, 15.6, 'deck', shade=14.4, ch=.3); b.box('glass', 0, y, w * .55, l * .55, 15.6, 15.65, ch=.1)
    def lifeboat(s, y): C = lambda w, l, q: [(s * 7.55 + w * v, y + l * u, q) for v, u in [(-.35, -1), (-1, -.55), (-1, .55), (0, 1.05), (1, .55), (1, -.55), (.35, -1)]]; b.loft('pale', [C(.55, 3.3, 13.0), C(.95, 3.7, 14.2)], 'pale', shade=11.6); b.loft('deckshade', [C(.8, 3.4, 14.2), C(.5, 3.1, 14.3)], 'deckshade'); [b.line('metal', [(s * 6.2, y + d, 11.7), (s * 6.5, y + d, 15.1), (s * 7.6, y + d, 15.2)], .22, shade=11.6) for d in (-2.3, 2.3)]
    b.both(lambda s: [lifeboat(s, y) for y in (-4, 8)]); b.loft('ring', [[(7.4 + .8 * math.cos(a), -19 + 2 * math.sin(a), q) for a in [i * math.tau / 10 for i in range(10)]] for q in (11.9, 12.9)], 'dark', shade=11.6); b.both(lambda s: [b.line('pale', [(s * 7.5, y, 12.3), (s * 7.5, y + 1.3, 12.3)], .8, shade=11.6) for y in (-11, -13.4, -15.8, -25, -27.4, -32)])
    # the open decks fore and aft: people, benches, masts, windlass and both anchors
    for i in range(7): b.both(lambda s: b.box('teak', s * (1.5 + (i % 2) * 2.4), 33.4 + 1.1 * i, 1.9, .45, 11.6, 12.1, shade=11.6, ch=.05)) if i % 2 == 0 else None
    for i, (x, y) in enumerate(((-4.6, 35.4), (-2.2, 38.8), (.4, 39.4), (2.9, 38.6), (4.9, 36.6), (-5.6, 32.0), (5.2, 32.4), (1.4, 36.4), (-3, -54), (1.2, -57.8), (4.4, -55.4), (-5.5, -52.6), (-3.4, 45.5), (2.2, 47.2), (-1.0, 54.2), (1.6, 52.4), (5.0, 42.8), (-4.8, 42), (.2, 58))): (q := u((y + 62) / 124.5), b.ball(('blue', 'red', 'cushion', 'pale', 'green')[i % 5], x, y, q + 1.3, .32, shade=q), b.ball('dark', x, y + .05, q + 1.65, .16))
    for y, q in ((22.8, 32), (-37.5, 28)): b.line('metal', [(0, y, 14.4), (0, y - .6, q)], .42, shade=14.4); b.line('metal', [(-2.0, y - .4, q - 4), (2.0, y - .4, q - 4)], .25); b.ball('lamp', 0, y - .6, q, .6, glow=7)
    b.both(lambda s: [b.box('teak', s * 3.2, -50.5 - 1.6 * k, 2.4, .45, 11.6, 12.1, shade=11.6, ch=.05) for k in range(4)]); b.line('metal', [(0, 60.2, 13.4), (0, 60.2, 18)], .22, shade=13)
    lights(b, 8.15, 28.4, 16.1, glow=6, r=.5)
    for y in range(-52, 24, 8): b.both(lambda s: b.ball('lamp', s * 8.9, y, 11.0, .22, glow=3.2))
    return b

def hercules():
    """A four-engine search plane, the C-130: 97 ft 9 in long, 132 ft 7 in across, 38 ft 10 in tall. Everything else is a GUESS. No emblem, no stripe, no lettering."""
    b = Boat(29.8, 40.4, 0); b.aloft = True; white, under, gray = '#e2e1d9', '#c9cac5', '#8d9497'
    def body(k, y0, y1, q):            # the outline of the fuselage at one height
        S = [(0, .05), (.03, .30), (.10, .52), (.24, .80), (.40, 1), (.80, 1), (.90, .84), (.96, .58), (1, .16)]
        return [(-k * w, y0 + (y1 - y0) * t, q) for t, w in S] + [(k * w, y0 + (y1 - y0) * t, q) for t, w in S[::-1]]
    def wing(x0, x1, c0, c1, a0, a1, q, t, role=white):            # a flat piece out to one side: its leading edges, its chords
        R = lambda m, h: [(x0, a0 - m, h), (x1, a1 - m, h), (x1, a1 - c1 + m, h), (x0, a0 - c0 + m, h)]; b.loft(role, [R(.5, q), R(.0, q + t * .5), R(.45, q + t)], role)
    def engine(s, x, a):
        N = lambda k, q, tail, nose: [(s * x + w * k, a + y, q) for y, w in ((tail, .12), (-1.6, .5), (1.2, .62), (nose, .45))] + [(s * x - w * k, a + y, q) for y, w in ((nose, .45), (1.2, .62), (-1.6, .5), (tail, .12))]
        b.loft(white, [N(.5, 3.05, -1.7, 1.7), N(1, 3.5, -2.5, 2.3), N(1, 4.2, -3.6, 2.5), N(.5, 4.7, -3.9, 2.1)], white); b.box('dark', s * x, a + 2.42, .7, .1, 3.3, 3.75)
        for k in range(6): t = math.radians(14 + 60 * k); b.line('#3a3f42', [(s * x, a + 2.85, 4.1), (s * x + 2.05 * math.sin(t), a + 2.85, 4.1 + 2.05 * math.cos(t))], .24)
        b.ball('#b9bdbd', s * x, a + 2.95, 4.1, .42)
    def side(s):
        wing(s * 1.2, s * 20.2, 4.9, 2.6, 4.1, 3.3, 4.35, .55); b.line(gray, [(s * 2, .1, 4.95), (s * 19.4, 1.45, 4.92)], .1)
        for x, a in ((10.2, 3.1), (5.0, 3.3))[::1 if s < 0 else -1]: engine(s, x, a)
        b.ball('red' if s < 0 else 'green', s * 20.1, 2.6, 4.7, .16, glow=2.4)
    T = lambda s: wing(s * .2, s * 8.0, 3.7, 2.0, -11.3, -12.6, 4.5, .3)
    wheels = lambda s: b.box(white, s * 2.15, .6, .9, 6.4, .25, 1.5, ch=.3, taper=.2)            # the wheels are up, in the long bulges
    side(-1); T(-1); wheels(-1)
    b.loft(under, [body(1.15, -3.5, 10.6, 0), body(1.85, -6.0, 12.6, .6)], under); b.loft(white, [body(1.85, -6.0, 12.6, .6), body(2.15, -8.8, 13.7, 1.5), body(2.15, -11.6, 13.6, 2.4), body(1.95, -14.0, 12.2, 3.3), body(1.35, -14.8, 10.6, 4.1), body(.6, -14.9, 9.6, 4.5)], white)
    wheels(1)
    b.loft('#2b2f32', [[(w, y, q) for w, y in ((-.95, 12.55), (-.55, 13.5), (0, 13.95), (.55, 13.5), (.95, 12.55))] for q in (1.15, 2.1)], '#3a3f42')
    b.both(lambda s: [b.sheet('glass', [(s * 1.62, 10.3 - .9 * i, 3.2), (s * 1.62, 9.6 - .9 * i, 3.2), (s * 1.36, 9.6 - .9 * i, 3.95), (s * 1.36, 10.2 - .9 * i, 3.95)], s) for i in range(2)]); b.loft('glass', [[(-1.35, 11.2, 3.15), (1.35, 11.2, 3.15), (1.5, 10.5, 3.2), (-1.5, 10.5, 3.2)], [(-.95, 10.3, 4.0), (.95, 10.3, 4.0), (1.1, 9.9, 4.0), (-1.1, 9.9, 4.0)]], white)
    b.both(lambda s: [b.sheet('glass', [(s * 2.17, y, 2.2), (s * 2.17, y + .5, 2.2), (s * 2.15, y + .5, 2.75), (s * 2.15, y, 2.75)], s) for y in (6.6, -4.2)])
    b.loft(white, [[(-.28, -7.2, 4.3), (.28, -7.2, 4.3), (.2, -14.9, 4.3), (-.2, -14.9, 4.3)], [(-.2, -10.6, 6.2), (.2, -10.6, 6.2), (.15, -15.0, 6.2), (-.15, -15.0, 6.2)], [(-.1, -12.9, 11.6), (.1, -12.9, 11.6), (.08, -15.2, 11.6), (-.08, -15.2, 11.6)]], white)
    b.ball('red', 0, -14.0, 11.7, .16, glow=2.4); T(1); side(1); return b

MODELS = {f.__name__: f for f in (cruiser, burned, charter, sailboat, towboat, tug, fishtug, airboat, jetski, fireboat26, fireboat38, patrol25, response45, cutter, laker, bulker, tugbarge, liner, ferry, lifeboat47, hercules)}
# Every color is a GUESS: none of these boats' colors were found published, and the private ones are invented. Only the station's own boat is orange.
BASE = dict(hull='#d9d8d0', bottom='#2b3036', deck='#dedcd3', deckshade='#c2c0b6', cabin='#dad9d1', gunwale='#a4abae', nonskid='#555c60', trim='#2a2e31', stripe='#8f979a', canvas='#31506b', canvasdark='#22384c', cushion='#c9bfa6', teak='#8f6a42', helm='#3b4146', glass='#15222b', sole='#8b8e8b',
    metal='#b3b9bc', dark='#1e2123', pale='#e3e1d9', engine='#2a2d30', red='#96281f', green='#1b6b40', blue='#24489c', redlamp='#9c241c', lamp='#efe8d2', brass='#ab8a44', hose='#b9a878', rope='#cfc7ad', ring='#c8501c', roofmark='#dad9d1', amber='#c98a1e', collar='#3a3f43', tire='#17191b', stack='#a33226', roof='#cfcdc4', vest='#c9501f', seat='#24272a', sled='#c6a53a',
    sail='#e9e6dc', sailshade='#a9a596', char='#26211d', soot='#14110f', scorched='#6d6257', ash='#4b453f', ember='#2c1a12', rust='#6b3a22', maindeck='#7c4435', hatch='#8d5a4b', deckline='#c9c3b4', boom='#c9c8c0', deckgreen='#6a7a6c', crane='#b6a06a', tughull='#23272b', pool='#5a9db5')
c = lambda **k: k
# The first color set of each model is its own; boats whose names have none below take one of the sets, always the same one.
PAINT = dict(
    cruiser=[c(stripe='#27476b', hull='#27476b', canvas='#2b4c74', canvasdark='#1f3856'), c(hull='#dddbd2', stripe='#2f5a45', canvas='#2f5a45', canvasdark='#22432f'), c(hull='#dddbd2', stripe='#6d2630', canvas='#6d2630', canvasdark='#511b23'), c(stripe='#3a3f45', canvas='#a89672', canvasdark='#857553')], burned=[c()],
    charter=[c(stripe='#28506b'), c(hull='#2c4a66', stripe='#d8d6cc', canvas='#c9c2ae'), c(stripe='#7a2a2e', canvas='#7a2a2e'), c(hull='#37604f', stripe='#d8d6cc', canvas='#37604f'), c(stripe='#3b3f44', canvas='#4a5258'), c(hull='#d8cfb4', stripe='#8a5a2c', canvas='#8a6a42')],
    sailboat=[c(stripe='#27476b', canvas='#27476b', canvasdark='#1f3856'), c(hull='#24405f', stripe='#c9a54a', canvas='#c9c2ae', canvasdark='#a59d86'), c(stripe='#7a2a2e', canvas='#7a2a2e', canvasdark='#511b23'), c(hull='#2f5a45', stripe='#d8d6cc', canvas='#2f5a45', canvasdark='#22432f')],
    towboat=[c(hull='#b8a12e', cabin='#dad9d1', trim='#1f2224', roofmark='#b8a12e', collar='#2d3134')], tug=[c(hull='#22313d', cabin='#d6d2c4', trim='#8f2f24', stack='#22313d', sole='#6e4a3c'), c(hull='#1f3a2e', cabin='#d6d2c4', trim='#1f3a2e', stack='#b79a3a', sole='#5f6a62')],
    fishtug=[c(hull='#2d4f6b', cabin='#d9d8d0', roof='#a8adab', canvas='#4c6a58')], airboat=[c(hull='#8f979a', trim='#2a2e31', nonskid='#6a7174')], jetski=[c(hull='#98271f', deck='#d9d8d0', trim='#24272a', vest='#b9a12e')],
    fireboat26=[c(hull='#8f2a21', trim='#1f2224', gunwale='#a9afb1', roofmark='#8f2a21')], fireboat38=[c(hull='#8f2a21', trim='#d8d6cc', roofmark='#8f2a21', cabin='#dad9d1')],
    patrol25=[c(hull='#dcdad2', trim='#39424a', nonskid='#666d70'), c(hull='#3a4a3f', trim='#c9a54a', nonskid='#666d70'), c(hull='#1f2f4d', trim='#d8d6cc', nonskid='#5b6266')],
    response45=[c(hull='#9ba2a5', collar='#c8501c', nonskid='#4a5053', trim='#1c1e20'), c(hull='#9ba2a5', collar='#33383c', nonskid='#4a5053', trim='#1c1e20')], lifeboat47=[c(hull='#a3a9ab', cabin='#c9ccca', gunwale='#8b9295', nonskid='#454b4e', trim='#1c1e20')], cutter=[c(hull='#dcdad2', nonskid='#767d80', collar='#3a3f43')],
    laker=[c(hull='#5c2a20'), c(hull='#26282a', stack='#2b4c74', maindeck='#6a4a40'), c(hull='#3b3f44', maindeck='#6f3a2d', stack='#c9a54a'), c(hull='#24405f', maindeck='#7c4435', stack='#d8d6cc')],
    bulker=[c(hull='#2a3f5a', maindeck='#7c3f33', hatch='#8a4f41', stack='#2a3f5a'), c(hull='#22262a', maindeck='#4f6b58', hatch='#5c7864', crane='#c4bfae', stack='#a33226'), c(hull='#6a2a24', maindeck='#5a6468', hatch='#6c777b', crane='#c98a3a', stack='#d8d6cc'), c(hull='#2f5a4a', maindeck='#7c4435', hatch='#905848', stack='#c9a54a')],
    tugbarge=[c(hull='#2b2f33', maindeck='#6b716c', trim='#8f2f24', hatch='#7d837e', stack='#8f2f24'), c(hull='#6a2a24', maindeck='#77706a', trim='#22313d', hatch='#88817a', tughull='#22313d', stack='#22313d'), c(hull='#27343f', maindeck='#55705f', trim='#1f3a2e', hatch='#64806e', stack='#b79a3a')],
    liner=[c(hull='#dcdad2', stripe='#27476b', stack='#27476b')], ferry=[c(hull='#1e2022', maindeck='#6b4a3e', stack='#1e2022', stripe='#a33226', deck='#8d9693', roof='#d6d4cb', canvas='#c9a06a')])
# Boats with a name always keep their own colors: the number of a set above.
NAMED = {'BLUE HERON': ('cruiser', 0), 'STARDUST': ('cruiser', 3), 'SECOND WIND': ('charter', 3), 'MORNING STAR': ('charter', 5), 'EBB TIDE': ('charter', 2), 'LUCKY COHO': ('charter', 1), 'THIRD COAST LADY': ('charter', 2), 'LAKE VOYAGER': ('laker', 0), 'THOMAS HARLAN': ('laker', 2), 'IRON HARVEST': ('bulker', 2), 'DOROTHY KANE': ('tugbarge', 0), 'TUG HAMPTON PRIDE': ('tug', 1)}
def data():
    from markers import MARKERS            # what stands on land, flies, or had a picture before: see there
    return dict(base=BASE, paint=PAINT, named={k: dict(model=m, paint=i) for k, (m, i) in NAMED.items()}, models={k: dict(length=b.length, beam=b.beam, parts=b.parts, **({'ground': True} if b.ground else {}), **({'aloft': True} if b.aloft else {}), **({'night': b.night} if b.night else {})) for k, b in ((k, f()) for k, f in {**MODELS, **MARKERS}.items())})
if __name__ == '__main__': json.dump(data(), open(sys.argv[1], 'w'), separators=(',', ':'))
