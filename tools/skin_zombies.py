"""Bakar realistiska ytor till zombierna: tygveck, väv, sjuk hud, hårstrån, sår och var blodet samlas.

Körs av tools/skin_zombies.sh (Blender utan fönster). Allt räknas i kroppens egna 3D-koordinater,
så mönstren går obrutna över texturskarvarna. Ut: build/skin/<namn>_{albedo,normal,orm}.png
  albedo.a = tyg som får färgas om per individ, orm = skugga i veck, ytjämnhet, blodkarta
"""
import math, os, sys
import bpy
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC, OUT = ROOT + "/assets/zombies/source/", ROOT + "/build/skin/"
NAME = sys.argv[-1]
S = 2048
BARE = {"office": ("Foot",), "shambler": ("Foot", "LowerArm"), "man": (), "woman": ()}[NAME]
SEED = {"man": 3, "office": 11, "shambler": 23, "woman": 37}[NAME]
F = np.float32


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(p, seed=0):
    """Mjukt värdebrus 0..1 i 3D."""
    p = p + F(seed * 17.13)
    i = np.floor(p)
    f = (p - i).astype(F)
    f = f * f * (3 - 2 * f)
    i = i.astype(np.int64)
    r = np.zeros(len(p), F)
    for c in range(8):
        o = ((c & 1), (c >> 1) & 1, (c >> 2) & 1)
        h = (i[:, 0] + o[0]) * 73856093 ^ (i[:, 1] + o[1]) * 19349663 ^ (i[:, 2] + o[2]) * 83492791
        h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
        h = ((h ^ (h >> 16)) & 0xFFFF).astype(F) / 65535
        w = np.ones(len(p), F)
        for a in range(3):
            w *= f[:, a] if o[a] else 1 - f[:, a]
        r += h * w
    return r


def fbm(p, k, o=3, seed=0):
    r, a, t = 0, 1.0, 0
    for j in range(o):
        r = r + a * noise(p * F(k * 2.03 ** j), seed + j * 5)
        t += a
        a *= .5
    return r / t


def ridge(n):
    return (1 - np.abs(2 * n - 1)) ** 2


# ---------------------------------------------------------------- modellen
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC + NAME + ".glb")
ob = next(o for o in bpy.data.objects if o.type == "MESH" and o.vertex_groups)
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
for o in list(bpy.data.objects):
    if o.type == "MESH" and o != ob:
        bpy.data.objects.remove(o)
me = ob.data
me.calc_loop_triangles()
MW = np.array(ob.matrix_world, F)
V = np.empty(len(me.vertices) * 3, F)
me.vertices.foreach_get("co", V)
V = V.reshape(-1, 3) @ MW[:3, :3].T + MW[:3, 3]
VN = np.empty(len(me.vertices) * 3, F)
me.vertices.foreach_get("normal", VN)
VN = VN.reshape(-1, 3) @ MW[:3, :3].T
names = [g.name for g in ob.vertex_groups]
VW = np.zeros((len(V), len(names)), F)
for v in me.vertices:
    for g in v.groups:
        VW[v.index, g.group] = g.weight
VW /= np.maximum(VW.sum(1, keepdims=True), 1e-6)
J = {b.name: np.array(arm.matrix_world @ b.head_local, F) for b in arm.data.bones}
TV = np.empty(len(me.loop_triangles) * 3, np.int32)
me.loop_triangles.foreach_get("vertices", TV)
TL = np.empty_like(TV)
me.loop_triangles.foreach_get("loops", TL)
TV, TL = TV.reshape(-1, 3), TL.reshape(-1, 3)
UV = np.empty(len(me.loops) * 2, F)
me.uv_layers.active.data.foreach_get("uv", UV)
UV = UV.reshape(-1, 2)

# ---------------------------------------------------------------- rita trianglarna i texturen
tri = np.full((S, S), -1, np.int32)
bary = np.zeros((S, S, 3), F)
for t in range(len(TV)):
    a, b, c = UV[TL[t]] * S - .5
    d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
    if abs(d) < 1e-9:
        continue
    x0, x1 = int(max(min(a[0], b[0], c[0]) - 1, 0)), int(min(max(a[0], b[0], c[0]) + 2, S))
    y0, y1 = int(max(min(a[1], b[1], c[1]) - 1, 0)), int(min(max(a[1], b[1], c[1]) + 2, S))
    if x1 <= x0 or y1 <= y0:
        continue
    X, Y = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
    w1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / d
    w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / d
    w0 = 1 - w1 - w2
    e = -.75 / max(math.sqrt(abs(d)), 1)  # en aning utanför kanten
    k = (w0 >= e) & (w1 >= e) & (w2 >= e)
    k &= (tri[y0:y1, x0:x1] < 0) | ((w0 >= 0) & (w1 >= 0) & (w2 >= 0))
    tri[y0:y1, x0:x1][k] = t
    bary[y0:y1, x0:x1][k] = np.stack([w0, w1, w2], -1)[k]
