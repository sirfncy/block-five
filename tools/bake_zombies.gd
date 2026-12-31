extends Node
## Bakar CC0-zombies till vertex-animationstexturer (VAT) så att hundratals kan
## ritas i ett enda draw call. Körs av tools/bake_zombies.sh. Behövs bara om
## modellerna i assets/zombies/source byts ut.

const FRAMES := 16
const CLIPS := ["walk", "run", "attack", "crawl"]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/zombies/baked")
	for k in ZombieRenderer.MODELS:
		if not "--only-tex" in OS.get_cmdline_user_args():
			_bake(k)
		_textures(k)
	print("BAKE OK")
	get_tree().quit()


func _clip(ap: AnimationPlayer, want: String) -> String:
	for a in ap.get_animation_list():
		if a == want or a.ends_with("|" + want) or a.ends_with("/" + want):
			return a
	push_error("saknar klipp " + want)
	return ap.get_animation_list()[0]


func _bake(name_: String) -> void:
	var doc := GLTFDocument.new()
	var gs := GLTFState.new()
	assert(doc.append_from_file("res://assets/zombies/source/%s.glb" % name_, gs) == OK)
	var root: Node3D = doc.generate_scene(gs)
	add_child(root)
	var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var srcs: Array[Dictionary] = []
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null:
			continue
		var mesh: ArrayMesh = mi.mesh
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var base := verts.size()
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			verts.append_array(v)
			norms.append_array(a[Mesh.ARRAY_NORMAL])
			uvs.append_array(a[Mesh.ARRAY_TEX_UV])
			for i in a[Mesh.ARRAY_INDEX]:
				idx.append(base + i)
			srcs.append({"mi": mi, "base": base, "n": v.size(), "bones": a[Mesh.ARRAY_BONES], "w": a[Mesh.ARRAY_WEIGHTS]})
	var nv := verts.size()
	var rows: int = FRAMES * CLIPS.size()
	var img_p := Image.create_empty(nv, rows, false, Image.FORMAT_RGBAH)
	var img_n := Image.create_empty(nv, rows, false, Image.FORMAT_RGBA8)
	var lo := Vector3.ONE * 1e9
	var hi := -lo
	var frames: Array[PackedVector3Array] = []
	var fn: Array[PackedVector3Array] = []
	for c in CLIPS:
		var clip := _clip(ap, c)
		var dur := ap.get_animation(clip).length
		for f in FRAMES:
			ap.play(clip)
			ap.seek(dur * f / FRAMES, true)
			var pv := PackedVector3Array()
			var pn := PackedVector3Array()
			pv.resize(nv)
			pn.resize(nv)
			for q in srcs:
				var mi: MeshInstance3D = q.mi
				var sk: Skeleton3D = mi.get_node(mi.skeleton)
				var skin := mi.skin
				var pal: Array[Transform3D] = []
				var to_root := root.global_transform.affine_inverse() * sk.global_transform
				for b in skin.get_bind_count():
					var bone := skin.get_bind_bone(b)
					if bone < 0:
						bone = sk.find_bone(skin.get_bind_name(b))
					pal.append(to_root * sk.get_bone_global_pose(bone) * skin.get_bind_pose(b))
				var per: int = q.bones.size() / q.n
				for i in q.n:
					var p := Vector3.ZERO
					var nn := Vector3.ZERO
					var g: int = q.base + i
					for j in per:
						var w: float = q.w[i * per + j]
						if w > 0.0:
							var x := pal[q.bones[i * per + j]]
							p += (x * verts[g]) * w
							nn += (x.basis * norms[g]) * w
					pv[g] = p
					pn[g] = nn.normalized()
			frames.append(pv)
			fn.append(pn)
			if c == CLIPS[0]:
				for p in pv:
					lo = lo.min(p)
					hi = hi.max(p)
	# modellerna är 1,8 m raka i ryggen. Fötter på marken, tittar mot -Z
	var sc := 1.06
	var mid := Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)
	var turn := Basis(Vector3.UP, PI)
	for r in rows:
		for i in nv:
			var p := turn * ((frames[r][i] - mid) * sc)
			var n := turn * fn[r][i]
			img_p.set_pixel(i, r, Color(p.x, p.y, p.z, 1))
			img_n.set_pixel(i, r, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1))
	var uv2 := PackedVector2Array()
	var rest := PackedVector3Array()
	for i in nv:
		uv2.append(Vector2(i, 0))
		rest.append(turn * ((frames[0][i] - mid) * sc))
	var out := "res://assets/zombies/baked/%s" % name_
	for lod in 2:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = rest
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = idx if lod == 0 else _reduce(rest, norms, uvs, idx)
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		ResourceSaver.save(am, out + "_lod%d.res" % lod, ResourceSaver.FLAG_COMPRESS)
		print(name_, " lod", lod, ": ", arr[Mesh.ARRAY_INDEX].size() / 3, " trianglar")
	ResourceSaver.save(ImageTexture.create_from_image(img_p), out + "_pos.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(ImageTexture.create_from_image(img_n), out + "_nrm.res", ResourceSaver.FLAG_COMPRESS)
	print(name_, " verts=", nv, " höjd=", (hi.y - lo.y))
	root.queue_free()


## Ytorna från tools/skin_zombies.py.
func _textures(name_: String) -> void:
	for t: String in ["albedo", "normal", "orm"]:
		var im := Image.load_from_file(ProjectSettings.globalize_path("res://build/skin/%s_%s.png" % [name_, t]))
		var px := 1024 if t == "orm" else 2048
		if im.get_width() != px:
			im.resize(px, px, Image.INTERPOLATE_LANCZOS)
		im.convert(Image.FORMAT_RGBA8 if t == "albedo" else Image.FORMAT_RGB8)
		im.generate_mipmaps(t == "normal")
		im.compress(Image.COMPRESS_S3TC, {"albedo": Image.COMPRESS_SOURCE_SRGB, "normal": Image.COMPRESS_SOURCE_NORMAL, "orm": Image.COMPRESS_SOURCE_GENERIC}[t])
		ResourceSaver.save(ImageTexture.create_from_image(im), "res://assets/zombies/baked/%s_%s.res" % [name_, t], ResourceSaver.FLAG_COMPRESS)


## Godots egen LOD-generator: färre trianglar, samma vertexlista (= samma VAT).
func _reduce(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array) -> PackedInt32Array:
	var im := ImporterMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(60.0, 25.0, [])
	var best := idx
	for l in im.get_surface_lod_count(0):
		var li := im.get_surface_lod_indices(0, l)
		if li.size() >= 900:
			best = li
	return best
