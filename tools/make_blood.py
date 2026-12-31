"""Räknar fram blodtexturerna i assets/blood (körs av tools/make_blood.sh, Blenders numpy).

Rådata (splats, hand, lens): R,G = lutning, B = tjocklek, A = täckning. ui_*: färdigt ljussatta. blood_tile (bilar, väggar): R = stänk, G = rinn, B = tjocklek.
"""
import math, os, sys
import numpy as np
import bpy

OUT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/assets/blood/"
os.makedirs(OUT, exist_ok=True)


def save(name, a):
    h, w, _ = a.shape
    im = bpy.data.images.new(name, w, h, alpha=True, is_data=True)
    im.alpha_mode = "CHANNEL_PACKED"
    im.pixels.foreach_set(np.clip(a, 0, 1)[::-1].astype(np.float32).ravel())
    im.filepath_raw, im.file_format = OUT + name + ".png", "PNG"
    im.save()
    print("BILD", name, w, h)


def noise(rng, h, w, cell):
    """Tilebart värdebrus."""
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


class Mask:
    """Täckning i bildpunkter, kantutjämnad. Streck och droppar läggs på varandra."""
    def __init__(s, h, w, wrap=False):
        s.f, s.h, s.w, s.wrap = np.zeros((h, w), np.float32), h, w, wrap
        s.k = np.zeros((h, w), np.float32)  # hur tjockt blodet ligger, 1 = droppe, 0 = bara en hinna

    def cap(s, ax, ay, bx, by, ra, rb, k=1.0, kb=None):
        R = max(ra, rb) + 1.5
        xs, ys = np.arange(int(min(ax, bx) - R), int(max(ax, bx) + R) + 2), np.arange(int(min(ay, by) - R), int(max(ay, by) + R) + 2)
        if not s.wrap:
            xs, ys = xs[(xs >= 0) & (xs < s.w)], ys[(ys >= 0) & (ys < s.h)]
        else:
            ys = ys[(ys >= 0) & (ys < s.h)] if s.wrap == "x" else ys
        if not len(xs) or not len(ys):
            return
        X, Y = np.meshgrid(xs, ys)
        dx, dy = bx - ax, by - ay
        L = dx * dx + dy * dy
        t = np.clip(((X - ax) * dx + (Y - ay) * dy) / L, 0, 1) if L > 0 else np.zeros(X.shape)
        c = np.clip(ra + (rb - ra) * t - np.hypot(X - ax - t * dx, Y - ay - t * dy) + .5, 0, 1)
        ix = np.ix_(ys % s.h, xs % s.w)
        s.f[ix] = np.maximum(s.f[ix], c)
        s.k[ix] = np.maximum(s.k[ix], np.minimum(c * 4, 1) * (k + ((k if kb is None else kb) - k) * t))

    def dot(s, x, y, r, k=1.0):
        s.cap(x, y, x, y, r, r, k)

    def tear(s, x, y, a, r, L, k=1.0, end=.12):
        """Droppe som landat snett: rund framände, spetsig svans."""
        if r > 3 and end < .2:  # större droppar är ovala med en kort svans, aldrig pilspetsar
            q, c, d = min(L, r * .9), math.cos(a), math.sin(a)
            s.cap(x, y, x + c * q, y + d * q, r, r * .72, k)
            if L > r * 1.2:
                s.cap(x + c * q, y + d * q, x + c * (q + L * .6), y + d * (q + L * .6), r * .4, .5, k * .7)
            return
        s.cap(x, y, x + math.cos(a) * L, y + math.sin(a) * L, r, max(.35, r * end), k)


def warp(rng, f, amt, cell, o=4):
    """Bilinjär förskjutning med brus: ingen kant blir geometriskt perfekt."""
    h, w = f.shape
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    x = np.clip(x + (fbm(rng, h, w, cell, o) - .5) * 2 * amt, 0, w - 1.001)
    y = np.clip(y + (fbm(rng, h, w, cell, o) - .5) * 2 * amt, 0, h - 1.001)
    xi, yi = x.astype(int), y.astype(int)
    fx, fy = x - xi, y - yi
    return ((f[yi, xi] * (1 - fx) + f[yi, xi + 1] * fx) * (1 - fy) + (f[yi + 1, xi] * (1 - fx) + f[yi + 1, xi + 1] * fx) * fy).astype(np.float32)


def merge(m, s):
    """Ytspänning: närliggande droppar dras ihop, vassa hörn rundas."""
    return np.clip((gauss(m, s) - .46) * s * 2.5 + .5, 0, 1).astype(np.float32)


