"""Renderar mobilkontrollens bilder (ratt, pedaler, durkplåt) och packar blodet för webben. Körs av tools/build_phone.sh.

Allt hamnar i qr_controller/web/*.bin (webp, men .bin så att Godot inte importerar dem).
*_c = mask för det som ska ha spelarens färg.
"""
import math, os, sys, random
import numpy as np
import bpy

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB, TEX = ROOT + "/qr_controller/web/", ROOT + "/assets/materials/"
ARGS = sys.argv[sys.argv.index("--") + 1:]
WHAT, DRAFT = ARGS[0], "utkast" in ARGS
TAU = math.tau
rnd = random.Random(5)


def save(name, px, q=86):
    """px: rad 0 överst, sRGB 0..1."""
    h, w, _ = px.shape
    im = bpy.data.images.new(name, w, h, alpha=True, is_data=True)
    im.alpha_mode = "CHANNEL_PACKED"
    im.pixels.foreach_set(np.clip(px, 0, 1)[::-1].astype(np.float32).ravel())
    im.filepath_raw, im.file_format = WEB + name + ".bin", "WEBP"
    im.save(quality=q)
    print("BILD", name, w, h, os.path.getsize(WEB + name + ".bin") // 1024, "kB")


def load(path):
    im = bpy.data.images.load(path)
    im.colorspace_settings.name = "Non-Color"
    im.alpha_mode = "CHANNEL_PACKED"
    w, h = im.size
    a = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(a)
    return a.reshape(h, w, 4)[::-1].copy()


def half(a):
    p = a.copy()
    p[..., :3] *= p[..., 3:]
    p = (p[::2, ::2] + p[1::2, ::2] + p[::2, 1::2] + p[1::2, 1::2]) / 4
    p[..., :3] /= np.maximum(p[..., 3:], 1e-4)
    return p


# --- material
def mat(name, col, metal, rough, rust=0.0, grime=.6, bump=.15, tex=None, stretch=(1, 1, 1), dark=(.035, .018, .01), dent=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    N, L = t.nodes, t.links
    b = N["Principled BSDF"]
    co = N.new("ShaderNodeTexCoord").outputs["Object"]
    mp = N.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = stretch
    L.new(co, mp.inputs[0])

    def noise(scale, detail=8, vec=co, lo=.4, hi=.6):
        n = N.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value, n.inputs["Detail"].default_value = scale, detail
        L.new(vec, n.inputs["Vector"])
        r = N.new("ShaderNodeMapRange")
        r.inputs[1].default_value, r.inputs[2].default_value = lo, hi
        L.new(n.outputs["Fac"], r.inputs[0])
        return r.outputs[0]

    def mix(f, a, c):
        x = N.new("ShaderNodeMix")
        x.data_type = "RGBA"
        for s, v in ((x.inputs[0], f), (x.inputs[6], a), (x.inputs[7], c)):
            if isinstance(v, (int, float)):
                s.default_value = v
            elif isinstance(v, tuple):
                s.default_value = (*v, 1)
            else:
                L.new(v, s)
        return x.outputs[2]

    def math_(op, a, c):
        x = N.new("ShaderNodeMath")
        x.operation = op
        for s, v in ((x.inputs[0], a), (x.inputs[1], c)):
            if isinstance(v, (int, float)):
                s.default_value = v
            else:
                L.new(v, s)
        return x.outputs[0]
    fine = noise(9, 12, mp.outputs[0], .3, .7)
    c = mix(math_("MULTIPLY", fine, .35), tuple(col), tuple(k * .55 for k in col))
    r = math_("ADD", rough, math_("MULTIPLY", fine, .22))
    me = metal
    ao = N.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value, ao.samples = .13, 8
    crev = math_("SUBTRACT", 1.0, ao.outputs["AO"])
    g = math_("MULTIPLY", math_("MULTIPLY", crev, 2.1), noise(5, 9, co, .3, .62))
    g = math_("MINIMUM", math_("MULTIPLY", g, grime), 1.0)
    if rust > 0:
        im = N.new("ShaderNodeTexImage")
        im.image = bpy.data.images.load(TEX + "rusty_metal_02_col.jpg", check_existing=True)
        im.projection, im.projection_blend = "BOX", .2
        s = N.new("ShaderNodeMapping")
        s.inputs["Scale"].default_value = (.45, .45, .45)
        L.new(co, s.inputs[0]); L.new(s.outputs[0], im.inputs[0])
        f = math_("MINIMUM", math_("ADD", noise(2.6, 12, co, .66 - rust * .3, .74 - rust * .3), math_("MULTIPLY", crev, rust * 1.4)), 1.0)
        dk = N.new("ShaderNodeMix")  # mörkare rost, utan färgrester
        dk.data_type, dk.blend_type = "RGBA", "MULTIPLY"
        dk.inputs[0].default_value, dk.inputs[7].default_value = 1, (.34, .17, .1, 1)
        L.new(im.outputs["Color"], dk.inputs[6])
        c = mix(f, c, dk.outputs[2])
        r = math_("MAXIMUM", r, math_("MULTIPLY", f, .8))
        me = math_("MULTIPLY", metal, math_("SUBTRACT", 1.0, math_("MULTIPLY", f, .85)))
    c = mix(g, c, dark)
    L.new(c, b.inputs["Base Color"])
    L.new(math_("MAXIMUM", r, math_("MULTIPLY", g, .7)), b.inputs["Roughness"])
    if isinstance(me, float) or isinstance(me, int):
        b.inputs["Metallic"].default_value = me
    else:
        L.new(me, b.inputs["Metallic"])
    bp = N.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value, bp.inputs["Distance"].default_value = bump, .02
    L.new(math_("ADD", math_("ADD", fine, noise(38, 6)), math_("MULTIPLY", noise(1.3, 2, co, .2, .8), dent)), bp.inputs["Height"])
    bv = N.new("ShaderNodeBevel")
    bv.inputs["Radius"].default_value = .012
    L.new(bv.outputs[0], bp.inputs["Normal"])
    L.new(bp.outputs[0], b.inputs["Normal"])
    return m


STEEL = mat("stål", (.3, .295, .29), 1.0, .24, .2, 1.3, .16, stretch=(1, 26, 26), dent=9)
ALU = mat("aluminium", (.36, .355, .35), 1.0, .22, .08, 1.3, .14, stretch=(1, 30, 30), dent=9)
IRON = mat("gjutjärn", (.075, .073, .075), .85, .4, .3, .8, .2)
TREAD = mat("durkplåt", (.085, .083, .085), .9, .34, .17, 1.0, .08, dent=4)
BOLT = mat("bult", (.34, .33, .33), 1.0, .28, .35, 1.0, .2)
RUBBER = mat("gummi", (.014, .014, .015), 0.0, .55, 0, .5, .35, dark=(.05, .035, .025))
PAINT = mat("färg", (.78, .77, .75), 0.0, .34, .1, .9, .2)
BLACK = mat("svart", (.012, .012, .013), 0.0, .36, .1, .5, .2)
LEATHER = mat("läder", (.028, .021, .018), 0.0, .42, 0, .7, .5, dark=(.02, .008, .006))
THREAD = mat("tråd", (.42, .33, .2), 0.0, .8, 0, .8, .2)


# --- former
def obj(name, data, m, at=(0, 0, 0), rot=(0, 0, 0)):
    o = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(o)
    o.location, o.rotation_euler = at, rot
    if m:
        data.materials.append(m)
    return o


def rrect(w, h, r, n=10):
    return [(sx * (w / 2 - r) + math.cos(a) * r, sy * (h / 2 - r) + math.sin(a) * r)
            for sx, sy, q in ((1, 1, 0), (-1, 1, 1), (-1, -1, 2), (1, -1, 3)) for a in [(q + k / n) * TAU / 4 for k in range(n + 1)]]


def ring(x, y, r, n=40):
    return [(x + math.cos(-k * TAU / n) * r, y + math.sin(-k * TAU / n) * r) for k in range(n)]


def plate(loops, th, bev, m, z=0.0, rot=0.0):
    """Utskuren plåt: första slingan är ytterkanten, resten hål."""
    c = bpy.data.curves.new("plåt", "CURVE")
    c.dimensions, c.fill_mode, c.extrude, c.bevel_depth, c.bevel_resolution = "2D", "BOTH", th / 2 - bev, bev, 3
    for l in loops:
        s = c.splines.new("POLY")
        s.points.add(len(l) - 1)
        for p, q in zip(s.points, l):
            p.co = (*q, 0, 1)
        s.use_cyclic_u = True
    return obj("plåt", c, m, (0, 0, z + th / 2), (0, 0, rot))


def mesh(f, m, **k):
    f(**k)
    o = bpy.context.object
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def cyl(x, y, z, r, h, m, n=48, bev=.01, flat=False):
    o = mesh(bpy.ops.mesh.primitive_cylinder_add, m, vertices=n, radius=r, depth=h, location=(x, y, z + h / 2))
    if bev:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method = bev, 3, "ANGLE"
    if flat:
        for p in o.data.polygons:
            p.use_smooth = False
    return o


def bolt(x, y, z, r):
    cyl(x, y, z, r * 1.5, r * .22, BOLT, bev=r * .08)
    o = cyl(x, y, z + r * .2, r, r * .75, BOLT, n=6, bev=r * .16, flat=True)
    o.rotation_euler[2] = rnd.uniform(0, TAU)
    cyl(x, y, z + r * .9, r * .62, r * .16, BOLT, bev=r * .1)


def text(s, size, m, z, x=0.0, y=0.0, th=.012):
    c = bpy.data.curves.new("text", "FONT")
    c.body, c.size, c.extrude, c.bevel_depth = s, size, th, .004
    c.font = bpy.data.fonts.load(ROOT + "/assets/fonts/BarlowCondensed-BlackItalic.ttf", check_existing=True)
    c.align_x, c.align_y = "CENTER", "CENTER"
    return obj("text", c, m, (x, y, z))


def torus(R, r, m, a0=0.0, a1=TAU, n=256, k=28, shape=None):
    """Ring eller bit av ring. shape(u, v) -> tillägg på radien."""
    v, f = [], []
    full = a1 - a0 > TAU - .001
    nn = n if full else n + 1
    for i in range(nn):
        a = a0 + (a1 - a0) * i / n
        for j in range(k):
            b = j * TAU / k
            q = r + (shape(a, b) if shape else 0)
            d = R + math.cos(b) * q
            v.append((math.cos(a) * d, math.sin(a) * d, math.sin(b) * q))
    for i in range(n):
        for j in range(k):
            i2, j2 = (i + 1) % nn, (j + 1) % k
            f.append((i * k + j, i2 * k + j, i2 * k + j2, i * k + j2))
    d = bpy.data.meshes.new("ring")
    d.from_pydata(v, [], f)
    o = obj("ring", d, m)
    for p in d.polygons:
        p.use_smooth = True
    return o


# --- scenerna. Returnerar (bredd, höjd i enheter, bredd i bildpunkter, föremål i spelarens färg)
def wheel():
    wraps = 46

    def wrap(a, b):  # läderremsan ligger om lott, snett runt ringen
        t = (a / TAU * wraps + b / TAU) % 1
        return .012 * t ** 1.6 - .016 * max(0, 1 - t / .1) + .003 * math.sin(a * 31 + b * 3) * math.sin(a * 17)
    R = 1.0
    torus(R, .1, LEATHER, n=1840, k=30, shape=wrap)
    tint = []
    top, w = TAU / 4, .2
    for k in range(6):  # tejp klockan tolv
        a0, a1 = top - w + k * w / 3, top - w + (k + 1) * w / 3 + .002
        o = torus(R, .119, PAINT if k % 2 == 0 else BLACK, a0, a1, 20, 30)
        if k % 2 == 0:
            tint.append(o)
    for a in (top - w - .012, top + w + .012):
        torus(R, .124, BLACK, a - .014, a + .014, 6, 30)
    n = 150  # söm på insidan
    for k in range(n):
        a = k * TAU / n
        if abs((a - top + math.pi) % TAU - math.pi) < w + .04:
            continue
        o = mesh(bpy.ops.mesh.primitive_uv_sphere_add, THREAD, segments=10, ring_count=6, radius=1, location=(math.cos(a) * .925, math.sin(a) * .925, .078))
        o.scale, o.rotation_euler = (.016, .0062, .0062), (0, 0, a + .5)
    for a in (0, math.pi, -TAU / 4):
        arm = [(.1, -.16), (.55, -.112), (.95, -.13), (.95, .13), (.55, .112), (.1, .16)]
        plate([arm, ring(.45, 0, .062), ring(.615, 0, .05), ring(.765, 0, .04)], .05, .012, STEEL, -.06, a)
        for s in (-1, 1):
            x, y = .872, .062 * s
            bolt(x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a), -.012, .019)
    cyl(0, 0, -.1, .345, .11, IRON, 96, .02)
    plate([ring(0, 0, .31, 96), ring(0, 0, .2, 72)], .03, .008, STEEL, .01)
    for k in range(6):
        a = (k + .5) * TAU / 6
        bolt(math.cos(a) * .256, math.sin(a) * .256, .038, .025)
    cyl(0, 0, .0, .205, .05, BLACK, 72, .012)
    o = cyl(0, 0, .02, .178, .075, PAINT, 72, .03)
    tint.append(o)
    text("5", .3, BLACK, .096, -.006, -.006, .004)
    return 2.28, 2.28, 720, tint


def frame(w, h, holes, m, z=0.0):
    return plate([rrect(w, h, .13)] + [ring(*q) for q in holes], .09, .022, m, z)


def gas():
    w, h = 2.5, 2.0
    holes = [(x * .31, y, .082) for y in (.72, .44, -.44, -.72) for x in range(-3, 4) if not (abs(x) == 3 and abs(y) > .7)]
    frame(w, h, holes, ALU)
    for x, y, r in holes:  # försänkta kanter med grepp
        torus(r + .012, .014, STEEL, n=40, k=10).location = (x, y, .088)
    for s in (-1, 1):
        plate([rrect(2.2, .035, .016)], .035, .01, STEEL, .085).location[1] = s * .25
        for t in (-1, 1):
            bolt(s * 1.1, t * .86, .09, .045)
    return w + .06, h + .06, 640, []


def brake():
    w, h = 1.5, 2.6
    frame(w, h, [], IRON)
    plate([rrect(w - .2, h - .2, .09)], .05, .016, RUBBER, .08)
    for k in range(13):
        y = -1.06 + k * 2.12 / 12
        if abs(y) < .4:
            continue
        o = plate([rrect(1.14, .095, .03)], .075, .024, RUBBER, .12)
        o.location[1] = y
    plate([rrect(1.22, .72, .05)], .03, .009, STEEL, .125)
    for s in (-1, 1):
        for t in (-1, 1):
            bolt(s * .54, t * .29, .156, .032)
    return w + .06, h + .06, 460, []


def drift():
    w, h = 2.5, 1.24
    frame(w, h, [], STEEL)
    tint = []
    n, sk = 12, .5  # varningsränder, lutande
    x0, x1, y0, y1 = -1.15, 1.15, -.52, .52
    st = .26
    for k in range(-3, 12):
        a = x0 + k * st * 2 * .62
        pts = [(a, y0), (a + st * .62, y0), (a + st * .62 + sk, y1), (a + sk, y1)]
        poly = [(min(max(x, x0), x1), y) for x, y in pts]
        # klipp mot kanterna längs randens lutning
        def clip(poly, lim, sign):
            out = []
            for i, p in enumerate(poly):
                q = poly[(i + 1) % 4 if len(poly) == 4 else (i + 1) % len(poly)]
                ip, iq = (p[0] - lim) * sign <= 0, (q[0] - lim) * sign <= 0
                if ip:
                    out.append(p)
                if ip != iq:
                    t = (lim - p[0]) / (q[0] - p[0])
                    out.append((lim, p[1] + t * (q[1] - p[1])))
            return out
        poly = clip(clip(pts, x1, 1), x0, -1)
        if len(poly) > 2:
            tint.append(plate([poly], .012, .003, PAINT, .0885))
    plate([rrect(2.3, 1.04, .04)], .008, .002, BLACK, .086)
    plate([rrect(1.62, .6, .06)], .04, .012, IRON, .1)
    for s in (-1, 1):
        for t in (-1, 1):
            bolt(s * 1.13, t * .5, .092, .042)
    return w + .06, h + .06, 640, tint


def floor():
    """Durkplåten i bilens golv."""
    w, h = 9.0, 4.6
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
    o = bpy.context.object
    o.scale = (w * 1.2, h * 1.3, 1)
    o.data.materials.append(TREAD)
    d = None
    st = .31
    for i in range(-18, 19):
        for j in range(-10, 11):
            if d is None:
                o = mesh(bpy.ops.mesh.primitive_uv_sphere_add, TREAD, segments=20, ring_count=10, radius=1, location=(0, 0, 0))
                d = o.data
            else:
                o = obj("knopp", d, None)
            o.location = (i * st, j * st, 0)
            o.scale, o.rotation_euler = (.125, .032, .026), (0, 0, TAU / 8 * (1 if (i + j) % 2 else -1))
    return w, h, 1440, []


def light(at, size, power, col):
    d = bpy.data.lights.new("ljus", "AREA")
    d.shape, d.size, d.size_y, d.energy, d.color = "RECTANGLE", size[0], size[1], power, col
    o = obj("ljus", d, None, at)
    o.rotation_euler = (-o.location).to_track_quat("-Z", "Y").to_euler()


def shoot(what):
    sc = bpy.context.scene
    for o in list(sc.collection.all_objects):
        bpy.data.objects.remove(o)
    w, h, px, tint = {"wheel": wheel, "gas": gas, "brake": brake, "drift": drift, "floor": floor}[what]()
    cam = bpy.data.cameras.new("k")
    cam.type, cam.ortho_scale = "ORTHO", max(w, h)
    sc.camera = obj("k", cam, None, (0, 0, 8))
    # samma ljus som på gatan: kall himmel uppifrån, varm lykta från sidan, rött bakljus
    light((-2.5, 4.5, 4.5), (3.4, .9), 420, (.78, .88, 1))
    light((4.5, 1.2, 3.0), (.8, 2.6), 230, (1, .62, .3))
    light((-4.0, -3.5, 1.6), (.7, 3), 90, (1, .16, .08))
    light((0, 1.0, 8.5), (5, .5), 40, (.9, .95, 1))
    for x, e in ((-.9, 260), (1.5, 70)) if what == "floor" else ((-.6, 13), (1.2, 3.5)):  # strimmor som speglas snett över plåten
        d = bpy.data.lights.new("strimma", "AREA")
        d.shape, d.size, d.size_y, d.energy, d.color = "RECTANGLE", .35, 7, e, (.86, .93, 1)
        obj("strimma", d, None, (x * w / 2.5, 0, 3.4), (0, 0, -.55)).visible_camera = False
    wo = bpy.data.worlds.new("v")
    sc.world, wo.use_nodes = wo, True
    wo.node_tree.nodes["Background"].inputs[0].default_value = (.05, .06, .075, 1)
    sc.render.engine = "CYCLES"
    sc.cycles.samples, sc.cycles.use_denoising = (24 if DRAFT else 48 if what == "floor" else 160), True
    sc.cycles.max_bounces = 5
    sc.render.film_transparent = what != "floor"
    sc.view_settings.view_transform, sc.view_settings.look = "AgX", "AgX - Medium High Contrast"
    sc.view_settings.exposure = .35 if what != "floor" else -.5
    sc.render.resolution_x, sc.render.resolution_y = px, round(px * h / w)
    sc.render.image_settings.file_format, sc.render.image_settings.color_mode = "PNG", "RGBA"
    tmp = bpy.app.tempdir + what + ".png"
    sc.render.filepath = tmp
    bpy.ops.render.render(write_still=True)
    a = load(tmp)
    if what == "floor":  # lugnare mitt, mörka hörn
        y, x = np.mgrid[-1:1:a.shape[0] * 1j, -1:1:a.shape[1] * 1j]
        a[..., :3] *= (1 - .55 * np.clip(np.hypot(x, y) - .25, 0, 1))[..., None]
        a[..., 3] = 1
    save(what, a, 80 if what == "floor" else 88)
    if tint:  # mask: bara färgade ytor lyser, resten skymmer
        for o in sc.collection.all_objects:
            if o.type in ("MESH", "CURVE", "FONT"):
                m = bpy.data.materials.new("mask")
                m.use_nodes = True
                n = m.node_tree.nodes
                e = n.new("ShaderNodeEmission" if o in tint else "ShaderNodeHoldout")
                m.node_tree.links.new(e.outputs[0], n["Material Output"].inputs[0])
                o.data.materials.clear()
                o.data.materials.append(m)
        sc.cycles.samples, sc.cycles.use_denoising = 16, False
        bpy.ops.render.render(write_still=True)
        k = load(tmp)
        k[..., :3] = 1
        save(what + "_c", k, 80)


if WHAT == "blood":
    B = ROOT + "/assets/blood/"
    save("splats", half(load(B + "ui_splats.png")), 55)
    save("drips", half(load(B + "ui_drips.png")), 84)
    save("hand", load(B + "ui_hand.png"), 84)
    save("paint", half(load(B + "ui_paint.png")), 84)
    save("title", half(load(B + "ui_title.png")), 88)
    g = half(load(B + "grunge.png"))
    v = np.clip(.5 + .5 * np.clip(g[..., :1] * 1.15, 0, 1) * (1 - .6 * g[..., 1:2]) * (1 - .45 * g[..., 2:3]), 0, 1)
    save("worn", np.dstack([v, v, v, np.ones_like(v)]), 70)
else:
    shoot(WHAT)
