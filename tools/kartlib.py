"""Verktygslåda för tools/build_karts.py. Allt anges i Godots koordinater: x höger, y upp, -z framåt."""
import math, random
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector, Euler, Quaternion, noise
from mathutils.bvhtree import BVHTree

# ytans nummer läses av shaders/car_paint.gdshader (COLOR.r * 16)
RUBBER, WOOD, SHEET, STEEL, CHROME, IRON, LEATHER, FABRIC, CONCRETE, RED, BRASS, STRAP, PLASTIC, BURNT, WHITE, HAZARD = range(16)
V = Vector


def b(v):  # Godot -> Blender
    return Vector((v[0], -v[2], v[1]))


def frame(axis):
    a = V(axis).normalized()
    u = a.cross(V((0, 1, 0)) if abs(a.y) < 0.95 else V((1, 0, 0))).normalized()
    return a, u, a.cross(u).normalized()


class Part:
    def __init__(self, name):
        self.name, self.v, self.f = name, [], []  # f: (index, yta, färgmottaglighet, slitage)
        self.rng = random.Random(name)

    # ---- grund
    def add(self, verts, faces, m, p, wear=0.0):
        o = len(self.v)
        self.v += [V(q) for q in verts]
        for i, f in enumerate(faces):
            self.f.append(([o + k for k in f], m, p, wear[i] if isinstance(wear, list) else wear))

    def bm(self, bm, m, p, bev=0.0, seg=1, xf=None, dent=0.0):
        edge = set()
        if bev > 0:
            es = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.5]
            r = bmesh.ops.bevel(bm, geom=es, offset=bev, segments=seg, profile=0.6, affect="EDGES", clamp_overlap=True)
            edge = set(r["faces"])
        if dent > 0:
            for v in bm.verts:
                v.co += V([math.sin(v.co.x * 9 + v.co.y * 13 + self.rng.random() * .3), math.sin(v.co.y * 11 + v.co.z * 7), math.sin(v.co.z * 12 + v.co.x * 8)]) * dent
        bm.verts.index_update()
        vs = [(xf @ v.co) if xf else v.co.copy() for v in bm.verts]
        fs, w = [], []
        for f in bm.faces:
            fs.append([v.index for v in f.verts])
            w.append(1.0 if f in edge else 0.0)
        self.add(vs, fs, m, p, w)
        bm.free()

    # ---- former
    def box(self, c, s, r=(0, 0, 0), m=SHEET, p=1.0, bev=0.006, seg=1, cuts=0, dent=0.0):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            v.co = V((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
        if cuts:
            bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
        self.bm(bm, m, p, min(bev, min(s) * 0.3), seg, Matrix.Translation(c) @ Euler(r).to_matrix().to_4x4(), dent)

    def lathe(self, prof, at, axis, n=24, m=STEEL, p=0.0, closed=False, wear=0.0, squash=None):
        """prof: [(radie, läge längs axeln)]"""
        a, u, w = frame(axis)
        vs, fs = [], []
        for i in range(n):
            t = math.tau * i / n
            d = u * math.cos(t) + w * math.sin(t)
            vs += [V(at) + d * r + a * h for r, h in prof]
        k = len(prof)
        for i in range(n):
            j = (i + 1) % n
            for q in range(k if closed else k - 1):
                r = (q + 1) % k
                if prof[q][0] < 1e-6 and prof[r][0] < 1e-6:
                    continue
                f = [i * k + q, i * k + r, j * k + r, j * k + q]
                if prof[r][0] < 1e-6:
                    f = [i * k + q, i * k + r, j * k + q]
                elif prof[q][0] < 1e-6:
                    f = [i * k + q, i * k + r, j * k + r]
                fs.append(f)
        self.add(vs, fs, m, p, wear)

    def cyl(self, a, b_, r, r2=None, m=STEEL, p=0.0, n=14, bev=0.004):
        a, b_ = V(a), V(b_)
        L = (b_ - a).length
        r2 = r if r2 is None else r2
        e = min(bev, r * 0.4, L * 0.3)
        pr = [(0, 0), (max(r - e, 0), 0), (r, e), (r2, L - e), (max(r2 - e, 0), L), (0, L)]
        self.lathe(pr, a, b_ - a, n, m, p)

    def smooth(self, pts, fil, n=5):
        """Rundar hörnen i en bruten linje, som ett bockat rör."""
        P = [V(q) for q in pts]
        out = [P[0]]
        for i in range(1, len(P) - 1):
            a, c, d = P[i - 1], P[i], P[i + 1]
            l = min(fil, (a - c).length * 0.48, (d - c).length * 0.48)
            s, e = c + (a - c).normalized() * l, c + (d - c).normalized() * l
            for k in range(n + 1):
                t = k / n
                out.append(s * (1 - t) ** 2 + c * 2 * t * (1 - t) + e * t * t)
        return out + [P[-1]]

    def tube(self, pts, r, m=STEEL, p=0.0, n=10, fil=0.08, bend=5, loop=False, wob=0.0, square=False):
        P = self.smooth(pts, fil, bend) if fil > 0 and len(pts) > 2 and not loop else [V(q) for q in pts]
        if square:
            n = 4
        N = len(P)
        tang = [((P[(i + 1) % N] - P[i - 1]) if loop else (P[min(i + 1, N - 1)] - P[max(i - 1, 0)])).normalized() for i in range(N)]
        _, u, _ = frame(tang[0])
        vs, fs = [], []
        for i in range(N):
            u = (u - tang[i] * u.dot(tang[i])).normalized()
            w = tang[i].cross(u)
            rr = r * (1 + (self.rng.random() - 0.5) * wob)
            for k in range(n):
                t = math.tau * (k + (0.5 if square else 0)) / n
                vs.append(P[i] + (u * math.cos(t) + w * math.sin(t)) * rr * (1.414 if square else 1))
        for i in range(N if loop else N - 1):
            j = (i + 1) % N
            for k in range(n):
                q = (k + 1) % n
                fs.append([i * n + k, i * n + q, j * n + q, j * n + k])
        if not loop:
            fs += [list(range(n))[::-1], [(N - 1) * n + k for k in range(n)]]
        self.add(vs, fs, m, p)

    def grid(self, fn, nu, nv, th=0.0, m=SHEET, p=1.0, wrap=False):
        """Böjd plåt eller dyna: fn(u, v) -> punkt. th > 0 ger tjocklek."""
        A = [[V(fn(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
        Nn = [[None] * (nv + 1) for _ in range(nu + 1)]
        for i in range(nu + 1):
            for j in range(nv + 1):
                du = A[min(i + 1, nu)][j] - A[max(i - 1, 0)][j]
                dv = A[i][min(j + 1, nv)] - A[i][max(j - 1, 0)]
                c = du.cross(dv)
                Nn[i][j] = c.normalized() if c.length > 1e-9 else V((0, 1, 0))
        k = nv + 1
        vs = [A[i][j] + Nn[i][j] * th / 2 for i in range(nu + 1) for j in range(k)]
        fs = [[i * k + j, (i + 1) * k + j, (i + 1) * k + j + 1, i * k + j + 1] for i in range(nu) for j in range(nv)]
        w = [0.0] * len(fs)
        if th > 0:
            o = len(vs)
            vs += [A[i][j] - Nn[i][j] * th / 2 for i in range(nu + 1) for j in range(k)]
            fs += [[o + x for x in f[::-1]] for f in fs]
            w += [0.0] * (len(fs) - len(w))
            rim = [(i, 0) for i in range(nu + 1)] + [(nu, j) for j in range(1, nv + 1)] + [(i, nv) for i in range(nu - 1, -1, -1)] + [(0, j) for j in range(nv - 1, 0, -1)]
            for q in range(len(rim)):
                a, c = rim[q], rim[(q + 1) % len(rim)]
                x, y = a[0] * k + a[1], c[0] * k + c[1]
                fs.append([y, x, o + x, o + y])
                w.append(1.0)
        self.add(vs, fs, m, p, w)

    def plate(self, outline, holes, at, ax, ay, th, m=SHEET, p=1.0, bev=0.003, fil=0.0):
        """Utskuren plåt eller skiva. outline i (a, b) längs riktningarna ax, ay. holes: [(a, b, r)]"""
        cu = bpy.data.curves.new("c", "CURVE")
        cu.dimensions, cu.fill_mode, cu.extrude, cu.bevel_depth, cu.bevel_resolution = "2D", "BOTH", th / 2 - bev, bev, 0
        pts = outline
        if fil > 0:
            n = len(pts)
            pts = []
            for i in range(n):
                s = self.smooth([outline[i - 1] + (0,), outline[i] + (0,), outline[(i + 1) % n] + (0,)], fil, 3)
                pts += [(q.x, q.y) for q in s[1:-1]]
        loops = [pts] + [[(h[0] + h[2] * math.cos(t * math.tau / 12), h[1] + h[2] * math.sin(t * math.tau / 12)) for t in range(12)] for h in holes]
        for L in loops:
            s = cu.splines.new("POLY")
            s.points.add(len(L) - 1)
            for q, l in zip(s.points, L):
                q.co = (l[0], l[1], 0, 1)
            s.use_cyclic_u = True
        ob = bpy.data.objects.new("c", cu)
        bpy.context.scene.collection.objects.link(ob)
        me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        X, Y = V(ax).normalized(), V(ay).normalized()
        Z = X.cross(Y)
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        fs, w = [], []
        bm.verts.index_update()
        for f in bm.faces:
            fs.append([v.index for v in f.verts])
            w.append(1.0 if 0.2 < abs(f.normal.z) < 0.95 else 0.0)
        self.add([V(at) + X * v.co.x + Y * v.co.y + Z * v.co.z for v in bm.verts], fs, m, p, w)
        bm.free()
        bpy.data.objects.remove(ob)
        bpy.data.curves.remove(cu)

    def ball(self, c, s, m=STEEL, p=0.0, n=16, k=10):
        pr = [(max(0, math.sin(math.pi * i / k)), -math.cos(math.pi * i / k)) for i in range(k + 1)]
        o = len(self.v)
        self.lathe(pr, (0, 0, 0), (0, 1, 0), n, m, p)
        for i in range(o, len(self.v)):
            q = self.v[i]
            self.v[i] = V((c[0] + q.x * s[0], c[1] + q.y * s[1], c[2] + q.z * s[2]))

    # ---- detaljer
    def bolt(self, at, nrm, r=0.011, m=STEEL):
        a = V(nrm).normalized()
        at = V(at)
        self.lathe([(r * 1.65, 0), (r * 1.6, r * .3), (r * 1.0, r * .32)], at, a, 12, m, 0.0)
        self.lathe([(r, 0), (r, r * .75), (r * .82, r * .95), (0, r * .95)], at + a * r * .3, a, 6, m, 0.0, wear=0.6)

    def rivets(self, a, c, n, nrm, r=0.007, m=STEEL, p=0.6):
        for i in range(n):
            q = V(a).lerp(V(c), (i + .5) / n)
            self.lathe([(r, 0), (r * .8, r * .5), (0, r * .75)], q, nrm, 7, m, p)

    def weld(self, a, c, r=0.007):
        a, c = V(a), V(c)
        n = max(3, int((c - a).length / 0.012))
        self.tube([a.lerp(c, i / n) for i in range(n + 1)], r, BURNT, 0.0, 6, 0, wob=0.7)

    def ring_weld(self, c, axis, r, w=0.006):
        a, u, k = frame(axis)
        self.tube([V(c) + (u * math.cos(t * math.tau / 18) + k * math.sin(t * math.tau / 18)) * r for t in range(18)], w, BURNT, 0, 5, 0, loop=True, wob=.7)

    def spring(self, a, c, R, wire, turns, m=RED, p=0.8, n=12):
        ax, u, w = frame(V(c) - V(a))
        L = (V(c) - V(a)).length
        N = int(turns * n)
        self.tube([V(a) + ax * L * i / N + (u * math.cos(math.tau * i / n) + w * math.sin(math.tau * i / n)) * R for i in range(N + 1)], wire, m, p, 6, 0)

    def chain(self, pts, link=0.05, r=0.007, m=STEEL):
        P = self.smooth(pts, .1, 6)
        L = [0]
        for i in range(1, len(P)):
            L.append(L[-1] + (P[i] - P[i - 1]).length)
        n = int(L[-1] / (link * .72))
        for q in range(n):
            d = (q + .5) / n * L[-1]
            i = next(k for k in range(1, len(L)) if L[k] >= d)
            c = P[i - 1].lerp(P[i], (d - L[i - 1]) / max(1e-6, L[i] - L[i - 1]))
            a, u, w = frame(P[i] - P[i - 1])
            s = u if q % 2 else w
            loop = [c + a * math.cos(t * math.tau / 10) * link * .5 + s * math.sin(t * math.tau / 10) * link * .3 for t in range(10)]
            self.tube(loop, r, m, 0, 5, 0, loop=True)

    def fins(self, c, axis, r, L, n, m=IRON, sq=1.0, core=.72):
        a = V(axis).normalized()
        pr = []
        for i in range(n):
            x = -L / 2 + L * i / n
            pr += [(r * core, x), (r, x + L / n * .22), (r, x + L / n * .5), (r * core, x + L / n * .72)]
        self.lathe([(0, -L / 2)] + pr + [(r * core, L / 2), (0, L / 2)], c, a, 20, m, 0.0)

    # ---- till Blender-objekt
    def build(self, ao_rays=20, reach=0.3):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([b(v) for v in self.v], [], [f[0] for f in self.f])
        bm = bmesh.new()
        bm.from_mesh(me)
        ids = bm.faces.layers.int.new("i")
        for i, f in enumerate(bm.faces):
            f[ids] = i
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        order = [f[ids] for f in bm.faces]
        bm.to_mesh(me)
        bm.free()
        me.attributes.remove(me.attributes["i"])
        for q in me.polygons:
            q.use_smooth = True
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        me.set_sharp_from_angle(angle=math.radians(48))
        md = ob.modifiers.new("n", "WEIGHTED_NORMAL")
        md.keep_sharp, md.weight = True, 60
        bpy.ops.object.modifier_apply(modifier="n")
        ob.select_set(False)
        # skuggning per hörn: hur mycket av omgivningen ser punkten?
        tree = BVHTree.FromPolygons([v.co for v in me.vertices], [q.vertices[:] for q in me.polygons])
        rng = np.random.default_rng(5)
        d = rng.normal(size=(ao_rays, 3))
        dirs = [V(x).normalized() for x in d]
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        cache = {}
        # läs allt en gång: varje uppslag i corner_normals räknar annars om hela modellen
        L = len(me.loops)
        nor, vix, out = np.empty(L * 3, np.float32), np.empty(L, np.int32), np.empty((L, 4), np.float32)
        me.corner_normals.foreach_get("vector", nor)
        me.loops.foreach_get("vertex_index", vix)
        nor, pos = nor.reshape(-1, 3).tolist(), [v.co.copy() for v in me.vertices]
        vix = vix.tolist()
        for pi, q in enumerate(me.polygons):
            _, m, p, w = self.f[order[pi]]
            for li in q.loop_indices:
                vi, n = vix[li], V(nor[li])
                key = (vi, round(n.x, 1), round(n.y, 1), round(n.z, 1))
                if key not in cache:
                    o, hit = pos[vi] + n * 0.004, 0.0
                    for r in dirs:
                        r = r if r.dot(n) > 0 else -r
                        h = tree.ray_cast(o, (r + n * .35).normalized(), reach)
                        if h[0] is not None:
                            hit += 1.0 - h[3] / reach * .7
                    cache[key] = max(0.0, 1.0 - hit / ao_rays * 1.15)
                out[li] = ((m + .5) / 16.0, p, cache[key], w)
        col.data.foreach_set("color", out.ravel())
        me.color_attributes.active_color = col
        return ob


def _font():
    import os
    return bpy.data.fonts.load(os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/assets/fonts/BarlowCondensed-BlackItalic.ttf", check_existing=True)


def text(self, s, at, ax, ay, h, m=WHITE, p=0.0, th=0.004, around=None):
    """Upphöjda bokstäver. around=(centrum, axel, radie) böjer texten runt ett däck."""
    cu = bpy.data.curves.new("t", "FONT")
    cu.body, cu.font, cu.size, cu.extrude, cu.resolution_u = s, _font(), h * 1.38, th / 2, 2
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    ob = bpy.data.objects.new("t", cu)
    bpy.context.scene.collection.objects.link(ob)
    me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    X, Y = V(ax).normalized(), V(ay).normalized()
    Z = X.cross(Y)
    vs = []
    for v in me.vertices:
        if around:
            c, r = V(around[0]), around[1]
            t = around[2] - v.co.x / r
            vs.append(c + (X * math.cos(t) + Y * math.sin(t)) * (r + v.co.y) + Z * v.co.z)
        else:
            vs.append(V(at) + X * v.co.x + Y * v.co.y + Z * v.co.z)
    self.add(vs, [q.vertices[:] for q in me.polygons], m, p)
    bpy.data.objects.remove(ob)
    bpy.data.curves.remove(cu)


def flesh(self, limbs, m, p=0.0, voxel=0.014, smooth=4, fold=0.0, freq=22.0, tris=2500, steps=.45):
    """Mjuka former (kropp, kläder, dynor): kapslar [(a, b, ra, rb)] som smälts ihop till en yta.
    fold = djup på vecken i meter. De löper tvärs över varje lem och är tätast vid lederna."""
    bm = bmesh.new()
    L = [(V(a), V(c), ra, rb) for a, c, ra, rb in limbs]
    for a, c, ra, rb in L:
        n = max(1, int((c - a).length / (min(ra, rb) * steps)))
        for i in range(n + 1):
            t = i / n
            bmesh.ops.create_icosphere(bm, subdivisions=3 if steps < .4 else 2, radius=ra + (rb - ra) * t, matrix=Matrix.Translation(a.lerp(c, t)))
    me = bpy.data.meshes.new("fl")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("fl", me)
    bpy.context.scene.collection.objects.link(ob)
    r = ob.modifiers.new("r", "REMESH")
    r.mode, r.voxel_size = "VOXEL", voxel
    s = ob.modifiers.new("s", "SMOOTH")
    s.iterations, s.factor = smooth, 0.6
    d = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    me2 = d.copy()
    if fold > 0:
        ns = [v.normal.copy() for v in me2.vertices]
        for v, n in zip(me2.vertices, ns):
            q, best = v.co, (9, None, 0, 0)
            for a, c, ra, rb in L:
                ab = c - a
                t = max(0.0, min(1.0, (q - a).dot(ab) / max(ab.length_squared, 1e-9)))
                e = (q - a - ab * t).length - ra - (rb - ra) * t
                if e < best[0]:
                    best = (e, ab.normalized(), t * ab.length, min(t, 1 - t) * ab.length)
            _, ax, along, end = best
            warp = noise.noise(q * 11) * .05 + noise.noise(q * 27 + V((3, 7, 1))) * .016
            ridge = 1 - abs(math.sin((along + warp) * freq * 2))
            deep = .35 + .65 * max(0, 1 - end / .09)
            v.co += n * fold * (ridge ** 2 * deep * (.4 + .9 * abs(noise.noise(q * 9 + V((5, 0, 2))))) + .5 * noise.noise(q * 16))
    ob2 = bpy.data.objects.new("fl2", me2)
    bpy.context.scene.collection.objects.link(ob2)
    n = sum(len(q.vertices) - 2 for q in me2.polygons)
    if n > tris:
        k = ob2.modifiers.new("d", "DECIMATE")
        k.ratio = tris / n
    d = ob2.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    self.add([v.co.copy() for v in d.vertices], [q.vertices[:] for q in d.polygons], m, p)
    bpy.data.objects.remove(ob2)
    bpy.data.objects.remove(ob)


Part.text = text
Part.flesh = flesh
