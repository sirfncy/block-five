"""Räknar fram gatans egna texturer i assets/street (körs av tools/make_street_tex.sh, Blenders numpy).

ground.png  (12 x 12 m, tilebar): R = sprickor, G = tjärskarvar och lagningar, B = markens höjd (var vattnet samlas), A = fläckar
graffiti.png: åtta sprejade rader, 8 x 1,33 m var. Vitt = färg.
"""
import math, os, random, sys
import numpy as np
import bpy

OUT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/assets/street/"


def save(name, a):
    h, w = a.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=True, is_data=True)
    im.alpha_mode = "CHANNEL_PACKED"
    im.pixels.foreach_set(np.clip(a, 0, 1)[::-1].astype(np.float32).ravel())
    im.filepath_raw, im.file_format = OUT + name + ".png", "PNG"
    im.save()
    print("BILD", name, w, h)


def noise(rng, h, w, cell):
    gh, gw = max(1, round(h / cell)), max(1, round(w / cell))
    g = rng.random((gh, gw))
    y, x = np.arange(h) * gh / h, np.arange(w) * gw / w
    yi, xi = y.astype(int), x.astype(int)
    fy, fx = y - yi, x - xi
    fy, fx = (fy * fy * (3 - 2 * fy))[:, None], (fx * fx * (3 - 2 * fx))[None]
    a = g[np.ix_(yi % gh, xi % gw)] * (1 - fx) + g[np.ix_(yi % gh, (xi + 1) % gw)] * fx
    b = g[np.ix_((yi + 1) % gh, xi % gw)] * (1 - fx) + g[np.ix_((yi + 1) % gh, (xi + 1) % gw)] * fx
    return a * (1 - fy) + b * fy