on = tri >= 0
ti, ba = tri[on], bary[on]


def lerp(a):
    q = a[TV[ti]]
    return (q * ba[..., None]).sum(1)


P, N, W = lerp(V), lerp(VN), lerp(VW)
N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
e1, e2 = V[TV[:, 1]] - V[TV[:, 0]], V[TV[:, 2]] - V[TV[:, 0]]
u1, u2 = UV[TL[:, 1]] - UV[TL[:, 0]], UV[TL[:, 2]] - UV[TL[:, 0]]
det = u1[:, 0] * u2[:, 1] - u2[:, 0] * u1[:, 1]
det = np.where(np.abs(det) < 1e-12, 1e-12, det)[:, None]
TT = (e1 * u2[:, 1:2] - e2 * u1[:, 1:2]) / det
BB = (e2 * u1[:, 0:1] - e1 * u2[:, 0:1]) / det
TT /= np.maximum(np.linalg.norm(TT, axis=1, keepdims=True), 1e-9)
BB /= np.maximum(np.linalg.norm(BB, axis=1, keepdims=True), 1e-9)
print(NAME, "täckning %.2f" % on.mean(), "höjd", V[:, 2].min(), V[:, 2].max(), flush=True)


def part(*keys):
    return sum(W[:, i] for i, n in enumerate(names) if any(n.endswith(k) for k in keys)) + np.zeros(len(P), F)


def image(kind):
    im = next(i for i in bpy.data.images if i.name.startswith(kind))
    im.colorspace_settings.name = "Non-Color"
    a = np.empty(im.size[0] * im.size[1] * 4, F)
    im.pixels.foreach_get(a)
    a = a.reshape(im.size[1], im.size[0], 4)[..., :3]
    return a[on]


src = image("diffuse") ** 2.2
nor = image("normal") * 2 - 1
orm = image("orm")
lum = src @ np.array([.3, .59, .11], F)

# ---------------------------------------------------------------- vad är vad
head = part("Head")
crown = J["Head"] + np.array([0, .01, .11], F)
mouth = J["Head"] + np.array([0, -.1, .035], F)
sat = (src.max(1) - src.min(1)) / np.maximum(src.max(1), 1e-3)
# hår: mörkt på huvudet, eller allt bakom och ovanpå
back = ss(-.03, .03, (P - crown)[:, 1]) * ss(-.12, -.04, (P - crown)[:, 2])
hair = np.clip(ss(.5, .9, head + part("Neck") * .5) * np.clip(ss(.16, .08, lum) + back * ss(.3, .2, lum), 0, 1), 0, 1)
if NAME == "woman":  # långt hår ner över axlarna
    hair = np.maximum(hair, ss(.10, .05, lum) * ss(1.22, 1.3, P[:, 2]) * (part("Head", "Neck", "Chest") > .5))
face = head * (1 - hair)
skin = np.clip(face + ss(.45, .6, part("Neck")) * (1 - hair) + ss(.55, .75, part("Hand", *BARE)), 0, 1) * (1 - hair)
cloth = np.clip(1 - skin - hair, 0, 1)

# ---------------------------------------------------------------- former: höjd i meter
LIMB = []
for s in ("Left", "Right"):
    LIMB += [(s + "UpperArm", s + "LowerArm", s + "LowerArm", .0055, 34), (s + "LowerArm", s + "Hand", s + "LowerArm", .0055, 34),
             (s + "UpperLeg", s + "LowerLeg", s + "LowerLeg", .0015 if NAME == "woman" else .0075, 24),
             (s + "LowerLeg", s + "Foot", s + "LowerLeg", .0015 if NAME == "woman" else .008, 24)]