def film(m, lam=15.0):
    """Vätskans höjd i bildpunkter. Linjäriserad Young-Laplace: små droppar blir kupoler, stora pölar plana med rundad kant."""
    h, w = m.shape
    if min(h, w) > 200 and lam > 4:
        q = m[:h // 2 * 2, :w // 2 * 2]
        q = (q[::2, ::2] + q[1::2, ::2] + q[::2, 1::2] + q[1::2, 1::2]) / 4
        c = film(q, lam / 2) ** 2 * 4
        u = np.repeat(np.repeat(c, 2, 0), 2, 1)
        u = np.pad(u, ((0, h - u.shape[0]), (0, w - u.shape[1])), mode="edge")
        n = 36
    else:
        u, n = np.zeros((h, w), np.float32), 220
    k = np.float32(1 / (4 + 1 / lam ** 2))
    for _ in range(n):
        u = (np.roll(u, 1, 0) + np.roll(u, -1, 0) + np.roll(u, 1, 1) + np.roll(u, -1, 1) + 4) * k * m
    return np.sqrt(np.maximum(u, 0))


def liquid(m, k, rng, lam=15.0, wob=3.0, flat=.5):
    """-> normal x, y, tjocklek (1 = ogenomskinlig pöl), täckning"""
    h, w = m.shape
    H = film(m, lam)
    k = np.clip(gauss(k, 1.6), 0, 1)
    big = ss(lam * .7, lam * 1.8, H)
    Z = H * (.25 + .75 * k) + big * wob * (fbm(rng, h, w, 95, 3) - .5) * 2 + big * wob * .35 * (fbm(rng, h, w, 26, 2) - .5) * 2
    Z = gauss(Z, .8) * flat
    gx, gy = (np.roll(Z, 1, 1) - np.roll(Z, -1, 1)) * .5, (np.roll(Z, 1, 0) - np.roll(Z, -1, 0)) * .5
    l = np.sqrt(gx * gx + gy * gy + 1)
    vary = fbm(rng, h, w, 150, 5)
    t = H / (2 * lam) * (.12 + .88 * k) * (.3 + 1.0 * ss(.3, .75, vary))
    t = t * (1 - .2 * big) + .16 * big * ss(.45, .7, fbm(rng, h, w, 34, 3))  # levrade klumpar
    return np.dstack([gx / l, gy / l, np.clip(t * 1.1, 0, 1), m]).astype(np.float32)


def raw(q):
    """Till 3D-shadrarna: normal, tjocklek, täckning i en bild."""
    return np.dstack([q[..., 0] * .5 + .5, q[..., 1] * .5 + .5, q[..., 2], q[..., 3]])


def burst(M, rng, cx, cy, core, lean=None, limit=1e9, n_fine=2600):
    """Ett slag: sönderriven massa, trådar, droppar som blir mindre och mer utdragna längre bort."""
    lean = rng.uniform(0, math.tau) if lean is None else lean
    lobes = [(lean + rng.normal(0, .55), rng.uniform(.6, 1.0)) for _ in range(4)] + [(rng.uniform(0, math.tau), rng.uniform(.25, .7)) for _ in range(5)]

    def angle():
        a, p = lobes[rng.integers(len(lobes))]
        return a + rng.normal(0, .3 + .25 * rng.random()), p
    fine = min(1.0, 170 / core)  # stora träffar får fler och finare flikar, inte större
    for _ in range(int(150 / fine ** 2)):  # kärnan: utslungade flikar åt alla håll, inte en cirkel
        a, p = angle() if rng.random() < .8 else (rng.uniform(0, math.tau), .5)
        d = core * rng.random() ** .7 * (.3 + .8 * p)
        q = core * rng.uniform(.04, .2) * (1.2 - d / core * .6) * fine
        M.tear(cx + math.cos(a) * d, cy + math.sin(a) * d, a + rng.normal(0, .25), q, q * rng.uniform(.4, 1 + 14 * core ** -.3), rng.uniform(.25, .9) ** 1.3, .3)
    for _ in range(int(150 / fine)):  # trådar
        a, p = angle()
        r0 = core * rng.uniform(.35, .85)
        L = core * (.2 + rng.gamma(1.5, .4) * p)
        r = core * .012 * (1 + rng.pareto(2.4))
        r = min(r, core * .07)
        x, y, b = cx + math.cos(a) * r0, cy + math.sin(a) * r0, a
        n = 7
        for j in range(n):
            b += rng.normal(0, .07)
            q0, q1 = r * (1.5 - 1.2 * j / n), r * (1.5 - 1.2 * (j + 1) / n)
            nx, ny = x + math.cos(b) * L / n, y + math.sin(b) * L / n
            if rng.random() > .1 or j < 3:
                M.cap(x, y, nx, ny, q0, q1, .55)
            x, y = nx, ny
        if rng.random() < .6:
            M.tear(x, y, b, r * rng.uniform(.6, 1.6), r * rng.uniform(1, 5))
    for _ in range(900):  # droppar
        a, p = angle()
        d = core * (.8 + rng.gamma(1.6, .6) * (.5 + p))
        if d > limit:
            continue
        r = min(core * fine * .012 * (1 + rng.pareto(1.75)), core * fine * .055) * (1.25 - .55 * min(d / core / 4, 1))
        M.tear(cx + math.cos(a) * d, cy + math.sin(a) * d, a + rng.normal(0, .12), r, r * rng.uniform(.2, 1.2 + 1.5 * min(d / core / 3, 1)), rng.uniform(.7, 1))
    for _ in range(n_fine):  # dimma av små prickar
        a, p = angle() if rng.random() < .75 else (rng.uniform(0, math.tau), .6)
        d = core * (.6 + rng.gamma(1.7, .85))
        if d < limit:
            M.dot(cx + math.cos(a) * d, cy + math.sin(a) * d, min(.55 * (1 + rng.pareto(2.6)), 4), .8)


def run(M, rng, x, y, L, r, T=None, t0=0.0, v=1.0):
    """En rännil: tunn hinna efter sig, tjock droppe längst ner. T = när varje bildpunkt nås."""
    n = max(4, int(L / 9))
    X, dx = x, 0.0
    for j in range(n):
        dx = dx * .82 + rng.normal(0, .3)
        u = (j + 1) / n
        nx, ny = X + dx, y + L * u
        q = r * (.62 + .22 * math.sin(j * .37 + x) * rng.random() + .25 * u ** 3)
        M.cap(X, y + L * j / n, nx, ny, q, q, .1 + .5 * u ** 4)
        X = nx
    M.cap(X, y + L - r * 2.4, X, y + L, r * .85, r * 1.25, .6, 1)
    M.dot(X, y + L + r * .25, r * 1.3, 1)
    return X


def splat(seed, S=1024, runs=False):
    rng = np.random.default_rng(seed)
    M = Mask(S, S)
    core = rng.uniform(.15, .19) * S
    burst(M, rng, S / 2, S / 2, core, limit=S * .47)
    F = Mask(S, S)
    F.f, F.k = M.f, M.k
    if runs:
        col = np.nonzero(merge(M.f, 4).max(0) > .5)[0]
        for _ in range(rng.integers(7, 12)):
            x = rng.normal(S / 2, core * .55)
            ys = np.nonzero(M.f[:, int(np.clip(x, 0, S - 1))] > .5)[0]
            ys = ys[ys < S / 2 + core]
            if len(ys):
                run(F, rng, x, ys[-1] - 6, min(S * .06 + S * .3 * rng.random() ** 2, S * .97 - ys[-1]), rng.uniform(3, 6.5))
    y, x = np.mgrid[0:S, 0:S]
    m = np.maximum(warp(rng, merge(F.f, 2.4), 5, 40), F.f * (gauss(F.f, 6) < .4))
    m = m * ss(S * .5, S * .475, np.maximum(np.abs(x - S / 2), np.abs(y - S / 2)))
    return liquid(m, F.k, rng)


def drips(seed, W=2048, H=1024):
    """Blod som runnit ner från överkanten. Tilebart i sidled."""
    rng = np.random.default_rng(seed)
    M = Mask(H, W, "x")
    edge = 26 + 74 * ss(.35, .8, fbm(rng, 1, W, 300, 3)[0]) + 16 * fbm(rng, 1, W, 50, 3)[0]
    y = np.arange(H)[:, None]
    M.f = np.clip(edge[None] - y, 0, 1).astype(np.float32)
    M.k = M.f * .9
    for i in range(64):
        x = (i + rng.uniform(0, 1)) * W / 64
        big = rng.random() < .24
        L = rng.uniform(260, 800) if big else 24 + 230 * rng.random() ** 2
        r = rng.uniform(5, 8.5) if big else rng.uniform(2.6, 5)
        y0 = edge[int(x) % W]
        M.cap(x, y0 - 14, x, y0 + r * 3, r * 3.4, r * .8, .8, .4)
        run(M, rng, x, y0 - 4, L, r)
        if big and rng.random() < .5:  # droppar som blivit kvar längs spåret
            for _ in range(4):
                M.dot(x + rng.normal(0, 4), y0 + L * rng.uniform(.2, .9), r * rng.uniform(.6, 1.1), .9)
    m = merge(np.pad(M.f, ((0, 0), (64, 64)), mode="wrap"), 2.4)[:, 64:-64]
    q = liquid(np.maximum(m, M.f), M.k, rng, 13)
    q[:14] = q[14]
    return q


def bristle(rng, H, W, cell, L):
    """Penselhår: brus utdraget längs strecket."""
    a = noise(rng, H, W, 2.2) * .5 + noise(rng, H, W, cell) * .5
    c = np.cumsum(np.pad(a, ((0, 0), (L, 0)), mode="reflect"), 1)
    a = (c[:, L:] - c[:, :-L]) / L
    a = (a - a.mean()) / a.std()
    return np.clip(a * .22 + .5, 0, 1)


def brush(seed, W=1024, H=256):
    """Penseldrag: vått och täckande i början, torrt och strimmigt på slutet."""
    rng = np.random.default_rng(seed)
    x, y = np.linspace(0, 1, W)[None], np.linspace(-1, 1, H)[:, None]
    half = .74 + .12 * (fbm(rng, 1, W, 160, 3) - .5)
    yy = (y - .1 * (fbm(rng, 1, W, 420, 2) - .5)) / half
    hair = bristle(rng, H, W, 7, 190)
    st = .03 + .05 * noise(rng, H, 1, 22) * noise(rng, H, 1, 5) + .015 * np.abs(yy) ** 3
    en = .985 - .3 * noise(rng, H, 1, 7) ** 1.5 * (.4 + .6 * noise(rng, H, 1, 40))
    wet = 1.15 - ss(.3, 1.0, x) * .75 - .35 * np.abs(yy) ** 6
    f = ss(-.05, .05, wet - .46 + (hair - .5) * 1.35) * ss(1.03, .97, np.abs(yy) + (hair - .5) * .18) * ss(0, .008, x - st) * ss(0, .02, en - x)
    M = Mask(H, W)
    for _ in range(130):
        M.dot(rng.uniform(.01, .97) * W, (.5 + rng.choice([-1, 1]) * rng.uniform(.33, .485)) * H, min(.6 * (1 + rng.pareto(2.0)), 4))
    m = np.maximum(warp(rng, f.astype(np.float32), 2.5, 30), M.f)
    e = np.minimum(np.minimum(np.arange(W), W - 1 - np.arange(W))[None], np.minimum(np.arange(H), H - 1 - np.arange(H))[:, None])
    k = np.clip(.18 + .75 * (hair - .35) + .5 * ss(.3, .02, x) + .25 * ss(.72, .95, np.abs(yy)), .08, 1)
    q = liquid(m * ss(0, 4, e), k * np.ones((H, W)), rng, 9, 1.5, .8)
    q[..., 0] += 0
    q[..., 1] += (np.roll(hair, 1, 0) - np.roll(hair, -1, 0)) * .55  # fåror efter håren
    q[..., 2] = np.clip(.34 + .55 * k + .3 * (hair - .5), 0, 1) * m
    return q


def hand(seed, S=1024):
    """Handavtryck som glidit nedåt: tunn hinna, hudlinjer, tjockare i kanterna."""
    rng = np.random.default_rng(seed)
    M = Mask(S, S)
    for (ax, ay), (bx, by), r in [((395, 520), (300, 300), 36), ((450, 480), (415, 195), 39), ((525, 475), (540, 170), 40), ((595, 505), (655, 230), 34)]:
        for a, b, k in ((.1, .4, 1.0), (.5, .72, .93), (.82, 1.0, 1.02)):
            M.cap(ax + (bx - ax) * a, ay + (by - ay) * a, ax + (bx - ax) * b, ay + (by - ay) * b, r * k, r * k * .93)
    M.cap(655, 640, 745, 545, 46, 40)
    M.cap(765, 520, 800, 470, 39, 34)
    for x, y, r in ((420, 575, 58), (500, 555, 56), (580, 575, 58), (440, 690, 72), (610, 680, 76), (560, 745, 60), (470, 760, 56), (520, 650, 80), (690, 600, 52)):
        M.dot(x, y, r)
    y, x = np.mgrid[0:S, 0:S]
    f = warp(rng, merge(M.f, 11), 8, 60)
    swirl = 60 * fbm(rng, S, S, 190, 2)
    ridge = .5 + .5 * np.sin((x * .55 + y * .42 + swirl * 2.2) * 1.05)
    press = fbm(rng, S, S, 90, 4) * .8 + fbm(rng, S, S, 12, 3) * .55
    thick = np.clip(press * 1.5 - .5 + .55 * ss(.95, .55, gauss(f, 9)), 0, 1)
    cov = f * np.clip(ss(.12, .5, thick + (ridge - .5) * .3) + .06, 0, 1)
    R = Mask(S, S)
    for _ in range(13):
        run(R, rng, rng.uniform(410, 650), rng.uniform(735, 790), 30 + 190 * rng.random() ** 1.6, rng.uniform(2.6, 5))
    for _ in range(240):
        R.dot(rng.normal(520, 200), rng.normal(520, 220), min(.7 * (1 + rng.pareto(2)), 7))
    e = ss(0, 14, np.minimum(np.minimum(x, S - 1 - x), np.minimum(y, S - 1 - y)))
    A = liquid(np.maximum(f * ss(.1, .5, thick), 0), thick * .3, rng, 8, 1, .5)
    B = liquid(R.f, R.k, rng, 12)
    A[..., 2] = .12 + .5 * thick
    A[..., 3] = cov * .92
    o = B[..., 3:]
    q = A * (1 - o) + B * o
    q[..., 3] = np.maximum(A[..., 3], B[..., 3]) * e
    return q


def lens(seed, W=2048, H=1152):
    """Blod på kameralinsen när man krossas, och en bild med när varje bit syns."""
    rng = np.random.default_rng(seed)
    M = Mask(H, W)
    hits = [(.44, .4, .2, .3, 0.0), (.87, .2, .1, 2.4, .16), (.1, .82, .12, -.7, .3), (.72, .9, .06, 1.2, .42)]
    T = np.full((H, W), 1.0, np.float32)
    y, x = np.mgrid[0:H, 0:W]
    for hx, hy, r, lean, t in hits:
        N = Mask(H, W)
        burst(N, rng, hx * W, hy * H, r * H, lean, n_fine=1700)
        T = np.where((N.f > 0) & (M.f <= 0), t * .12 + .00006 * np.hypot(x - hx * W, y - hy * H), T)
        M.f, M.k = np.maximum(M.f, N.f), np.maximum(M.k, N.k)
    solid = merge(M.f, 5) > .5
    for _ in range(46):  # rinner långsamt nedåt efteråt
        hx, hy, r, _, t = hits[rng.choice(4, p=(.5, .2, .2, .1))]
        X = rng.normal(hx * W, r * H * .8)
        c = np.nonzero(solid[:, int(np.clip(X, 0, W - 1))])[0]
        c = c[c < hy * H + r * H * 1.3]
        if not len(c):
            continue
        L = (60 + 620 * rng.random() ** 1.8) * (r / .2) ** .3
        N = Mask(H, W)
        q = rng.uniform(3.2, 8)
        run(N, rng, X, c[-1] - 8, L, q)
        v = rng.uniform(.5, 1.0)
        arr = .14 + .8 * np.clip((y - c[-1]) / (L * 1.02 + 20), 0, 1) ** 1.5 * v
        T = np.where((N.f > 0) & (M.f <= 0), arr, T)
        M.f, M.k = np.maximum(M.f, N.f), np.maximum(M.k, N.k)
    m = np.maximum(warp(rng, merge(M.f, 3), 6, 50), M.f * (gauss(M.f, 6) < .4))
    # sprid tiden en bit utanför kanten så att masken inte klipper den
    for _ in range(12):
        T = np.minimum(T, np.minimum(np.minimum(np.roll(T, 1, 0), np.roll(T, -1, 0)), np.minimum(np.roll(T, 1, 1), np.roll(T, -1, 1))) + .002)
    q = liquid(m, M.k, rng, 17, 4)
    return raw(q), np.dstack([T, T, T, np.ones_like(T)])


def glass(seed, S=1024):
    """Sprucket glas: raka brott ut från träffen, tvärsprickor, krossad mitt. R = ljus kant, G = mörk kant."""
    rng = np.random.default_rng(seed)
    A, B = Mask(S, S), Mask(S, S)
    c = S / 2

    def line(x0, y0, x1, y1, w):
        M_ = rng.uniform(.25, 1)
        A.cap(x0, y0, x1, y1, w, w)
        B.cap(x0 + 1.3, y0 + 1.6, x1 + 1.3, y1 + 1.6, w * 1.3, w * 1.3)
        return M_
    rays, n = [], 27
    for i in range(n):
        a = (i + rng.uniform(-.36, .36)) / n * math.tau
        L = S * (rng.uniform(.07, .24) if rng.random() < .5 else rng.uniform(.3, .72))
        pts, r = [(0.0, a)], 0.0
        while r < L:
            r += rng.uniform(.03, .1) * S
            a += rng.normal(0, .012)
            pts.append((r, a))
        rays.append(pts)
        for (r0, a0), (r1, a1) in zip(pts, pts[1:]):
            line(c + math.cos(a0) * r0, c + math.sin(a0) * r0, c + math.cos(a1) * r1, c + math.sin(a1) * r1, .75 * (1 - r0 / S) + .1)
            if rng.random() < .16 and r0 > 0:  # gren
                b, q = a1 + rng.choice([-1, 1]) * rng.uniform(.25, .7), rng.uniform(.04, .16) * S
                line(c + math.cos(a0) * r0, c + math.sin(a0) * r0, c + math.cos(a0) * r0 + math.cos(b) * q, c + math.sin(a0) * r0 + math.sin(b) * q, .4)

    def at(p, r):
        for (r0, a0), (r1, a1) in zip(p, p[1:]):
            if r0 <= r <= r1:
                a = a0 + (a1 - a0) * (r - r0) / (r1 - r0)
                return c + math.cos(a) * r, c + math.sin(a) * r
        return None
    for i in range(n):  # tvärsprickor mellan två strålar
        r = .018 * S
        while r < .15 * S:
            if rng.random() < .8 - 4 * r / S:
                p, q = at(rays[i], r * rng.uniform(.93, 1.07)), at(rays[(i + 1) % n], r * rng.uniform(.93, 1.07))
                if p and q:
                    line(*p, *q, .5)
            r *= rng.uniform(1.2, 1.45)
    for _ in range(260):  # splitter i mitten
        a, d = rng.uniform(0, math.tau), abs(rng.normal(0, .025 * S))
        b, q = rng.uniform(0, math.tau), rng.uniform(3, 16)
        x, y = c + math.cos(a) * d, c + math.sin(a) * d
        line(x, y, x + math.cos(b) * q, y + math.sin(b) * q, .5)
    glint = ss(.25, .75, fbm(rng, S, S, 60, 3))  # bara delar av sprickan fångar ljuset
    return np.dstack([A.f * (.25 + .75 * glint), B.f, gauss(A.f, 5) * 3, np.ones((S, S))])


def tile(S=1024):
    """Tröskelbild: ju mer blod, desto fler droppar är synliga."""
    rng = np.random.default_rng(11)

    def layer(n, fn):
        out, th = np.zeros((S, S), np.float32), np.zeros((S, S), np.float32)
        for i in range(n):
            M = Mask(S, S, True)
            birth = rng.random() ** .8
            fn(M, birth)
            m = gauss(M.f, .7)
            out = np.maximum(out, m * (1 - birth * .92))
            th = np.maximum(th, np.clip(gauss(M.f, 3.5) * 1.3 - .25, 0, 1) * M.k)
        return out, th

    def group(M, birth):  # ett stänk åt gången: massor av små droppar i samma riktning
        x, y, a = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(0, math.tau)
        sp = rng.uniform(40, 170)
        for _ in range(int(rng.integers(0, 6))):
            M.dot(x + rng.normal(0, 14), y + rng.normal(0, 14), rng.uniform(4, 19) * (1.2 - birth * .5), rng.uniform(.6, 1))
        for _ in range(70):
            d, b = abs(rng.normal(0, sp)), a + rng.normal(0, .5)
            q = min(.8 * (1 + rng.pareto(1.35)), 11)
            M.tear(x + math.cos(b) * d, y + math.sin(b) * d, b, q, q * rng.uniform(.3, 3.5), rng.uniform(.5, 1))
    R, t1 = layer(130, group)

    def runs(M, birth):
        run(M, rng, rng.uniform(0, S), rng.uniform(0, S), rng.uniform(70, 480), rng.uniform(2.4, 5.5))
    G, t2 = layer(52, runs)
    return np.dstack([R, G, np.clip(np.maximum(t1, t2), 0, 1), np.ones((S, S))])


def room(x, y, z):
    """Det som speglas i blodet: ett högt fönster med spröjs, en lampa, svagt tak och mörkt golv."""
    def box(u, v, cu, cv, w, h, s):
        return ss(w + s, w - s, np.abs(u - cu)) * ss(h + s, h - s, np.abs(v - cv))
    k = 1 / np.maximum(z + 1.05, .05)  # stereografisk karta över hela klotet
    u, v = x * k, y * k
    win = box(u, v, -.36, -.42, .13, .2, .012) * (1 - .92 * ss(.02, .008, np.abs(u + .36))) * (1 - .92 * ss(.02, .008, np.abs(v + .46)))
    lamp = ss(.07, .03, np.hypot(u - .5, v + .2))
    roof = ss(.1, -1.0, y)
    return win[..., None] * np.array([26, 25, 24.]) + lamp[..., None] * np.array([13, 8.5, 5.]) + roof[..., None] * np.array([1.3, 1.3, 1.4]) + .1


THIN, MID, THICK = (.56, .022, .02), (.35, .007, .01), (.13, .001, .006)


def lit(q, thin=THIN, mid=MID, thick=THICK, gloss=1.0, see=1.0, shadow=.5, sheen=1.0):
    """Färdig bild för gränssnittet: ljuset sugs upp efter tjockleken (Beer-Lambert) och rummet speglas i ytan."""
    nx, ny, t, m = (q[..., i] for i in range(4))
    nx, ny = np.clip(nx, -.98, .98), np.clip(ny, -.98, .98)
    nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, .02, 1))
    a = ss(0, .34, t)[..., None]
    b = ss(.26, .85, t)[..., None]
    c = np.array(thin) * (1 - a) + np.array(mid) * a
    c = c * (1 - b) + np.array(thick) * b
    dif = np.clip(nx * -.42 + ny * -.5 + nz * .76, 0, 1)
    c = c * (.42 + .72 * dif)[..., None]
    glow = np.clip(nx * .55 + ny * .65, 0, 1) ** 1.5 * (1 - b[..., 0] * .7)  # ljus som brutits genom droppen
    c = c + glow[..., None] * np.array(thin) * .85
    fr = .03 + .97 * (1 - nz) ** 5 * .55
    refl = room(2 * nz * nx, 2 * nz * ny, 2 * nz * nz - 1) * fr[..., None] * gloss * sheen
    refl = refl / (1 + refl * .55)
    c = c + refl
    spec = np.clip(refl.max(-1), 0, 1)
    al = m * np.clip(1 - np.exp(-(t * 7.5 + .55) * 1.0 / max(see, .01)) * see + spec, 0, 1)
    if shadow:
        sh = np.roll(gauss(m, 4.5), (4, 3), (0, 1)) * shadow
        out = al + sh * (1 - al)
        c = c * (al / np.maximum(out, 1e-4))[..., None]
        al = np.clip(out, 0, 1)
    return np.dstack([np.clip(c, 0, 1), al])


