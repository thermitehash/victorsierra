"""Draws the vector boats the way the game does, to look at them without a Mac (`pip install skia-python pillow numpy`).
Keep it the same as `Fleet.swift`: same projection, light, shadows and night."""
import math, skia, numpy as np
from PIL import Image
from fleet import data
TILT = math.radians(20); SUN = np.array((-.50, .52, .69)); SUN = SUN / np.linalg.norm(SUN)
def rgb(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])
def draw(c, D, model, paint, at, px, heading, roll=0, night=False):
    """`px`: pixels to a meter."""
    M = D['models'][model]; col = {**D['base'], **(D['paint'].get(model) or [{}])[paint]}; h, r = math.radians(heading), math.radians(roll); ch, sh, cr, sr, ct, st = math.cos(h), math.sin(h), math.cos(r), math.sin(r), math.cos(TILT), math.sin(TILT)
    def world(p): x, y, z = p; x, z = x * cr + z * sr, z * cr - x * sr; return (x * ch + y * sh, -x * sh + y * ch, z)
    def scr(w): return (at[0] + w[0] * px, at[1] - (w[1] * ct + w[2] * st) * px)
    def path(P, close=True):
        q = skia.Path(); q.moveTo(*P[0]); [q.lineTo(*p) for p in P[1:]]
        if close: q.close()
        return q
    def paint(role, lit, width=0, alpha=1, add=0):
        k = rgb(role if role[0] == '#' else col[role]) * lit + add
        if night and role not in ('lamp',): k = k * np.array(M.get('night', (.46, .46, .534)))
        p = skia.Paint(AntiAlias=True, Color4f=skia.Color4f(*[float(min(max(v, 0), 1)) for v in k], alpha))
        if width: p.setStyle(skia.Paint.kStroke_Style); p.setStrokeWidth(width); p.setStrokeCap(skia.Paint.kRound_Cap); p.setStrokeJoin(skia.Paint.kRound_Join)
        return p
    land = M.get('ground', False); LOW, MORE = (.84, .32) if land else (.70, .38) if M.get('aloft') else (.50, .62)            # on land the walls toward the eye get more light from the ground
    def fall(w, z): k = (w[2] - z) / SUN[2] * (.45 if land else 1); return scr((w[0] - SUN[0] * k, w[1] - SUN[1] * k, z))
    def dim(w): return skia.Paint(AntiAlias=True, Color4f=skia.Color4f(.02, .04, .07, w), MaskFilter=skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle, max(px * .035, .15)))
    deck = None
    if M.get('ground'):            # everything's shadow in one piece, on the ground
        q = skia.Path()
        def add(P):
            a = sum(P[i][0] * P[(i + 1) % len(P)][1] - P[(i + 1) % len(P)][0] * P[i][1] for i in range(len(P))); q.addPath(path(P if a >= 0 else P[::-1]))
        for P in M['parts']:
            if P['k'] != 'loft': continue
            A, B = [[fall(world(p), 0) for p in P['g'][i]] for i in (0, -1)]; add(A); add(B)
            for i in range(len(A)): j = (i + 1) % len(A); add([A[i], A[j], B[j], B[i]])
        q.setFillType(skia.PathFillType.kWinding); f = skia.Paint(AntiAlias=True, Color4f=skia.Color4f(.02, .04, .07, 1))
        for wide, a in ((2.6, .15), (1.3, .11), (0, .20)):            # softer toward its edge
            c.saveLayerAlpha(None, int(255 * a)); f.setStyle(skia.Paint.kStrokeAndFill_Style if wide else skia.Paint.kFill_Style); f.setStrokeWidth(wide * px); f.setStrokeJoin(skia.Paint.kRound_Join); c.drawPath(q, f); c.restore()
    for P in M['parts']:
        if P['k'] == 'deck': deck = None; continue            # a second hull begins: the next loft with a lid is the deck its shadows fall on
        role, g = P['r'], P['g']
        if P['k'] == 'loft':
            R = [[world(p) for p in q] for q in g]
            if 's' in P and deck and not M.get('ground'):
                c.save(); c.clipPath(deck, skia.ClipOp.kIntersect, True)
                q = skia.Path()
                for A in R[:1] + R[-1:]: q.addPath(path([fall(w, P['s']) for w in A]))
                n = len(R[0])
                for i in range(n):
                    a, b = R[0][i], R[0][(i + 1) % n]; u, v = R[-1][i], R[-1][(i + 1) % n]; q.addPath(path([fall(w, P['s']) for w in (a, b, v, u)]))
                q.setFillType(skia.PathFillType.kWinding); u = skia.Op(q, q, skia.PathOp.kUnion_PathOp) if False else q
                c.drawPath(skia.Simplify(q) or q, dim(.42)); c.restore()
            for A, B in zip(R, R[1:]):
                n = len(A)
                for i in range(n):
                    a, b, v, u = A[i], A[(i + 1) % n], B[(i + 1) % n], B[i]; S = [scr(w) for w in (a, b, v, u)]
                    nrm = np.cross(np.subtract(v, a), np.subtract(u, b)); m = np.linalg.norm(nrm)
                    if m < 1e-9: continue
                    nrm = nrm / m; cen = np.mean(A, 0); nrm = nrm if np.dot(nrm[:2], np.subtract(np.mean((a, b), 0), cen)[:2]) >= 0 or P['k'] != 'loft' else -nrm
                    if nrm[1] * -st + nrm[2] * ct <= 0: continue            # turned away from the eye
                    lit = LOW + MORE * max(0, float(np.dot(nrm, SUN))); f = paint(role, lit); c.drawPath(path(S), f); f.setStyle(skia.Paint.kStroke_Style); f.setStrokeWidth(.35); c.drawPath(path(S), f)
            T = R[-1]; S = [scr(w) for w in T]; q = path(S); up = np.array(world((0, 0, 1))) - np.array(world((0, 0, 0))); lit = LOW + MORE * max(0, float(np.dot(up, SUN)))
            xs, ys = [p[0] for p in S], [p[1] for p in S]; cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2; d = max(max(xs) - min(xs), max(ys) - min(ys)) / 2 * .8
            f = paint(P['t'], lit); k = [paint(P['t'], lit * v).getColor() for v in (1.10, .92)]; f.setShader(skia.GradientShader.MakeLinear([(cx - d * .7, cy - d * .7), (cx + d * .7, cy + d * .7)], k)); c.drawPath(q, f)
            if len(R) > 1 or len(T) > 20:                                     # a worn bright edge toward the light
                e = skia.Paint(AntiAlias=True, Style=skia.Paint.kStroke_Style, StrokeWidth=max(px * .018, .2)); e.setShader(skia.GradientShader.MakeLinear([(cx - d * .7, cy - d * .7), (cx + d * .7, cy + d * .7)], [skia.Color4f(1, 1, 1, .16 if night else .42).toColor(), skia.Color4f(0, 0, 0, .25).toColor()])); c.drawPath(q, e)
            if role != 'bottom' and deck is None: deck = q
        elif P['k'] == 'sheet':
            if 'o' in P and P['o'] * (sh * cr * -1 * -st + -sr * ct) <= 0: continue            # a window on the far side
            W = [world(p) for p in g]; nrm = np.cross(np.subtract(W[1], W[0]), np.subtract(W[-1], W[0])); nrm = nrm / max(np.linalg.norm(nrm), 1e-9); q = path([scr(w) for w in W]); f = paint(role, .66 + .42 * abs(float(np.dot(nrm, SUN)))); c.drawPath(q, f); f.setStyle(skia.Paint.kStroke_Style); f.setStrokeWidth(.5); c.drawPath(q, f)
        elif P['k'] == 'line':
            W = [world(p) for p in g]
            if 's' in P and deck and not M.get('ground'): c.save(); c.clipPath(deck, skia.ClipOp.kIntersect, True); f = dim(.34); f.setStyle(skia.Paint.kStroke_Style); f.setStrokeWidth(P['w'] * px); c.drawPath(path([fall(w, P['s']) for w in W], False), f); c.restore()
            S = path([scr(w) for w in W], False); c.drawPath(S, paint(role, .82, P['w'] * px))
            if P['w'] > .06: c.save(); c.translate(-P['w'] * px * .16, -P['w'] * px * .16); c.drawPath(S, paint(role, 1.12, P['w'] * px * .4)); c.restore()
        else:
            w = world(g); x, y = scr(w); q = P['w'] * px
            if 's' in P and deck and not M.get('ground'): c.save(); c.clipPath(deck, skia.ClipOp.kIntersect, True); c.drawCircle(*fall(w, P['s']), q, dim(.40)); c.restore()
            f = paint(role, 1); f.setShader(skia.GradientShader.MakeRadial((x - q * .35, y - q * .35), q * 1.5, [paint(role, 1.18).getColor(), paint(role, .62).getColor()])); c.drawCircle(x, y, q, f)
            if night and 'glow' in P:
                k = {'red': (1, .2, .12), 'green': (.15, .9, .4), 'blue': (.25, .45, 1), 'redlamp': (1, .2, .12)}.get(role, (1, .9, .65)); R_ = P['glow'] * px; f = skia.Paint(AntiAlias=True, BlendMode=skia.BlendMode.kPlus); f.setShader(skia.GradientShader.MakeRadial((x, y), R_, [skia.Color4f(*k, .9).toColor(), skia.Color4f(*k, .25).toColor(), skia.Color4f(*k, 0).toColor()], [0, .25, 1])); c.drawCircle(x, y, R_, f)
def picture(D, model, paint, size, px, heading, roll=0, night=False, over=1):
    s = skia.Surface(size, size)
    draw(s.getCanvas(), D, model, paint, (size / 2, size / 2), px, heading, roll, night); return Image.fromarray(s.makeImageSnapshot().toarray(colorType=skia.kRGBA_8888_ColorType), 'RGBA')