def folds(p):
    h = np.zeros(len(p), F)
    q = p + (np.stack([fbm(p, 7, 2, 60 + a) for a in range(3)], 1) - .5) * F(.09)
    for bone, to, joint, amp, k in LIMB:
        w = W[:, names.index(bone)]
        m = np.nonzero(w > .01)[0]
        if not len(m):
            continue
        a = J[to] - J[bone]
        a = a / np.linalg.norm(a)
        r = q[m] - J[bone]
        al = r @ a
        c = r - np.outer(al, a)
        # tyget knycklas tvärs över leden, längre bort blir vecken glesa och sneda
        dj = np.abs((p[m] - J[joint]) @ a)
        near = np.exp(-(dj / .11) ** 2)
        co = np.outer(al * k, [1, .2, 0]) + c * F(k * .32)
        big = ridge(noise(co.astype(F), 3))
        small = ridge(noise((co * 2.1).astype(F), 9))
        h[m] += w[m] * F(amp) * ((.4 + .85 * near) * big + (.15 + .4 * near) * small)
    w = part("Hips", "Spine", "Chest")
    m = np.nonzero(w > .01)[0]
    r = q[m]
    sg = np.sign(r[:, 0])
    # bålen: drar snett ner från axlarna mot midjan
    d1 = r[:, 2] * .85 + np.abs(r[:, 0]) * .55
    co = np.stack([d1 * 19, (r[:, 2] * .5 - np.abs(r[:, 0]) * .85) * 6 + sg * 9, r[:, 1] * 6], 1).astype(F)
    waist = np.exp(-((p[m, 2] - J["Spine"][2] + .04) / .11) ** 2)
    h[m] += w[m] * (.0045 * ridge(noise(co, 21)) + .0022 * ridge(noise(co * F(2.2), 27))) * (.55 + .8 * waist)
    return h


def strands(p):
    r = p - crown
    th = np.arctan2(r[:, 0], r[:, 1] + 1e-6)
    R = np.linalg.norm(r, axis=1)
    c = np.stack([np.sin(th) * 34, np.cos(th) * 34, r[:, 2] * 7 + R * 9], 1).astype(F)
    c += (fbm(p, 16, 2, 80)[:, None] - .5) * F(5)
    return noise(c, 81) * .55 + noise(c * np.array([3, 3, 1.4], F), 82) * .45


def veins(p):
    q = p + (np.stack([fbm(p, 22, 2, 90 + a) for a in range(3)], 1) - .5) * F(.05)
    return ss(.9, 1.0, 1 - np.abs(2 * noise(q * F(24), 95) - 1)) * ss(.4, .6, noise(p * F(9), 96))


rng = np.random.default_rng(SEED)
WOUND = []
cand = np.nonzero(part("Chest", "Spine", "UpperArm", "LowerArm", "UpperLeg", "LowerLeg") > .7)[0]
for _ in range(9):
    WOUND.append((P[rng.choice(cand)], rng.uniform(.022, .06)))
cheek = np.nonzero((face > .8) & (np.abs(P[:, 0]) > .03) & (N[:, 1] < -.2))[0]
if len(cheek):
    WOUND.append((P[rng.choice(cheek)], .022))


def wounds(p, stretch=0.0):
    """1 mitt i såret, 0 utanför. Fransig kant."""
    r = np.zeros(len(p), F)
    j = (fbm(p, 55, 3, 40) - .5) * 1.5
    for at, q in WOUND:
        d = np.linalg.norm((p - at) * np.array([1, 1, .62], F), axis=1) / q
        r = np.maximum(r, 1 - d - j * .8)
    return np.clip(r, -1, 1)


def height(p):
    w = wounds(p)
    h = cloth * (folds(p) * (1 - ss(0, .3, w)) + .00055 * fbm(p, 240, 2, 50) + .0011 * fbm(p, 60, 2, 52))
    h += skin * (.0016 * fbm(p, 95, 3, 54) + .0007 * veins(p) + .0011 * ridge(noise(p * np.array([60, 60, 130], F), 55)) * (1 - face * .5))
    h += hair * .0021 * strands(p)
    h -= ss(-.05, .3, w) * .004 - ss(.1, .6, w) * .0035 * fbm(p, 120, 3, 56)
    return h.astype(F)


H = height(P)
eps = F(.0007)
gu = (height(P + TT[ti] * eps) - H) / eps
gv = (height(P + BB[ti] * eps) - H) / eps
g = np.sqrt(gu ** 2 + gv ** 2)
lim = np.minimum(1, 1.1 / np.maximum(g, 1e-6))
nor[:, 0] -= gu * lim * .95
nor[:, 1] -= gv * lim * .95
nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-6)
print(NAME, "form klar", flush=True)

# ---------------------------------------------------------------- skuggan i vecken (Cycles)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 48
sc.render.threads_mode, sc.render.threads = "FIXED", 3
if sc.world is None:
    sc.world = bpy.data.worlds.new("w")
