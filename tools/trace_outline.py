"""Traces the outlines of the open-end wrench drawing (art/ref/wrench_top.png) into pixel polygons.

Writes art/ref/wrench_outline.json: steel (head + neck, cut at the grip line), grip (yellow part), hole, jaw_px.
"""
import json
import sys

import numpy as np
from PIL import Image

SRC, OUT = 'art/ref/wrench_top.png', 'art/ref/wrench_outline.json'
GRIP_Y = 530


def fill_holes(mask):
    """Pixels not reachable from the border through ~mask count as inside."""
    from collections import deque
    h, w = mask.shape
    seen = np.zeros_like(mask)
    q = deque([(0, x) for x in range(w)] + [(h - 1, x) for x in range(w)] + [(y, 0) for y in range(h)] + [(y, w - 1) for y in range(h)])
    while q:
        y, x = q.popleft()
        if 0 <= y < h and 0 <= x < w and not mask[y, x] and not seen[y, x]:
            seen[y, x] = True
            q.extend(((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)))
    return ~seen


def trace(mask):
    """Moore-neighbour boundary of the blob that holds the first pixel in raster order."""
    ring = [(0, -1), (-1, -1), (-1, 0), (-1, 1), (0, 1), (1, 1), (1, 0), (1, -1)]  # clockwise from west
    h, w = mask.shape
    on = lambda y, x: 0 <= y < h and 0 <= x < w and mask[y, x]
    ys, xs = np.nonzero(mask)
    s = (int(ys[0]), int(xs[0]))
    c, back = s, (s[0], s[1] - 1)
    pts = [s]
    for _ in range(500000):
        k = ring.index((back[0] - c[0], back[1] - c[1]))
        for i in range(1, 9):
            dy, dx = ring[(k + i) % 8]
            if on(c[0] + dy, c[1] + dx):
                py, px = ring[(k + i - 1) % 8]
                back = (c[0] + py, c[1] + px)
                c = (c[0] + dy, c[1] + dx)
                break
        if c == s:
            break
        pts.append(c)
    return [(float(x), float(y)) for y, x in pts]


def simplify(pts, eps):
    def dp(a):
        if len(a) < 3:
            return a
        p0, p1 = np.array(a[0]), np.array(a[-1])
        d = p1 - p0
        n = np.hypot(*d) or 1.0
        dist = [abs(d[0] * (p0[1] - p[1]) - d[1] * (p0[0] - p[0])) / n for p in a]
        i = int(np.argmax(dist))
        if dist[i] > eps:
            return dp(a[:i + 1])[:-1] + dp(a[i:])
        return [a[0], a[-1]]
    half = len(pts) // 2
    return dp(pts[:half + 1])[:-1] + dp(pts[half:] + [pts[0]])[:-1]


def main():
    im = np.asarray(Image.open(SRC).convert('RGB')).astype(int)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    ink = (r + g + b) < 600
    body = fill_holes(ink)
    yellow = (r > 200) & (g > 170) & (b < 90)
    rows = np.arange(body.shape[0])[:, None]
    hole_mask = fill_holes(ink | ~((rows > 1100) & np.ones_like(ink)))
    hole_mask &= ~ink & ~yellow & (rows > 1100)
    steel = body & (rows < GRIP_Y)
    grip = body & (rows >= GRIP_Y - 6)
    out = {'steel': simplify(trace(steel), 1.2), 'grip': simplify(trace(grip), 1.2),
           'hole': simplify(trace(hole_mask), 1.0) if hole_mask.any() else []}
    # jaw: the white gap between the prongs, measured across the jaw axis (15 deg to the handle)
    widths = []
    for y in range(110, 200):
        xs = np.nonzero(~body[y, 250:500])[0]
        if len(xs):
            widths.append((xs.max() - xs.min() + 1) * np.cos(np.radians(15)))
    out['jaw_px'] = float(np.median(widths))
    json.dump(out, open(OUT, 'w'))
    print({k: (len(v) if isinstance(v, list) else v) for k, v in out.items()})


if __name__ == '__main__':
    sys.exit(main())