def half(a):
    k = a[..., 3:]
    p = np.dstack([a[..., :3] * k, k])
    p = (p[::2, ::2] + p[1::2, ::2] + p[::2, 1::2] + p[1::2, 1::2]) / 4
    return np.dstack([p[..., :3] / np.maximum(p[..., 3:], 1e-4), p[..., 3]])


def gauss(a, s):
    h, w = a.shape
    fy, fx = np.fft.fftfreq(h)[:, None], np.fft.rfftfreq(w)[None]
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (math.pi * s) ** 2 * (fx * fx + fy * fy)), s=(h, w)).astype(np.float32)


def raster(text, font, size, W, H, ox, oy, rot, spacing=1.0):
    """Ritar text som mask, utan andra bibliotek än Blender och numpy."""
    cu = bpy.data.curves.new("t", "FONT")
    cu.font, cu.body, cu.size, cu.resolution_u, cu.space_character = bpy.data.fonts.load(font), text, size, 6, spacing
    ob = bpy.data.objects.new("t", cu)
    bpy.context.scene.collection.objects.link(ob)
    me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    me.calc_loop_triangles()
    c, s = math.cos(rot), math.sin(rot)
    P = np.array([(ox + v.co.x * c + v.co.y * s, oy + v.co.x * s - v.co.y * c) for v in me.vertices])
    M = np.zeros((H, W), np.float32)
    for t in me.loop_triangles:
        A, B, C = (P[i] for i in t.vertices)
        x0, x1 = int(max(0, min(A[0], B[0], C[0]))), int(min(W - 1, max(A[0], B[0], C[0]) + 1))
        y0, y1 = int(max(0, min(A[1], B[1], C[1]))), int(min(H - 1, max(A[1], B[1], C[1]) + 1))
        if x1 <= x0 or y1 <= y0:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        d = (B[1] - C[1]) * (A[0] - C[0]) + (C[0] - B[0]) * (A[1] - C[1])
        if abs(d) < 1e-9:
            continue
        a = ((B[1] - C[1]) * (X - C[0]) + (C[0] - B[0]) * (Y - C[1])) / d
        b = ((C[1] - A[1]) * (X - C[0]) + (A[0] - C[0]) * (Y - C[1])) / d
        M[y0:y1 + 1, x0:x1 + 1] = np.maximum(M[y0:y1 + 1, x0:x1 + 1], (a >= -.002) & (b >= -.002) & (a + b <= 1.002))
    return M


