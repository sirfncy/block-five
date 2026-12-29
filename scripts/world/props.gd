class_name Props
extends RefCounted
## Skannad rekvisita (Poly Haven, CC0) i assets/props. Görs av tools/import_props.py.

const DIR := "res://assets/props/"
static var _list := {}
static var _mesh := {}


static func list() -> Dictionary:
	if _list.is_empty():
		_list = JSON.parse_string(FileAccess.get_file_as_string(DIR + "props.json"))
	return _list


static func size(id: String) -> Vector3:
	var s: Array = list()[id].size
	return Vector3(s[0], s[1], s[2])


static func material(id: String, glow := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if id in ["glass", "bulb"]:
		m.albedo_color = Color(0.9, 0.85, 0.75)
		m.roughness = 0.1
		m.emission_enabled = glow != Color.BLACK
		m.emission = glow
		m.emission_energy_multiplier = 5.0
		return m
	m.albedo_texture = load(DIR + id + "_col.jpg")
	m.normal_enabled = true
	m.normal_texture = load(DIR + id + "_nor.jpg")
	var arm: Texture2D = load(DIR + id + "_arm.jpg")
	m.roughness_texture = arm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic = 1.0
	m.metallic_texture = arm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	return m


## Mesh med färdiga material. Samma mesh delas av alla som frågar.
static func mesh(id: String, glow := Color.BLACK) -> Mesh:
	var key := id + glow.to_html()
	if not _mesh.has(key):
		var root: Node = load(DIR + id + ".glb").instantiate()
		var m: Mesh = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		root.free()
		if glow != Color.BLACK:
			m = m.duplicate()
		var made := {}
		for i in m.get_surface_count():
			var n: String = list()[id].mats[mini(i, list()[id].mats.size() - 1)]
			if not made.has(n):
				made[n] = material(n, glow)
			m.surface_set_material(i, made[n])
		_mesh[key] = m
	return _mesh[key]


static func node(id: String, pos := Vector3.ZERO, yaw := 0.0, glow := Color.BLACK) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh(id, glow)
	n.position = pos
	n.rotation.y = yaw
	return n