sc.world.light_settings.distance = .35
for m in ob.modifiers:
    m.show_render = m.show_viewport = False
im = bpy.data.images.new("ao", 1024, 1024, float_buffer=True)
mt = bpy.data.materials.new("ao")
mt.use_nodes = True
nd = mt.node_tree.nodes.new("ShaderNodeTexImage")
nd.image = im
mt.node_tree.nodes.active = nd
me.materials.clear()
me.materials.append(mt)
bpy.ops.object.select_all(action="DESELECT")
ob.select_set(True)
bpy.context.view_layer.objects.active = ob
bpy.ops.object.bake(type="AO", margin=6)
ao = np.empty(1024 * 1024 * 4, F)
im.pixels.foreach_get(ao)
ao = np.repeat(np.repeat(ao.reshape(1024, 1024, 4)[..., 0], 2, 0), 2, 1)[on]

# ---------------------------------------------------------------- färg
fo = folds(P)
crease = ss(.0008, .0055, fo)  # 0 nere i vecket, 1 på åsen
w = wounds(P)
low, mid, fine = fbm(P, 5, 3, 1), fbm(P, 26, 3, 2), fbm(P, 210, 2, 4)
c = src.copy()

# tyg: urblekt på åsarna, mörkt i vecken, smutsigt nertill, fläckar
k = np.minimum(1, .42 / np.maximum(lum, 1e-3))  # inget tyg är kritvitt
t = c * k[:, None]
g_ = (t @ np.array([.3, .59, .11], F))[:, None]
t = g_ + (t - g_) * .8
t = t * ((.7 + .3 * crease) * (.72 + .56 * mid) * (.78 + .44 * fine) * (.55 + .45 * ao))[:, None]
stain = ss(.53, .62, fbm(P, 11, 4, 6))
t = t * (1 - stain[:, None] * np.array([.35, .42, .55], F))
mudd = np.clip(ss(.55, .0, P[:, 2]) * (.35 + .9 * mid) + ss(.62, .75, low + mid * .2) * .5 + (1 - ao) * .5, 0, 1)
t = t * (1 - mudd[:, None] * .75) + np.array([.035, .027, .019], F) * mudd[:, None] * .75

# hud: blek och grönaktig med likfläckar, ådror och mörka fingrar
ref = np.median(lum[skin > .7]) if (skin > .7).any() else .3
det_ = np.clip(lum / ref, .06, 1.7) ** 1.15
pal = np.array([.27, .25, .21], F) * (1 - ss(.42, .6, low))[:, None] + np.array([.175, .2, .145], F) * ss(.42, .6, low)[:, None]
liv = ss(.5, .66, fbm(P, 13, 4, 7))
pal = pal * (1 - liv[:, None] * .75) + np.array([.125, .078, .088], F) * liv[:, None] * .75
s_ = pal * det_[:, None] * (.7 + .6 * mid)[:, None] * (.82 + .36 * fine)[:, None]
s_ = s_ * (1 - .55 * veins(P)[:, None] * np.array([.9, .75, .5], F))
tip = part("Hand") * ss(.06, .15, np.minimum(np.linalg.norm(P - J["LeftHand"], axis=1), np.linalg.norm(P - J["RightHand"], axis=1)))
s_ = s_ * (1 - tip[:, None] * np.array([.55, .66, .62], F))
sock = np.exp(-(np.linalg.norm((P - J["Head"] - np.array([0, -.1, .095], F)) * np.array([.55, 1, 1.5], F), axis=1) / .034) ** 2) * face
s_ = s_ * (1 - sock[:, None] * np.array([.5, .68, .62], F))  # insjunkna ögon
s_ = s_ * (.45 + .55 * ao)[:, None]

st = strands(P)
h_ = np.array([.05, .034, .022], F) * (.55 + .8 * ss(.25, .8, st))[:, None] * (.5 + .5 * ao)[:, None]
c = t * cloth[:, None] + s_ * skin[:, None] + h_ * hair[:, None]

# sår: revor med mörkt kött, ljusare vävnad i kanten och torkat blod runt om
fl = fbm(P, 85, 3, 41)
flesh = np.array([.032, .003, .003], F) * (1 - fl)[:, None] * 1.4 + np.array([.12, .02, .016], F) * (ss(.5, .72, fl) * ss(.75, .1, w))[:, None]
wm = ss(.0, .1, w)
rim = ss(-.55, 0, w) * (1 - wm)
c = c * (1 - rim[:, None] * np.array([.55, .86, .88], F))
c = c * (1 - wm[:, None]) + flesh * wm[:, None]
c = np.clip(c, .0015, .6)

