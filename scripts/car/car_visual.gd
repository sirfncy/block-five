class_name CarVisual
extends Node3D
## Bygger bilens utseende av enkla former. Byt mot riktiga modeller genom att
## ändra _shape() – resten av spelet bryr sig bara om delens id.

const WOOD := Color("8a6a45")
const STEEL := Color("6d7278")
const DARK := Color("24272b")
const RUBBER := Color("17181a")
const METALS: Array[Color] = [STEEL, DARK, Color("7a2a20"), Color("a9afb6")]

var mat: ShaderMaterial
var nodes: Array[Node3D] = [] ## samma index som build.all_parts()
var wheel_nodes := {} ## index -> snurrande nod


static func paint_material(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/car_paint.gdshader")
	m.set_shader_parameter("spray", color)
	Mats.feed(m, "wood", "plywood")
	Mats.feed(m, "iron", "rusty_metal_02")
	return m


func setup(build: Build, color: Color, progress := 1.0) -> void:
	for c in get_children():
		c.free()
	nodes.clear()
	wheel_nodes.clear()
	mat = paint_material(color)
	mat.set_shader_parameter("progress", progress)
	for q in build.all_parts():
		var n := part_node(q.id, q.at)
		add_child(n)
		if n.has_meta("spin"):
			wheel_nodes[nodes.size()] = n.get_meta("spin")
		nodes.append(n)
	_driver()


func part_node(id: String, at: Vector3i) -> Node3D:
	var n := Node3D.new()
	n.position = Parts.center(id, at)
	_shape(n, id, at)
	return n


func _add(n: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, col: Color, paint: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.rotation = rot
	m.material_override = mat
	m.set_instance_shader_parameter("base_color", col)
	m.set_instance_shader_parameter("surface", 1.0 if col == WOOD else (2.0 if col in METALS else 0.0))
	var o := (n.position if n.get_parent() == null else Vector3.ZERO) + pos
	m.set_instance_shader_parameter("part_offset", Vector4(o.x, o.y, o.z, paint))
	n.add_child(m)
	return m


static func box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func cyl(r1: float, r2: float, h: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r2
	c.height = h
	c.radial_segments = seg
	c.rings = 0
	return c


func _shape(n: Node3D, id: String, at: Vector3i) -> void:
	var e := Parts.extents(id)
	var d: Dictionary = Parts.DEFS[id]
	var side := signf(at.x - 1.9)
	match d.kind:
		"core":
			_add(n, box(e.x, e.y * 0.62, e.z), Vector3(0, -e.y * 0.18, 0), Vector3.ZERO, WOOD, 1.0)
			_add(n, box(0.06, e.y * 0.55, e.z), Vector3(-e.x * 0.5, e.y * 0.25, 0), Vector3.ZERO, WOOD, 1.0)
			_add(n, box(0.06, e.y * 0.55, e.z), Vector3(e.x * 0.5, e.y * 0.25, 0), Vector3.ZERO, WOOD, 1.0)
			_add(n, box(e.x * 0.8, e.y * 0.75, 0.5), Vector3(0, e.y * 0.45, e.z * 0.34), Vector3.ZERO, STEEL, 0.2)
			_add(n, box(e.x * 0.85, e.y * 0.5, 0.07), Vector3(0, 0.02, -e.z * 0.5), Vector3.ZERO, DARK, 0.0)
			for s in [-0.3, 0.3]:
				_add(n, cyl(0.045, 0.045, 0.6, 8), Vector3(s, 0.5, e.z * 0.42), Vector3(0.5, 0, 0), DARK, 0.0)
		"wheel":
			var spin := Node3D.new()
			n.add_child(spin)
			n.set_meta("spin", spin)
			var r: float = d.r
			var w := 0.2 if id == "wheel_small" else (0.34 if id == "wheel_big" else 0.3)
			_add(spin, cyl(r, r, w, 18), Vector3.ZERO, Vector3(0, 0, PI / 2), RUBBER, 0.0)
			_add(spin, cyl(r * 0.5, r * 0.5, w + 0.03, 6), Vector3.ZERO, Vector3(0, 0, PI / 2), STEEL, 0.9)
			if id == "wheel_big":
				for k in 9:
					var a := TAU * k / 9.0
					_add(spin, box(w + 0.02, 0.07, 0.09), Vector3(0, cos(a), sin(a)) * r, Vector3(a, 0, 0), RUBBER, 0.0)
			_add(n, box(0.22, 0.07, 0.07), Vector3(-side * 0.18, 0, 0), Vector3.ZERO, STEEL, 0.0)
		"axle":
			_add(n, cyl(0.07, 0.07, e.x, 8), Vector3.ZERO, Vector3(0, 0, PI / 2), STEEL, 0.0)
			_add(n, box(0.24, 0.24, 0.24), Vector3.ZERO, Vector3.ZERO, STEEL, 0.5)
		"beam":
			_add(n, box(e.x - 0.14 if id == "beam" else e.x, 0.2, e.z if id == "beam" else e.z - 0.14), Vector3.ZERO, Vector3.ZERO, WOOD if id == "beam" else STEEL, 1.0)
		"front":
			_front(n, id, e)
		"weight":
			_add(n, box(e.x * 0.92, e.y * 0.9, e.z * 0.92), Vector3.ZERO, Vector3.ZERO, Color("8d9196"), 0.35)
			_add(n, cyl(0.03, 0.03, 0.2, 6), Vector3(0, e.y * 0.5, 0), Vector3(0, 0, PI / 2), DARK, 0.0)
		"engine":
			_add(n, box(e.x * 0.8, e.y * 0.6, e.z * 0.8), Vector3(0, -0.05, 0), Vector3.ZERO, Color("7a2a20"), 0.3)
			_add(n, cyl(0.13, 0.13, 0.12, 10), Vector3(0, 0.14, 0), Vector3.ZERO, STEEL, 0.0)
			_add(n, cyl(0.035, 0.035, 0.35, 6), Vector3(0.12, 0.08, 0.2), Vector3(0.9, 0, 0), DARK, 0.0)
		"spoiler":
			_add(n, box(e.x + 0.3, 0.04, 0.34), Vector3(0, 0.16, 0), Vector3(-0.22, 0, 0), WOOD, 1.0)
			for s in [-0.45, 0.45]:
				_add(n, box(0.05, 0.4, 0.2), Vector3(s, -0.03, 0), Vector3.ZERO, STEEL, 0.4)
		"lamp":
			_add(n, cyl(0.15, 0.09, 0.2, 10), Vector3(0, 0, 0), Vector3(-PI / 2, 0, 0), STEEL, 0.5)
			var glass := MeshInstance3D.new()
			glass.mesh = cyl(0.13, 0.13, 0.03, 10)
			glass.position = Vector3(0, 0, -0.11)
			glass.rotation = Vector3(PI / 2, 0, 0)
			var gm := StandardMaterial3D.new()
			gm.albedo_color = Color("fff3cf")
			gm.emission_enabled = true
			gm.emission = Color("fff0c0")
			gm.emission_energy_multiplier = 4.0
			glass.material_override = gm
			n.add_child(glass)
			n.set_meta("glass", gm)
			_add(n, box(0.05, 0.25, 0.05), Vector3(0, -0.12, 0.05), Vector3.ZERO, DARK, 0.0)


func _front(n: Node3D, id: String, e: Vector3) -> void:
	match id:
		"plow":
			for s in [-1.0, 1.0]:
				_add(n, box(e.x * 0.68, e.y * 1.15, 0.06), Vector3(s * e.x * 0.29, 0.02, 0.02), Vector3(0.12, s * -0.55, 0), STEEL, 1.0)
			_add(n, box(0.09, e.y * 1.2, 0.09), Vector3(0, 0.02, -0.24), Vector3(0, PI / 4, 0), DARK, 0.0)
		"wedge":
			_add(n, box(e.x * 1.15, 0.05, 0.62), Vector3(0, 0, -0.05), Vector3(0.75, 0, 0), STEEL, 1.0)
			for s in [-0.4, 0.0, 0.4]:
				_add(n, box(0.05, 0.3, 0.35), Vector3(s, -0.05, 0.08), Vector3.ZERO, DARK, 0.0)
		"spikes":
			_add(n, box(e.x * 1.1, 0.16, 0.1), Vector3(0, 0, 0.1), Vector3.ZERO, WOOD, 1.0)
			for k in 7:
				_add(n, cyl(0.0, 0.035, 0.42, 5), Vector3((k - 3) * 0.2, 0.0, -0.13), Vector3(-PI / 2, 0, 0), Color("a9afb6"), 0.0)
		"bullbar":
			for y in [-0.12, 0.1]:
				_add(n, cyl(0.05, 0.05, e.x * 1.1, 8), Vector3(0, y, -0.1), Vector3(0, 0, PI / 2), STEEL, 1.0)
			for s in [-0.42, 0.0, 0.42]:
				_add(n, cyl(0.04, 0.04, 0.42, 8), Vector3(s, 0, -0.1), Vector3.ZERO, STEEL, 0.6)
				_add(n, box(0.06, 0.06, 0.3), Vector3(s, -0.05, 0.08), Vector3.ZERO, DARK, 0.0)
		"mattress":
			_add(n, box(e.x * 1.1, e.y * 1.25, 0.26), Vector3(0, 0.05, 0), Vector3.ZERO, Color("c9c3b4"), 0.8)
			for s in [-0.3, 0.3]:
				_add(n, box(0.05, e.y * 1.3, 0.29), Vector3(s, 0.05, 0), Vector3.ZERO, DARK, 0.0)


func _driver() -> void:
	var n := Node3D.new()
	n.name = "Driver"
	n.position = Vector3(0, 0.55, 0.12)
	_add(n, box(0.4, 0.5, 0.26), Vector3(0, 0.05, 0), Vector3(0.1, 0, 0), Color("3b4048"), 0.0)
	var head := SphereMesh.new()
	head.radius = 0.17
	head.height = 0.34
	head.radial_segments = 14
	head.rings = 8
	_add(n, head, Vector3(0, 0.45, 0.0), Vector3.ZERO, Color("d8dbde"), 1.0)
	_add(n, box(0.26, 0.09, 0.08), Vector3(0, 0.47, -0.13), Vector3.ZERO, DARK, 0.0)
	for s in [-0.22, 0.22]:
		_add(n, box(0.09, 0.09, 0.4), Vector3(s, 0.08, -0.22), Vector3(0.25, 0, 0), Color("3b4048"), 0.0)
	_add(n, cyl(0.15, 0.15, 0.03, 12), Vector3(0, 0.05, -0.42), Vector3(1.1, 0, 0), DARK, 0.0)
	add_child(n)


func blood(v: float) -> void:
	mat.set_shader_parameter("blood", v)


func spray(v: float) -> void:
	mat.set_shader_parameter("progress", v)
