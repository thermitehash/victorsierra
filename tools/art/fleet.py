"""Boats as vector art. Each is a small model in meters: x to starboard, y toward the bow, z up. The game projects, shades and colors it in code.
A part is a loft (rings of points, bottom to top, with a lid), a line, or a ball. Its color is a role (hull, cabin, trim, canvas...) that a livery fills in.
Modelled here from published lengths and kinds; nothing is traced, and nothing carries an emblem. GUESS: all proportions but the lengths.
Usage: python fleet.py OUT.json      draft pictures: fleet_preview.py"""
import json, math, sys
r2 = lambda v: round(v, 3)
class Boat:
    def __init__(s, length, beam, deck): s.length, s.beam, s.deck, s.parts = length, beam, deck, []
    def loft(s, role, rings, top=None, shade=None, flat=False):
        """`shade`: the height its shadow falls on. None casts none."""
        s.parts.append(dict(k='loft', r=role, t=top or role, g=[[[r2(c) for c in p] for p in q] for q in rings], **({'s': shade} if shade is not None else {}), **({'f': 1} if flat else {})))
    def line(s, role, pts, w, shade=None): s.parts.append(dict(k='line', r=role, g=[[r2(c) for c in p] for p in pts], w=w, **({'s': shade} if shade is not None else {})))
    def ball(s, role, x, y, z, r, shade=None, glow=0): s.parts.append(dict(k='ball', r=role, g=[r2(x), r2(y), r2(z)], w=r, **({'s': shade} if shade is not None else {}), **({'glow': glow} if glow else {})))
    def box(s, role, x, y, w, l, z0, z1, top=None, shade=None, ch=.06, taper=0, rz=0):
        a, b = w / 2, l / 2; c = min(ch, a * .8, b * .8)
        def ring(k, z):
            P = [(-a + k, -b + k + c), (-a + k, b - k - c), (-a + k + c, b - k), (a - k - c, b - k), (a - k, b - k - c), (a - k, -b + k + c), (a - k - c, -b + k), (-a + k + c, -b + k)]
            return [(x + p * math.cos(rz) - q * math.sin(rz), y + p * math.sin(rz) + q * math.cos(rz), z) for p, q in P]
        s.loft(role, [ring(0, z0), ring(taper, z1)], top, shade)
    def both(s, f): f(-1); f(1)
def side(half, y0, y1, n=18, a=0, b=1, inset=0):
    """One side of a plan, stern to bow. `half` gives the half width from 0 at the stern to 1 at the bow."""
    return [(max(half(a + (b - a) * i / n) - inset, .02), y0 + (y1 - y0) * (a + (b - a) * i / n), a + (b - a) * i / n) for i in range(n + 1)]
def ring(S, z, k=1): return [(-x * k, y, z(t)) for x, y, t in S] + [(x * k, y, z(t)) for x, y, t in S[::-1]]
def bow(half, start=.45, p=2.4, q=.75, stern=.94): return lambda t: half * (1 - max(0, (t - start) / (1 - start)) ** p) ** q * (stern + (1 - stern) * min(1, t * 4))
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

MODELS = dict(cruiser=cruiser, fireboat26=fireboat26, patrol25=patrol25)
BASE = dict(hull='#d9d8d0', bottom='#2b3036', deck='#dedcd3', deckshade='#c2c0b6', cabin='#dad9d1', gunwale='#a4abae', nonskid='#555c60', trim='#2a2e31', stripe='#8f979a', canvas='#31506b', canvasdark='#22384c', cushion='#c9bfa6', teak='#8f6a42', helm='#3b4146', glass='#15222b',
    metal='#b3b9bc', dark='#1e2123', pale='#e3e1d9', engine='#2a2d30', red='#96281f', green='#1b6b40', blue='#24489c', redlamp='#9c241c', lamp='#efe8d2', brass='#ab8a44', hose='#b9a878', rope='#cfc7ad', ring='#c8501c', roofmark='#dad9d1')
LIVERY = {'BLUE HERON': ('cruiser', dict(hull='#27476b', stripe='#d8d6cc', canvas='#2b4c74', canvasdark='#1f3856')), 'green': ('cruiser', dict(hull='#dddbd2', stripe='#2f5a45', canvas='#2f5a45', canvasdark='#22432f', cushion='#b9b4a4')), 'burgundy': ('cruiser', dict(hull='#dddbd2', stripe='#6d2630', canvas='#6d2630', canvasdark='#511b23', cushion='#d2cab6')),
    'HARBOR ONE': ('fireboat26', dict(hull='#8f2a21', trim='#1f2224', gunwale='#a9afb1', roofmark='#8f2a21')), 'MARINE PATROL': ('patrol25', dict(hull='#dcdad2', trim='#39424a', stripe='#6b5a3a', nonskid='#666d70'))}
def data(): return dict(base=BASE, livery={k: dict(model=m, color=c) for k, (m, c) in LIVERY.items()}, models={k: dict(length=b.length, beam=b.beam, deck=b.deck, parts=b.parts) for k, b in ((k, f()) for k, f in MODELS.items())})
if __name__ == '__main__': json.dump(data(), open(sys.argv[1], 'w'), separators=(',', ':'))
