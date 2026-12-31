"""Shared by make_chart.py and make_harbor.py."""
import numpy as np
from scipy import ndimage as nd
def inland(lake, surveyed):
    """The open water without the lakes behind the shore that nobody has surveyed whole. They hang on the big lake by a channel."""
    core, n = nd.label(nd.binary_erosion(lake, iterations=3)); size = np.bincount(core.ravel()); part = np.unique(core[lake & ~surveyed])
    small = [i for i in range(1, n + 1) if size[i] < 24000 and i in part]; body = np.isin(core, [i for i in range(1, n + 1) if i not in small])
    # Every cell of water belongs to the nearest body, but a channel stays with the big lake.
    far = nd.distance_transform_edt(~body); near = nd.distance_transform_edt(~np.isin(core, small)) if small else np.full(lake.shape, 1e9)
    out = lake & ~((near < 4.5) & (near < far)) & (surveyed | (far < near)); lab, k = nd.label(out); size = np.bincount(lab.ravel())
    return out & (size[lab] > 24000) if small else lake & surveyed
def pack_water(mask, x0, y0, out, side=256, lap=2, across=16):
    """The water mask (white is open water) without the squares that are all land or all water. The rest go side by side in one picture.
    Returns [x, y, place in that picture, or -1 for all water], in chart points. The phone needs a third of the memory of the whole mask."""
    from PIL import Image
    n = side + 2 * lap; m = np.pad(mask, lap, mode='edge'); m = np.pad(m, ((0, side), (0, side)), mode='edge'); rows, some = [], []
    for y in range(0, mask.shape[0], side):
        for x in range(0, mask.shape[1], side):
            a = m[y:y + n, x:x + n]
            if a.max() == 0: continue
            rows.append([x + x0, y + y0, -1 if a.min() == 255 else len(some)]); some += [] if a.min() == 255 else [a]
    sheet = np.zeros((-(-len(some) // across) * n, across * n), 'u1')
    for i, a in enumerate(some): sheet[i // across * n:i // across * n + n, i % across * n:i % across * n + n] = a
    Image.fromarray(sheet).save(f'{out}/water-squares.png', optimize=True); print(len(rows), 'squares with water,', len(some), 'with a shore'); return rows
