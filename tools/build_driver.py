"""Föraren i tre delar: driver (bål och ben), arms (armar, handskar, ratt) och head (hjälm). Körs av tools/build_mods.sh.

Origo för driver och arms är bilens (0, .55, .12). head har origo i nacken, HEAD nedan, så att huvudet kan vridas.
Armarna och ratten vrids i shaders/car_paint.gdshader (pose.y), runt WHEEL och AXIS.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_karts as K
from kartlib import *

K.PARTS.clear()
part = K.part
TAU = math.tau
HEAD = V((0, .33, .075))
WHEEL, AXIS = V((0, .06, -.37)), V((0, .42, .9)).normalized()


def ring(q, c, axis, r, w, m, p=0.0, n=22, bulge=.004):
    """Band runt en arm eller ett ben."""
    q.lathe([(r - .006, -w / 2), (r, -w / 2 + .003), (r + bulge, 0), (r, w / 2 - .003), (r - .006, w / 2)], c, axis, n, m, p)


@part
def driver(q):
    # byxor i tjockt tyg
    legs = [((-.06, -.15, .1), (.06, -.15, .1), .125, .125)]
    for s in (-1, 1):
        legs += [((s * .08, -.17, .08), (s * .205, -.055, -.3), .097, .077), ((s * .205, -.055, -.3), (s * .135, -.3, -.5), .073, .058)]
    q.flesh(legs, FABRIC, 0, .0085, 10, .013, 42, 7000, .3)
    # skinnjacka
    q.flesh([((-.05, -.06, .11), (.05, -.06, .11), .124, .124), ((-.07, .06, .105), (.07, .06, .105), .125, .125), ((-.095, .17, .1), (.095, .17, .1), .12, .12),
             ((-.16, .235, .1), (.16, .235, .1), .074, .074), ((-.08, .275, .095), (.08, .275, .095), .056, .056)], LEATHER, 0, .0085, 10, .011, 30, 7000, .3)
    q.lathe([(.128, -.02), (.136, -.014), (.137, .014), (.128, .02)], (0, -.095, .105), (0, 1, 0), 36, LEATHER, 0, squash=None)
    # krage, halsduk
    q.flesh([((0, .28, .09), (0, .35, .078), .078, .066)], FABRIC, 0, .007, 5, .012, 60, 1600, .3)
    for k in range(3):
        q.tube([(math.sin(t * TAU / 26) * (.088 - k * .004), .292 + k * .014 - .022 * (1 + math.cos(t * TAU / 26)) * .5, .088 - math.cos(t * TAU / 26) * (.082 - k * .004)) for t in range(26)], .0085, LEATHER, 0, n=8, fil=0, loop=True)
    # blixtlås
    for k in range(20):
        y = -.06 + k * .016
        z = -.012 - .02 * math.sin((y + .06) / .32 * math.pi) if y < .22 else -.005 + (y - .22) * .4
        q.box((.03, y, z - .006), (.011, .006, .006), m=BRASS, p=0, bev=.001)
    # kängor
    for s in (-1, 1):
        q.flesh([((s * .13, -.25, -.49), (s * .13, -.37, -.53), .068, .058), ((s * .13, -.385, -.52), (s * .135, -.392, -.67), .052, .047)], LEATHER, 0, .008, 5, .006, 50, 2600, .35)
        q.box((s * .132, -.432, -.6), (.106, .026, .256), m=RUBBER, p=0, bev=.01, seg=2)
        q.box((s * .132, -.447, -.535), (.1, .02, .09), m=RUBBER, p=0, bev=.006)
        for k in range(5):
            y, z = -.275 - k * .022, -.56 - k * .01
            q.tube([(s * .13 - .032, y, z + .012), (s * .13, y - .006, z - .008), (s * .13 + .032, y - .011, z + .012)], .0042, STRAP, n=5, fil=0)
        ring(q, (s * .13, -.262, -.494), (0, 1, .25), .073, .028, LEATHER)
        q.box((s * .13, -.262, -.57), (.03, .026, .008), m=CHROME, p=0, bev=.002)
        # knäskydd: plåt med remmar
        o, d = V((s * .207, -.0, -.335)), (s * .2, .75, -.65)
        q.lathe([(0, .04), (.03, .038), (.055, .026), (.072, .004), (.076, -.014)], o, d, 22, SHEET, .9, wear=.3)
        q.lathe([(.05, .03), (.054, .034), (.058, .027)], o, d, 22, STEEL, .3)
        q.bolt(o + V(d).normalized() * .04, d, .012)
        ring(q, (s * .176, -.1, -.215), (s * .31, .27, -.9), .092, .03, LEATHER)
        ring(q, (s * .186, -.13, -.36), (-s * .2, -.75, -.6), .078, .026, LEATHER)
    # höger axel: kupad plåt med piggar. vänster: bit av ett däck
    o, d = V((.212, .262, .095)), V((.7, .72, -.05)).normalized()
    q.lathe([(0, .056), (.04, .05), (.072, .03), (.092, .002), (.097, -.022), (.092, -.022)], o, d, 26, SHEET, 1, wear=.35)
    q.lathe([(.088, -.01), (.101, -.006), (.101, .004), (.086, .012)], o, d, 26, STEEL, .5)
    for k in range(5):
        a = (k - 2) * .5
        e = (d + V((0, 0, 1)) * math.sin(a) * .9 + V((-.3, .3, 0)) * math.cos(a * 2) * .3).normalized()
        q.lathe([(.015, 0), (.008, .024), (0, .068)], o + e * .05 - d * .004, e, 9, CHROME)
    def tyre(u, v):
        a, t = (u - .5) * 2.3, (v - .5) * 1.5
        r = .1 + .012 * math.cos(t * 2)
        return V((-.19, .222, .1)) + V((-math.sin(a * .8 + .75) * r, math.cos(a * .8 + .75) * r, t * .105))
    q.grid(tyre, 14, 8, .018, RUBBER, 0)
    for i in range(7):
        for j in range(4):
            c = V(tyre((i + .5) / 7, (j + .5 + (.25 if i % 2 else -.1)) / 4.3))
            n = (c - V((-.19, .222, c.z))).normalized()
            q.box(c + n * .01, (.026, .016, .03), (0, 0, math.atan2(-n.x, n.y)), m=RUBBER, p=0, bev=.003)
    for z in (.045, .155):
        q.bolt(V(tyre(.16, .5 + (z - .1) * 6)) + V((0, .02, 0)), (-.3, 1, 0), .012)
    # sele: fyra band till ett runt lås
    for s in (-1, 1):
        q.grid(lambda u, v, s=s: (s * (.092 - .05 * u) + (v - .5) * .046, .318 - u * .35, -.05 * math.sin(min(1, u * 2.2 + .12) * math.pi / 2) - .012 + (.1 * (1 - u / .12) if u < .12 else 0)), 20, 1, .005, STRAP, 0)
        q.box((s * .074, .17, -.069), (.06, .04, .012), m=CHROME, p=0, bev=.003)
        q.box((s * .074, .17, -.077), (.05, .008, .006), m=IRON, p=0, bev=.002)
        q.grid(lambda u, v, s=s: (s * (.03 + .13 * u), -.045 - .05 * u + (v - .5) * .044, -.06 + .12 * u * u), 8, 1, .005, STRAP, 0)
    q.cyl((0, -.04, -.056), (0, -.04, -.088), .036, m=CHROME, n=24)
    q.cyl((0, -.04, -.086), (0, -.04, -.093), .024, m=RED, n=20)
    # verktygsbälte: hagelpatroner och skiftnyckel
    for k in range(7):
        a = .55 + k * .2
        c = V((math.sin(a) * .142, -.1, .105 - math.cos(a) * .142))
        q.cyl(c + V((0, -.03, 0)), c + V((0, .012, 0)), .0105, m=BRASS, n=10)
        q.cyl(c + V((0, .01, 0)), c + V((0, .038, 0)), .0098, m=RED, n=10)
    q.box((-.145, -.12, .07), (.016, .2, .026), (.15, 0, .1), m=CHROME, p=0, bev=.004)
    q.lathe([(.014, -.008), (.028, -.008), (.028, .008), (.014, .008)], (-.152, -.005, .086), (1, 0, 0), 16, CHROME, closed=True)
    # ryggplåt: en vägskylt fastnitad på jackan
    q.grid(lambda u, v: ((u - .5) * .25, .06 + v * .19, .232 - ((u - .5) * 2) ** 2 * .022 - max(0, v - .6) ** 2 * .12), 8, 6, .006, SHEET, 1)
    q.text("5", (0, .155, .236), (1, 0, 0), (0, 1, 0), .13, WHITE, 0, .003)
    for x in (-.105, .105):
        for y in (.078, .228):
            q.bolt((x, y, .22), (0, 0, 1), .01)


@part
def arms(q):
    sleeve = []
    for s in (-1, 1):
        sleeve += [((s * .17, .225, .1), (s * .28, .015, -.02), .076, .061), ((s * .28, .015, -.02), (s * .178, .03, -.245), .06, .043)]
    for s in (-1, 1):
        q.flesh(sleeve[:2] if s < 0 else sleeve[2:], LEATHER, 0, .0075, 8, .012, 38, 4200, .3)
        A, B = V((s * .28, .015, -.02)), V((s * .178, .03, -.245))
        d = (B - A).normalized()
        q.lathe([(0, .03), (.03, .026), (.05, .008), (.054, -.008)], A + V((s * .03, -.022, .03)), (s * .7, -.45, .6), 18, SHEET, .8, wear=.3)  # armbågsskydd
        ring(q, A + d * .05, d, .062, .02, STRAP)
        if s < 0:  # smutsigt bandage
            for k in range(8):
                ring(q, A.lerp(B, .34 + k * .065), d + V((.16 * math.sin(k * 2), .18 * math.cos(k * 3), 0)), .0575 - k * .0013 + .001 * (k % 2), .036, WHITE, 0, 24, .0015)
        else:  # patroner i en rem runt underarmen
            ring(q, A.lerp(B, .55), d, .056, .034, LEATHER)
            _, u, w = frame(d)
            for k in range(6):
                t = 2.2 + k * .36
                c = A.lerp(B, .55) + (u * math.cos(t) + w * math.sin(t)) * .063
                q.cyl(c - d * .024, c + d * .008, .0088, m=BRASS, n=9)
                q.cyl(c + d * .006, c + d * .028, .0082, m=RED, n=9)
        # handskar som griper om ratten
        X, E = V((s, 0, 0)), AXIS
        T = AXIS.cross(V((1, 0, 0))).normalized()
        T = T if T.y > 0 else -T
        g = WHEEL + X * .15
        palm = g + X * .016 + E * .033
        q.flesh([(palm - T * .024, palm + T * .024, .0225, .0215), (palm + X * .008 + E * .006, B + d * -.01, .027, .037)], LEATHER, 0, .0055, 5, .003, 70, 1900, .3)
        ring(q, B + d * .002, d, .047, .05, LEATHER, 0, 22, .006)
        ring(q, B + d * .018, d, .05, .012, STRAP)
        for k in range(4):
            y = (k - 1.45) * .0215
            pts = []
            for i in range(13):
                t = math.radians(82 - i * 22)
                rr = .0265 + .002 * math.cos(t * 2)
                pts.append(g + T * (y + .004 * math.sin(i * .5)) + X * math.cos(t) * rr + E * math.sin(t) * rr)
            rad = .0112 - .0012 * abs(k - 1)
            q.tube(pts, rad, LEATHER, 0, n=9, fil=0, wob=.05)
            q.ball(pts[-1], (rad, rad, rad), LEATHER, 0, 9, 6)
            for i in (3, 7):  # leder
                q.ball(pts[i], (rad * 1.12,) * 3, LEATHER, 0, 9, 6)
            q.box(g + T * y + X * .041 + E * .012, (.013, .0165, .022), (.45, s * -.35, 0), m=SHEET, p=.4, bev=.003)  # knogjärn
        th = [palm + T * .02 - X * .004, palm + T * .045 - X * .02, g + T * .052 - X * .012 + E * .026, g + T * .05 - X * .028 + E * .004]
        q.tube(th, .0125, LEATHER, 0, n=10, fil=.02, bend=4)
        q.ball(th[-1], (.0125,) * 3, LEATHER, 0, 10, 6)
    # ratt: läderlindad ring, borrade ekrar, varningstejp klockan tolv
    c, ax = WHEEL, AXIS
    _, u, w = frame(ax)
    at = lambda a, r=.15: c + (u * math.cos(a) + w * math.sin(a)) * r
    q.tube([at(t * TAU / 48) for t in range(48)], .0135, LEATHER, 0, n=12, fil=0, loop=True)
    up = math.atan2(w.y, u.y)
    q.tube([at(up - .16 + k * .04) for k in range(9)], .0148, HAZARD, 0, n=12, fil=0)
    for k in range(3):
        t = up + math.pi + k * TAU / 3
        sd = ax.cross(at(t) - c).normalized()
        q.grid(lambda a, b_, t=t, sd=sd: at(t, .03 + a * .112) + sd * (b_ - .5) * (.03 - .01 * a) - ax * .012 * (1 - a), 5, 1, .005, STEEL, .2)
        for r in (.065, .09, .113):
            q.cyl(at(t, r) - ax * .001, at(t, r) + ax * .0035, .0068 - r * .02, m=IRON, n=12)
    q.cyl(c - ax * .03, c + ax * .008, .038, m=IRON, n=24)
    q.cyl(c + ax * .006, c + ax * .014, .022, m=RED, n=20)
    for k in range(6):
        q.bolt(at(k * TAU / 6, .03) + ax * .008, ax, .006)
    q.tube([c - ax * .02, c - ax * .3], .015, STEEL, fil=0)
    q.cyl(c - ax * .1, c - ax * .04, .024, m=IRON, n=16)


@part
def head(q):
    C, R = V((0, .455, .06)) - HEAD, .163

    def shell(th, ph, k=1.0):
        x, y, z = math.sin(th) * math.cos(ph), math.sin(ph), -math.cos(th) * math.cos(ph)
        r = R * k
        front = max(0, math.cos(th)) ** 2
        chin = front * max(0, min(1, (-ph - .1) / .25))
        r *= 1 + .2 * chin + .04 * max(0, min(1, (ph - .3) / .1)) * front
        return C + V((x * r * .94, y * r * 1.06, z * r * 1.12))
    nu, nv = 72, 40
    LO, HI, W = -.2, .4, 1.12
    lat = lambda j: -.98 + (j / nv) * (math.pi / 2 + .98)
    P = lambda i, j: (i * TAU / nu - math.pi, lat(j))
    hole = lambda i, j: abs(P(i, j)[0] + math.pi / nu) < W and LO < (lat(j) + lat(j + 1)) / 2 < HI
    vs, fs = [], []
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
    # gummilist runt visiröppningen
    lip = [(-W + 2 * W * i / 24, LO) for i in range(25)] + [(W, LO + (HI - LO) * i / 7) for i in range(1, 7)] + [(W - 2 * W * i / 24, HI) for i in range(25)] + [(-W, HI - (HI - LO) * i / 7) for i in range(1, 7)]
    q.tube([shell(t, p, 1.0) for t, p in lip], .0075, RUBBER, 0, n=8, fil=0, loop=True)
    vis = lambda u, v, k=.945: C + V((math.sin((u - .5) * 2.5) * math.cos(-.27 + v * .75) * R * k, math.sin(-.27 + v * .75) * R * (k + .1), -math.cos((u - .5) * 2.5) * math.cos(-.27 + v * .75) * R * (k + .15)))
    q.grid(vis, 30, 12, .004, PLASTIC, 0)
    # svetsat galler framför visiret, en stång saknas
    for x in (.14, .32, .68, .86):
        q.tube([shell((x - .5) * 2 * W, LO - .07, 1.03), shell((x - .5) * 2 * W, .1, 1.1), shell((x - .5) * 2 * W, HI + .07, 1.02)], .0055, IRON, .2, n=7, fil=.05)
        for p in (LO - .07, HI + .07):
            q.ball(shell((x - .5) * 2 * W, p, 1.015), (.01, .008, .01), IRON, 0, 8, 5)
    # käke: målade hajtänder av plåt
    for row, (p0, up, n) in enumerate(((-.3, -1, 9), (-.62, 1, 8))):
        for i in range(n):
            t = (i - (n - 1) / 2) * .17
            a, c, d = shell(t - .07, p0, 1.012), shell(t + .07, p0, 1.012), shell(t, p0 + up * .17, 1.014)
            nn = (shell(t, p0 + up * .05) - C).normalized() * .006
            tri = [a, c, d, a + nn, c + nn, d + nn * 1.3]
            f = [(3, 4, 5), (0, 2, 1), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)]
            q.add(tri, f if (tri[4] - tri[3]).cross(tri[5] - tri[3]).dot(nn) > 0 else [x[::-1] for x in f], WHITE, 0, .2)
    # gasmaskfilter
    for s in (-1, 1):
        o = shell(s * 1.0, -.5, .98)
        d = (V((s * .85, -.35, -.55))).normalized()
        q.lathe([(0, 0), (.03, 0), (.033, .008), (.033, .018), (.041, .022), (.043, .03), (.043, .05), (.039, .056), (.03, .056), (.028, .052), (0, .052)], o, d, 26, IRON, .15)
        _, u, w = frame(d)
        for k in range(10):
            t = k * TAU / 10
            q.cyl(o + d * .05 + (u * math.cos(t) + w * math.sin(t)) * .019, o + d * .0535 + (u * math.cos(t) + w * math.sin(t)) * .019, .0042, m=RUBBER, n=8)
        ring(q, o + d * .04, d, .0435, .01, RED, .3, 26, .002)
        # visirfäste
        q.cyl(C + V((s * .147, .02, -.02)), C + V((s * .166, .02, -.02)), .032, m=STEEL, p=.3, n=24)
        q.lathe([(.022, 0), (.026, .004), (.022, .008)], C + V((s * .164, .02, -.02)), (s, 0, 0), 20, IRON)
        q.bolt(C + V((s * .168, .02, -.02)), (s, 0, 0), .012)
        # hakrem
        q.tube([shell(s * 1.75, -.75, .97), C + V((s * .07, -.19, .0)), C + V((0, -.2, -.02))], .007, LEATHER, 0, n=6, fil=.05)
    # söm över hjälmen: den har varit itu
    w0 = [shell(.55 + .05 * math.sin(k * 1.9), .45 + k * .095, 1.004) for k in range(11)]
    for a, c in zip(w0, w0[1:]):
        q.weld(a, c, .0055)
    for k in (1, 4, 7):
        m_ = (w0[k] + w0[k + 1]) / 2
        nn = (m_ - C).normalized()
        sd = nn.cross((w0[k + 1] - w0[k]).normalized())
        q.tube([m_ + sd * .024 - nn * .004, m_ + sd * .022 + nn * .005, m_ - sd * .022 + nn * .005, m_ - sd * .024 - nn * .004], .0042, CHROME, 0, n=6, fil=.004)
    # piggkam av sågklingor och spik
    for k in range(10):
        a = -.3 + k * .16
        d = V((0, math.cos(a), math.sin(a)))
        o = C + V((0, d.y * R * 1.05, d.z * R * 1.11))
        h = .05 + .026 * math.sin((k + .5) / 10 * math.pi)
        q.lathe([(.017, -.004), (.017, .003), (.0095, .006), (.007, h * .55), (0, h)], o, d + V((.06 * math.sin(k * 7), 0, 0)), 10, CHROME)
        q.ring_weld(o, d, .016, .005)
    q.text("5", C + V((0, -.035, .178)), (1, 0, 0), (0, 1, 0), .13, WHITE, 0, .018)


if __name__ == "__main__":
    K.main("driver", None, 6 if "utkast" in sys.argv else 20)