rough = cloth * (.74 + .16 * fine - .1 * mudd) + skin * (.5 - .12 * liv + .14 * (fine - .5)) + hair * (.62 + .2 * (1 - st))
rough = rough * (1 - wm) + .36 * wm

# ---------------------------------------------------------------- var blodet hamnar först (1) och sist (0)
dn = mouth[2] - P[:, 2]
front = ss(.35, -.35, N[:, 1])
bib = np.exp(-(np.abs(P[:, 0] - mouth[0]) / (.035 + .3 * np.clip(dn, 0, 1))) ** 2) * ss(-.025, .015, dn) * (1 - ss(.1, .62, dn)) * front * (part("Head", "Neck", "Chest", "Spine") > .4)
arms = part("Hand") * .85 + part("LowerArm") * .5
near = np.zeros(len(P), F)
for at, q in WOUND:
    d = P - at
    d[:, 2] = np.where(d[:, 2] < 0, d[:, 2] * .3, d[:, 2])  # rinner nedåt
    near = np.maximum(near, 1 - np.linalg.norm(d, axis=1) / (q * 3.2))
runs = ridge(noise(P * np.array([52, 52, 3.2], F) + (mid[:, None] - .5) * F(1.6), 70))
spat = np.zeros(len(P), F)
for kk, sd in ((38, 71), (75, 72)):
    spat = np.maximum(spat, ss(.77, .9, noise(P * F(kk), sd)) * ss(.45, .6, noise(P * F(4), sd + 5)))
B = .95 * bib + .62 * arms + .8 * np.clip(near, 0, 1) + .42 * fbm(P, 8, 4, 73) + .2 * runs * (.4 + bib + near.clip(0, 1)) + .3 * spat + .06 * fine - .08 * crease - .1 * hair
o = np.argsort(np.argsort(-B[::1])).astype(F) / len(B)  # andel av kroppen som blir blodig före den här punkten
B = np.clip(1 - o / .62, 0, 1)


def save(name, rgb, a=None):
    A = np.zeros((S, S, 4), F)
    A[on, :3] = rgb
    A[on, 3] = 1 if a is None else a
    m = on.astype(F)
    lv = [(A * m[..., None], m)]
    while lv[-1][1].shape[0] > 1:  # fyll allt utanför öarna med närmaste färg, så att mipmaps inte blöder
        x, y = lv[-1]
        lv.append(tuple((q[::2, ::2] + q[1::2, ::2] + q[::2, 1::2] + q[1::2, 1::2]) / 4 for q in (x, y)))
    f = lv[-1][0] / np.maximum(lv[-1][1], 1e-6)[..., None]
    for x, y in reversed(lv[:-1]):
        f = np.repeat(np.repeat(f, 2, 0), 2, 1)
        f = np.where(y[..., None] > 1e-4, x / np.maximum(y, 1e-6)[..., None], f)
    A = np.clip(f, 0, 1)
    im = bpy.data.images.new(name, S, S, alpha=True)
    im.colorspace_settings.name = "Non-Color"
    im.alpha_mode = "CHANNEL_PACKED"
    im.pixels.foreach_set(A.ravel())
    im.filepath_raw = OUT + NAME + "_" + name + ".png"
    im.file_format = "PNG"
    im.save()


os.makedirs(OUT, exist_ok=True)  # mellanfiler, ingår inte i spelet
open(OUT + ".gdignore", "w").close()
# överdel och underdel har olika färg i originalet: dela tyget i två grupper efter kulör
q = np.log(np.maximum(src, .004))
q = q - q.mean(1, keepdims=True) * .6
m = np.nonzero(cloth > .8)[0]
up, lo = m[P[m, 2] > 1.15], m[(P[m, 2] < .75) & (P[m, 2] > .2)]
cu, cl = np.median(q[up], 0), np.median(q[lo], 0)
du, dl = np.linalg.norm(q - cu, axis=1), np.linalg.norm(q - cl, axis=1)
upper = ss(-.25, .25, (dl - du) / max(np.linalg.norm(cu - cl), 1e-3) + (P[:, 2] - .95) * 1.6)
save("albedo", c ** (1 / 2.2), cloth * (1 - wm) * (.5 + .5 * upper))
save("normal", nor * .5 + .5)
save("orm", np.stack([np.clip(ao * (.6 + .4 * np.where(cloth > .5, crease, 1)), 0, 1), np.clip(rough, .05, 1), B], 1))
print("KLAR", NAME, flush=True)