def title():
    """ZOMBIE RUN målat med blod: strimmor längs strecket, tjockare i slutet av dragen, rinner."""
    W, H = 2048, 1024
    rng = np.random.default_rng(12)
    root = os.path.dirname(os.path.dirname(OUT)) + "/fonts/Smooch-Regular.ttf"
    T = raster("Zombie Run", root, 745, W, H, 60, 660, -.075)
    g = gauss(T, 7)
    # streckets riktning ur bildens strukturtensor
    gx, gy = np.gradient(g, axis=1), np.gradient(g, axis=0)
    xx, yy, xy = gauss(gx * gx, 9), gauss(gy * gy, 9), gauss(gx * gy, 9)
    th = .5 * np.arctan2(2 * xy, xx - yy) + math.pi / 2
    vx, vy = np.cos(th), np.sin(th)
    # dra ut brus längs riktningen: penselhår
    n0 = noise(rng, H, W, 2.6) * .55 + noise(rng, H, W, 6) * .45
    y0, x0 = np.mgrid[0:H, 0:W].astype(np.float32)
    acc = n0.copy()
    for sg in (1, -1):
        px, py, dx, dy = x0.copy(), y0.copy(), vx * sg, vy * sg
        for _ in range(26):
            px, py = np.clip(px + dx * 1.6, 0, W - 1), np.clip(py + dy * 1.6, 0, H - 1)
            ix, iy = px.astype(int), py.astype(int)
            acc += n0[iy, ix]
            ax, ay = vx[iy, ix], vy[iy, ix]
            f = np.where(ax * dx + ay * dy < 0, -1, 1)
            dx, dy = ax * f, ay * f
    hair = np.clip(gauss((acc - acc.mean()) / acc.std(), 1.3) * .24 + .5, 0, 1)
    fat = merge(np.clip(gauss(T, 2) * 1.55, 0, 1), 2.5)  # strecken lite fetare än typsnittet
    m = warp(rng, fat, 4.5, 30)
    dry = fbm(rng, H, W, 210, 3)
    inner = gauss(m, 6)
    m = m * (1 - ss(.0, .16, dry * .9 + (.5 - hair) * .9 - .66) * ss(1.0, .8, inner) * .95)  # torra strimmor vid kanterna
    k = np.clip(.3 + .9 * (hair - .5) + 1.1 * (fbm(rng, H, W, 150, 3) - .42), .06, 1)
    D = Mask(H, W)
    n = 0
    while n < 44:  # rinner från undersidan av strecken
        x = int(rng.uniform(100, W - 100))
        col = np.nonzero(T[:, x] > .5)[0]
        if not len(col):
            continue
        ends = col[np.nonzero(np.diff(np.append(col, 9999)) > 3)[0]]
        y = int(rng.choice(ends)) if rng.random() < .35 else int(ends[-1])
        L = 16 + 330 * rng.random() ** 3
        r = rng.uniform(3, 6.4)
        if y + L > H - 24:
            continue
        D.cap(x, y - 14, x, y + r * 2.5, r * 2.6, r * .8, .8, .4)
        run(D, rng, x, y - 6, L, r)
        n += 1
    for _ in range(9):  # stänk från penseln
        x, y, a = rng.uniform(120, W - 120), rng.normal(500, 150), rng.normal(-.3, .5)
        for _ in range(60):
            d = abs(rng.normal(0, 120))
            q = min(.8 * (1 + rng.pareto(1.6)), 9)
            b = a + rng.normal(0, .3)
            D.tear(x + math.cos(b) * d, y + math.sin(b) * d, b, q, q * rng.uniform(.3, 3))
    for _ in range(500):
        D.dot(rng.uniform(30, W - 30), rng.normal(520, 170), min(.6 * (1 + rng.pareto(2.4)), 5))
    joined = np.maximum(m, D.f)
    q = liquid(joined, np.maximum(k * m, D.k), rng, 13, 2.5, .62)
    edge = np.clip(gauss(m, 2), 0, 1)
    q[..., 0] += (np.roll(hair, 1, 1) - np.roll(hair, -1, 1)) * .5 * edge * (1 - D.f)
    q[..., 1] += (np.roll(hair, 1, 0) - np.roll(hair, -1, 0)) * .5 * edge * (1 - D.f)
    q[..., 2] = np.clip(np.maximum(q[..., 2], (.2 + .62 * k) * m * (1 - D.f)), 0, 1)
    return q


