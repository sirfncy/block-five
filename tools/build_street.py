"""Modellerar gatans stolpar, skyltar, staket, koner och stuprör. Körs av tools/build_street.sh.

Samma vertexfärger som lådbilarna (tools/kartlib.py). Origo står på marken, -Z längs vägen, -X in mot vägen.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kartlib import *

bpy.ops.wm.read_factory_settings(use_empty=True)
PARTS = {}


def part(f):
    q = Part(f.__name__)
    f(q)
    PARTS[f.__name__] = q
    return f


@part
def stolpe(q):
    q.box((0, .02, 0), (.42, .04, .42), m=CONCRETE, bev=.01)
    q.lathe([(0, .04), (.17, .04), (.17, .065), (.115, .075), (.115, .95), (.095, 1.0), (.085, 1.05), (.052, 5.35), (0, 5.36)], (0, 0, 0), (0, 1, 0), 14, STEEL, 1)
    for i in range(4):
        t = math.tau * (i + .5) / 4
        q.bolt((math.cos(t) * .145, .066, math.sin(t) * .145), (0, 1, 0), .016)
    q.box((0, .55, .112), (.1, .34, .012), m=SHEET, p=.8, bev=.004)  # lucka
    q.bolt((0, .68, .119), (0, 0, 1), .009)
    q.tube([(0, 5.2, 0), (0, 5.75, 0), (-.45, 5.98, 0), (-1.25, 6.02, 0)], .034, STEEL, 1, n=8, fil=.4, bend=5)
    q.tube([(0, 4.75, 0), (-.5, 5.93, 0)], .012, STEEL, .8, n=5, fil=0)
    q.cyl((0, 4.7, 0), (0, 4.8, 0), .075, m=STEEL, n=12)
    # armatur: platt huv med glas undertill
    def hood(u, v):
        a = (u - .5) * math.pi
        L = -1.12 - v * .78
        w = .155 * (math.sin(min(1, v * 1.25 + .16) * math.pi * .62)) ** .6 * (1 - .35 * v ** 3)
        return (L, 5.985 + math.cos(a) * .115 * (1 - .35 * v), math.sin(a) * w)
    q.grid(hood, 10, 9, .008, SHEET, 1)
    q.box((-1.5, 5.98, 0), (.66, .014, .25), m=IRON, bev=.004)
    q.lathe([(.05, 0), (.045, .07), (0, .08)], (-1.3, 6.09, 0), (0, 1, 0), 10, PLASTIC)  # ljussensor
    for y in (1.6, 2.35):  # klisterlappar och band
        q.cyl((0, y, 0), (0, y + .035, 0), .083, m=STRAP if y > 2 else WHITE, n=14)


@part
def skylt(q):
    q.cyl((0, 0, 0), (0, 2.75, 0), .03, m=STEEL, p=0, n=10)
    q.lathe([(.07, 0), (.06, .03), (.032, .05)], (0, 0, 0), (0, 1, 0), 10, CONCRETE)
    s = .4
    q.plate([(0, -s), (s, 0), (0, s), (-s, 0)], [], (0, 2.3, .042), (1, 0, 0), (0, 1, 0), .004, SHEET, 1, fil=.05)
    s = .37
    for a, c in (((0, -s), (s, 0)), ((s, 0), (0, s)), ((0, s), (-s, 0)), ((-s, 0), (0, -s))):
        q.tube([(a[0], 2.3 + a[1], .045), (c[0], 2.3 + c[1], .045)], .007, RUBBER, 0, n=4, fil=0)
    q.text("5", (0, 2.31, .05), (1, 0, 0), (0, 1, 0), .42, RUBBER, 0, .006)
    q.box((0, 1.72, .042), (.5, .2, .004), m=SHEET, p=1, bev=.001)
    q.text("VARV", (0, 1.72, .048), (1, 0, 0), (0, 1, 0), .13, RUBBER, 0, .005)
    for y in (2.12, 2.48, 1.72):
        q.box((0, y, .0), (.09, .035, .078), m=STEEL, bev=.004)
        q.bolt((0, y, .046), (0, 0, 1), .009)


@part
def staket(q):
    for y in (.14, 1.02):
        q.tube([(0, y, -1.0), (0, y, 1.0)], .021, STEEL, .7, n=6, fil=0)
    for z in (-1.0, 0, 1.0):
        q.cyl((0, 0, z), (0, 1.14, z), .032, m=STEEL, p=.7, n=8)
        q.lathe([(.032, 0), (.04, .015), (.03, .05), (0, .065)], (0, 1.14, z), (0, 1, 0), 8, IRON, .6)
        q.cyl((0, 0, z), (0, .015, z), .075, m=STEEL, n=8)
    for i in range(16):
        z = -.94 + i * .1253
        if abs(z) < .05:
            continue
        q.box((0, .58, z), (.016, .88, .016), (0, 0, .05 if i == 11 else 0), m=STEEL, p=.7, bev=0)


@part
def kon(q):
    q.box((0, .02, 0), (.4, .04, .4), m=RUBBER, bev=.012, seg=2)
    def r(y):
        return .152 - .118 * (y - .04) / .66
    cuts = [.04, .06, .25, .37, .46, .54, .69, .7]
    for a, c, m in ((.04, .25, SHEET), (.25, .37, WHITE), (.37, .46, SHEET), (.46, .54, WHITE), (.54, .7, SHEET)):
        o = .0025 if m == WHITE else 0
        q.lathe([(r(a) + o, a), (r(c) + o, c)] + ([(.02, .705), (.018, .66)] if c > .69 else []), (0, 0, 0), (0, 1, 0), 18, PLASTIC if m == SHEET else m, 1 if m == SHEET else 0)
    q.lathe([(.19, .04), (.17, .05), (.152, .075)], (0, 0, 0), (0, 1, 0), 18, PLASTIC, 1)


@part
def stupror(q):  # tre meter, staplas
    q.cyl((0, 0, 0), (0, 2.9, 0), .055, m=SHEET, p=.8, n=9, bev=.002)
    q.cyl((0, 2.78, 0), (0, 2.9, 0), .064, m=SHEET, p=.8, n=9)
    for y in (.5, 2.0):
        q.cyl((0, y, 0), (0, y + .035, 0), .066, m=STEEL, n=9)
        q.box((0, y + .017, -.09), (.03, .03, .1), m=STEEL, bev=0)


@part
def portal(q):  # startportalens ena ben: fackverk
    for x in (-.2, .2):
        for z in (-.2, .2):
            q.tube([(x, 0, z), (x, 7.1, z)], .034, STEEL, 1, n=8, fil=0)
    for i in range(9):
        y = .1 + i * .78
        for a, c in (((-.2, -.2), (.2, -.2)), ((.2, -.2), (.2, .2)), ((.2, .2), (-.2, .2)), ((-.2, .2), (-.2, -.2))):
            q.tube([(a[0], y, a[1]), (c[0], y + .78, c[1])], .016, STEEL, 1, n=5, fil=0)
            q.tube([(a[0], y, a[1]), (c[0], y, c[1])], .016, STEEL, 1, n=5, fil=0)
    q.box((0, .03, 0), (.8, .06, .8), m=STEEL, p=.6, bev=.01)
    q.box((0, .3, .55), (.7, .55, .42), m=CONCRETE, bev=.03)


@part
def balk(q):  # portalens tvärbalk
    for y in (5.35, 7.05):
        for z in (-.2, .2):
            q.tube([(-8.4, y, z), (8.4, y, z)], .034, STEEL, 1, n=8, fil=0)
    n = 20
    for i in range(n):
        x = -8.2 + i * 16.4 / n
        a, c = (5.35, 7.05) if i % 2 else (7.05, 5.35)
        for z in (-.2, .2):
            q.tube([(x, a, z), (x + 16.4 / n, c, z)], .018, STEEL, 1, n=5, fil=0)
    q.box((0, 6.2, .24), (13.2, 1.35, .03), m=SHEET, p=0, bev=.004, cuts=3, dent=.004)
    for i in range(12):
        for y in (5.6, 6.8):
            q.bolt((-6.4 + i * 12.8 / 11, y, .26), (0, 0, 1), .02)


tot = 0
for n, q in PARTS.items():
    ob = q.build()
    t = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    tot += t
    print("DEL %-12s %6d trianglar" % (n, t))
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.makedirs(root + "/assets/street", exist_ok=True)
bpy.ops.export_scene.gltf(filepath=root + "/assets/street/street.glb", export_format="GLB", export_materials="NONE", export_vertex_color="ACTIVE", export_yup=True, export_texcoords=False, export_animations=False)
print("KLAR %d trianglar" % tot)
