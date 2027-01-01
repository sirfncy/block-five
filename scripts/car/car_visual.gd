class_name CarVisual
extends Node3D
## Bygger bilen av modellerna i assets/karts/ (en mesh per del, samma namn som delens id).
## De görs av tools/build_karts.py och tools/build_mods.py. Allt ritas med ett enda material.

const MODELS: Array[String] = ["res://assets/karts/karts.glb", "res://assets/karts/mods_seat.glb",
	"res://assets/karts/mods_rear.glb", "res://assets/karts/mods_wheel.glb", "res://assets/karts/driver.glb"]
## Huvudets fäste i föraren, samma som i tools/build_driver.py
const NECK := Vector3(0, 0.33, 0.075)
## Bakljusens och avgasrörens plats, räknat från delens origo. Rör: [plats, riktning]
const TAILS := {"rear_bare": [Vector3(0.4, -0.02, 0.07)], "rear_twin": [Vector3(0, -0.1, 0.22)], "rear_v8": [Vector3(0.36, -0.14, 0.37)],
	"rear_wing": [Vector3(0.2, -0.34, 0.155)], "rear_spikes": [Vector3(0.24, 0.02, 0.1)], "core": [Vector3(0.43, -0.04, 0.87)]}
static var _meshes := {}

var mat: ShaderMaterial
var nodes: Array[Node3D] = [] ## samma index som build.all_parts()
var driver: Node3D
var head: Node3D
var look := Vector3.ZERO ## dit huvudet ska titta, i bilens rymd. ZERO = framåt
var pipes := 0 ## antal avgasrör
var _body: Array[MeshInstance3D] = []
var _pose := Vector4.ZERO
var _turn := Vector3.ZERO
var _tail: ShaderMaterial
var _flame: ShaderMaterial
var _flames: Array[MeshInstance3D] = []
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
	_flames.clear()
	pipes = 0
	_tail = ShaderMaterial.new()
	_tail.shader = preload("res://shaders/tail_glow.gdshader")
	_flame = ShaderMaterial.new()
	_flame.shader = preload("res://shaders/exhaust_flame.gdshader")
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
			_trim(n, id)


func _driver() -> void:
	driver = Node3D.new()
	driver.name = "Driver"
	driver.position = Vector3(0, 0.55, 0.12)
	head = Node3D.new()
	head.position = NECK
	driver.add_child(head)
	_body = [_add(driver, "driver", driver.position), _add(driver, "arms", driver.position)]
	_add(head, "head", driver.position + NECK)
	add_child(driver)


## Bakljus, avgasrör och vattnet i duschen hör till delarna och försvinner med dem.
func _trim(n: Node3D, id: String) -> void:
	if _tail == null: # lös del i garagets rutnät
		return
	var seat: bool = Parts.DEFS[id].kind == "core"
	for p: Vector3 in TAILS.get("core" if seat else id, []):
		for s in ([-1.0, 1.0] if p.x > 0.0 else [1.0]):
			_quad(n, Vector3(p.x * s, p.y, p.z), _tail, 0.5)
	var tips := []
	if seat:
		tips = [[Vector3(0.335, 0.455, 0.966), Vector3(0.13, 0.96, 0.17)]]
	elif id == "rear_twin":
		tips = [[Vector3(0.444, 0.315, 0.3), Vector3(0.1, 0.95, 0.3)], [Vector3(0.514, 0.315, 0.3), Vector3(0.1, 0.95, 0.3)]]
	elif id == "rear_v8":
		for k in 4:
			tips.append([Vector3(0.545, 0.38 + k * 0.02, (-0.155 + k * 0.104) * 1.25 + 0.107), Vector3(0.3, 0.93, 0.18)])
	for t in tips:
		for s in [-1.0, 1.0]:
			var q := _quad(n, Vector3(t[0].x * s, t[0].y, t[0].z), _flame, 1.0)
			q.basis = Basis(Quaternion(Vector3.UP, Vector3(t[1].x * s, t[1].y, t[1].z).normalized()))
			q.visible = false
			_flames.append(q)
			pipes += 1
	if id == "seat_tub":
		var w := Mist.shower()
		w.position = Vector3(0, 1.115, 0.035)
		n.add_child(w)


static var _unit: QuadMesh


func _quad(n: Node3D, at: Vector3, m: Material, size: float) -> MeshInstance3D:
	if _unit == null:
		_unit = QuadMesh.new()
	var q := MeshInstance3D.new()
	q.mesh = _unit
	q.material_override = m
	q.position = at
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	q.extra_cull_margin = size
	n.add_child(q)
	return q


## Föraren lever: rattar, lutar sig mot kurvan, trycks bakåt av gas och framåt av broms.
## steer -1..1, side och push = acceleration i g.
func drive(steer: float, side: float, push: float, dt: float) -> void:
	if driver == null:
		return
	var t := Time.get_ticks_msec() * 0.001 + get_instance_id() % 97
	var want := Vector4(clampf(side, -1.2, 1.2) * 0.34 + sin(t * 1.1) * 0.008, -steer * 0.9, clampf(push, -1.0, 1.0) * 0.26 + sin(t * 2.1) * 0.014, 0)
	_pose = _pose.lerp(want, 1.0 - exp(-dt * 9.0))
	for i in 2: # bara armarna får rattens vinkel
		_body[i].set_instance_shader_parameter("pose", _pose if i == 1 else Vector4(_pose.x, 0, _pose.z, 0))
	var turn := Vector3(0.0, -steer * 0.55, clampf(side, -1.0, 1.0) * 0.16)
	if look != Vector3.ZERO:
		var d := look - driver.position - NECK
		turn = Vector3(clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.4, 0.5), clampf(atan2(-d.x, -d.z), -1.75, 1.75), 0)
	_turn = _turn.lerp(turn, 1.0 - exp(-dt * 7.0))
	var up := NECK.y + 0.1
	head.position = NECK + Vector3(_pose.x, 0, _pose.z) * up * up
	head.rotation = _turn + Vector3(-_pose.z * 0.5, 0, -_pose.x * 0.5)


## Bakljusens styrka och lågorna ur rören, båda 0..1.
func lights(tail: float, fire: float) -> void:
	_tail.set_shader_parameter("power", tail)
	_flame.set_shader_parameter("fire", fire)
	for q in _flames:
		q.visible = fire > 0.03


func blood(v: float) -> void:
	mat.set_shader_parameter("blood", v)


func spray(v: float) -> void:
	mat.set_shader_parameter("progress", v)
