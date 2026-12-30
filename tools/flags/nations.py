"""Draws every nation's flag flying at the masthead, for the yearly screen.  python3 nations.py PNGS ../../App/Resources/Art

Flag pictures: flag-icons 7.10.0 (MIT license, npm). `node render_nations.js FLAG_ICONS_4x3 PNGS` turns them into PNGs first.
Which flags: the member states of the United Nations. Afghanistan is left out, because which flag stands for it is disputed. A region that isn't
here, or no region at all, gets the ship's own US ensign, which is what flies there when no other nation is honored (NTP 13(B), 602 and 603)."""
import json, math, sys
import numpy as np
from PIL import Image
CODES = """ad ae ag al am ao ar at au az ba bb bd be bf bg bh bi bj bn bo br bs bt bw by bz ca cd cf cg ch ci cl cm cn co cr cu cv cy cz de dj dk dm do dz ec ee
eg er es et fi fj fm fr ga gb gd ge gh gm gn gq gr gt gw gy hn hr ht hu id ie il in iq ir is it jm jo jp ke kg kh ki km kn kp kr kw kz la lb lc li lk lr ls lt lu lv ly
ma mc md me mg mh mk ml mm mn mr mt mu mv mw mx my mz na ne ng ni nl no np nr nz om pa pe pg ph pk pl pt pw py qa ro rs ru rw sa sb sc sd se sg si sk sl sm sn so sr ss st sv
sy sz td tg th tj tl tm tn to tr tt tv tz ua ug us uy uz va vc ve vn vu ws ye za zm zw""".split()
CODES.remove('va'); assert len(CODES) == 192 == len(set(CODES))         # the Vatican is an observer, not a member
# In the picture's own units (1600 wide), drawn twice as fine. The foot of the staff is at the bottom right.
W, H, K, S = 40, 38, 2, 8; COLS = 12
# Writing reads the right way round on both sides of these flags. Saudi Arabia's sword still points to the staff, so only the words turn.
BOTH = {'sa': .62, 'iq': 1, 'br': 1}
def cell(art, both=0):
    n = K * S; w, h = W * n, H * n; out = np.zeros((h, w, 4), np.float32); a = np.asarray(art.convert('RGBA').resize((480, 320), 3), np.float32) / 255; a[..., :3] *= a[..., 3:]; r = int(320 * both); a[:r] = a[:r, ::-1].copy()
    yy, xx = np.mgrid[0:h, 0:w] / n; staff = 37.2; u = (staff - xx) / 31.0; q = np.clip(u, 0, 1); wave = np.sin(u * 7.2 + .3); y0 = 3.0 + 5.2 * q ** 1.25 + 1.0 * q * wave; v = (yy - y0) / (20.5 - 1.2 * q); on = (u >= 0) & (u <= 1) & (v >= 0) & (v < 1); u = q; v = np.clip(v, 0, .999)
    # It flies aft, to the left, so the hoist is at the right and we see the flag's other side.
    c = a[(v * 319).astype(int), (u * 479).astype(int)]; shade = (.86 + .17 * np.cos(u * 7.2 + .3))[..., None]
    c = np.concatenate([np.clip(c[..., :3] * shade, 0, 1), c[..., 3:]], 2); out[on] = c[on]
    d = np.abs(xx - staff - .1); pole = (d < .75) & (yy > 1.2); side = np.clip(.95 - (xx - staff) * .22, .6, 1.05)[..., None]; buff = np.array([.80, .60, .30]) * side; out[pole] = np.concatenate([buff, np.ones((h, w, 1))], 2)[pole]
    ball = (xx - staff - .1) ** 2 + (yy - 1.5) ** 2 < 1.3; out[ball] = np.concatenate([buff, np.ones((h, w, 1))], 2)[ball]
    o = out.reshape(H * K, S, W * K, S, 4).mean((1, 3)); al = o[..., 3:]; o[..., :3] = np.divide(o[..., :3], al, out=np.zeros_like(o[..., :3]), where=al > 0); return Image.fromarray((o.clip(0, 1) * 255 + .5).astype(np.uint8), 'RGBA')
if __name__ == '__main__':
    pngs, out = sys.argv[1:3]; rows = math.ceil(len(CODES) / COLS); s = Image.new('RGBA', (COLS * W * K, rows * H * K))
    for i, c in enumerate(CODES): s.paste(cell(Image.open(f'{pngs}/{c}.png'), BOTH.get(c, 0)), (i % COLS * W * K, i // COLS * H * K))
    s.save(f'{out}/nations.png', optimize=True); json.dump(CODES, open(f'{out}/nations.json', 'w')); print(s.size)
