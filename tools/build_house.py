"""Modellerar husens lösa delar: omfattningar, taklister, skorstenar, markiser, skräp. Körs av tools/build_street.sh.

Origo sitter på väggen (eller marken/taket), +Z ut från väggen, +X längs den, +Y upp. Bredder är ungefärliga: delarna skalas
till husets fönsteravstånd i scripts/world/street.gd. Stendelar ritas med shaders/trim.gdshader, resten med lådbilarnas.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kartlib import *

bpy.ops.wm.read_factory_settings(use_empty=True)
PARTS = {}
W, H = 1.55, 1.62  # fönstrets nominella mått


def part(f):
    q = Part(f.__name__)
    f(q)
    PARTS[f.__name__] = q
    return f


def mould(q, prof, w, y=0.0, x=0.0, m=CONCRETE, p=0.0):
    """Profil (z, y) dragen längs väggen."""
    n = len(prof)
    v = [(x + s * w / 2, y + b_, a) for s in (-1, 1) for a, b_ in prof]
    f = [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    q.add(v, f + [list(range(n)), list(range(2 * n - 1, n - 1, -1))], m, p)


SILL = [(0, -.12), (.03, -.12), (.03, -.085), (.13, -.075), (.15, -.06), (.15, -.02), (.14, -.01), (0, .015)]


@part
def omf_sten(q):
    for s in (-1, 1):
        q.box((s * (W / 2 + .09), H / 2, .035), (.18, H, .09), m=CONCRETE, p=0, bev=.012)
        q.box((s * (W / 2 + .09), .09, .045), (.21, .18, .12), m=CONCRETE, p=0, bev=.012)
        q.box((s * (W / 2 + .1), H + .12, .04), (.24, .25, .11), m=CONCRETE, p=0, bev=.012)
    q.box((0, H + .12, .035), (W - .02, .22, .09), m=CONCRETE, p=0, bev=.012)
    q.box((0, H + .14, .06), (.2, .32, .15), m=CONCRETE, p=0, bev=.018)
    mould(q, SILL, W + .5)


@part
def omf_tegel(q):
    mould(q, SILL, W + .2)
    n = 13
    for i in range(n):  # stående tegel över fönstret
        q.box(((i - (n - 1) / 2) * (W + .3) / n, H + .11 + .02 * math.cos((i / (n - 1) - .5) * math.pi), .012), ((W + .3) / n - .012, .23, .05), m=CONCRETE, p=0, bev=.006)


@part
def omf_krona(q):
    for s in (-1, 1):
        q.box((s * (W / 2 + .07), H / 2, .025), (.14, H, .07), m=CONCRETE, p=0, bev=.01)
        q.box((s * (W / 2 + .07), H / 2, .06), (.05, H - .3, .03), m=CONCRETE, p=0, bev=.008)
        q.box((s * (W / 2 + .07), H + .17, .08), (.11, .24, .16), m=CONCRETE, p=0, bev=.02)
        q.box((s * (W / 2 + .07), H + .08, .06), (.08, .1, .1), m=CONCRETE, p=0, bev=.02)
    q.box((0, H + .13, .02), (W + .1, .26, .06), m=CONCRETE, p=0, bev=.006)
    mould(q, [(0, 0), (.1, 0), (.12, .03), (.19, .05), (.21, .08), (.26, .09), (.26, .14), (.24, .15), (0, .22)], W + .5, H + .28)
    mould(q, SILL, W + .42)


@part
def omf_plat(q):
    for s in (-1, 1):
        q.box((s * (W / 2 + .02), H / 2, .03), (.045, H + .06, .11), m=STEEL, p=0, bev=.005)
    q.box((0, H + .02, .045), (W + .1, .045, .14), m=STEEL, p=0, bev=.005)
    mould(q, [(0, -.03), (.12, -.045), (.13, -.06), (.135, -.03), (0, 0)], W + .14)


@part
def band(q):  # list mellan våningarna, tre meter
    mould(q, [(0, 0), (.05, .01), (.05, .05), (.085, .07), (.1, .1), (.1, .15), (.085, .16), (0, .19)], 3.25)


@part
def list_tand(q):  # taklist med tandsnitt
    mould(q, [(0, 0), (.07, 0), (.07, .1), (.12, .13), (.12, .16), (0, .16)], 3.25)
    for i in range(11):
        q.box(((i - 5) * 3.25 / 11, .235, .1), (.15, .15, .2), m=CONCRETE, p=0, bev=.008)
    mould(q, [(0, .16), (.12, .16), (.12, .3), (.3, .32), (.34, .36), (.42, .4), (.46, .47), (.46, .55), (.4, .57), (-.3, .68), (-.3, .16)], 3.25)


@part
def list_enkel(q):  # murkrön med plåt
    mould(q, [(-.28, 0), (0, 0), (.04, .02), (.04, .12), (0, .14), (0, .5), (-.28, .5)], 3.25)
    mould(q, [(-.34, .5), (.07, .5), (.085, .44), (.095, .44), (.09, .54), (-.12, .58), (-.34, .54)], 3.25, m=STEEL)
    for i in (-1, 0, 1):
        q.box((i * 1.08, .52, -.12), (.03, .11, .44), m=STEEL, p=0, bev=.004)


@part
def list_konsol(q):  # utskjutande takfot på konsoler
    for i in range(4):
        x = (i - 1.5) * 3.25 / 4
        q.box((x, .16, .14), (.16, .3, .3), m=CONCRETE, p=0, bev=.03, seg=2)
        q.box((x, .02, .06), (.13, .16, .14), m=CONCRETE, p=0, bev=.03, seg=2)
    mould(q, [(-.3, .3), (.42, .3), (.44, .34), (.52, .38), (.52, .46), (.47, .48), (-.3, .62)], 3.25)


@part
def hornsten(q):  # hörnkedja, en våning
    for i in range(6):
        q.box((0, .24 + i * .483, .025), (.62 if i % 2 else .44, .455, .085), m=CONCRETE, p=0, bev=.02)


@part
def sockel(q):
    mould(q, [(0, 0), (.09, 0), (.09, .38), (.06, .43), (0, .45)], 3.25)


@part
def butik(q):  # skyltfönstrets inramning
    for s in (-1, 1):
        q.box((s * 1.5, 1.14, .05), (.22, 2.28, .13), m=CONCRETE, p=0, bev=.012)
        q.box((s * 1.5, 1.14, .115), (.1, 1.9, .03), m=CONCRETE, p=0, bev=.008)
        q.box((s * 1.5, .16, .07), (.27, .32, .17), m=CONCRETE, p=0, bev=.012)
    q.box((0, 2.52, .06), (3.2, .44, .13), m=CONCRETE, p=0, bev=.01)
    mould(q, [(0, 2.74), (.13, 2.74), (.16, 2.78), (.24, 2.8), (.24, 2.85), (0, 2.89)], 3.25)


@part
def port(q):  # omfattning till dörr: 1,3 x 2,3
    for s in (-1, 1):
        q.box((s * .78, 1.15, .06), (.24, 2.3, .16), m=CONCRETE, p=0, bev=.02)
        q.box((s * .78, .15, .08), (.3, .3, .22), m=CONCRETE, p=0, bev=.02)
    q.box((0, 2.42, .06), (1.86, .26, .16), m=CONCRETE, p=0, bev=.02)
    mould(q, [(0, 2.55), (.16, 2.55), (.2, 2.6), (.3, 2.62), (.3, 2.68), (0, 2.76)], 2.1)
    q.box((0, .06, .2), (1.5, .13, .42), m=CONCRETE, p=0, bev=.015)


@part
def markis(q):
    n = 15
    def cloth(u, v):
        x = (u - .5) * 2.9
        sag = -.05 * math.sin(v * math.pi) * (1 + .5 * math.sin(u * 23)) - .03 * abs(math.sin(u * math.pi * 3)) * v
        return (x, 2.78 - .62 * v + sag, .1 + 1.05 * v)
    q.grid(cloth, 26, 7, .006, FABRIC, 1)
    def skirt(u, v):
        x = (u - .5) * 2.9
        return (x, 2.13 - .17 * v - .035 * abs(math.sin(u * math.pi * 10)) * v, 1.15 + .02 * math.sin(u * 31) * v)
    q.grid(skirt, 40, 2, .005, FABRIC, 1)
    for s in (-1.42, 0, 1.42):
        q.tube([(s, 2.2, .02), (s, 2.13, 1.14)], .014, STEEL, 0, n=5, fil=0)
        q.tube([(s, 2.74, .06), (s, 2.13, 1.14)], .012, STEEL, 0, n=5, fil=0)
    q.tube([(-1.45, 2.13, 1.14), (1.45, 2.13, 1.14)], .014, STEEL, 0, n=6, fil=0)


@part
def skyltlada(q):  # skylt vinkelrätt ut från väggen
    q.box((0, 0, .78), (.2, 2.3, .74), m=SHEET, p=.8, bev=.012)
    for y in (-.8, .8):
        q.tube([(0, y, 0), (0, y, .5)], .022, STEEL, .5, n=6, fil=0)
        q.box((0, y, .012), (.12, .16, .02), m=STEEL, bev=.003)
    q.tube([(0, 1.5, 0), (0, 1.13, .95)], .008, STEEL, 0, n=5, fil=0)


@part
def skorsten(q):
    q.box((0, 1.0, 0), (1.15, 2.2, .7), m=CONCRETE, p=0, bev=.01)
    q.box((0, 1.98, 0), (1.29, .12, .84), m=CONCRETE, p=0, bev=.015)
    q.box((0, 2.14, 0), (1.38, .1, .93), m=CONCRETE, p=0, bev=.015)
    for x in (-.32, 0, .32):
        q.lathe([(.1, 0), (.12, .02), (.1, .06), (.085, .42), (.11, .46), (.11, .5), (.07, .5), (.07, .2)], (x, 2.18, 0), (0, 1, 0), 12, CONCRETE)


@part
def takhus(q):
    q.box((0, 1.1, 0), (3.2, 2.4, 2.6), m=CONCRETE, p=0, bev=.02)
    q.box((0, 2.34, 0), (3.5, .12, 2.9), m=CONCRETE, p=0, bev=.02)
    q.box((-.8, .95, 1.31), (.95, 1.95, .05), m=STEEL, p=0, bev=.01)


@part
def antenn(q):
    q.tube([(0, 0, 0), (0, 3.6, 0)], .024, STEEL, 0, n=6, fil=0)
    q.tube([(-.75, 3.35, 0), (.85, 3.35, 0)], .012, STEEL, 0, n=5, fil=0)
    for i in range(9):
        L = .5 - i * .035
        q.tube([(-.7 + i * .18, 3.35, -L), (-.7 + i * .18, 3.35, L)], .006, STEEL, 0, n=4, fil=0)
    q.tube([(0, 2.7, -.6), (0, 2.7, .6)], .01, STEEL, 0, n=4, fil=0)
    for s in (-.6, .6):
        q.tube([(-.3, 2.7, s), (.3, 2.7, s)], .007, STEEL, 0, n=4, fil=0)
    for a in (0, 2.1, 4.2):
        q.tube([(0, 2.4, 0), (math.cos(a) * 1.2, 0, math.sin(a) * 1.2)], .004, STEEL, 0, n=3, fil=0)


@part
def ventil(q):
    q.lathe([(.17, 0), (.17, .9), (.14, .9), (.14, .6)], (0, 0, 0), (0, 1, 0), 14, SHEET, 0)
    q.lathe([(0, 1.22), (.1, 1.2), (.31, 1.05), (.31, 1.02), (0, 1.1)], (0, 0, 0), (0, 1, 0), 16, SHEET, 0)
    for i in range(3):
        a = i * 2.1
        q.box((math.cos(a) * .15, .98, math.sin(a) * .15), (.02, .2, .02), m=STEEL, bev=0)


@part
def parabol(q):
    q.tube([(0, 0, 0), (0, 0, .28), (0, .22, .32)], .02, STEEL, 0, n=6, fil=.05)
    q.lathe([(0, 0), (.18, .02), (.32, .075), (.4, .13), (.4, .14), (.31, .087), (.17, .03), (0, .01)], (0, .24, .32), (.35, .45, 1), 20, WHITE)
    q.tube([(.02, .1, .34), (.12, .3, .74)], .009, STEEL, 0, n=5, fil=0)
    q.box((.13, .32, .75), (.05, .05, .09), m=PLASTIC, bev=.006)


def junk(q, seed, n, w):
    r = random.Random(seed)
    for i in range(n):
        x, z, a = r.gauss(0, w * .42), r.uniform(-.32, .32), r.random() * math.tau
        k = r.random()
        if k < .52:  # papper: skrynkligt, ligger och suger åt sig vatten
            s, t, f = r.uniform(.09, .2), r.uniform(.7, 1.4), r.random() * 9
            def sheet(u, v, x=x, z=z, a=a, s=s, t=t, f=f):
                px, pz = (u - .5) * s * t, (v - .5) * s
                y = .012 + .03 * s / .2 * abs(math.sin(u * 5 + f) * math.cos(v * 4 + f * 2)) + .02 * math.sin(u * 13 + v * 7 + f) ** 2
                return (x + px * math.cos(a) - pz * math.sin(a), y, z + px * math.sin(a) + pz * math.cos(a))
            q.grid(sheet, 6, 6, .002, WHITE, 0)
        elif k < .68:  # burk
            c, s_ = math.cos(a) * .058, math.sin(a) * .058
            q.cyl((x - c, .034, z - s_), (x + c, .034, z + s_), .033, m=r.choice((RED, STEEL, CHROME)), n=12, bev=.004)
        elif k < .8:  # flaska
            q.lathe([(0, 0), (.034, 0), (.036, .02), (.036, .15), (.013, .2), (.013, .25), (0, .25)], (x, .036, z), (math.cos(a), 0, math.sin(a)), 12, PLASTIC)
        elif k < .92:  # tegelbit och puts
            s = r.uniform(.05, .13)
            q.box((x, s * .3, z), (s * 1.6, s * .8, s), (r.uniform(-.2, .2), a, r.uniform(-.3, .3)), m=CONCRETE, p=0, bev=.012, dent=.004)
        else:  # brädbit
            q.box((x, .018, z), (r.uniform(.3, .7), .022, .09), (0, a, .02), m=WOOD, p=0, bev=.003)


@part
def skrap_a(q):
    junk(q, 4, 13, 1.4)


@part
def skrap_b(q):
    junk(q, 11, 9, 1.0)


@part
def skrap_c(q):
    junk(q, 23, 18, 1.9)


tot = 0
for n, q in PARTS.items():
    ob = q.build(24, .45)
    t = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    tot += t
    print("DEL %-12s %6d trianglar" % (n, t))
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
bpy.ops.export_scene.gltf(filepath=root + "/assets/street/house.glb", export_format="GLB", export_materials="NONE", export_vertex_color="ACTIVE", export_yup=True, export_texcoords=False, export_animations=False)
print("KLAR %d trianglar" % tot)
