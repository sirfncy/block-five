"""Riggar CC0-zombierna i assets/zombies/original och skriver assets/zombies/source.

Körs av tools/rig_zombies.sh (Blender utan fönster). Behövs bara om modellerna byts.
Alla modeller får samma 17 ben. Gång och språng kommer från den riggade mannens
CC0-rörelser, attack och kryp beräknas här. Leder för nya modeller anges i JOINTS.
"""
import math, os, sys
import bpy
from mathutils import Matrix, Quaternion, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC, OUT = ROOT + "/assets/zombies/original/", ROOT + "/assets/zombies/source/"
FRAMES, TRIS, HEIGHT = 16, 6000, 1.8
PARENT = {"Hips": None, "Spine": "Hips", "Chest": "Spine", "Neck": "Chest", "Head": "Neck"}
for s in ("Left", "Right"):
    PARENT.update({s + "UpperArm": "Chest", s + "LowerArm": s + "UpperArm", s + "Hand": s + "LowerArm",
                   s + "UpperLeg": "Hips", s + "LowerLeg": s + "UpperLeg", s + "Foot": s + "LowerLeg"})
NEXT = {"Hips": "Spine", "Spine": "Chest", "Chest": "Neck", "Neck": "Head"}
for s in ("Left", "Right"):
    NEXT.update({s + "UpperArm": s + "LowerArm", s + "LowerArm": s + "Hand", s + "UpperLeg": s + "LowerLeg", s + "LowerLeg": s + "Foot"})
# (x, z) i meter för en 1,8 m hög figur. Djupet mäts i modellen.
JOINTS = {
    "office": dict(hips=.90, spine=1.05, chest=1.25, neck=1.50, head=1.56, sh=(.21, 1.40), el=(.355, 1.17), wr=(.40, 1.02), hip=(.10, .86), kn=(.19, .50), an=(.20, .12)),
    "shambler": dict(hips=.90, spine=1.05, chest=1.25, neck=1.52, head=1.58, sh=(.22, 1.42), el=(.43, 1.24), wr=(.55, 1.04), hip=(.10, .86), kn=(.13, .47), an=(.17, .11)),
    "woman": dict(hips=.92, spine=1.07, chest=1.27, neck=1.52, head=1.60, sh=(.165, 1.42), el=(.31, 1.25), wr=(.405, 1.38), hip=(.09, .88), kn=(.09, .50), an=(.12, .10)),
}


def load(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]


def rot(m):
    return m.to_quaternion().normalized()


def read_man():
    """Leder och rörelser (världsrotation relativt viloläget) ur den riggade mannen."""
    objs = load(SRC + "man_rigged_mint.glb")
    arm = next(o for o in objs if o.type == "ARMATURE")
    rest = {b.name: arm.data.bones[b.name].head_local.copy() for b in arm.data.bones}
    clips = {}
    for key, action in (("walk", "zombie-walk"), ("run", "sprint")):
        act = bpy.data.actions[action]
        arm.animation_data_create()
        for t in arm.animation_data.nla_tracks:
            t.mute = True
        arm.animation_data.action = act
        if hasattr(arm.animation_data, "action_slot") and act.slots:
            arm.animation_data.action_slot = act.slots[0]
        a, b = act.frame_range
        frames = []
        for f in range(FRAMES):
            t = a + (b - a) * f / FRAMES
            bpy.context.scene.frame_set(int(t), subframe=t - int(t))
            bpy.context.view_layer.update()
            d = {}
            for pb in arm.pose.bones:
                d[pb.name] = rot(pb.matrix) @ rot(arm.data.bones[pb.name].matrix_local).inverted()
            d["_hip"] = arm.pose.bones["Hips"].head - rest["Hips"]
            frames.append(d)
        # ta bort förflyttning framåt, behåll gung
        my = sum(fr["_hip"].y for fr in frames) / FRAMES
        for fr in frames:
            fr["_hip"] = Vector((fr["_hip"].x, (fr["_hip"].y - my) * .5, fr["_hip"].z))
        clips[key] = frames
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix()
    mesh = next(o for o in objs if o.type == "MESH" and len(o.data.vertices) > 1000)
    bpy.context.view_layer.update()
    mesh.parent = None
    for m in list(mesh.modifiers):
        mesh.modifiers.remove(m)
    mesh.vertex_groups.clear()
    for o in objs:
        if o is not mesh:
            bpy.data.objects.remove(o)
    return mesh, rest, clips


