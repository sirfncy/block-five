"""Gör om nedladdade Poly Haven-modeller (glTF) till lätta spelmodeller i assets/props.

blender -b -P tools/import_props.py -- <mapp med nedladdade modeller>
Per modell: <namn>.glb (utan material), <namn>_{col,nor,arm}.jpg och en rad i props.json.
"""
import json, os, re, sys
import bpy
from mathutils import Matrix, Vector

SRC = sys.argv[sys.argv.index("--") + 1] + "/"
OUT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/assets/props/"
os.makedirs(OUT, exist_ok=True)
# namn: (källa, vilka objekt, max trianglar, texturstorlek, origo: b = golv, w = vägg, t = tak)
SPEC = {
    "car": ("covered_car", "", 9000, 1024, "b"), "barrier": ("concrete_road_barrier_02", "", 2500, 1024, "b"),
    "barrel_a": ("Barrel_01", "", 1500, 512, "b"), "barrel_b": ("barrel_03", "", 1400, 512, "b"),
    "bin": ("metal_trash_can", "metal_trash_can_rust", 3600, 512, "b"), "trashbag": ("trashbag", "", 1800, 512, "b"),
    "lamp_wall": ("industrial_wall_lamp", "", 3000, 512, "w"), "hydrant": ("fire_hydrant", "aged", 5000, 512, "b"),
    "tyre": ("old_tyre", "", 1500, 512, "c"), "utility_box": ("utility_box_01", "", 2500, 512, "b"),
    "manhole": ("water_manhole_cover", "", 1500, 512, "b"), "shutter": ("rollershutter_door", "graffiti", 600, 1024, "b"),
    "shutter_clean": ("rollershutter_door", "door$", 600, 1024, "b"),
    "crate": ("wooden_crate_02", "", 2600, 512, "b"), "cardboard": ("cardboard_box_01", "", 1200, 512, "b"),
    "aircon": ("exterior_aircon_unit", "rusted", 3000, 512, "b"), "rim": ("rusted_wheel_rim_01", "", 2500, 512, "c"),
    "fire_escape": ("modular_fire_escape", "", 11500, 1024, "w"),
    "tool_chest": ("metal_tool_chest", "", 5000, 512, "b"), "shelves": ("steel_frame_shelves_03", "", 6000, 1024, "b"),
    "lamp_hang": ("hanging_industrial_lamp", "", 5000, 512, "t"), "tube": ("mounted_fluorescent_lights", "_f$", 2500, 512, "t"),
    "vice": ("bench_vice_01", "bench_vice", 2800, 512, "b"), "welder": ("portable_welding_cart", "", 9000, 1024, "b"),
    "propane": ("propane_tank", "", 2500, 512, "b"), "jerrycan": ("metal_jerrycan", "", 3000, 512, "b"),
    "toolbox": ("metal_toolbox", "", 5000, 512, "b"), "spraycan": ("spray_paint_bottles", "", 2600, 512, "b"),
    "pipe_wrench": ("pipe_wrench", "", 2200, 512, "c"), "sledge": ("sledgehammer_01", "", 1500, 512, "c"),
    "crowbar": ("crowbar_01", "", 1300, 512, "c"), "hatchet": ("hatchet", "", 1500, 512, "c"), "machete": ("machete", "", 1500, 512, "c"),
    "bat": ("baseball_bat", "", 1000, 512, "c"), "gas_mask": ("old_gas_mask", "", 5000, 512, "c"),
    "medical_box": ("medical_box", "", 2500, 512, "b"), "hand_truck": ("hand_truck", "", 4500, 512, "b"),
    "generator": ("portable_generator", "", 8000, 1024, "b"), "table": ("wooden_table_02", "", 200, 512, "b"),
    "drill_press": ("old_drill_press", "", 7000, 512, "b"), "crate_plastic": ("plastic_crate_02", "", 2000, 512, "b"),
}
man = {}
if "--only" in sys.argv:
    SPEC = {k: SPEC[k] for k in sys.argv[sys.argv.index("--only") + 1].split(",")}
    man = json.load(open(OUT + "props.json"))


def image(sock):
    """Följ noderna bakåt till bilden."""
    if not sock or not sock.is_linked:
        return None
    n = sock.links[0].from_node
    if n.type == "TEX_IMAGE":
        return n.image
    for i in n.inputs:
        r = image(i)
        if r:
            return r


for name, (src, flt, tris, size, org) in SPEC.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC + src + "/m.gltf")
    obs = [o for o in bpy.data.objects if o.type == "MESH" and re.search(flt, o.name) and not o.name.startswith("Icosphere")]
    if src == "fire_hydrant" or src == "metal_trash_can":
        cx = sum(o.matrix_world.translation.x for o in obs) / len(obs)
    for o in bpy.data.objects:
        o.select_set(o in obs)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    if o.data.shape_keys:
        o.shape_key_clear()
    o.data.transform(o.matrix_world)
    o.parent = None
    o.matrix_world = Matrix()
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if n > tris:
        m = o.modifiers.new("d", "DECIMATE")
        m.ratio = tris / n
        bpy.ops.object.modifier_apply(modifier="d")
    v = [q.co for q in o.data.vertices]
    lo, hi = [Vector([f(q[i] for q in v) for i in range(3)]) for f in (min, max)]
    c = (lo + hi) / 2
    z = {"b": lo.z, "w": lo.z, "t": hi.z, "c": c.z}[org]
    o.data.transform(Matrix.Translation(-Vector((c.x, c.y, z))))
    o.name = o.data.name = name
    used = sorted({p.material_index for p in o.data.polygons})
    mats, imgs = [], {}
    for k in used:
        m = o.data.materials[k]
        if re.search("glass|bulb", m.name):
            mats.append("glass" if "glass" in m.name else "bulb")
            continue
        b = next((q for q in m.node_tree.nodes if q.type == "BSDF_PRINCIPLED"), None)
        tri = (image(b.inputs["Base Color"]), image(b.inputs["Normal"]), image(b.inputs["Roughness"]))
        key = tri[0].name
        if key not in imgs:
            imgs[key] = name + ("" if not imgs else str(len(imgs) + 1))
            for im, suf in zip(tri, ("col", "nor", "arm")):
                if im is None:
                    print("SAKNAS", name, m.name, suf)
                    continue
                im = im.copy()
                w, h = im.size
                if max(w, h) > size:
                    im.scale(size * w // max(w, h), size * h // max(w, h))
                im.filepath_raw, im.file_format = OUT + imgs[key] + "_" + suf + ".jpg", "JPEG"
                im.save(quality=84)
        mats.append(imgs[key])
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT + name + ".glb", export_format="GLB", use_selection=True, export_materials="PLACEHOLDER", export_animations=False)
    d = o.dimensions
    man[name] = {"mats": mats, "size": [round(d.x, 2), round(d.z, 2), round(d.y, 2)], "src": src}
    print("PROP", name, sum(len(p.vertices) - 2 for p in o.data.polygons), mats, man[name]["size"])
json.dump(man, open(OUT + "props.json", "w"), indent=1)