def fbm(rng, h, w, cell, o=4):
    s, t = 0, 0
    for i in range(o):
        s = s + noise(rng, h, w, max(2, cell / 2 ** i)) / 2 ** i
        t += 1 / 2 ** i
    return s / t


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def cells(rng, n, k, wx, wy):
    """Tilebart voronoi -> avstånd till närmaste cellgräns i bildpunkter."""
    P = (np.dstack(np.meshgrid(np.arange(k), np.arange(k))) + rng.random((k, k, 2)) * .9 + .05)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    x, y = (x + wx) * k / n, (y + wy) * k / n
    cx, cy = np.floor(x).astype(int), np.floor(y).astype(int)
    a, b = np.full((n, n), 9., np.float32), np.full((n, n), 9., np.float32)
    for j in (-1, 0, 1):
        for i in (-1, 0, 1):
            gx, gy = cx + i, cy + j
            q = P[gy % k, gx % k]
            d = np.hypot(q[..., 0] + (gx // k) * k - x, q[..., 1] + (gy // k) * k - y)
            b = np.where(d < a, a, np.minimum(b, d))
            a = np.minimum(a, d)
    return (b - a) * n / k * .5


def ground():
    n, rng = 1024, np.random.default_rng(12)
    wx, wy = (fbm(rng, n, n, 90, 5) - .5) * 60, (fbm(rng, n, n, 90, 5) - .5) * 60
    fine = fbm(rng, n, n, 12, 2)
    # krackelerad asfalt i sjok, och några långa sprickor
    net = ss(1.5, .2, cells(rng, n, 30, wx, wy) - fine * .8) * ss(.56, .66, fbm(rng, n, n, 256, 4))
    long_ = ss(1.9, .3, cells(rng, n, 4, wx * 1.6, wy * 1.6) - fine * 1.4) * ss(.42, .54, fbm(rng, n, n, 200, 3))
    crack = np.maximum(net * .85, long_)
    # tjära som hällts i gamla sprickor, och en lagning med kant
    tar = ss(6.5, 4.0, cells(rng, n, 3, wx * 1.2 + 90, wy * 1.2 + 40) + (fine - .5) * 5) * ss(.5, .56, fbm(rng, n, n, 340, 2))
    y, x = np.mgrid[0:n, 0:n]
    e = (fbm(rng, n, n, 60, 4) - .5) * 14
    q = np.maximum(np.abs(x - 700) - 150, np.abs(y - 330) - 95) + e
    patch = ss(2, -2, q) * .45 + ss(5, 1, np.abs(q)) * .5
    # höjd: stora svackor + små, kornigt i kanten så att pölen får en naturlig strandlinje
    low = fbm(rng, n, n, 340, 2) * .52 + fbm(rng, n, n, 120, 3) * .3 + fbm(rng, n, n, 26, 4) * .18
    low = (low - low.mean()) / low.std() * .16 + .5 + crack * .05
    # fläckar: olja, tuggummi, grus
    st = ss(.6, .8, fbm(rng, n, n, 110, 5)) * .7
    r = random.Random(3)
    for i in range(190):
        cx, cy, s = r.randrange(n), r.randrange(n), r.uniform(1.4, 3.4)
        ix = np.ix_(np.arange(cy - 5, cy + 6) % n, np.arange(cx - 5, cx + 6) % n)
        yy, xx = np.mgrid[-5:6, -5:6]
        st[ix] = np.maximum(st[ix], ss(s + .7, s - .7, np.hypot(xx * r.uniform(.8, 1.2), yy)) * r.uniform(.5, 1))
    save("ground", np.dstack([crack, np.maximum(tar, patch), low, st]))


# en hands bokstäver: linjer i en ruta, x 0..1, y 0 (nere)..1 (uppe)
def arc(cx, cy, rx, ry, a, b, n=14):
    return [(cx + rx * math.cos(math.radians(a + (b - a) * i / n)), cy + ry * math.sin(math.radians(a + (b - a) * i / n))) for i in range(n + 1)]


O = arc(.5, .5, .46, .5, 100, 470, 22)
ABC = {
    "A": [[(0, 0), (.52, 1.02), (1, -.02)], [(.16, .36), (.9, .34)]], "B": [[(.05, 0), (.08, 1)], arc(.1, .76, .72, .25, 95, -90) + arc(.1, .26, .86, .26, 90, -95)],
    "C": [arc(.55, .5, .52, .5, 50, 315)], "D": [[(.06, 0), (.08, 1)], arc(.05, .5, .92, .51, 95, -95)], "E": [[(.95, .98), (.08, 1), (.04, 0), (.95, .02)], [(.06, .52), (.78, .53)]],
    "F": [[(.95, .98), (.08, 1), (.04, 0)], [(.06, .52), (.78, .53)]], "G": [arc(.55, .5, .52, .5, 50, 340) + [(.98, .46), (.6, .45)]], "H": [[(.05, 1), (.03, 0)], [(.95, 1.02), (.97, 0)], [(.04, .5), (.96, .53)]],
    "I": [[(.5, 1), (.48, 0)]], "J": [[(.8, 1), (.8, .3)] + arc(.45, .28, .35, .28, 0, -160)], "K": [[(.05, 1), (.04, 0)], [(.95, 1), (.08, .45), (1, -.03)]], "L": [[(.08, 1), (.05, .02), (.92, 0)]],
    "M": [[(0, 0), (.1, 1), (.5, .3), (.9, 1.02), (1, 0)]], "N": [[(.03, 0), (.06, 1), (.93, .02), (.96, 1.03)]], "O": [O], "Ö": [O, [(.28, 1.2), (.3, 1.22)], [(.7, 1.2), (.72, 1.21)]],
    "P": [[(.05, 0), (.08, 1)], arc(.1, .73, .8, .28, 95, -95)], "R": [[(.05, 0), (.08, 1)], arc(.1, .74, .78, .27, 95, -90) + [(1, -.02)]], "S": [arc(.52, .75, .44, .25, 40, 250) + arc(.48, .25, .46, .26, 70, -150)],
    "T": [[(0, 1), (1, .98)], [(.5, 1), (.48, 0)]], "U": [[(.04, 1), (.05, .35)] + arc(.5, .33, .45, .34, 180, 360) + [(.96, 1.02)]], "V": [[(0, 1), (.5, 0), (1, 1.04)]],
    "Ä": [[(0, 0), (.52, 1.02), (1, -.02)], [(.16, .36), (.9, .34)], [(.26, 1.2), (.28, 1.22)], [(.76, 1.2), (.78, 1.21)]],
    "Y": [[(0, 1), (.5, .48)], [(1, 1.03), (.5, .48), (.46, 0)]],
    "5": [[(.92, 1), (.2, .98), (.12, .56)] + arc(.45, .32, .5, .32, 110, -150)], "!": [[(.5, 1), (.45, .3)], [(.45, .02), (.46, .03)]],
}


def spray(rows):
    h, w, up = 256, 1536, 2
    out = []
    for k, (txt, size, extra) in enumerate(rows):
        rng, r = np.random.default_rng(k + 40), random.Random(k + 7)
        lines, x = [], 0.0
        for ch in txt:
            if ch == " ":
                x += size * .42
                continue
            cw = size * (.12 if ch in "I!" else .62) * r.uniform(.92, 1.08)
            hh, dy, sl = size * r.uniform(.93, 1.07), r.uniform(-.05, .05) * size, .2 + r.uniform(-.05, .05)
            for l in ABC[ch]:
                lines.append([(x + px * cw + py * hh * sl, dy + py * hh) for px, py in l])
            x += cw + size * .2
        lines += extra(x, size) if extra else []
        xs = [p[0] for l in lines for p in l]
        ox = w / 2 - (min(xs) + max(xs)) / 2
        base = 178
        d = np.full((h, w), 99., np.float32)
        Y, X = np.mgrid[0:h, 0:w].astype(np.float32)
        X = X + (fbm(rng, h, w, 60, 3) - .5) * 9
        Y = Y + (fbm(rng, h, w, 60, 3) - .5) * 9
        rad = size * .068
        for l in lines:
            for a, c in zip(l, l[1:]):
                ax, ay, bx, by = a[0] + ox, base - a[1], c[0] + ox, base - c[1]
                dx, dy = bx - ax, by - ay
                t = np.clip(((X - ax) * dx + (Y - ay) * dy) / (dx * dx + dy * dy + 1e-6), 0, 1)
                d = np.minimum(d, np.hypot(X - ax - t * dx, Y - ay - t * dy))
        core = ss(rad * 1.25, rad * .6, d + (fbm(rng, h, w, 40, 3) - .5) * rad * .7)
        thin = .82 + .3 * (fbm(rng, h, w, 34, 4) - .35)
        dust = (rng.random((h, w)) < .5 * np.exp(-(d / (rad * 1.9)) ** 2)) * .75 + (rng.random((h, w)) < .035 * np.exp(-(d / (rad * 6)) ** 2)) * .8
        m = np.maximum(core * thin, dust * (1 - core))
        for i in range(len(txt)):  # rinner där handen dröjt
            l = r.choice(lines)
            p = r.choice(l)
            px, py, L, wd = int(p[0] + ox), int(base - p[1]), r.uniform(14, 95), r.uniform(1.0, 2.1)
            for y in range(py, min(h - 2, int(py + L))):
                e = 1 if y < py + L - 4 else 1.5
                q = np.abs(np.arange(px - 4, px + 5) - px - math.sin(y * .05 + i) * .8)
                ix = np.arange(px - 4, px + 5).clip(0, w - 1)
                m[y, ix] = np.maximum(m[y, ix], ss(wd * e + .6, wd * e - .5, q) * .85)
        out.append(m)
    a = np.vstack(out)
    save("graffiti", np.dstack([a, a, a, np.ones_like(a)]))


def ring(x, s):  # pil runt femman: ett varv till
    q = arc(s * .36, s * .5, s * .95, s * .72, 150, -165, 30)
    e = q[-1]
    return [q, [(e[0] - s * .3, e[1] - s * .02), e, (e[0] + s * .04, e[1] - s * .34)]]


def tally(x, s):
    o = []
    for g in range(3):
        b = x + s * .5 + g * s * 1.15
        o += [[(b + i * s * .19, -s * .02), (b + i * s * .19 + s * .06, s)] for i in range(4)]
        if g < 2:
            o.append([(b - s * .14, s * .2), (b + s * .8, s * .84)])
    return o


ground()
spray([("5 LAPS", 150, None), ("DRIVE OR DIE", 122, None), ("NO BRAKES", 128, None), ("NOTHING SURVIVES", 104, None), ("BLOCK 5", 150, None), ("5", 118, ring), ("THEY HEAR YOU", 128, None), ("HELP!", 118, tally)])
