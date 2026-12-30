"""The 40 flags and pennants of the International Code of Signals, drawn from their published designs.

SOURCE: the flag plate inside the front cover of NGA Pub. 102, International Code of Signals. The colors' exact shades are ours.
Every flag is a square of 100 by 100. Pennants are 170 long and taper, substitutes are triangles 150 long.
"""
W, B, R, Y, K = '#f4f1e8', '#1d4f9c', '#c8322b', '#f2c230', '#1c1d20'
def rect(x, y, w, h, c): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{c}"/>'
def poly(p, c): return f'<polygon points="{" ".join(f"{a},{b}" for a, b in p)}" fill="{c}"/>'
def across(*c): n = 100 / len(c); return ''.join(rect(0, i * n, 100, n + .4, k) for i, k in enumerate(c))
def upright(*c, w=100): n = w / len(c); return ''.join(rect(i * n, 0, n + .4, 100, k) for i, k in enumerate(c))
def box(c, *inner): return rect(0, 0, 100, 100, c) + ''.join(inner)
def middle(s, c): return rect(50 - s / 2, 50 - s / 2, s, s, c)
def cross(t, c): return rect(50 - t / 2, 0, t, 100, c) + rect(0, 50 - t / 2, 100, t, c)
def saltire(t, c): return f'<path d="M0 0L100 100M100 0L0 100" stroke="{c}" stroke-width="{t}"/>'
def quarters(a, b, c, d): return rect(0, 0, 50.3, 50.3, a) + rect(50, 0, 50, 50.3, b) + rect(0, 50, 50.3, 50, c) + rect(50, 50, 50, 50, d)
SQUARE, TAIL = 'M0 0H100V100H0Z', 'M0 0H100L74 50L100 100H0Z'
LETTERS = {
    'A': upright(W, B), 'B': box(R), 'C': across(B, W, R, W, B), 'D': rect(0, 0, 100, 100, Y) + rect(0, 25, 100, 50, B), 'E': across(B, R),
    'F': box(W, poly([(50, 0), (100, 50), (50, 100), (0, 50)], R)), 'G': upright(Y, B, Y, B, Y, B), 'H': upright(W, R), 'I': box(Y, f'<circle cx="50" cy="50" r="24" fill="{K}"/>'),
    'J': across(B, W, B), 'K': upright(Y, B), 'L': quarters(Y, K, K, Y), 'M': box(B, saltire(20, W)),
    'N': ''.join(rect(25 * x, 25 * y, 25.3, 25.3, B if (x + y) % 2 == 0 else W) for x in range(4) for y in range(4)), 'O': box(R, poly([(0, 0), (100, 100), (0, 100)], Y)),
    'P': box(B, middle(36, W)), 'Q': box(Y), 'R': box(R, cross(20, Y)), 'S': box(W, middle(36, B)), 'T': upright(R, W, B), 'U': quarters(R, W, W, R),
    'V': box(W, saltire(20, R)), 'W': box(B, middle(66, W), middle(33, R)), 'X': box(W, cross(20, B)),
    'Y': box(Y, *[poly([(20 * i - 100, 100), (20 * i - 90, 100), (20 * i + 10, 0), (20 * i, 0)], R) for i in range(0, 11)]),
    'Z': poly([(0, 0), (100, 0), (50, 50)], Y) + poly([(0, 0), (0, 100), (50, 50)], K) + poly([(0, 100), (100, 100), (50, 50)], R) + poly([(100, 0), (100, 100), (50, 50)], B),
}
P = 170; PENNANT = f'M0 0L{P} 32V68L0 100Z'
def long(c): return rect(0, 0, P, 100, c)
NUMBERS = {
    '1': long(W) + f'<circle cx="58" cy="50" r="22" fill="{R}"/>', '2': long(B) + f'<circle cx="58" cy="50" r="22" fill="{W}"/>', '3': upright(R, W, B, w=P),
    '4': long(R) + rect(0, 40, P, 20, W) + rect(48, 0, 20, 100, W), '5': upright(Y, B, w=P), '6': rect(0, 0, P, 50, K) + rect(0, 50, P, 50, W), '7': rect(0, 0, P, 50, Y) + rect(0, 50, P, 50, R),
    '8': long(W) + rect(0, 40, P, 20, R) + rect(48, 0, 20, 100, R), '9': rect(0, 0, 75, 50, W) + rect(75, 0, 95, 50, K) + rect(0, 50, 75, 50, R) + rect(75, 50, 95, 50, Y), '0': upright(Y, R, Y, w=P),
}
T = 150; TRIANGLE = f'M0 0L{T} 50L0 100Z'
SUBS = {
    'sub1': rect(0, 0, T, 100, B) + poly([(0, 20), (90, 50), (0, 80)], Y), 'sub2': rect(0, 0, 60, 100, B) + rect(60, 0, 90, 100, W),
    'sub3': rect(0, 0, T, 100, W) + rect(0, 36, T, 28, K),
}
CODE = upright(R, W, R, W, R, w=P)
ORDER = [*LETTERS, *'1234567890', 'sub1', 'sub2', 'sub3', 'code']
def flag(n):
    """(drawing, outline, length) of a flag. The drawing must be clipped to its outline."""
    if n in LETTERS: return LETTERS[n], TAIL if n in 'AB' else SQUARE, 100
    if n in NUMBERS: return NUMBERS[n], PENNANT, P
    if n in SUBS: return SUBS[n], TRIANGLE, T
    return CODE, PENNANT, P
