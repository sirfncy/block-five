"""Det som står på vägen: bomb (sprängfat) och ramp. Körs av tools/build_mods.sh.

Origo ligger på marken. Rampen stiger framåt (-z) från z = 0. Måtten RAMP måste vara samma som i scripts/race/hazards.gd.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_karts as K
from kartlib import *

K.PARTS.clear()
part = K.part
TAU = math.tau
W, L, H = 3.2, 3.6, .95  # RAMP


@part
def bomb(q):
    R, T = .29, .88
    pr = [(0, .03), (R - .03, .03), (R - .012, .0), (R + .008, .004), (R + .01, .022), (R - .004, .034)]
    for y in (.3, .58):  # rullsickar
        pr += [(R, y - .03), (R + .014, y - .012), (R + .014, y + .012), (R, y + .03)]
    pr += [(R - .004, T - .034), (R + .01, T - .022), (R + .008, T - .004), (R - .012, T), (R - .03, T - .03), (0, T - .034)]
    q.lathe(pr, (0, 0, 0), (0, 1, 0), 40, SHEET, 1, wear=.1)
    for y in (.165, .715):  # varningsband
        q.lathe([(R + .001, y - .05), (R + .004, y - .048), (R + .004, y + .048), (R + .001, y + .05)], (0, 0, 0), (0, 1, 0), 40, HAZARD)
    for s in (-1, 1):  # text åt båda håll, bokstav för bokstav runt fatet
        for k, ch in enumerate("BOOM"):
            a = (k - 1.5) * .36 + (0 if s > 0 else math.pi)
            n = V((math.sin(a), 0, math.cos(a)))
            q.text(ch, V((0, .44, 0)) + n * (R + .004), (n.z, 0, -n.x), (0, 1, 0), .17, WHITE, 0, .02)
    q.cyl((.15, T - .035, .06), (.15, T - .008, .06), .035, m=BRASS, n=8)
    q.cyl((-.14, T - .035, -.08), (-.14, T - .012, -.08), .022, m=STEEL, n=8)
    # tre dynamitrör, fasttejpade på locket, med stubin
    for k in range(3):
        a = k * TAU / 3
        c = V((math.cos(a) * .042, T - .03, math.sin(a) * .042 - .02))
        q.cyl(c, c + V((0, .2, 0)), .036, m=RED, p=0, n=14, bev=.006)
        q.tube([c + V((0, .2, 0)), c + V((0, .25, 0)), V((.02, T + .25, .0)), V((.06, T + .2, .09)), V((.15, T, .06))], .005, WHITE, 0, n=5, fil=.03)
    q.lathe([(.077, -.02), (.082, -.018), (.082, .018), (.077, .02)], (0, T + .08, -.02), (0, 1, 0), 18, PLASTIC)
    # bränslerör och hopsvetsad handtagsbygel
    q.tube([(-.2, T - .03, .1), (-.2, T + .05, .1), (.0, T + .06, .21), (.2, T + .05, .1), (.2, T - .03, .1)], .011, STEEL, .3, n=8, fil=.04)
    q.box((R + .012, .44, 0), (.02, .1, .14), m=PLASTIC, bev=.006)  # blinkande mottagare
    q.tube([(R + .01, .49, .03), (R + .03, .62, .05), (R - .02, T + .02, .03), (.06, T + .05, 0)], .006, RED, 0, n=5, fil=.05)


@part
def ramp(q):
    ang = math.atan2(H, L)
    S = math.hypot(H, L)
    up, fw = V((0, math.cos(ang), math.sin(ang))), V((0, math.sin(ang), -math.cos(ang)))

    def at(x, d, h=0.0):  # d = meter upp längs rampen, h = höjd över ytan
        return V((x, 0, 0)) + fw * d + up * h
    n = 15  # plankor tvärs över, olika långa och lite sneda
    step = S / n
    for i in range(n):
        d = (i + .5) * step
        t = .045
        w = W + .16 * math.sin(i * 7.3)
        q.box(at(.04 * math.sin(i * 3.1), d, -t / 2 - .006), (w, t, step - .012), (-0 + ang, .012 * math.sin(i * 5.7), 0), m=WOOD, p=.45, bev=.006, cuts=5, dent=.0025)
        for s in (-1, 0, 1):
            for z in (-.05, .05):
                q.bolt(at(s * (W / 2 - .22), d + z, -.004), up, .012)
    q.box(at(0, .05, -.004), (W + .04, .012, .22), (ang, 0, 0), m=SHEET, p=.3, bev=.003)  # plåtläpp
    q.box(at(0, S - .03, -.03), (W + .1, .1, .07), (ang, 0, 0), m=HAZARD, p=0)
    for s in (-1, 0, 1):  # reglar
        x = s * (W / 2 - .22)
        q.box(at(x, S * .53, -.125), (.1, .15, S * .9), (ang, 0, 0), m=WOOD, p=.2, bev=.008, cuts=4, dent=.003)
        for d in (1.55, 2.6):
            y = at(x, d, -.19).y
            if y > .08:
                q.box((x, y / 2, at(x, d).z), (.09, y, .09), m=WOOD, p=.2, bev=.006)
    # bakkanten vilar på däckstaplar och ett fat
    for x, k in ((-W / 2 + .36, 3), (W / 2 - .36, 3)):
        for j in range(k):
            q.lathe(
                [(.19, -.09), (.24, -.115), (.31, -.11), (.345, -.07), (.35, 0), (.345, .07), (.31, .11), (.24, .115), (.19, .09), (.2, 0)],
                (x + .03 * math.sin(j * 4 + x), .115 + j * .235, -L + .36), (.03 * math.sin(j), 1, .02), 32, RUBBER, closed=True)
    q.lathe([(0, 0), (.28, 0), (.285, .26), (.297, .28), (.285, .3), (.285, .52), (.297, .54), (.285, .56), (.28, .74), (0, .74)], (0, .0, -L + .36), (0, 1, 0), 32, SHEET, .9)
    # kryss och vajrar
    for s in (-1, 1):
        q.tube([(s * (W / 2 - .05), .05, -1.7), (s * (W / 2 - .05), .74, -L + .12)], .022, STEEL, .6, n=8, fil=0)
        q.tube([(s * (W / 2 - .05), .36, -1.6), (s * (W / 2 - .05), .1, -L + .1)], .022, STEEL, .6, n=8, fil=0)
    # målade pilar
    for i in range(3):
        d0 = .75 + i * .95
        for s in (-1, 1):
            a, b_ = at(s * .72, d0, .002), at(0, d0 + .5, .002)
            c, d_ = at(0, d0 + .78, .002), at(s * .72, d0 + .28, .002)
            pts = [a, b_, c, d_] if s < 0 else [a, d_, c, b_]
            lo = [p_ - up * .004 for p_ in pts]
            q.add(pts + lo, [[3, 2, 1, 0], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], WHITE, 0)
    for s in (-1, 1):  # skyltplåt med text på kortsidorna
        q.text("JUMP OR DIE", (s * (W / 2 + .02), .29, -2.5), (0, 0, -s), (0, 1, 0), .24, WHITE, 0, .01)
        q.box((s * (W / 2 - .0), .29, -2.5), (.02, .3, 1.5), m=SHEET, p=.9, bev=.003, cuts=3, dent=.003)


if __name__ == "__main__":
    K.main("hazards", None, 6 if "utkast" in sys.argv else 20)
