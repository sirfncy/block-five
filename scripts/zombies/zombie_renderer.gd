class_name ZombieRenderer
extends Node3D
## Ritar ALLA zombies (svärm + framifrån) med åtta MultiMesh: fyra modeller x två LOD.
## Andra system anropar add() varje bildruta; flush() laddar upp allt på en gång.

const MODELS: Array[String] = ["man", "office", "shambler", "woman"]
const WALK := 0
const RUN := 1
const ATTACK := 2
const CRAWL := 3
const FRAMES := 16
const STRIDE := 16

var near_count := 0
var far_count := 0
var _mm: Array[MultiMesh] = [] ## modell*2 + lod
var _buf: Array[PackedFloat32Array] = []
var _n := PackedInt32Array()
var _cap := 0
var _eyes := PackedVector3Array()
var _near2 := 0.0
var _freeze2 := 0.0
var _cull2 := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Quality.changed.connect(_build)
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	_mm.clear()
	_buf.clear()
	_n.resize(MODELS.size() * 2)
	_n.fill(0)
	_cap = int(Quality.p.swarm_count) + int(Quality.p.front_zombies_max) + 40
	_near2 = pow(Quality.p.zombie_lod_near_m, 2)
	_freeze2 = pow(Quality.p.zombie_lod_freeze_m, 2)
	_cull2 = pow(Quality.p.zombie_cull_m, 2)
	for m in MODELS:
		var base := "res://assets/zombies/baked/" + m
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/zombie_vat.gdshader")
		mat.set_shader_parameter("blood_tile", preload("res://assets/blood/blood_tile.png"))
		mat.set_shader_parameter("pos_tex", load(base + "_pos.res"))
		mat.set_shader_parameter("nrm_tex", load(base + "_nrm.res"))
		for t in ["albedo", "normal", "orm"]:
			mat.set_shader_parameter(t + "_tex", load(base + "_%s.res" % t))
		for lod in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = load(base + "_lod%d.res" % lod)
			mm.instance_count = _cap
			mm.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = mat
			mi.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 60, 400))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (lod == 0 and Quality.p.zombie_shadows) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_mm.append(mm)
			var b := PackedFloat32Array()
			b.resize(_cap * STRIDE)
			_buf.append(b)


## Slumptal 0..1 -> modell. Samma zombie får alltid samma modell.
static func pick(sd: float) -> int:
	return int(sd * 997.0) % MODELS.size()


func begin(eyes: PackedVector3Array) -> void:
	_eyes = eyes
	_n.fill(0)
	near_count = 0
	far_count = 0


## model = index i MODELS, clip = WALK.., phase = 0..1
func add(model: int, xf: Transform3D, clip: int, phase: float, tint: float, gore: float) -> void:
	var o := xf.origin
	var d := 1e12
	for e in _eyes:
		var q := e.distance_squared_to(o)
		if q < d:
			d = q
	if d > _cull2:
		return
	var lod := 0 if d < _near2 else 1
	var k := model * 2 + lod
	var i := _n[k]
	if i >= _cap:
		return
	_n[k] = i + 1
	if lod == 0:
		near_count += 1
	else:
		far_count += 1
	var f := fposmod(phase, 1.0) * FRAMES
	if d > _freeze2: # långt bort: halverad animationstakt syns inte
		f = floorf(f * 0.25) * 4.0
	f = clip * FRAMES + minf(f, FRAMES - 0.01)
	var b := xf.basis
	var j := i * STRIDE
	var a := _buf[k]
	a[j] = b.x.x
	a[j + 1] = b.y.x
	a[j + 2] = b.z.x
	a[j + 3] = o.x
	a[j + 4] = b.x.y
	a[j + 5] = b.y.y
	a[j + 6] = b.z.y
	a[j + 7] = o.y
	a[j + 8] = b.x.z
	a[j + 9] = b.y.z
	a[j + 10] = b.z.z
	a[j + 11] = o.z
	a[j + 12] = f
	a[j + 13] = tint
	a[j + 14] = gore
	a[j + 15] = 0.0
	_buf[k] = a


func flush() -> void:
	for k in _mm.size():
		if _n[k] > 0:
			_mm[k].buffer = _buf[k]
		_mm[k].visible_instance_count = _n[k]