def grunge(seed=9, N=1024):
    """Slitage till all ljus text. R = ton (fläckar och korn), G = var färgen flagnat, B = repor. Sömlös."""
    rng = np.random.default_rng(seed)
    f = np.sqrt(np.fft.fftfreq(N)[:, None] ** 2 + np.fft.rfftfreq(N)[None] ** 2) * N

    def cloud(lo, hi, k):
        a = np.fft.rfft2(rng.standard_normal((N, N))) * np.where((f >= lo) & (f <= hi), 1 / np.maximum(f, 1) ** k, 0)
        a = np.fft.irfft2(a, s=(N, N))
        return (a / a.std()).astype(np.float32)
    big, mid, fin = cloud(2, 40, 1.5), cloud(12, 220, 1.1), cloud(120, 512, .3)
    tone = .62 + .17 * big + .13 * mid + .1 * fin
    ring = np.exp(-(cloud(3, 30, 1.8) / .07) ** 2)  # torkade vattenkanter
    tone = tone - .16 * ring
    chip = ss(1.5, 1.72, cloud(9, 420, 1.0) + .45 * big + .22 * fin)
    scr = np.zeros((N, N), np.float32)
    for _ in range(150):  # långa sneda repor
        x, y, a, L = rng.uniform(0, N), rng.uniform(0, N), rng.normal(-.5, .5), int(rng.uniform(40, 420))
        t = np.arange(L)
        c = rng.normal(0, .0009)
        X, Y = (x + t * math.cos(a) - c * t * t).astype(int) % N, (y + t * math.sin(a) + c * t * t).astype(int) % N
        scr[Y, X] = np.maximum(scr[Y, X], rng.uniform(.35, 1) * np.sin(t / L * math.pi) ** .4 * (rng.random(L) > .18))
    scr = np.clip(scr + .4 * np.roll(scr, 1, 0), 0, 1)
    return np.dstack([np.clip(tone, 0, 1), chip, scr, np.ones((N, N))])


