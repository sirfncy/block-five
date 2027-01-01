"""Modellerar alla lådbilsdelar och föraren. Körs av tools/build_karts.sh.

En mesh per del. Vertexfärg: R = ytans nummer, G = hur mycket sprayfärg som fastnar, B = skuggning, A = slitna kanter.
Mått följer rutnätet i scripts/car/parts.gd (0,42 m per ruta), -Z är framåt.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kartlib import *

PARTS = {}


bpy.ops.wm.read_factory_settings(use_empty=True)


def part(f):
    q = Part(f.__name__)
    f(q)
    PARTS[f.__name__] = q
    return f


def engine(q, c, s=1.0, twin=True):
    """Luftkyld motor: vevhus, kylflänsar, toppar, luftfilter, remskiva."""
    x, y, z = c
    q.box((x, y, z), (.3 * s, .2 * s, .26 * s), m=IRON, p=0, bev=.025, seg=3)
    q.box((x, y - .11 * s, z), (.36 * s, .03, .32 * s), m=STEEL, p=0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            q.bolt((x + sx * .155 * s, y - .095 * s, z + sz * .135 * s), (0, 1, 0))
    q.cyl((x + .15 * s, y, z), (x + .19 * s, y, z), .075 * s, m=STEEL, n=24)
    for i in range(6):
        t = i * math.tau / 6
        q.bolt((x + .19 * s, y + math.cos(t) * .058 * s, z + math.sin(t) * .058 * s), (1, 0, 0), .006)
    q.cyl((x - .15 * s, y, z), (x - .2 * s, y, z), .09 * s, m=STEEL, n=28)
    q.cyl((x - .2 * s, y, z), (x - .215 * s, y, z), .04 * s, m=CHROME, n=16)
    tilts = (-.42, .42) if twin else (0.0,)
    for t in tilts:
        a = V((0, math.cos(t), math.sin(t)))
        o = V((x, y + .06 * s, z + math.sin(t) * .07))
        q.fins(o + a * .13 * s, a, .098 * s, .17 * s, 7, IRON)
        q.fins(o + a * .245 * s, a, .105 * s, .055 * s, 3, STEEL, core=.8)
        q.cyl(o + a * .272 * s, o + a * .295 * s, .05 * s, m=CHROME, n=6)
        q.cyl(o + a * .29 * s, o + a * .335 * s, .012, m=WHITE, n=10)
        q.tube([o + a * .335 * s, o + a * .37 * s + V((-.03, 0, 0)), V((x - .12 * s, y + .22 * s, z)), V((x - .13 * s, y + .06 * s, z))], .006, RUBBER, n=6, fil=.05)
        for k in range(4):
            f = k * math.tau / 4 + .78
            _, u, w = frame(a)
            q.bolt(o + a * .272 * s + (u * math.cos(f) + w * math.sin(f)) * .078 * s, a, .008)
    return x, y, z


def hub(q):  # fästet mellan hjul och chassi, pekar mot -x
    q.cyl((-.21, 0, 0), (.02, 0, 0), .028, m=STEEL)
    q.box((-.19, 0, 0), (.03, .2, .16), m=SHEET, p=.5)
    for y in (-.075, .075):
        for z in (-.055, .055):
            q.bolt((-.173, y, z), (1, 0, 0), .009)
    q.tube([(-.2, .05, .06), (-.09, .02, .02)], .013, STEEL)
    q.tube([(-.2, .05, -.06), (-.09, .02, -.02)], .013, STEEL)
    q.spring((-.185, .13, 0), (-.08, .035, 0), .032, .0065, 5)
    q.cyl((-.185, .13, 0), (-.08, .035, 0), .013, m=CHROME, n=8)


part(hub)


def tyre(q, r, w, rim, bulge=.012, m=RUBBER):
    h = w / 2
    pr = [(rim, -h * .82), (rim + .012, -h * .9), (rim + (r - rim) * .4, -h - bulge), (rim + (r - rim) * .75, -h * .98), (r - .012, -h * .86), (r, -h * .7),
          (r + .001, 0), (r, h * .7), (r - .012, h * .86), (rim + (r - rim) * .75, h * .98), (rim + (r - rim) * .4, h + bulge), (rim + .012, h * .9), (rim, h * .82)]
    q.lathe(pr, (0, 0, 0), (1, 0, 0), 48, m)


def rimdish(q, rim, w, dish, holes=8, m=STEEL, p=.8):
    h = w / 2
    q.lathe([(rim - .004, -h * .8), (rim + .012, -h * .86), (rim + .012, -h * .92), (rim - .006, -h * .92), (rim - .014, -h * .5), (rim - .014, h * .5), (rim - .006, h * .92), (rim + .012, h * .92), (rim + .012, h * .86), (rim - .004, h * .8)], (0, 0, 0), (1, 0, 0), 40, m, p, wear=.35)
    q.plate([(math.cos(t * math.tau / 40) * (rim - .01), math.sin(t * math.tau / 40) * (rim - .01)) for t in range(40)],
            [(math.cos(i * math.tau / holes) * rim * .68, math.sin(i * math.tau / holes) * rim * .68, rim * .15) for i in range(holes)], (h * dish, 0, 0), (0, 1, 0), (0, 0, 1), .012, m, p)
    q.lathe([(0, h * dish + .05), (rim * .16, h * dish + .048), (rim * .24, h * dish + .03), (rim * .42, h * dish + .008), (rim * .42, h * dish)], (0, 0, 0), (1, 0, 0), 24, CHROME)
    for i in range(5):
        t = i * math.tau / 5
        q.bolt((h * dish + .006, math.cos(t) * rim * .47, math.sin(t) * rim * .47), (1, 0, 0), .01)
    q.cyl((-h * .9, 0, 0), (h * dish, 0, 0), .035, m=IRON)


@part
def wheel_slick(q):
    tyre(q, .28, .29, .15)
    rimdish(q, .15, .29, .45)
    for s in (0, math.pi):
        q.text("BLOCK FIVE", None, (0, 0, -1), (0, 1, 0), .05, WHITE, th=.004, around=((.1535, 0, 0), .212, math.pi / 2 + s))
    for k in (-.09, -.03, .03, .09):  # slitspår
        q.lathe([(.2795, k - .004), (.2815, k), (.2795, k + .004)], (0, 0, 0), (1, 0, 0), 48, RUBBER)


@part
def wheel_small(q):
    tyre(q, .27, .075, .222, .006)
    q.lathe([(.224, -.03), (.226, -.022), (.212, -.012), (.212, .012), (.226, .022), (.224, .03)], (0, 0, 0), (1, 0, 0), 40, CHROME, .3)
    q.lathe([(0, -.06), (.02, -.06), (.022, -.045), (.034, -.042), (.034, -.034), (.018, -.03), (.018, .03), (.034, .034), (.034, .042), (.022, .045), (.03, .06), (.02, .075), (0, .078)], (0, 0, 0), (1, 0, 0), 20, CHROME)
    for i in range(24):  # tangentiella ekrar
        a = i * math.tau / 24
        s = 1 if i % 2 else -1
        o = a + (.5 if (i // 2) % 2 else -.5)
        q.tube([(s * .038, math.cos(a) * .03, math.sin(a) * .03), (0, math.cos(o) * .214, math.sin(o) * .214)], .0024, CHROME, n=4, fil=0)
    q.cyl((0, .2, 0), (0, .235, 0), .006, m=BRASS, n=6)


@part
def wheel_big(q):
    tyre(q, .385, .32, .2, .016)
    rimdish(q, .2, .32, .3, 6, SHEET, .9)
    n = 13
    for i in range(n):  # traktormönster
        for s in (-1, 1):
            t = (i + (.5 if s > 0 else 0)) * math.tau / n
            vs, k = [], 5
            for j in range(k + 1):
                f = j / k
                x = s * (.006 + f * .158)
                a = t + f * .3
                top = .42 - .012 * f - (.05 if f > .99 else 0)
                bot = .37 - (.05 if f > .99 else 0)
                for da, r in ((-.055, bot), (-.036, top), (.036, top), (.055, bot)):
                    vs.append((x, math.cos(a + da) * r, math.sin(a + da) * r))
            fs = [[j * 4 + c, j * 4 + c + 1, j * 4 + c + 5, j * 4 + c + 4] for j in range(k) for c in range(3)]
            fs += [[j * 4 + 3, j * 4, j * 4 + 4, j * 4 + 7] for j in range(k)] + [[0, 1, 2, 3], [k * 4 + c for c in range(4)]]
            q.add(vs, fs, RUBBER, 0)
    for s in (0, math.pi):
        q.text("TRACTOR", None, (0, 0, -1), (0, 1, 0), .05, WHITE, th=.004, around=((.172, 0, 0), .275, math.pi / 2 + s))


@part
def axle(q):
    q.cyl((-.21, 0, 0), (.21, 0, 0), .032, m=STEEL, n=18)
    q.box((0, 0, 0), (.2, .19, .19), m=IRON, p=.5, bev=.03, seg=3)
    q.cyl((-.115, 0, 0), (.115, 0, 0), .075, m=IRON, n=24)
    for s in (-1, 1):
        q.cyl((s * .115, 0, 0), (s * .135, 0, 0), .055, m=STEEL, n=20)
        for i in range(6):
            t = i * math.tau / 6
            q.bolt((s * .116, math.cos(t) * .064, math.sin(t) * .064), (s, 0, 0), .006)
        for k in range(5):  # bladfjäder
            L = .4 - k * .06
            q.grid(lambda u, v, L=L, k=k, s=s: (s * .16 + (v - .5) * .045, .12 + k * .009 - (2 * u - 1) ** 2 * .05 * (L / .4) ** 2, (u - .5) * L), 12, 1, .007, STEEL, .3)
        q.box((s * .16, .135, 0), (.06, .06, .045), m=SHEET, p=.6)
        q.bolt((s * .16, .166, 0), (0, 1, 0), .012)


@part
def beam(q):
    for s in (-1, 1):  # två reglar med stegbeslag
        q.box((s * .085, 0, 0), (.075, .17, .83), m=WOOD, p=1, bev=.006, cuts=3, dent=.0016)
    q.box((0, .088, -.3), (.27, .02, .1), m=WOOD, p=1)
    q.box((0, .088, .3), (.27, .02, .1), m=WOOD, p=1)
    for z in (-.39, 0, .39):
        q.box((0, 0, z), (.262, .186, .035), m=SHEET, p=.5, bev=.004)
        for s in (-1, 1):
            for y in (-.05, .05):
                q.bolt((s * .131, y, z), (s, 0, 0), .009)
    q.cyl((0, -.03, -.42), (0, -.03, .42), .022, m=STEEL)


@part
def beam_wide(q):
    for y in (-.07, .07):
        q.tube([(-.62, y, 0), (.62, y, 0)], .032, SHEET, 1, square=True, fil=0)
    n = 8
    for i in range(n):  # fackverk
        a, c = -.6 + 1.2 * i / n, -.6 + 1.2 * (i + 1) / n
        s = .07 if i % 2 else -.07
        q.tube([(a, s, 0), (c, -s, 0)], .013, STEEL, .6, n=8, fil=0)
        q.ring_weld((a, s * .75, 0), (0, 1, 0), .017)
    for s in (-1, 1):
        q.plate([(-.1, -.1), (.1, -.1), (.1, .1), (-.1, .1)], [(-.065, -.065, .012), (.065, .065, .012)], (s * .615, 0, 0), (0, 0, 1), (0, 1, 0), .014, SHEET, .8, fil=.02)
        for z, y in ((.065, -.065), (-.065, .065)):
            q.bolt((s * .622, y, z), (s, 0, 0), .011)
    q.box((0, 0, .045), (.5, .1, .012), m=HAZARD, p=.3)
    q.rivets((-.23, 0.035, .052), (.23, 0.035, .052), 6, (0, 0, 1))


@part
def plow(q):
    def blade(s):
        def f(u, v):
            x = s * u * .74
            y = -.24 + v * .56
            c = (v - .42)
            return (x, y, -.3 + u * .34 + c * c * .42 - .02 * math.sin(u * 9))
        return f
    for s in (-1, 1):
        q.grid(blade(s), 14, 10, .014, SHEET, 1)
        # slitskär längst ner
        q.grid(lambda u, v, s=s: (s * u * .745, -.262 + v * .075, -.312 + u * .34 + (v * .13 - .42) ** 2 * .42), 14, 1, .014, HAZARD, 0)
        for i in range(6):
            u = .08 + i * .165
            q.bolt((s * u * .74, -.225, -.322 + u * .34 + .16 * .42), (0, 0, -1), .012)
        for u in (.3, .62, .92):  # ribbor bakom
            pts = [blade(s)(u, v / 6) for v in range(7)]
            q.tube([(p_[0], p_[1], p_[2] + .025) for p_ in pts], .016, STEEL, .5, square=True, fil=0)
        q.tube([(s * .5, -.02, -.1), (s * .34, -.05, .2)], .03, STEEL, .4)
        q.tube([(s * .5, .2, -.03), (s * .36, .05, .2)], .022, STEEL, .4)
        q.weld((s * .03, -.2, -.24), (s * .03, .28, -.24))
        q.tube([blade(s)(k / 10, 1.0) for k in range(11)], .02, STEEL, .8, fil=0)
    q.cyl((0, -.26, -.31), (0, .33, -.3), .026, m=STEEL)
    q.box((0, -.05, .19), (.86, .14, .035), m=SHEET, p=.4)
    q.chain([(-.42, .3, -.1), (-.3, .1, -.04), (-.1, .16, .1), (.05, .02, .18)])


@part
def wedge(q):
    q.grid(lambda u, v: ((u - .5) * 1.42, -.245 + v * .5 + .05 * math.sin(v * 3.1), -.36 + v * .56), 16, 6, .012, SHEET, 1)
    for i in range(7):  # stänger som leder upp dem
        x = -.63 + i * .21
        q.tube([(x, -.25, -.4), (x, .02, -.09), (x, .285, .2)], .013, STEEL, .2, n=8, fil=.1)
        q.weld((x - .014, -.2, -.33), (x - .014, -.1, -.22), .005)
    for s in (-1, 1):
        q.plate([(-.38, -.25), (.2, -.25), (.2, .26), (.12, .26)], [(.08, -.1, .05), (.12, .07, .035)], (s * .71, 0, 0), (0, 0, 1), (0, 1, 0), .012, SHEET, 1, fil=.02)
        q.rivets((s * .717, -.215, -.25), (s * .717, -.215, .17), 8, (s, 0, 0), .009)
        q.tube([(s * .5, .22, .16), (s * .45, -.12, .2)], .024, STEEL, .3)
    q.box((0, -.24, -.38), (1.44, .035, .05), m=HAZARD, p=0)
    q.box((0, -.14, .17), (1.2, .1, .04), m=IRON, p=.2)
    q.chain([(-.6, .28, .19), (-.2, .17, .15), (.2, .17, .15), (.6, .28, .19)])


def blade_disc(q, c, r, m=CHROME, teeth=22, axis=(0, 1, 0)):
    a, u, w = frame(axis)
    pts = []
    for i in range(teeth):
        t = i * math.tau / teeth
        for d, rr in ((0, r), (.45, r * .97), (.55, r * .88)):
            t2 = t + d * math.tau / teeth
            pts.append((math.cos(t2) * rr, math.sin(t2) * rr))
    q.plate(pts, [(0, 0, r * .12)] + [(math.cos(k * math.tau / 5) * r * .55, math.sin(k * math.tau / 5) * r * .55, r * .08) for k in range(5)], c, u, w, .006, m, 0, bev=.001)
    q.bolt(V(c) + a * .003, a, .016)


@part
def spikes(q):
    q.box((0, .03, .06), (1.36, .17, .075), m=WOOD, p=1, bev=.008, cuts=4, dent=.003)
    q.box((0, -.12, .07), (1.3, .1, .06), m=WOOD, p=1, bev=.008, cuts=3, dent=.003)
    for i in range(11):  # armeringsjärn, filade spetsar
        x = -.62 + i * .124
        y = .07 if i % 2 else -.02
        L = .34 + .09 * ((i * 7) % 5) / 5
        e = V((x + (.02 if i % 3 else -.03), y + .03, .02 - L))
        q.tube([(x, y, .12), (x, y, .0), e], .0125, IRON, 0, n=8, fil=.02, wob=.12)
        d = (e - V((x, y, 0))).normalized()
        q.lathe([(.0125, 0), (.004, .075), (0, .09)], e, d, 8, CHROME)
        q.bolt((x, y, .022), (0, 0, -1), .012)
    for s in (-1, 1):
        blade_disc(q, (s * .45, -.12, -.09), .17)
        q.cyl((s * .45, -.17, -.09), (s * .45, -.09, -.09), .02, m=IRON)
        q.box((s * .45, -.165, -.01), (.06, .03, .2), m=SHEET, p=.3)
        q.tube([(s * .4, .02, .09), (s * .4, .0, .21)], .026, STEEL, .3)
        q.box((s * .4, .03, .1), (.12, .16, .012), m=SHEET, p=.4)
    # taggtråd
    P = [V((-.68 + 1.36 * i / 90, .125 + math.sin(i * .62) * .035, .06 + math.cos(i * .62) * .06)) for i in range(91)]
    q.tube(P, .0035, STEEL, 0, n=5, fil=0)
    for i in range(3, 90, 6):
        for d in ((.02, .02, 0), (-.015, .02, .015)):
            q.tube([P[i] - V(d), P[i] + V(d)], .0025, STEEL, 0, n=4, fil=0)


@part
def bullbar(q):
    for y, z in ((-.17, -.13), (.15, -.12)):
        q.tube([(-.68, y, .12), (-.66, y, z), (.66, y, z), (.68, y, .12)], .034, STEEL, 1, n=14, fil=.13, bend=7)
    q.tube([(-.4, .14, -.12), (-.34, .34, -.08), (.34, .34, -.08), (.4, .14, -.12)], .03, STEEL, 1, n=14, fil=.12, bend=7)
    for x in (-.42, -.2, .2, .42):
        q.tube([(x, -.17, -.125), (x, .15, -.12)], .02, STEEL, .8, n=10, fil=0)
        for y in (-.14, .12):
            q.ring_weld((x, y, -.122), (0, 1, 0), .023)
    for i in range(12):  # sträckmetall framför kylaren
        x = -.37 + i * .062
        q.tube([(x, -.15, -.1), (x + .06, .13, -.1)], .0035, STEEL, .3, n=4, fil=0)
        q.tube([(x + .06, -.15, -.096), (x, .13, -.096)], .0035, STEEL, .3, n=4, fil=0)
    q.cyl((-.13, -.03, -.13), (.13, -.03, -.13), .05, m=IRON, n=20)  # vinsch
    for k in range(9):
        q.lathe([(.052, -.004), (.06, 0), (.052, .004)], (-.1 + k * .025, -.03, -.13), (1, 0, 0), 16, STEEL)
    for s in (-1, 1):
        q.box((s * .15, -.03, -.13), (.04, .15, .13), m=SHEET, p=.8, bev=.012, seg=2)
        q.box((s * .45, -.06, .05), (.07, .1, .32), m=SHEET, p=.5)
        for z in (-.04, .06, .16):
            q.bolt((s * .486, -.06, z), (s, 0, 0), .011)
    q.tube([(0, -.05, -.18), (.02, -.14, -.22), (.05, -.12, -.2)], .008, IRON, fil=.03)
    q.tube([(.02, -.1, -.19), (.0, -.19, -.21), (.05, -.2, -.23), (.06, -.15, -.24)], .012, CHROME, fil=.03)


@part
def mattress(q):
    W, H, D = 1.36, .56, .24
    for s in (-1, 1):  # vadderad yta, knappar
        def f(u, v, s=s):
            x, y = (u - .5), (v - .5)
            e = (1 - abs(2 * x) ** 8) * (1 - abs(2 * y) ** 6)
            pu = abs(math.sin(u * math.pi * 6)) ** .5 * abs(math.sin(v * math.pi * 3)) ** .5
            sag = .02 * math.sin(u * 5 + 1)
            return (x * W, .05 + y * H + sag * (1 - v), s * (D * .32 + (.055 * pu + .03) * max(0, e)))
        q.grid(f, 48, 24, .004, FABRIC, .8)
        for i in range(1, 6):
            for j in range(1, 3):
                q.cyl((-W / 2 + W * i / 6, .05 - H / 2 + H * j / 3, s * (D * .32 + .026)), (-W / 2 + W * i / 6, .05 - H / 2 + H * j / 3, s * (D * .32 + .04)), .014, m=LEATHER, n=10)
    q.box((0, .05, 0), (W * .985, H * .985, D * .7), m=FABRIC, p=.8, bev=.05, seg=4)
    for z in (-.085, .085):  # kantband
        a, c = W / 2 - .01, H / 2 - .01
        q.tube([(-a, .05 - c, z), (a, .05 - c, z), (a, .05 + c, z), (-a, .05 + c, z), (-a, .05 - c + .02, z)], .009, LEATHER, 0, n=6, fil=.05)
    for x in (-.36, .33):  # spännband
        q.tube([(x, .05 - H / 2 - .03, -.14), (x, .05 + H / 2 + .02, -.135), (x, .05 + H / 2 + .02, .14), (x, .05 - H / 2 - .03, .14), (x, .05 - H / 2 - .03, -.13)], .006, STRAP, 0, n=4, fil=.05)
        for d in (-.012, .012):
            q.tube([(x + d, .05 - H / 2 - .03, -.142), (x + d, .05 + H / 2 + .02, -.137), (x + d, .05 + H / 2 + .02, .14), (x + d, .05 - H / 2 - .03, .14)], .006, STRAP, 0, n=4, fil=.05)
        q.box((x, .1, -.15), (.06, .09, .025), m=CHROME, p=0)
    for i, (x, y) in enumerate(((-.55, .2), (.12, -.12), (.56, .05))):  # fjädrar som stuckit ut
        q.spring((x, y, -.09), (x + .02, y + .03, -.24), .028, .004, 4, STEEL, 0)
    q.box((0, -.02, .16), (1.1, .1, .05), m=WOOD, p=.6)


@part
def weight(q):
    q.box((0, -.01, 0), (.385, .36, .385), m=CONCRETE, p=.35, bev=.03, seg=2, cuts=5, dent=.004)
    for s in (-1, 1):
        q.tube([(s * .09, .14, -.07), (s * .09, .25, -.07), (s * .09, .25, .07), (s * .09, .14, .07)], .013, IRON, 0, fil=.05, wob=.1)
        q.tube([(s * .197, -.2, .09), (s * .197, .175, .09), (0, .18, .09)], .009, STRAP, 0, n=4, fil=.02)
    q.text("50 KG", (0, .02, .196), (1, 0, 0), (0, 1, 0), .11, IRON, 0, .006)
    q.text("50 KG", (0, .02, -.196), (-1, 0, 0), (0, 1, 0), .11, IRON, 0, .006)
    q.chain([(-.2, -.15, -.2), (-.1, .1, -.21), (0, .2, -.05), (.1, .1, .21), (.2, -.12, .2)], .05, .0075)


@part
def booster(q):
    engine(q, (0, -.06, .0), .92, False)
    # fläktkåpa med snörstart
    q.lathe([(0, .245), (.05, .245), (.085, .235), (.125, .205), (.135, .17), (.128, .165)], (0, -.06, 0), (0, 1, 0), 28, RED, .8, wear=.2)
    for i in range(14):
        t = i * math.tau / 14
        q.box((math.cos(t) * .078, .181, math.sin(t) * .078), (.045, .006, .01), (0, -t, 0), m=IRON, p=0, bev=0)
    q.cyl((0, .18, 0), (0, .2, 0), .035, m=PLASTIC, n=16)
    q.box((.12, .15, .1), (.09, .025, .025), (0, .6, 0), m=PLASTIC, p=0, bev=.01, seg=2)
    q.box((-.11, .03, .09), (.09, .1, .1), m=RED, p=.7, bev=.02, seg=2)  # tank
    q.cyl((-.11, .08, .09), (-.11, .105, .09), .022, m=PLASTIC, n=14)
    for s in (0, 1):  # avgasrör
        x = .1 + s * .055
        q.tube([(x, -.02, .06), (x + .02, -.03, .14), (x, .06, .2), (x - .01, .2, .27)], .021, BURNT, 0, n=14, fil=.07)
        q.lathe([(.021, 0), (.027, .012), (.027, .05), (.021, .05), (.019, .01)], (x - .008, .17, .258), (0, .9, .42), 14, CHROME)
    q.box((-.13, -.08, -.12), (.08, .09, .08), m=PLASTIC, p=0, bev=.012, seg=2)
    q.cyl((-.13, -.08, -.16), (-.13, -.08, -.19), .035, m=CHROME, n=16)


@part
def spoiler(q):
    def wing(ch, y0, z0, k):
        def f(u, v):
            a = -.3 * k
            z = (v - .5) * ch
            c = .035 * math.sin(v * math.pi)
            return ((u - .5) * 1.58, y0 + c * -1 + math.sin(-a) * z, z0 + math.cos(a) * z)
        return f
    q.grid(wing(.3, .17, 0, .8), 10, 8, .022, WOOD, 1)
    q.grid(wing(.13, .29, .16, 1.9), 10, 5, .014, SHEET, 1)
    for s in (-1, 1):
        q.plate([(-.2, .02), (.27, .06), (.29, .36), (.2, .38), (-.17, .24)], [(.18, .3, .02)], (s * .8, 0, 0), (0, 0, 1), (0, 1, 0), .014, SHEET, 1, fil=.03)
        for z, y in ((-.08, .15), (.06, .19), (.16, .29)):
            q.bolt((s * .807, y, z), (s, 0, 0), .01)
        q.plate([(-.12, -.21), (.12, -.21), (.05, .16), (-.07, .13)], [(0, -.12, .035), (0, -.02, .025)], (s * .42, 0, 0), (0, 0, 1), (0, 1, 0), .012, SHEET, .5, fil=.02)
        q.box((s * .42, -.2, 0), (.09, .016, .26), m=SHEET, p=.4)
        for z in (-.09, .09):
            q.bolt((s * .42 + s * .03, -.192, z), (0, 1, 0), .01)
        q.tube([(s * .42, .12, .02), (0, -.2, .08)], .008, STEEL, 0, n=6, fil=0)
    q.text("5", (0, .19, .238), (1, 0, 0), (0, 1, .55), .08, WHITE, 0, .004)


@part
def lamp(q):
    q.lathe([(0, .13), (.05, .128), (.1, .1), (.135, .045), (.148, -.02), (.148, -.05), (.158, -.052), (.158, -.085), (.14, -.09), (.13, -.075), (.12, -.03), (.06, .05), (0, .06)], (0, 0, 0), (0, 0, 1), 32, SHEET, .6, wear=.15)
    q.lathe([(.143, -.088), (.156, -.094), (.163, -.08), (.16, -.06)], (0, 0, 0), (0, 0, 1), 32, CHROME)
    q.lathe([(.132, -.07), (.1, .0), (.03, .045), (0, .05)], (0, 0, 0), (0, 0, 1), 28, CHROME)
    for x in (-.075, 0, .075):  # stenskott-galler
        h = math.sqrt(.155 ** 2 - x * x)
        q.tube([(x, -h, -.085), (x, -h * .8, -.135), (x, h * .8, -.135), (x, h, -.085)], .005, STEEL, .4, n=6, fil=.04)
    q.tube([(-.155, 0, -.085), (-.12, 0, -.14), (.12, 0, -.14), (.155, 0, -.085)], .005, STEEL, .4, n=6, fil=.04)
    q.tube([(-.165, 0, 0), (-.17, -.17, .02), (.17, -.17, .02), (.165, 0, 0)], .013, STEEL, .3, fil=.06, square=True)
    for s in (-1, 1):
        q.bolt((s * .165, 0, 0), (s, 0, 0), .014)
    q.cyl((0, -.21, .02), (0, -.16, .02), .025, m=STEEL)
    q.tube([(0, .02, .13), (0, -.02, .19), (.03, -.2, .16)], .008, RUBBER, fil=.06)


# Motorlådan i bitar, så att tools/build_mods.py kan bygga andra mittendelar på samma ram.
def c_frame(q):
    hz = .84
    for s in (-1, 1):
        q.tube([(s * .5, -.175, -hz), (s * .5, -.175, hz)], .03, STEEL, .5, square=True, fil=0)
        q.tube([(s * .56, .0, -hz + .06), (s * .635, .03, -.3), (s * .635, .03, .45), (s * .52, .0, hz - .03)], .021, STEEL, 1, fil=.15)  # sidorör
        for z in (-.55, -.05, .4):
            q.tube([(s * .5, -.16, z), (s * .625, .02, z)], .014, STEEL, .6, fil=0)
    for z in (-.8, -.3, .22, .8):
        q.tube([(-.5, -.175, z), (.5, -.175, z)], .026, STEEL, .4, square=True, fil=0)
        for s in (-1, 1):
            q.weld((s * .465, -.15, z - .03), (s * .465, -.15, z + .03))


def c_floor(q):  # golv av plankor
    for i in range(7):
        q.box((-.45 + i * .15, -.135, 0), (.145, .022, 1.62), m=WOOD, p=.7, bev=.004, cuts=2, dent=.0012)


def c_sides(q):  # sidor: plankor och plåt
    for s in (-1, 1):
        q.box((s * .575, -.05, -.02), (.024, .145, 1.58), m=WOOD, p=1, bev=.004, cuts=3, dent=.0016)
        q.box((s * .578, .1, .0), (.024, .14, 1.3), (0, 0, s * -.05), m=WOOD, p=1, bev=.004, cuts=3, dent=.0016)
        for z in (-.62, .0, .58):
            q.box((s * .59, .02, z), (.012, .3, .05), m=SHEET, p=.5, bev=.003)
            for y in (-.09, .02, .13):
                q.bolt((s * .597, y, z), (s, 0, 0), .009)
        # lappad plåt med nitar
        zc = -.3 if s > 0 else .3
        q.box((s * .5935, .04, zc), (.006, .19, .34), (.04 * s, 0, 0), m=SHEET, p=1, bev=.002, cuts=2, dent=.002)
        for y in (-.04, .12):
            q.rivets((s * .597, y, zc - .16), (s * .597, y, zc + .16), 7, (s, 0, 0), .006, STEEL, .5)
        q.text("5", (s * .612, .035, zc), (0, 0, -s), (0, 1, 0), .19, WHITE, 0, .003)


def c_nose(q):  # nos: böjd plåthuv
    q.grid(lambda u, v: ((u - .5) * (1.02 + .14 * v), .02 + .23 * math.sin(min(1, v * 1.15) * 1.5) + .035 * math.sin(u * math.pi), -.83 + v * .5), 12, 9, .008, SHEET, 1)
    for s in (-1, 1):
        q.plate([(-.83, -.13), (-.33, -.13), (-.33, .24), (-.5, .2), (-.7, .1), (-.83, .01)], [], (s * .55, 0, 0), (0, 0, 1), (0, 1, 0), .01, SHEET, 1)
        q.box((s * .3, .235, -.5), (.02, .03, .1), m=LEATHER, p=0, bev=.006)
        q.box((s * .3, .25, -.45), (.035, .015, .05), m=CHROME, p=0)
    for i in range(5):  # gälar i huven
        q.box((0, .215 + .012 * i, -.61 + i * .045), (.34, .008, .035), (.5, 0, 0), m=SHEET, p=1, bev=.003)


def c_radiator(q):  # kylare
    q.box((0, -.05, -.845), (.84, .24, .03), m=IRON, p=0)
    q.tube([(-.43, -.175, -.87), (.43, -.175, -.87), (.43, .08, -.87), (-.43, .08, -.87), (-.43, -.16, -.87)], .02, CHROME, .3, square=True, fil=0)
    for i in range(20):
        q.box((-.4 + i * .042, -.05, -.866), (.006, .235, .02), m=STEEL, p=0, bev=0)
    for y in (-.1, 0.0):
        q.cyl((-.42, y, -.875), (.42, y, -.875), .006, m=CHROME, n=8)


def c_dash(q):  # instrumentbräda
    q.box((0, .21, -.34), (.95, .16, .03), (-.25, 0, 0), m=WOOD, p=.4, bev=.006)
    for x, r in ((-.2, .055), (.2, .055), (.33, .035)):
        q.lathe([(r, 0), (r, .02), (r * .86, .022), (r * .82, .01)], (x, .215, -.322), (0, .25, .97), 22, CHROME)
        q.cyl((x, .215, -.322), (x, .2175, -.31), r * .82, m=WHITE, n=22)
        q.box((x + r * .15, .222 + r * .15, -.3085), (r * .9, .005, .002), (-.25, 0, .8), m=RED, p=0, bev=0)
    for i in range(4):
        q.cyl((-.06 + i * .04, .18, -.33), (-.06 + i * .04, .19, -.295), .005, m=CHROME, n=8)


def c_seat(q):  # skålstol
    def seat(u, v):
        if v < .45:
            t = v / .45
            y, z = -.06 - .02 * math.sin(t * 3), -.26 + t * .32
        else:
            t = (v - .45) / .55
            y, z = -.06 + t * .56, .06 + t * .13 + .03 * math.sin(t * 3)
        x = (u - .5) * (.43 - .06 * max(0, v - .7))
        wall = max(0, abs(2 * u - 1) - .62) / .38
        return (x * (1 + .1 * wall), y + (.1 * wall if v < .5 else 0), z - (.11 * wall if v >= .45 else 0))
    q.grid(seat, 14, 18, .03, LEATHER, 0)
    for v in (.1, .22, .34, .58, .7, .82):
        q.tube([V(seat(.22 + .56 * k / 6, v)) + V((0, .017 if v < .45 else .0, 0 if v < .45 else -.018)) for k in range(7)], .006, LEATHER, 0, n=5, fil=0)


def c_bar(q):  # störtbåge
    q.tube([(-.36, -.15, .3), (-.33, .55, .3), (-.2, .92, .3), (.2, .92, .3), (.33, .55, .3), (.36, -.15, .3)], .028, STEEL, 1, n=14, fil=.16, bend=7)
    q.tube([(-.345, .3, .3), (.345, .3, .3)], .02, STEEL, .8, fil=0)
    for s in (-1, 1):
        q.tube([(s * .3, .68, .31), (s * .42, -.05, .79)], .022, STEEL, .9, fil=0)
        q.ring_weld((s * .3, .67, .32), (0, 1, 0), .028)
        q.box((s * .36, -.12, .3), (.1, .014, .1), m=SHEET, p=.4)
        for dz in (-.035, .035):
            q.bolt((s * .385, -.113, .3 + dz), (0, 1, 0), .009)
    for i in range(6):  # tejpad stoppning på bågen
        x = -.14 + i * .056
        q.lathe([(.034, -.028), (.043, -.022), (.043, .022), (.034, .028)], (x, .92, .3), (1, 0, 0), 14, STRAP if i % 2 else RUBBER)


def c_motor(q):  # motor bak
    engine(q, (0, .02, .56), 1.12)
    q.cyl((-.3, .27, .56), (-.18, .24, .56), .075, m=CHROME, n=26)  # luftfilter
    q.lathe([(.078, -.05), (.084, -.045)] + [(.084 - (.008 if i % 2 else 0), -.04 + i * .008) for i in range(11)] + [(.084, .045), (.078, .05), (0, .052)], (-.32, .275, .56), (-1, .25, 0), 26, FABRIC)
    q.tube([(-.2, .24, .56), (-.08, .21, .56), (0, .19, .56)], .028, RUBBER, fil=.05)
    q.lathe([(0, -.14), (.06, -.14), (.088, -.12), (.092, 0), (.088, .12), (.06, .14), (0, .14)], (.33, .11, .5), (0, 0, 1), 24, RED, .3, wear=.15)  # tank
    q.cyl((.33, .195, .5), (.33, .225, .5), .026, m=BRASS, n=16)
    for z in (.43, .57):
        q.lathe([(.093, -.012), (.097, -.01), (.097, .01), (.093, .012)], (.33, .11, z), (0, 0, 1), 24, STEEL)
    for s in (-1, 1):  # avgasrör med värmelindning och krökta slut
        q.tube([(s * .08, .16, .64), (s * .16, .1, .74), (s * .24, .06, .82), (s * .3, .2, .92), (s * .33, .42, .96)], .03, BURNT, 0, n=16, fil=.1, bend=6)
        P = q.smooth([(s * .1, .145, .665), (s * .16, .1, .74), (s * .23, .065, .81)], .06, 6)
        for i in range(0, len(P)):
            q.lathe([(.031, -.011), (.036, -.008), (.036, .008), (.031, .011)], P[i], (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]), 14, FABRIC)
        d = V((s * .03, .22, .04)).normalized()
        q.lathe([(.03, 0), (.038, .01), (.038, .075), (.034, .08), (.028, .075), (.028, .02), (0, .015)], V((s * .324, .375, .952)), d, 18, CHROME)
    # kedjedrift
    q.cyl((-.27, -.06, .56), (-.255, -.06, .56), .06, m=STEEL, n=16)
    q.cyl((-.27, -.13, .3), (-.255, -.13, .3), .045, m=STEEL, n=16)
    q.chain([(-.262, .0, .57), (-.262, -.085, .29)], .028, .004, IRON)
    q.chain([(-.262, -.12, .57), (-.262, -.175, .3)], .028, .004, IRON)
    # batteri, slangar, brandsläckare
    q.box((.36, -.05, .72), (.18, .13, .13), m=PLASTIC, p=0, bev=.01)
    for s, mm in ((-1, RED), (1, IRON)):
        q.cyl((.36 + s * .06, .015, .72), (.36 + s * .06, .035, .72), .01, m=BRASS, n=10)
        q.tube([(.36 + s * .06, .035, .72), (.36 + s * .05, .1, .7), (.16, .06, .62)], .008, mm, 0, n=6, fil=.05)
    q.lathe([(0, 0), (.045, .002), (.05, .02), (.05, .2), (.035, .235), (.016, .245), (.016, .27), (0, .27)], (-.44, -.11, .36), (0, 1, 0), 20, RED, 0)
    q.box((-.44, .17, .36), (.02, .02, .08), m=IRON, p=0)
    q.lathe([(.052, -.01), (.055, 0), (.052, .01)], (-.44, .02, .36), (0, 1, 0), 20, STEEL)


def c_tail(q):  # bakplåt med baklyktor och skylt
    q.plate([(-.55, -.16), (.55, -.16), (.55, .06), (.42, .09), (-.42, .09), (-.55, .06)], [(-.05 + .1 * i, .045, .02) for i in range(-3, 5)], (0, 0, .83), (1, 0, 0), (0, 1, 0), .01, SHEET, 1, fil=.02)
    q.box((0, -.07, .842), (.36, .11, .008), m=WHITE, p=0, bev=.002)
    q.text("BLOCK 5", (0, -.07, .848), (1, 0, 0), (0, 1, 0), .075, IRON, 0, .003)
    for s in (-1, 1):
        q.lathe([(.05, 0), (.054, .012), (.046, .02)], (s * .43, -.04, .835), (0, 0, 1), 20, CHROME)
        q.lathe([(.046, .012), (.035, .03), (0, .036)], (s * .43, -.04, .835), (0, 0, 1), 20, RED)
        q.bolt((s * .165, -.07, .846), (0, 0, 1), .007)


@part
def core(q):
    for f in (c_frame, c_floor, c_sides, c_nose, c_radiator, c_dash, c_seat, c_bar, c_motor, c_tail):
        f(q)


@part
def driver(q):  # origo i bilens (0, .55, .12). Golv ca -.42
    suit = [((0, -.17, .1), (0, .02, .12), .135, .15), ((0, .02, .12), (0, .2, .1), .15, .145), ((-.13, .23, .1), (.13, .23, .1), .085, .085), ((0, .25, .09), (0, .33, .08), .07, .062)]
    for s in (-1, 1):
        suit += [((s * .18, .22, .1), (s * .275, .01, -.02), .075, .058), ((s * .275, .01, -.02), (s * .16, .035, -.27), .056, .042),
                 ((s * .08, -.18, .08), (s * .15, -.05, -.3), .095, .075), ((s * .15, -.05, -.3), (s * .13, -.3, -.52), .07, .052)]
    q.flesh(suit, FABRIC, 0, .013, 3, .005, 34, 5200)
    for s in (-1, 1):
        # handskar runt ratten
        h = V((s * .148, .055, -.335))
        q.flesh([(h + V((s * .012, -.012, .06)), h, .043, .04), (h, h + V((-s * .01, .035, -.03)), .036, .026), (h + V((-s * .03, 0, .01)), h + V((-s * .05, .03, -.01)), .02, .015)], LEATHER, 0, .008, 2, 0, 1, 700)
        for k in range(4):
            f = h + V((s * .018 - s * k * .013, .03 - k * .018, -.05))
            q.flesh([(f + V((0, .01, .03)), f, .014, .014), (f, f + V((-s * .012, -.012, .02)), .013, .011)], LEATHER, 0, .006, 2, 0, 1, 160)
        q.flesh([(h + V((s * .02, -.02, .09)), h + V((s * .015, -.015, .06)), .05, .053)], LEATHER, 0, .008, 1, 0, 1, 260)
        # kängor
        q.flesh([((s * .13, -.27, -.5), (s * .13, -.37, -.53), .062, .058), ((s * .13, -.385, -.53), (s * .135, -.39, -.67), .05, .046)], LEATHER, 0, .01, 2, 0, 1, 800)
        q.box((s * .132, -.43, -.6), (.1, .025, .25), m=RUBBER, p=0, bev=.01)
        for k in range(4):
            q.tube([(s * .13 - .03, -.29 - k * .025, -.565 - k * .012), (s * .13 + .03, -.29 - k * .025, -.565 - k * .012)], .005, STRAP, n=5, fil=0)
        # knäskydd och axelskydd av plåt
        q.lathe([(0, .035), (.04, .03), (.066, .008), (.07, -.01)], (s * .15, -.0, -.34), (s * .1, .75, -.65), 16, SHEET, .9, wear=.3)
        q.lathe([(0, .05), (.05, .042), (.085, .012), (.092, -.015)], (s * .205, .262, .09), (s * .7, .7, -.05), 18, SHEET, 1, wear=.3)
        for k in range(3):
            q.lathe([(.014, 0), (.007, .02), (0, .055)], V((s * .205, .262, .09)) + V((s * .035, .035, (k - 1) * .045)), (s * .7, .7, (k - 1) * .3), 8, CHROME)
        # sele
        q.grid(lambda u, v, s=s: (s * (.085 - .02 * u) + (v - .5) * .045, .3 - u * .34, -.052 - .028 * math.sin(u * 2.6) + (.08 if u < .05 else 0)), 12, 1, .006, STRAP, 0)
        q.box((s * .074, .12, -.088), (.055, .035, .012), m=CHROME, p=0)
    q.cyl((0, -.05, -.08), (0, -.05, -.1), .036, m=CHROME, n=20)
    q.grid(lambda u, v: ((u - .5) * .3, -.09 + (v - .5) * .045, -.075 + (2 * u - 1) ** 2 * .09), 10, 1, .006, STRAP, 0)
    # ammunitionsbälte av verktyg: skiftnyckel på bröstet
    q.box((.02, .02, .275), (.2, .24, .05), m=LEATHER, p=0, bev=.02, seg=2)
    # hjälm
    C, R = V((0, .455, .06)), .163

    def shell(th, ph, k=1.0):
        x, y, z = math.sin(th) * math.cos(ph), math.sin(ph), -math.cos(th) * math.cos(ph)
        r = R * k
        front = max(0, math.cos(th)) ** 2
        chin = front * max(0, min(1, (-ph - .1) / .25))
        r *= 1 + .2 * chin + .04 * (1 if ph > .35 else 0) * front
        return C + V((x * r * .94, y * r * 1.06, z * r * 1.12))
    nu, nv = 44, 24
    vs, fs = [], []
    P = lambda i, j: (i * math.tau / nu - math.pi, -.98 + (j / nv) * (math.pi / 2 + .98))
    hole = lambda i, j: abs(P(i, j)[0] + math.pi / nu) < 1.12 and -.2 < P(i, j)[1] + .05 < .4
    for k in (1.0, .93):
        for i in range(nu):
            for j in range(nv + 1):
                vs.append(shell(*P(i, j), k))
    st = nu * (nv + 1)
    ed = {}
    for i in range(nu):
        for j in range(nv):
            if hole(i, j):
                continue
            a = [i * (nv + 1) + j, ((i + 1) % nu) * (nv + 1) + j, ((i + 1) % nu) * (nv + 1) + j + 1, i * (nv + 1) + j + 1]
            fs.append(a)
            fs.append([st + x for x in a[::-1]])
            for x, y in zip(a, a[1:] + a[:1]):
                if (y, x) in ed:
                    del ed[(y, x)]
                else:
                    ed[(x, y)] = 1
    n0 = len(fs)
    fs += [[y, x, st + x, st + y] for x, y in ed]
    q.add(vs, fs, SHEET, 1, [0.0] * n0 + [1.0] * (len(fs) - n0))
    q.grid(lambda u, v: shell((u - .5) * 2.4, -.28 + v * .74, .965) if False else C + V((math.sin((u - .5) * 2.5) * math.cos(-.27 + v * .7) * R * .93, math.sin(-.27 + v * .7) * R * 1.03, -math.cos((u - .5) * 2.5) * math.cos(-.27 + v * .7) * R * 1.09)), 22, 8, .004, PLASTIC, 0)
    for s in (-1, 1):
        q.cyl(C + V((s * .148, .02, -.02)), C + V((s * .168, .02, -.02)), .03, m=STEEL, n=20)
        q.bolt(C + V((s * .168, .02, -.02)), (s, 0, 0), .011)
        for k in range(3):
            q.box(C + V((s * (.03 + k * .022), -.075, -.2 + k * .008)), (.009, .035, .014), (0, s * -.25, 0), m=RUBBER, p=0, bev=.003)
    for k in range(9):  # piggkam
        a = -.35 + k * .24
        o = C + V((0, math.cos(a) * R * 1.05, math.sin(a) * R * 1.1))
        q.lathe([(.014, -.004), (.008, .022), (0, .06)], o, (0, math.cos(a), math.sin(a)), 8, CHROME)
    q.flesh([(C + V((0, -.12, .02)), C + V((0, -.17, .03)), .085, .095)], FABRIC, 0, .012, 2, .004, 50, 500)
    # ratt och rattstång
    c, ax = V((0, .06, -.37)), V((0, .42, .9)).normalized()
    _, u, w = frame(ax)
    q.tube([c + (u * math.cos(t * math.tau / 36) + w * math.sin(t * math.tau / 36)) * .15 for t in range(36)], .0135, LEATHER, 0, n=10, fil=0, loop=True)
    for k in range(3):
        t = math.pi / 2 + k * math.tau / 3
        q.tube([c - ax * .015, c + (u * math.cos(t) + w * math.sin(t)) * .145], .009, CHROME, 0, n=6, fil=0)
    q.cyl(c - ax * .03, c + ax * .012, .036, m=IRON, n=20)
    q.tube([c - ax * .02, c - ax * .3], .015, STEEL, fil=0)


def main(out="karts", names=None, rays=20):
    tot = 0
    for n in names or PARTS:
        q = PARTS[n]
        ob = q.build(rays)
        t = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        tot += t
        print("DEL %-12s %6d trianglar" % (n, t), flush=True)
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    os.makedirs(root + "/assets/karts", exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=root + "/assets/karts/%s.glb" % out, export_format="GLB", export_materials="NONE", export_vertex_color="ACTIVE", export_yup=True, export_texcoords=False, export_animations=False)
    print("KLAR %d trianglar" % tot)


if __name__ == "__main__":
    main()
