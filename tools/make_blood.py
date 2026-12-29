"""Räknar fram blodtexturerna i assets/blood (körs av tools/make_blood.sh, Blenders numpy).

UI-bilderna: R,G = lutning, B = tjocklek, A = täckning. blood_tile (bilar, väggar): R = stänk, G = rinn, B = tjocklek.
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


class Field:
    """Summan av mjuka droppar: närliggande flyter ihop som vätska."""
    def __init__(s, h, w, wrap=False):
        s.f, s.h, s.w, s.wrap = np.zeros((h, w), np.float32), h, w, wrap

    def _win(s, x0, x1, y0, y1):
        xs, ys = np.arange(int(x0), int(x1) + 1), np.arange(int(y0), int(y1) + 1)
        if not s.wrap:
            xs, ys = xs[(xs >= 0) & (xs < s.w)], ys[(ys >= 0) & (ys < s.h)]
        return xs, ys

    def cap(s, ax, ay, bx, by, ra, rb, amp=1.0, mode="add"):
        R = max(ra, rb) * 1.55
        xs, ys = s._win(min(ax, bx) - R, max(ax, bx) + R, min(ay, by) - R, max(ay, by) + R)
        if not len(xs) or not len(ys):
            return
        X, Y = np.meshgrid(xs, ys)
        dx, dy = bx - ax, by - ay
        L = dx * dx + dy * dy
        t = np.clip(((X - ax) * dx + (Y - ay) * dy) / L, 0, 1) if L > 0 else 0
        d2 = (X - ax - t * dx) ** 2 + (Y - ay - t * dy) ** 2
        r = (ra + (rb - ra) * t) * 1.55
        k = np.clip(1 - d2 / (r * r), 0, 1) ** 2 * 1.46 * amp  # = .5 vid radien
        ix = np.ix_(ys % s.h, xs % s.w)
        s.f[ix] = s.f[ix] + k if mode == "add" else np.maximum(s.f[ix], k)

    def dot(s, x, y, r, amp=1.0, mode="add"):
        s.cap(x, y, x, y, r, r, amp, mode)


def warp(rng, f, amt, cell):
    h, w = f.shape
    dx = ((fbm(rng, h, w, cell) - .5) * 2 * amt).astype(int)
    dy = ((fbm(rng, h, w, cell) - .5) * 2 * amt).astype(int)
    y, x = np.mgrid[0:h, 0:w]
    return f[np.clip(y + dy, 0, h - 1), np.clip(x + dx, 0, w - 1)]


def blur(a, n):
    for _ in range(n):
        a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5
    return a


def pack(f, rng, soft=.06, texture=.12, slope=26.0):
    """Fält -> lutning, tjocklek, täckning. Kanten blir en rundad vätskekant."""
    h, w = f.shape
    a = ss(.5 - soft, .5 + soft, f)
    t = np.clip((f - .42) / .9, 0, 1)
    ht = np.sqrt(np.clip(1 - (1 - np.clip(t * 1.7, 0, 1)) ** 2, 0, 1)) + texture * fbm(rng, h, w, 60, 3) + t * .25
    ht = blur(ht, 3)
    gx, gy = (np.roll(ht, 1, 1) - np.roll(ht, -1, 1)) * slope * .5, (np.roll(ht, 1, 0) - np.roll(ht, -1, 0)) * slope * .5
    l = np.sqrt(gx * gx + gy * gy + 1)
    return np.dstack([gx / l * .5 + .5, gy / l * .5 + .5, np.clip(t * .8 + .2 * fbm(rng, h, w, 120), 0, 1), a])


def splat(seed, S=1024):
    rng = np.random.default_rng(seed)
    F = Field(S, S)
    c = S / 2
    core = rng.uniform(.085, .125) * S
    for _ in range(16):
        a, d = rng.uniform(0, math.tau), rng.random() ** .7 * core * .95
        F.dot(c + math.cos(a) * d, c + math.sin(a) * d, core * rng.uniform(.35, .75), .8)
    for _ in range(rng.integers(26, 38)):  # strålar som slungats ut
        a = rng.uniform(0, math.tau)
        L = core * rng.uniform(1.2, 3.6) * rng.uniform(.6, 1)
        r = core * rng.uniform(.03, .11)
        x0, y0 = c + math.cos(a) * core * .7, c + math.sin(a) * core * .7
        x1, y1 = c + math.cos(a) * L, c + math.sin(a) * L
        F.cap(x0, y0, x1, y1, r * 1.9, r * .35, .9, "max")
        F.dot(x1, y1, r * rng.uniform(.8, 1.7), 1.1)
        d = L
        while rng.random() < .75 and d < S * .47:
            d += r * rng.uniform(3, 11)
            q = r * rng.uniform(.25, .95)
            F.cap(c + math.cos(a) * d, c + math.sin(a) * d, c + math.cos(a) * (d + q * 2.4), c + math.sin(a) * (d + q * 2.4), q, q * .5, 1.1, "max")
    for _ in range(420):  # fint stänk
        a, d = rng.uniform(0, math.tau), core * (1 + abs(rng.normal(0, 1.25)))
        F.dot(c + math.cos(a) * d, c + math.sin(a) * d, S * .0011 * (1 + rng.pareto(2.2)), 1.2, "max")
    y, x = np.mgrid[0:S, 0:S]
    f = warp(rng, F.f, S * .012, 70)
    f = f * ss(S * .5, S * .44, np.hypot(x - c, y - c))
    return pack(f, rng)


def drips(seed, W=2048, H=1024):
    """Blod som runnit ner från överkanten. Tilebart i sidled."""
    rng = np.random.default_rng(seed)
    F = Field(H, W, True)
    edge = 60 + 70 * fbm(rng, 1, W, 260, 3)[0] + 26 * fbm(rng, 1, W, 60, 2)[0]
    y = np.arange(H)[:, None]
    base = np.clip((edge[None] - y) / 34 + .5, 0, 1.6).astype(np.float32)
    n = 40
    for i in range(n):
        x = (i + rng.uniform(.1, .9)) * W / n
        L = 60 + 620 * rng.random() ** 2.3
        r = rng.uniform(4.5, 12) * (.75 + L / 900)
        y0 = edge[int(x) % W] - 20
        px, py, X = x, y0, x
        F.cap(x, y0 - 10, x, y0 + 26, r * 3.2, r * 1.1, .9)
        k = max(3, int(L / 26))
        for j in range(1, k + 1):
            X += rng.normal(0, .9)
            ny = y0 + L * j / k
            F.cap(px, py, X, ny, r * (.95 - .35 * (j - 1) / k), r * (.95 - .35 * j / k), 1, "max")
            px, py = X, ny
        F.cap(px, py - r * 1.4, px, py + r * .3, r * .75, r * 1.3, 1.2, "max")
    F.f[:40] = 0
    f = base + F.f
    f = np.clip(f, 0, 1.7)
    return pack(f, rng, .07, .1)


def brush(seed, W=1024, H=256):
    """Penseldrag: tjockt i början, torrt och strimmigt på slutet."""
    rng = np.random.default_rng(seed)
    x, y = np.linspace(0, 1, W)[None], np.linspace(-1, 1, H)[:, None]
    mid = .1 * (fbm(rng, 1, W, 380, 2) - .5) * 2
    half = .72 + .1 * (fbm(rng, 1, W, 90, 3) - .5) * 2
    yy = (y - mid) / half
    hair = noise(rng, H, 1, 3.2) * .5 + noise(rng, H, 1, 9) * .5
    hair = np.repeat(hair, W, 1) * .75 + .25 * np.repeat(noise(rng, H, W // 64, 4), 64, 1)
    st = .035 + .035 * noise(rng, H, 1, 26) + .012 * hair[:, :1]
    en = .985 - .2 * hair[:, :1] ** 1.6 - .05 * noise(rng, H, 1, 30)
    body = np.minimum(1 - np.abs(yy) ** 5, 1)
    wet = 1.25 - ss(.45, 1.0, x) * 1.05
    f = np.clip(body, 0, 1) * ss(-.004, .012, x - st) * ss(.0, .05, en - x)
    f = f * np.clip(wet - (hair - .35) * ss(.3, .95, x) * 1.5 - (np.abs(yy) ** 4) * .35 * hair, 0, 1.3)
    F = Field(H, W)
    for _ in range(90):
        q = rng.random()
        F.dot(rng.uniform(.01, .99) * W, (0.5 + rng.choice([-1, 1]) * rng.uniform(.36, .48)) * H, 1.2 * (1 + rng.pareto(2.5)), 1.1, "max")
    f = np.maximum(warp(rng, f.astype(np.float32), 5, 40), F.f)
    edge = np.minimum(np.minimum(np.arange(W), W - 1 - np.arange(W))[None], np.minimum(np.arange(H), H - 1 - np.arange(H))[:, None])
    return pack(f * ss(0, 5, edge), rng, .09, .1, 12)


def hand(seed, S=1024):
    """Handavtryck som glidit nedåt."""
    rng = np.random.default_rng(seed)
    F = Field(S, S)
    u = S / 1024
    fingers = [((395, 520), (300, 300), 40), ((450, 480), (415, 195), 43), ((525, 475), (540, 170), 44), ((595, 505), (655, 230), 38)]
    for (ax, ay), (bx, by), r in fingers:
        for a, b, k in ((.12, .42, 1.0), (.5, .72, .95), (.8, 1.0, 1.05)):
            F.cap((ax + (bx - ax) * a) * u, (ay + (by - ay) * a) * u, (ax + (bx - ax) * b) * u, (ay + (by - ay) * b) * u, r * k * u * .9, r * k * u * .86, 1, "max")
    F.cap(655 * u, 640 * u, 745 * u, 545 * u, 50 * u, 44 * u, 1, "max")
    F.cap(765 * u, 520 * u, 800 * u, 470 * u, 42 * u, 38 * u, 1, "max")
    for x, y, r in ((420, 575, 62), (500, 555, 60), (580, 575, 62), (440, 690, 74), (610, 680, 80), (560, 745, 62), (470, 760, 58), (520, 650, 84), (690, 600, 58)):
        F.dot(x * u, y * u, r * u, .8, "max" if (x, y) in ((420, 575), (500, 555), (580, 575)) else "add")
    f = np.minimum(F.f, 1.25)
    y, x = np.mgrid[0:S, 0:S]
    lines = np.abs(np.sin((x * .8 + y * .35 + 40 * fbm(rng, S, S, 150)) * .5 / u))  # hudlinjer
    dry = fbm(rng, S, S, 22, 4) * .6 + fbm(rng, S, S, 150, 3) * .55
    f = f * (.3 + .95 * dry) * (.95 + .07 * lines)
    # släpspår och rinn
    G = Field(S, S)
    for _ in range(9):
        x0 = rng.uniform(410, 640)
        G.cap(x0 * u, 760 * u, (x0 + rng.normal(0, 4)) * u, rng.uniform(800, 985) * u, rng.uniform(4, 11) * u, rng.uniform(3, 7) * u, 1.1, "max")
    for _ in range(120):
        G.dot(rng.normal(512, 190) * u, rng.normal(520, 210) * u, 1.6 * u * (1 + rng.pareto(2.4)), 1.1, "max")
    e = np.minimum(np.minimum(x, S - 1 - x), np.minimum(y, S - 1 - y))
    return pack(np.maximum(warp(rng, f, 7, 40), G.f) * ss(0, 14, e), rng, .1, .16)


def tile(S=1024):
    """Tröskelbild: ju mer blod, desto fler droppar är synliga."""
    rng = np.random.default_rng(11)

    def layer(n, fn):
        out, th = np.zeros((S, S), np.float32), np.zeros((S, S), np.float32)
        for i in range(n):
            F = Field(S, S, True)
            birth = rng.random() ** .8
            box = fn(F, birth)
            m = ss(.42, .6, F.f)
            out = np.maximum(out, m * (1 - birth * .92))
            th = np.maximum(th, np.clip(F.f - .4, 0, 1))
        return out, th

    def group(F, birth):  # ett helt stänk åt gången, många små droppar
        x, y, a = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(0, math.tau)
        sp = rng.uniform(40, 150)
        F.dot(x, y, rng.uniform(6, 34) * (1.2 - birth * .5), 1)
        for _ in range(34):
            d, b = abs(rng.normal(0, sp)), a + rng.normal(0, .7)
            q = 1.7 * (1 + rng.pareto(1.7))
            q = min(q, 15)
            px, py = x + math.cos(b) * d, y + math.sin(b) * d
            F.cap(px, py, px + math.cos(b) * q * 1.8, py + math.sin(b) * q * 1.8, q, q * .5, 1.1, "max")
    R, t1 = layer(120, group)

    def run(F, birth):
        x, y, L, r = rng.uniform(0, S), rng.uniform(0, S), rng.uniform(80, 520), rng.uniform(3, 8)
        px, py = x, y
        for j in range(1, 14):
            nx, ny = px + rng.normal(0, 1.5), y + L * j / 13
            F.cap(px, py, nx, ny, r, r * .9, 1, "max")
            px, py = nx, ny
        F.dot(px, py, r * 1.6, 1.1, "max")
        F.dot(x, y, r * 2.4, 1)
    G, t2 = layer(46, run)
    return np.dstack([R, G, np.clip(np.maximum(t1, t2), 0, 1), np.ones((S, S))])


def lit(a, fresh=(.76, .014, .02), deep=(.27, .0, .01), gloss=1.0):
    """Belyser färdigt för gränssnittet: två lampor och en ljuslist som speglas i vätskan."""
    nx, ny = a[..., 0] * 2 - 1, a[..., 1] * 2 - 1
    nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))

    def dot(x, y, z):
        k = math.sqrt(x * x + y * y + z * z)
        return np.clip((nx * x + ny * y + nz * z) / k, 0, 1)[..., None]
    t = ss(.08, .95, a[..., 2:3])
    c = np.array(fresh) * (1 - t) + np.array(deep) * t
    c = c * (.4 + .98 * dot(-.45, -.6, .65))
    strip = (ss(.12, 0, np.abs(ny + .36)) * ss(.8, .1, np.abs(nx)))[..., None]
    c = c + gloss * (dot(-.34, -.46, .82) ** 80 * np.array([1, .86, .82]) * .8 + dot(.5, -.2, .84) ** 40 * np.array([.6, .12, .1]) * .4 + strip * np.array([.55, .12, .1]) * .4)
    e = ss(.0, .5, a[..., 3:]) * (1 - ss(.5, 1.0, a[..., 3:]))
    return np.dstack([np.clip(c * (1 - .5 * e), 0, 1), a[..., 3]])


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
    """ZOMBIE RUN i blod: bokstäverna rinner och stänker."""
    W, H = 2048, 1024
    rng = np.random.default_rng(12)
    root = os.path.dirname(os.path.dirname(OUT)) + "/fonts/Smooch-Regular.ttf"
    M = raster("Zombie Run", root, 745, W, H, 60, 660, -.075)
    g = gauss(M, 5)
    f = np.clip(g * 1.55, 0, 1.0) + gauss(M, 13) * .55
    f = warp(rng, f.astype(np.float32), 3, 24)
    F = Field(H, W)
    n = 0
    while n < 26:  # rinner från undersidan av strecken
        x = int(rng.uniform(100, W - 100))
        col = np.nonzero(M[:, x] > .5)[0]
        if not len(col):
            continue
        ends = col[np.nonzero(np.diff(np.append(col, 9999)) > 3)[0]]
        y = int(rng.choice(ends)) if rng.random() < .4 else int(ends[-1])
        L = 24 + 300 * rng.random() ** 2.6
        r = rng.uniform(4, 9)
        if y + L > H - 20:
            continue
        F.cap(x, y - 12, x, y + 16, r * 2.2, r, .9, "max")
        F.cap(x, y, x + rng.normal(0, 2), y + L, r, r * .62, 1, "max")
        F.cap(x, y + L - r, x, y + L + r * .4, r * .7, r * 1.25, 1.2, "max")
        n += 1
    for _ in range(300):  # stänk runt om
        x, y = rng.uniform(40, W - 40), rng.normal(520, 190)
        F.dot(x, y, min(17, 1.6 * (1 + rng.pareto(2.0))), 1.1, "max")
    f = np.maximum(f, F.f)
    return pack(f, rng, .07, .05, 30)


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
    q = [splat(s) for s in (3, 8, 21, 34)]
    a = np.vstack([np.hstack(q[:2]), np.hstack(q[2:])])
    save("splats", a)
    save("ui_splats", lit(a))
elif what == "drips":
    a = drips(5)
    save("drips", a)
    save("ui_drips", lit(a))
elif what == "brush":
    a = np.vstack([brush(s) for s in (2, 7, 12, 19)])
    save("brush", a)
    save("ui_brush", lit(a))
    save("ui_paint", lit(a, (1, 1, 1), (.72, .72, .72), .25))  # färgas av spelarens färg
elif what == "hand":
    a = hand(4)
    save("hand", a)
    save("ui_hand", half(lit(a)))
elif what == "tile":
    save("blood_tile", tile())
elif what == "title":
    save("ui_title", lit(title(), (.95, .02, .022), (.46, .0, .012), 1.3))
elif what == "grunge":
    a = grunge()
    save("grunge", a)
    g = np.clip(a[..., :1] * 1.15, 0, 1) * (1 - .55 * a[..., 1:2]) * (1 - .4 * a[..., 2:3])  # till nedladdningssidan
    OUT = os.path.dirname(os.path.dirname(os.path.dirname(OUT))) + "/build/"
    g = .5 + .5 * g
    save("worn", half(np.dstack([g * .9, g * .84, g * .74, np.ones_like(g)])))
