"""Valbara moduler: mittendelar (seat_*), bakdelar (rear_*) och extra däck. Körs av tools/build_mods.sh.

Samma mått, ytor och vertexfärger som tools/build_karts.py. Mittendelarna har samma origo som "core",
bakdelarna har origo mitt i sina rutor (scripts/car/parts.gd), +z är bakåt.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_karts as K
from kartlib import *

K.PARTS.clear()
part = K.part
TAU = math.tau


def net(q, a, c, d, e, nu, nv, r=.003, m=STEEL, p=.3):
    """Hönsnät i fyrhörningen a-c-d-e (a->c är u, a->e är v)."""
    P = lambda u, v: V(a).lerp(V(c), u).lerp(V(e).lerp(V(d), u), v)
    for i in range(nu):
        for j in range(nv):
            x0, x1, y0, y1 = i / nu, (i + 1) / nu, j / nv, (j + 1) / nv
            if (i + j) % 2:
                q.tube([P(x0, y0), P(x1, y1)], r, m, p, n=3, fil=0)
            else:
                q.tube([P(x1, y0), P(x0, y1)], r, m, p, n=3, fil=0)


# ---------------------------------------------------------------- mittendelar

@part
def seat_tub(q):
    """Badkar i gjutjärn med dusch."""
    for f in (K.c_frame, K.c_floor, K.c_radiator, K.c_motor, K.c_tail):
        f(q)
    zc, L, W = -.25, .6, .5

    def ring(t, k):
        x, z = math.cos(t), math.sin(t)
        e = .72
        return V((math.copysign(abs(x) ** e, x) * W * k, 0, zc + math.copysign(abs(z) ** e, z) * L * k))

    def top(z):
        s = max(0.0, min(1.0, (z - zc) / L))
        return .27 + .13 * s * s

    def f(u, v):
        t = u * TAU
        if v < .7:
            s = v / .7
            o = ring(t, 1 - .2 * s ** 1.6)
            o.y = top(ring(t, 1).z) * (1 - s) - .09 * s
        else:
            s = (v - .7) / .3
            o = ring(t, .8 * (1 - s * .995))
            o.y = -.09 - .045 * math.sin(s * math.pi / 2)
        return o
    q.grid(f, 44, 14, .022, WHITE, .95)
    rim = []
    for i in range(44):
        o = ring(i * TAU / 44, 1.03)
        rim.append(V((o.x, top(o.z) + .004, o.z)))
    q.tube(rim, .027, WHITE, .95, n=10, fil=0, loop=True)
    for s in (-1, 1):  # lejonfötter och spännband som håller karet på ramen
        for z in (-.62, .12):
            q.tube([(s * .36, -.06, z), (s * .47, -.09, z), (s * .5, -.16, z * 1.03)], .03, BRASS, .1, n=10, fil=.05)
            q.ball((s * .505, -.165, z * 1.03), (.045, .03, .055), BRASS, .1, 12, 7)
        q.box((s * .53, .05, -.25), (.02, .42, .07), (0, 0, s * .16), m=SHEET, p=.5)
        for y in (-.1, .02, .16):
            q.bolt((s * (.525 + y * .16), y, -.25), (s, 0, 0), .011)
    # kranar längst fram
    q.cyl((0, .29, -.84), (0, .4, -.84), .022, m=CHROME, n=16)
    q.tube([(0, .38, -.84), (0, .43, -.78), (0, .37, -.7)], .02, CHROME, 0, n=12, fil=.05)
    for s in (-1, 1):
        q.tube([(0, .33, -.84), (s * .11, .33, -.84), (s * .11, .37, -.84)], .014, CHROME, 0, n=10, fil=.03)
        for k in range(2):
            a = V((math.cos(k * math.pi / 2), 0, math.sin(k * math.pi / 2))) * .042
            q.cyl(V((s * .11, .385, -.84)) - a, V((s * .11, .385, -.84)) + a, .009, m=CHROME, n=8)
        q.ball((s * .11, .395, -.84), (.016, .012, .016), RED if s < 0 else STEEL, 0, 10, 6)
    # duschen är störtbåge
    q.tube([(-.3, -.15, .34), (-.3, .62, .36), (0, .8, .36), (.3, .62, .36), (.3, -.15, .34)], .026, CHROME, .6, n=14, fil=.16)
    q.tube([(0, .78, .36), (0, 1.14, .36), (0, 1.2, .2), (0, 1.17, .04)], .018, CHROME, .3, n=12, fil=.09)
    q.lathe([(.016, .03), (.03, .02), (.085, -.01), (.09, -.022), (.08, -.028), (0, -.028)], (0, 1.15, .03), (0, 1, -.15), 24, CHROME)
    for i in range(5):  # rostiga kedjor runt karet
        pass
    q.chain([(-.52, .16, -.5), (-.5, .05, -.25), (-.53, .2, .05)], .05, .0075)
    q.chain([(.52, .16, -.5), (.5, .05, -.25), (.53, .2, .05)], .05, .0075)
    # badankan
    q.ball((.3, .345, -.66), (.055, .042, .065), STRAP, 0, 16, 9)
    q.ball((.3, .405, -.695), (.033, .033, .033), STRAP, 0, 14, 8)
    q.lathe([(.014, 0), (.008, .014), (0, .022)], (.3, .4, -.724), (0, -.1, -1), 8, RED)
    q.text("5", (.507, .1, -.02), (0, 0, -1), (-.2, 1, 0), .17, IRON, 0, .003)
    K.c_seat(q)


@part
def seat_cage(q):
    """Burlåda: rör och hönsnät runt föraren."""
    for f in (K.c_frame, K.c_floor, K.c_sides, K.c_nose, K.c_radiator, K.c_dash, K.c_seat, K.c_motor, K.c_tail):
        f(q)
    F, B = -.4, .36
    top = 1.02
    for s in (-1, 1):
        q.tube([(s * .56, -.1, F - .12), (s * .55, .32, F - .08), (s * .4, top, F + .12), (s * .4, top, B - .04), (s * .55, .32, B + .04), (s * .56, -.15, B + .04)], .027, STEEL, 1, n=12, fil=.09)
        q.tube([(s * .55, .3, F - .08), (s * .55, .3, B + .04)], .02, STEEL, .9, n=10, fil=0)
        q.tube([(s * .475, .68, F + .03), (s * .475, .68, B)], .016, STEEL, .9, n=8, fil=0)
        q.tube([(s * .4, top, 0), (s * .55, .31, 0)], .016, STEEL, .9, n=8, fil=0)
        net(q, (s * .55, .31, F - .06), (s * .55, .31, B + .03), (s * .405, top - .01, B - .04), (s * .405, top - .01, F + .12), 14, 12)
        for z in (F - .08, B + .04):
            q.ring_weld((s * .55, .3, z), (0, 1, 0), .028)
        for z in (F - .1, B + .04):
            q.box((s * .565, -.06, z), (.03, .13, .1), m=SHEET, p=.5)
            for y in (-.095, -.03):
                q.bolt((s * .581, y, z), (s, 0, 0), .011)
        q.tube([(s * .4, top, B - .04), (s * .44, -.05, .8)], .02, STEEL, .9, n=10, fil=0)
    for z in (F + .12, 0, B - .04):
        q.tube([(-.4, top, z), (.4, top, z)], .022, STEEL, 1, n=10, fil=0)
    net(q, (-.4, top, F + .12), (.4, top, F + .12), (.4, top, B - .04), (-.4, top, B - .04), 12, 9)
    net(q, (-.5, .3, B + .03), (.5, .3, B + .03), (.4, top, B - .03), (-.4, top, B - .03), 14, 12)
    for k, y in enumerate((.42, .55)):  # galler framför bröstet, man ser över det
        w = .53 - k * .02
        q.tube([(-w, y, F - .06 + k * .04), (w, y, F - .06 + k * .04)], .012, STEEL, .6, n=8, fil=0)
    for x in (-.3, .3):
        q.tube([(x * 1.2, .3, F - .08), (x, top, F + .12)], .012, STEEL, .6, n=8, fil=0)
    # takplåt och spikar så att ingen kan hänga sig fast
    q.box((.14, top + .018, .03), (.44, .008, .34), (0, .12, 0), m=SHEET, p=1, bev=.002, cuts=3, dent=.004)
    q.rivets((-.04, top + .022, -.1), (.33, top + .022, -.14), 6, (0, 1, 0))
    for i in range(7):
        for s in (-1, 1):
            z = F + .14 + i * .085
            q.lathe([(.011, 0), (.005, .05), (0, .09)], (s * .41, top + .01, z), (s * .8, .7, .1 * math.sin(i * 3)), 7, CHROME)
    q.text("5", (.14, top + .024, .03), (1, 0, -.12), (-.12, 0, -1), .2, WHITE, 0, .003)


@part
def seat_racer(q):
    """Låg racerkropp av hamrad plåt, vindruta och nackstöd."""
    for f in (K.c_frame, K.c_floor, K.c_motor, K.c_tail, K.c_seat):
        f(q)

    def hood(u, v):  # v: nos -> sittbrunn
        t = (u - .5) * 2
        w = .36 + .2 * math.sin(min(1, v * 1.1) * math.pi / 2)
        h = .1 + .27 * math.sin(v * math.pi / 2) ** .9
        a = t * math.pi / 2
        return (math.sin(a) * w, -.14 + (abs(math.cos(a)) ** .6) * h * (1.0 if True else 0) + .035, -.9 + v * .58)
    q.grid(hood, 26, 12, .01, SHEET, 1)
    for s in (-1, 1):
        def side(u, v, s=s):  # u framåt -> bakåt, v nere -> uppe
            z = -.34 + u * .84
            b = .56 + .05 * math.sin(u * math.pi) * math.sin(v * math.pi)
            y = -.15 + v * (.38 - .1 * math.sin(min(1, u * 1.35) * math.pi) + .03 * u)
            return (s * (b - .07 * v * v), y, z)
        q.grid(side, 18, 7, .01, SHEET, 1)
        q.tube([side(k / 14, 1.0) for k in range(15)], .014, LEATHER, 0, n=8, fil=0)
        q.rivets(V(side(.05, .12)) + V((s * .006, 0, 0)), V(side(.95, .12)) + V((s * .006, 0, 0)), 16, (s, 0, 0), .006)
        # sidopipor med värmesköld
        q.tube([(s * .2, .02, .5), (s * .5, -.02, .46), (s * .635, -.06, .3), (s * .64, -.06, -.28)], .03, BURNT, 0, n=14, fil=.1)
        q.lathe([(.03, 0), (.04, .012), (.04, .2), (.032, .212), (.026, .2), (.026, .02)], (s * .64, -.06, -.28), (0, 0, -1), 18, CHROME)
        q.grid(lambda u, v, s=s: (s * (.64 + .042 * math.cos((v - .5) * 2.4)), -.06 + .042 * math.sin((v - .5) * 2.4), -.16 + u * .4), 8, 5, .004, CHROME, .2)
        for z in (-.1, .18):
            q.bolt((s * .683, -.06, z), (s, 0, 0), .009)
        q.text("5", V(side(.42, .5)) + V((s * .012, 0, 0)), (0, 0, -s), (-s * .1, 1, 0), .2, WHITE, 0, .003)
        for k in range(5):  # gälar
            q.box((s * (.33 - .012 * k), .175 + .008 * k, -.64 + k * .05), (.12, .008, .03), (.5, 0, s * -.55), m=SHEET, p=1, bev=.002)
        q.tube([(s * .3, .2, -.42), (s * .36, .15, -.42)], .008, LEATHER, 0, n=6, fil=0)
    # nosintag
    o = [(math.cos(i * TAU / 30) * .34, -.035 + math.sin(i * TAU / 30) * .095, -.9) for i in range(30)]
    q.tube(o, .02, CHROME, .2, n=10, fil=0, loop=True)
    q.box((0, -.035, -.86), (.6, .16, .03), m=IRON, p=0)
    for i in range(15):
        x = -.29 + i * .0415
        h = .085 * math.sqrt(max(.05, 1 - (x / .34) ** 2))
        q.tube([(x, -.035 - h, -.895), (x, -.035 + h, -.895)], .004, CHROME, 0, n=5, fil=0)
    q.tube([(-.52, -.12, -.84), (.52, -.12, -.84)], .022, STEEL, .6, square=True, fil=0)
    # låg vindruta
    scr = lambda u, v: (math.sin((u - .5) * 2.3) * (.36 - .03 * v), .25 + v * .15, -.2 - math.cos((u - .5) * 2.3) * .17 + v * .06)
    q.grid(scr, 16, 3, .005, PLASTIC, 0)
    q.tube([scr(k / 16, 1) for k in range(17)], .009, CHROME, 0, n=8, fil=0)
    for k in range(7):
        q.bolt(scr(.1 + k * .8 / 6, .06), (math.sin((k / 6 - .5) * 2), 0, -1), .007)
    # nackstöd som löper ut i en fena
    def hump(u, v):
        t = (u - .5) * math.pi
        k = 1 - v
        return (math.sin(t) * (.17 * (.25 + .75 * k)), .2 + abs(math.cos(t)) ** .7 * (.44 * (k ** .6) + .1), .3 + v * .46)
    q.grid(hump, 14, 10, .01, SHEET, 1)
    q.box((0, .5, .285), (.24, .2, .05), m=LEATHER, p=0, bev=.02, seg=3)
    q.tube([(-.2, .05, .33), (-.17, .68, .33), (0, .74, .33), (.17, .68, .33), (.2, .05, .33)], .02, STEEL, .8, n=12, fil=.1)
    K.c_dash(q)


@part
def seat_cart(q):
    """Kundvagn. Lätt, billig, inget skydd alls."""
    for f in (K.c_frame, K.c_motor, K.c_tail, K.c_seat, K.c_radiator):
        f(q)
    q.box((0, -.135, -.25), (.98, .018, 1.1), m=WOOD, p=.8, bev=.003, cuts=3, dent=.002)
    y0, y1 = -.08, .44
    zf, zb = -.82, .38

    def P(a, k):  # a 0..4 runt korgen, k höjd 0..1
        w = .42 + .14 * k
        f, b_ = zf + .05 * (1 - k), zb - .05 * (1 - k)
        c = [(-w, f), (w, f), (w * .96, b_), (-w * .96, b_)]
        i = int(a) % 4
        t = a - int(a)
        x = c[i][0] * (1 - t) + c[(i + 1) % 4][0] * t
        z = c[i][1] * (1 - t) + c[(i + 1) % 4][1] * t
        return V((x, y0 + (y1 - y0) * k + (.05 * (z - zf) / (zb - zf)) * k, z))
    for j in range(9):
        k = j / 8
        q.tube([P(i, k) for i in range(4)], .0125 if j == 8 else (.008 if j in (0, 4) else .0045), CHROME, .5, n=8 if j == 8 else 5, fil=0, loop=True)
    for i, n in enumerate((16, 19, 15, 19)):
        for h in range(n):
            a = i + h / n
            q.tube([P(a, 0), P(a, 1)], .0045 if h else .01, CHROME, .5, n=5 if h else 8, fil=0)
    for s in (-1, 1):  # handtagets armar och hjul som aldrig går rakt
        q.tube([P(2 if s > 0 else 3, .5), P(2 if s > 0 else 3, 1.0), V((s * .5, .66, .5))], .016, CHROME, .5, n=10, fil=.08)
        q.tube([(s * .42, -.05, -.78), (s * .44, -.17, -.8)], .014, STEEL, .3, n=8, fil=0)
        q.lathe([(.05, -.014), (.056, 0), (.05, .014), (.02, .016), (.02, -.016)], (s * .445, -.185, -.79), (1, 0, .35 * s), 20, RUBBER, closed=True)
        q.chain([P(1.5 if s > 0 else 3.5, .95), (s * .6, .12, -.2), P(1.15 if s > 0 else 3.85, .9)], .045, .006)
    q.cyl((-.52, .66, .5), (.52, .66, .5), .017, m=CHROME, n=14)
    q.cyl((-.4, .66, .5), (.4, .66, .5), .025, m=RED, p=.5, n=16)
    q.text("BLOCK FIVE", (0, .687, .5), (1, 0, 0), (0, 0, -1), .035, WHITE, 0, .003)
    q.box((.34, .68, .47), (.09, .07, .07), m=PLASTIC, p=.2, bev=.012, seg=2)  # myntlås
    q.chain([(.34, .65, .45), (.38, .5, .43), (.43, .58, .42)], .03, .004)
    # reklamskylt i fronten, plåt längs sidorna
    q.box((0, .2, zf - .035), (.66, .25, .01), (-.06, 0, 0), m=SHEET, p=1, bev=.003, cuts=3, dent=.004)
    q.text("NO BRAKES", (0, .2, zf - .048), (-1, 0, 0), (0, 1, -.06), .11, WHITE, 0, .003)
    for x in (-.28, .28):
        for y in (.1, .3):
            q.bolt((x, y, zf - .045), (0, 0, -1), .012)
    K.c_dash(q)
    q.tube([(-.36, -.15, .34), (-.3, .62, .36), (.3, .62, .36), (.36, -.15, .34)], .022, STEEL, .9, n=12, fil=.14)


# ---------------------------------------------------------------- bakdelar (origo 1,26 m bakom mitten, 0,21 m upp)

def mount(q, w=.4, z1=.12):
    """Fästet mot ramen."""
    for s in (-1, 1):
        q.tube([(s * w, -.17, -.3), (s * w, -.17, z1)], .027, STEEL, .5, square=True, fil=0)
        q.box((s * w, -.17, -.2), (.09, .09, .012), m=SHEET, p=.5)
        for d in (-.03, .03):
            q.bolt((s * w + d, -.14, -.19), (0, 0, 1), .009)


def lights(q, y, z, w=.5):
    for s in (-1, 1):
        q.lathe([(.05, 0), (.054, .012), (.046, .02)], (s * w, y, z), (0, 0, 1), 20, CHROME)
        q.lathe([(.046, .012), (.035, .03), (0, .036)], (s * w, y, z), (0, 0, 1), 20, RED)


@part
def rear_bare(q):
    """Avskalad: en stötfångare, en dragkrok, en reservdunk."""
    mount(q, .36, .02)
    q.tube([(-.6, -.1, -.14), (-.56, -.1, .05), (.56, -.1, .05), (.6, -.1, -.14)], .03, STEEL, 1, n=14, fil=.12)
    q.tube([(-.3, -.1, .05), (-.24, .1, .03), (.24, .1, .03), (.3, -.1, .05)], .022, STEEL, 1, n=12, fil=.08)
    for s in (-1, 1):
        q.ring_weld((s * .3, -.09, .05), (0, 1, 0), .025)
        q.grid(lambda u, v, s=s: (s * .5 + (u - .5) * .17, -.13 - v * .17, .06 + .03 * v * v), 2, 5, .008, RUBBER, 0)  # stänkskydd
    lights(q, -.02, .035, .4)
    q.tube([(0, -.1, .06), (0, -.12, .15), (.03, -.19, .17), (.06, -.14, .15)], .013, CHROME, 0, n=10, fil=.04)
    q.chain([(-.18, -.08, .08), (-.08, -.2, .1), (.0, -.11, .09)], .04, .006)


@part
def rear_twin(q):
    """Två gräsklipparmotorer på en plåtbricka."""
    mount(q, .34)
    q.box((0, -.165, -.0), (1.06, .02, .36), m=SHEET, p=.7, bev=.004, cuts=3, dent=.002)
    for s in (-1, 1):
        x = s * .22
        K.engine(q, (x, -.05, 0), .9, False)
        q.lathe([(0, .245), (.05, .245), (.085, .235), (.125, .205), (.135, .17), (.128, .165)], (x, -.05, 0), (0, 1, 0), 28, RED, .8, wear=.2)
        for i in range(14):
            t = i * TAU / 14
            q.box((x + math.cos(t) * .078, .191, math.sin(t) * .078), (.045, .006, .01), (0, -t, 0), m=IRON, p=0, bev=0)
        q.cyl((x, .19, 0), (x, .21, 0), .035, m=PLASTIC, n=16)
        q.tube([(x + s * .08, .18, .08), (x + s * .12, .2, .12), (x + s * .14, .14, .17)], .006, RUBBER, 0, n=6, fil=.03)  # startsnöre
        for k in (0, 1):  # avgasrör, korta och elaka
            a = x + s * (.1 + k * .07)
            q.tube([(x + s * .06, .0, .08 - k * .04), (a + s * .06, -.02, .15), (a + s * .1, .1, .23), (a + s * .12, .28, .29)], .023, BURNT, 0, n=14, fil=.07)
            q.lathe([(.023, 0), (.03, .012), (.03, .055), (.023, .055), (.021, .01)], (a + s * .119, .262, .283), (s * .1, .95, .3), 16, CHROME)
        q.box((s * .46, -.08, -.03), (.13, .15, .2), m=RED, p=.7, bev=.02, seg=2)  # dunk
        q.cyl((s * .46, 0, -.06), (s * .46, .03, -.06), .022, m=PLASTIC, n=14)
        q.tube([(s * .46, .02, -.06), (s * .38, .08, -.05), (x + s * .1, .05, -.06)], .008, RUBBER, 0, n=6, fil=.05)
    q.chain([(-.22, -.1, -.17), (0, -.12, -.17), (.22, -.1, -.17)], .03, .005, IRON)
    q.tube([(-.53, -.16, .17), (-.53, -.02, .2), (.53, -.02, .2), (.53, -.16, .17)], .018, STEEL, 1, n=10, fil=.05)
    lights(q, -.1, .185, .0)


@part
def rear_v8(q):
    """Bilmotor med kompressor. Väger mer än föraren."""
    mount(q, .4, .24)
    q.box((0, -.05, .0), (.3, .24, .44), m=IRON, p=.1, bev=.02, seg=2)
    q.box((0, -.18, .0), (.26, .06, .4), m=STEEL, p=.1, bev=.02, seg=2)
    for s in (-1, 1):
        a = V((s * .68, .73, 0))
        c = V((s * .13, .06, .0))
        ang = -s * .75
        q.box(c + a * .03, (.17, .15, .44), (0, 0, ang), m=IRON, p=.1, bev=.01)
        q.box(c + a * .125, (.15, .07, .42), (0, 0, ang), m=CHROME, p=.15, bev=.025, seg=3)  # ventilkåpor
        for k in range(4):
            z = -.155 + k * .104
            q.bolt(c + a * .16 + V((0, 0, z)), a, .01)
            b0 = c + a * .03 + V((s * .08, -.05, z))
            zz = z * 1.25 + .05
            q.tube([b0, b0 + V((s * .1, -.03, 0)), V((s * .44, .1, zz)), V((s * .53, .34 + k * .02, zz + .05))], .026, BURNT, 0, n=14, fil=.08)
            q.lathe([(.026, 0), (.033, .01), (.033, .06), (.026, .06), (.024, .01)], (s * .526, .32 + k * .02, zz + .046), (s * .3, .93, .18), 16, CHROME)
            q.tube([c + a * .1 + V((s * -.05, .03, z)), V((s * .06, .17, z * .6)), V((0, .13, .2))], .006, RED, 0, n=5, fil=.05)
    q.box((0, .2, -.01), (.2, .13, .34), m=STEEL, p=.1, bev=.02, seg=2)  # kompressor
    for i in range(8):
        q.box((0, .2, -.15 + i * .04), (.216, .12, .012), m=STEEL, p=0, bev=.003)
    q.box((0, .3, -.02), (.19, .07, .26), m=SHEET, p=1, bev=.015, seg=2)
    q.grid(lambda u, v: ((u - .5) * (.24 + .05 * v), .34 + .12 * math.sin(u * math.pi) ** .5 * (.5 + .5 * v) + 0, .1 - v * .28), 12, 6, .008, SHEET, 1)  # luftintag
    for s in (-1, 1):
        q.box((s * .05, .36, -.17), (.085, .07, .006), (.3, 0, 0), m=BRASS, p=0, bev=0)
    for (x, y, r) in ((0, .2, .07), (0, -.07, .08), (-.13, .06, .045), (.13, .04, .05)):  # remskivor
        q.cyl((x, y, .22), (x, y, .255), r, m=CHROME, n=26)
        q.cyl((x, y, .255), (x, y, .265), r * .4, m=IRON, n=14)
    for s in (-1, 1):
        q.tube([(s * .072, .2, .24), (s * .082, -.07, .24)], .008, RUBBER, 0, n=4, fil=0, square=True)
    q.tube([(.13, .1, .24), (.02, -.15, .24)], .006, RUBBER, 0, n=4, fil=0, square=True)
    for i in range(5):  # fläkt
        t = i * TAU / 5
        q.box((math.cos(t) * .075, -.07 + math.sin(t) * .075, .285), (.1, .045, .006), (.0, .35, t), m=STEEL, p=.2, bev=.002)
    q.tube([(-.56, -.17, .2), (-.5, -.17, .34), (.5, -.17, .34), (.56, -.17, .2)], .028, STEEL, 1, n=12, fil=.08)
    lights(q, -.14, .335, .36)


@part
def rear_wing(q):
    """Stor vinge i två plan. Origo 0,42 m upp."""
    for s in (-1, 1):
        q.tube([(s * .36, -.38, -.3), (s * .36, -.38, .12)], .027, STEEL, .5, square=True, fil=0)
        q.plate([(-.2, -.38), (.14, -.38), (.2, .0), (.17, .42), (-.03, .4), (-.06, .0)], [(0, -.24, .05), (.05, -.06, .045), (.07, .12, .04), (.07, .27, .03)], (s * .36, 0, 0), (0, 0, 1), (0, 1, 0), .014, SHEET, .8, fil=.03)
        for z, y in ((-.14, -.34), (.1, -.34), (.02, .36), (.12, .36)):
            q.bolt((s * .368, y, z), (s, 0, 0), .011)
        q.tube([(s * .36, .36, .0), (s * .12, -.34, -.1)], .01, STEEL, 0, n=8, fil=0)
        # ändplattor
        q.plate([(-.24, .2), (.3, .26), (.36, .66), (.24, .7), (-.2, .54)], [(.22, .6, .025), (.12, .58, .018)], (s * .86, 0, 0), (0, 0, 1), (0, 1, 0), .014, SHEET, 1, fil=.04)
        q.text("5", (s * .87, .42, .05), (0, 0, -s), (0, 1, 0), .2, WHITE, 0, .003)
        for z, y in ((-.12, .4), (.08, .42), (.24, .56)):
            q.bolt((s * .867, y, z), (s, 0, 0), .011)

    def wing(ch, y0, z0, k):
        def f(u, v):
            z = (v - .5) * ch
            bow = .02 * math.cos((u - .5) * math.pi)
            return ((u - .5) * 1.72, y0 - .05 * math.sin(v * math.pi) + math.sin(k) * z - bow, z0 + math.cos(k) * z)
        return f
    q.grid(wing(.4, .42, .02, .22), 14, 9, .024, WOOD, 1)
    q.grid(wing(.19, .57, .22, .62), 14, 6, .016, SHEET, 1)
    for i in range(9):
        q.bolt(V(wing(.4, .42, .02, .22)(.06 + i * .11, .1)) + V((0, .014, 0)), (0, 1, 0), .009)
    q.box((0, .36, -.18), (1.7, .02, .02), m=HAZARD, p=0)
    for x in (-.12, .12):
        q.tube([(x, .4, .1), (x, .54, .2)], .01, STEEL, 0, n=6, fil=0)
    q.tube([(-.36, -.38, .1), (.36, -.38, .1)], .026, STEEL, .7, square=True, fil=0)
    lights(q, -.34, .12, .2)


@part
def rear_spikes(q):
    """Igelkottsrumpa: den som griper bakifrån ångrar sig."""
    mount(q, .4, .06)
    q.box((0, -.08, .02), (1.3, .17, .075), m=WOOD, p=1, bev=.008, cuts=4, dent=.003)
    q.box((0, .11, .0), (1.1, .14, .06), (-.15, 0, 0), m=WOOD, p=1, bev=.008, cuts=4, dent=.003)
    for s in (-1, 1):
        q.box((s * .4, .02, .05), (.1, .36, .014), m=SHEET, p=.5)
        for y in (-.11, -.04, .08, .15):
            q.bolt((s * .4, y, .06), (0, 0, 1), .012)
        q.tube([(s * .4, .15, .0), (s * .4, -.1, -.3)], .02, STEEL, .5, n=10, fil=0)
        K.blade_disc(q, (s * .56, .03, .14), .16, axis=(s * .35, 1, .2))
        q.cyl((s * .55, -.03, .12), (s * .565, .05, .15), .018, m=IRON)
    for r, (y, n, w, up) in enumerate(((-.09, 12, 1.2, -.02), (.0, 9, .9, .08), (.13, 10, 1.0, .2))):
        for i in range(n):
            x = -w / 2 + w * i / (n - 1)
            L = .24 + .1 * ((i * 7 + r * 3) % 5) / 5
            e = V((x * 1.12, y + up * .8 + .02 * math.sin(i * 5), .06 + L))
            q.tube([(x, y, -.03), (x, y, .07), e], .0125, IRON, 0, n=7, fil=.02, wob=.12)
            q.lathe([(.0125, 0), (.004, .07), (0, .085)], e, (e - V((x, y, .05))), 7, CHROME)
    P = [V((-.62 + 1.24 * i / 90, .2 + math.sin(i * .62) * .035, .01 + math.cos(i * .62) * .05)) for i in range(91)]  # taggtråd
    q.tube(P, .0035, STEEL, 0, n=4, fil=0)
    for i in range(3, 90, 6):
        for d in ((.02, .02, 0), (-.015, .02, .015)):
            q.tube([P[i] - V(d), P[i] + V(d)], .0025, STEEL, 0, n=4, fil=0)
    for x in (-.3, 0, .28):  # kedjor som släpar
        q.chain([(x, -.14, .05), (x + .02, -.24, .12), (x - .02, -.3, .3)], .045, .007)
    lights(q, .02, .065, .24)


# ---------------------------------------------------------------- däck

@part
def wheel_stud(q):
    """Dubbdäck med grova klackar."""
    K.tyre(q, .275, .26, .15, .014)
    K.rimdish(q, .15, .26, .4, 5, IRON, .7)
    n = 18
    for i in range(n):
        for k, x in enumerate((-.095, -.033, .033, .095)):
            t = (i + (.5 if k % 2 else 0)) * TAU / n
            o = V((x, math.cos(t) * .284, math.sin(t) * .284))
            q.box(o, (.05, .034, .05), (t, 0, .12 * (1 if k % 2 else -1)), m=RUBBER, p=0, bev=.005)
            if (i + k) % 2:
                d = V((0, math.cos(t), math.sin(t)))
                q.lathe([(.009, 0), (.007, .01), (0, .03)], o + d * .015, d, 6, CHROME)
    for s in (0, math.pi):
        q.text("KILLER", None, (0, 0, -1), (0, 1, 0), .05, WHITE, th=.004, around=((.143, 0, 0), .21, math.pi / 2 + s))


@part
def wheel_wood(q):
    """Vagnshjul: trä, järnskoning, kilar."""
    h = .045
    q.lathe([(.385, -h), (.42, -h), (.42, h), (.385, h)], (0, 0, 0), (1, 0, 0), 48, IRON, .1, closed=True, wear=.3)
    for i in range(6):  # lötar i sex bitar
        a0, a1 = i * TAU / 6 + .012, (i + 1) * TAU / 6 - .012
        def f(u, v, a0=a0, a1=a1):
            a = a0 + (a1 - a0) * u
            x, r = [(-.04, .325), (.04, .325), (.042, .386), (-.042, .386), (-.04, .325)][round(v * 4)]
            return (x, math.cos(a) * r, math.sin(a) * r)
        q.grid(f, 9, 4, 0, WOOD, .25)
        q.box((.043, math.cos(a0 - .012) * .355, math.sin(a0 - .012) * .355), (.006, .06, .08), (a0, 0, 0), m=SHEET, p=.4, bev=.002)
        for d in (-.07, .05):
            q.bolt((.045, math.cos(a0 + d) * .355, math.sin(a0 + d) * .355), (1, 0, 0), .009)
    for i in range(12):
        a = (i + .5) * TAU / 12
        d = V((0, math.cos(a), math.sin(a)))
        q.lathe([(.019, 0), (.027, .05), (.02, .2), (.024, .26)], d * .07, d, 9, WOOD, .2)
    q.lathe([(0, -.1), (.05, -.1), (.062, -.07), (.088, -.04), (.09, .04), (.066, .09), (.055, .15), (.03, .155), (0, .155)], (0, 0, 0), (1, 0, 0), 22, WOOD, .5)
    for x, r in ((-.07, .066), (.07, .078), (.14, .06)):
        q.lathe([(r, -.012), (r + .006, -.01), (r + .006, .01), (r, .012)], (x, 0, 0), (1, 0, 0), 24, IRON, .2)
    q.cyl((.15, 0, 0), (.185, 0, 0), .028, m=IRON, n=6)
    for i in range(14):  # järnklackar som biter i asfalten
        a = i * TAU / 14
        q.box((0, math.cos(a) * .421, math.sin(a) * .421), (.088, .012, .03), (a, 0, 0), m=IRON, p=0, bev=.003)


if __name__ == "__main__":
    g = sys.argv[sys.argv.index("--") + 1]  # seat, rear eller wheel: en fil per grupp så att de går att bygga samtidigt
    K.main("mods_" + g, [n for n in K.PARTS if n.startswith(g)], 6 if "utkast" in sys.argv else 20)
