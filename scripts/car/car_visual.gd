class_name CarVisual
extends Node3D
## Bygger bilen av modellerna i assets/karts/ (en mesh per del, samma namn som delens id).
## De görs av tools/build_karts.py och tools/build_mods.py. Allt ritas med ett enda material.

const MODELS: Array[String] = ["res://assets/karts/karts.glb", "res://assets/karts/mods_seat.glb",
	"res://assets/karts/mods_rear.glb", "res://assets/karts/mods_wheel.glb"]
static var _meshes := {}

var mat: ShaderMaterial
var nodes: Array[Node3D] = [] ## samma index som build.all_parts()
var driver: Node3D
var wheel_nodes := {} ## index -> snurrande nod


static func paint_material(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/car_paint.gdshader")
	m.set_shader_parameter("spray", color)
	Mats.feed(m, "wood", "plywood")
	Mats.feed(m, "iron", "rusty_metal_02")
	m.set_shader_parameter("blood_tile", preload("res://assets/blood/blood_tile.png"))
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


## Ställ bilen på ett plant golv: hjulen sänks så att alla når ner. Ger golvets höjd.
func settle(build: Build) -> float:
	var parts := build.all_parts()
	var big := 0.28
	for i in wheel_nodes:
		big = maxf(big, Parts.DEFS[parts[i].id].r)
	for i in wheel_nodes:
		nodes[i].position.y = Parts.center(parts[i].id, parts[i].at).y - (big - Parts.DEFS[parts[i].id].r)
	return Parts.CELL * 0.5 - big


func part_node(id: String, at: Vector3i) -> Node3D:
	var n := Node3D.new()
	n.position = Parts.center(id, at)
	_shape(n, id, at)
	return n


static func model(id: String) -> Mesh:
	if _meshes.is_empty():
		for f in MODELS:
			var root: Node = load(f).instantiate()
			for m in root.find_children("*", "MeshInstance3D", true, false):
				_meshes[String(m.name)] = m.mesh
			root.free()
	return _meshes[id]


func _add(n: Node3D, id: String, at: Vector3, turn := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = model(id)
	m.rotation.y = turn
	m.material_override = mat
	m.set_instance_shader_parameter("part_offset", Vector4(at.x, at.y, at.z, 0))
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
	var o := Parts.center(id, at)
	match Parts.DEFS[id].kind:
		"wheel": # navkapseln utåt, fjädringen inåt
			var turn := PI if at.x < 2 else 0.0
			var spin := Node3D.new()
			n.add_child(spin)
			n.set_meta("spin", spin)
			_add(spin, id, o, turn)
			_add(n, "hub", o, turn)
		"lamp":
			_add(n, id, o)
			var glass := MeshInstance3D.new()
			glass.mesh = cyl(0.13, 0.13, 0.012, 24)
			glass.position = Vector3(0, 0, -0.078)
			glass.rotation = Vector3(PI / 2, 0, 0)
			var gm := ShaderMaterial.new()
			gm.shader = preload("res://shaders/headlamp.gdshader")
			glass.material_override = gm
			n.add_child(glass)
		_:
			_add(n, id, o)


func _driver() -> void:
	driver = Node3D.new()
	driver.name = "Driver"
	driver.position = Vector3(0, 0.55, 0.12)
	_add(driver, "driver", driver.position)
	add_child(driver)


func blood(v: float) -> void:
	mat.set_shader_parameter("blood", v)


func spray(v: float) -> void:
	mat.set_shader_parameter("progress", v)