what = sys.argv[sys.argv.index("--") + 1]
if what == "splat":
    for name, runs in (("splats", False), ("ui_splats", True)):
        q = [splat(s, runs=runs) for s in (3, 8, 21, 34)]
        q = np.vstack([np.hstack(q[:2]), np.hstack(q[2:])])
        save(name, lit(q) if runs else raw(q))
elif what == "drips":
    q = drips(5)
    save("drips", raw(q))
    save("ui_drips", lit(q))
elif what == "brush":
    q = np.vstack([brush(s) for s in (2, 7, 12, 19)])
    save("brush", raw(q))
    save("ui_brush", lit(q))
    save("ui_paint", lit(q, (1, 1, 1), (.9, .9, .9), (.74, .74, .74), .22, .35, 0))  # färgas av spelarens färg
elif what == "hand":
    q = hand(4)
    save("hand", raw(q))
    save("ui_hand", half(lit(q)))
elif what == "tile":
    save("blood_tile", tile())
elif what == "lens":
    a, t = lens(6)
    save("lens", a)
    save("lens_time", t[::2, ::2])
elif what == "glass":
    save("glass", glass(5))
elif what == "title":
    save("ui_title", lit(title(), (.66, .02, .018), (.43, .006, .01), (.13, .0, .006), 1.1, .75))
elif what == "grunge":
    a = grunge()
    save("grunge", a)
    g = np.clip(a[..., :1] * 1.15, 0, 1) * (1 - .55 * a[..., 1:2]) * (1 - .4 * a[..., 2:3])  # till nedladdningssidan
    OUT = os.path.dirname(os.path.dirname(os.path.dirname(OUT))) + "/build/"
    g = .5 + .5 * g
    save("worn", half(np.dstack([g * .9, g * .84, g * .74, np.ones_like(g)])))