def prep(mesh):
    bpy.ops.object.select_all(action="DESELECT")
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = mesh
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=1e-5)
    bpy.ops.object.mode_set(mode="OBJECT")
    vs = mesh.data.vertices
    lo = min(v.co.z for v in vs)
    k = HEIGHT / (max(v.co.z for v in vs) - lo)
    for v in vs:
        v.co = Vector((v.co.x * k, v.co.y * k, (v.co.z - lo) * k))


def drop_plate(mesh):
    """Kontorsarbetaren står på en platta: ta bort den."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < .028], context="VERTS")
    bm.to_mesh(mesh.data)
    bm.free()


def joints(mesh, j):
    vs = [v.co for v in mesh.data.vertices]

    def depth(x, z, r):
        ys = [c.y for c in vs if abs(c.x - x) < r and abs(c.z - z) < r]
        return (min(ys) + max(ys)) / 2 if ys else 0.0
    p = {n: Vector((0, depth(0, j[k], .06), j[k])) for n, k in (("Hips", "hips"), ("Spine", "spine"), ("Chest", "chest"), ("Neck", "neck"), ("Head", "head"))}
    for s, sg in (("Left", 1), ("Right", -1)):
        for n, k, r in (("UpperArm", "sh", .04), ("LowerArm", "el", .04), ("Hand", "wr", .035), ("UpperLeg", "hip", .05), ("LowerLeg", "kn", .05), ("Foot", "an", .05)):
            x, z = j[k]
            p[s + n] = Vector((sg * x, depth(sg * x, z, r), z))
    return p


def direction(p, b):
    if b in NEXT:
        return (p[NEXT[b]] - p[b]).normalized()
    if b.endswith("Hand"):
        return (p[b] - p[PARENT[b]]).normalized()
    if b.endswith("Foot"):
        return Vector((0, -1, -.25)).normalized()
    return Vector((0, 0, 1))


def make_rig(name, mesh, p):
    data = bpy.data.armatures.new(name)
    arm = bpy.data.objects.new("Skeleton", data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for b in PARENT:
        e = data.edit_bones.new(b)
        e.head = p[b]
        ln = (p[NEXT[b]] - p[b]).length if b in NEXT else (.2 if b == "Head" else .13)
        e.tail = p[b] + direction(p, b) * max(ln, .03)
        if PARENT[b]:
            e.parent = data.edit_bones[PARENT[b]]
    bpy.ops.object.mode_set(mode="OBJECT")
    mesh.select_set(True)
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    fix_weights(mesh, p)
    return arm


def fix_weights(mesh, p):
    """Fyll i det Blenders värmeviktning missar: närmaste ben tar över."""
    idx = {g.name: g for g in mesh.vertex_groups}
    n = 0
    for v in mesh.data.vertices:
        if sum(g.weight for g in v.groups) > .05:
            continue
        n += 1
        best = min(PARENT, key=lambda b: seg(v.co, p[b], p[NEXT[b]] if b in NEXT else p[b] + direction(p, b) * .15))
        idx[best].add([v.index], 1.0, "REPLACE")
    print("  vikter ifyllda:", n, "av", len(mesh.data.vertices))
    bpy.context.view_layer.objects.active = mesh
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)


def seg(c, a, b):
    d = b - a
    t = max(0, min(1, (c - a).dot(d) / max(d.length_squared, 1e-9)))
    return (c - a - d * t).length


def aim(parent_q, rest_dir, want):
    """Vrid benet så att det pekar åt want, med minsta möjliga vridning från föräldern."""
    return (parent_q @ rest_dir).rotation_difference(want.normalized()) @ parent_q


def vec(s, x, y, z):
    return Vector((s * x, y, z))


def procedural(kind, f, p, base):
    """base = gångens rotationer (attack lånar benen). Framåt är -Y."""
    w = 2 * math.pi * f / FRAMES
    d = {}
    if kind == "attack":
        d.update(base)
        lean = Quaternion((1, 0, 0), math.radians(20 + 9 * math.sin(w)))
        for b in ("Spine", "Chest", "Neck", "Head"):
            d[b] = lean @ base[b]
        for s, sg, ph in (("Left", 1, 0), ("Right", -1, math.pi)):
            a = math.sin(w + ph)
            up = aim(d["Chest"], direction(p, s + "UpperArm"), vec(sg, .3, -1, .05 + .55 * a))
            d[s + "UpperArm"] = up
            d[s + "LowerArm"] = aim(up, direction(p, s + "LowerArm"), vec(sg, -.05, -1, .1 + .45 * math.sin(w + ph - .9)))
            d[s + "Hand"] = d[s + "LowerArm"]
        d["_hip"] = Vector((0, 0, -.03))
    elif kind == "crawl":
        tw = .22 * math.sin(w)
        body = Quaternion((0, 0, 1), tw) @ Quaternion((1, 0, 0), math.radians(74))
        hipq = Quaternion((0, 0, 1), -tw) @ Quaternion((1, 0, 0), math.radians(82))
        d["Hips"] = hipq
        d["Spine"] = d["Chest"] = body
        d["Neck"] = Quaternion((1, 0, 0), math.radians(45))
        d["Head"] = Quaternion((0, 0, 1), tw) @ Quaternion((1, 0, 0), math.radians(18))
        for s, sg, ph in (("Left", 1, 0), ("Right", -1, math.pi)):
            r = .5 + .5 * math.sin(w + ph)  # 1 = sträckt framåt, 0 = draget bakåt
            up = aim(body, direction(p, s + "UpperArm"), vec(sg, .55 - .15 * r, -1.0 * r + .1, -.22 + .12 * r))
            d[s + "UpperArm"] = up
            d[s + "LowerArm"] = aim(up, direction(p, s + "LowerArm"), vec(sg, -.1, -1, -.38 + .3 * r))
            d[s + "Hand"] = d[s + "LowerArm"]
            leg = aim(hipq, direction(p, s + "UpperLeg"), vec(sg, .2 + .25 * r, 1, -.1))
            d[s + "UpperLeg"] = leg
            d[s + "LowerLeg"] = aim(leg, direction(p, s + "LowerLeg"), vec(sg, .05, 1, .05 + .12 * (1 - r)))
            d[s + "Foot"] = aim(d[s + "LowerLeg"], direction(p, s + "Foot"), vec(sg, .1, 1, -.2))
        d["_hip"] = Vector((0, 0, -p["Hips"].z + .16))
    return d


def retarget(fr, p, man, run, f):
    """Mannens världsrotationer + rättning för att modellens vilopose är en annan."""
    fix = {}
    d = {"_hip": fr["_hip"].copy()}
    for b in PARENT:
        q = fix.get(PARENT[b], Quaternion())
        if b[:4] in ("Left", "Righ") and b in NEXT:
            q = (q @ direction(p, b)).rotation_difference(direction(man, b)) @ q
        elif not (b.endswith("Hand") or b.endswith("Foot")):
            q = Quaternion()
        fix[b] = q
        d[b] = fr[b] @ q
    if run:  # språng med armarna sträckta efter bilen
        w = 2 * math.pi * f / FRAMES
        lean = Quaternion((1, 0, 0), math.radians(8))
        for b in ("Spine", "Chest", "Neck", "Head"):
            d[b] = lean @ d[b]
        for s, sg, ph in (("Left", 1, 0), ("Right", -1, math.pi)):
            a = math.sin(w + ph)
            up = aim(d["Chest"], direction(p, s + "UpperArm"), vec(sg, .3, -1, -.12 + .32 * a))
            d[s + "UpperArm"] = up
            d[s + "LowerArm"] = aim(up, direction(p, s + "LowerArm"), vec(sg, .02, -1, .2 + .28 * a))
            d[s + "Hand"] = d[s + "LowerArm"]
    return d


def animate(arm, mesh, p, man, clips):
    leg = p["Hips"].z / man["Hips"].z
    bpy.context.scene.render.fps = FRAMES
    arm.animation_data_create()
    for name in ("walk", "run", "attack", "crawl"):
        act = bpy.data.actions.new(name)
        arm.animation_data.action = act
        for f in range(FRAMES + 1):
            k = f % FRAMES
            walk = retarget(clips["walk"][k], p, man, False, k)
            d = {"walk": walk}.get(name) or (retarget(clips["run"][k], p, man, True, k) if name == "run" else procedural(name, k, p, walk))
            mats = {}
            if name != "crawl":  # blicken upp mot bytet, inte ner i asfalten
                up = Quaternion((1, 0, 0), math.radians({"walk": -14, "run": -20, "attack": -30}[name]))
                d["Neck"] = Quaternion().slerp(up, .5) @ d["Neck"]
                d["Head"] = up @ d["Head"]
            for b, par in PARENT.items():
                rest = arm.data.bones[b].matrix_local
                q = d[b] @ rot(rest)
                if par:
                    pos = mats[par] @ (arm.data.bones[par].matrix_local.inverted() @ p[b])
                else:
                    pos = p[b] + d["_hip"] * leg
                mats[b] = Matrix.LocRotScale(pos, q, None)
            for b, par in PARENT.items():
                rest = arm.data.bones[b].matrix_local
                local = (arm.data.bones[par].matrix_local.inverted() @ rest) if par else rest
                m = local.inverted() @ (mats[par].inverted() @ mats[b] if par else mats[b])
                pb = arm.pose.bones[b]
                pb.rotation_mode = "QUATERNION"
                pb.matrix_basis = m
                pb.keyframe_insert("rotation_quaternion", frame=f)
                pb.keyframe_insert("location", frame=f)
        tr = arm.animation_data.nla_tracks.new()
        tr.name = name
        st = tr.strips.new(name, 0, act)
        st.name = name
        arm.animation_data.action = None


def finish(name, mesh, arm):
    m = mesh.modifiers.new("dec", "DECIMATE")
    tris = sum(len(q.vertices) - 2 for q in mesh.data.polygons)
    m.ratio = min(1.0, TRIS / tris)
    bpy.context.view_layer.objects.active = mesh
    while mesh.modifiers[0].name != "dec":
        bpy.ops.object.modifier_move_up(modifier="dec")
    bpy.ops.object.modifier_apply(modifier="dec")
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    bpy.ops.object.select_all(action="DESELECT")
    mesh.select_set(True)
    arm.select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT + name + ".glb", use_selection=True, export_animations=True, export_animation_mode="NLA_TRACKS",
                              export_force_sampling=False, export_image_format="JPEG", export_jpeg_quality=88, export_yup=True)
    print("KLAR", name, sum(len(q.vertices) - 2 for q in mesh.data.polygons), "trianglar")


def main():
    os.makedirs(OUT, exist_ok=True)
    for name in ("man", "office", "shambler", "woman"):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mesh, man, clips = read_man()
        p = man
        if name != "man":
            bpy.data.objects.remove(mesh)
            mesh = next(o for o in load(SRC + name + "_mint.glb") if o.type == "MESH")
        else:
            prep(mesh)
        if name != "man":
            prep(mesh)
            if name == "office":
                drop_plate(mesh)
                prep(mesh)
            p = joints(mesh, JOINTS[name])
        arm = make_rig(name, mesh, p)
        animate(arm, mesh, p, man, clips)
        finish(name, mesh, arm)


main()
