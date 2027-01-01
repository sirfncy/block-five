class_name Explosion
extends Node3D
## En sprängning: blixt, eldklot som blir sot, tryckvåg, glöd, bränd asfalt och eld som ligger kvar.

const LIFE := 24.0

var _t := 0.0
var _flash: OmniLight3D
var _ring: MeshInstance3D
var _scorch: MeshInstance3D
var _flames: Array[MeshInstance3D] = []


static func at(parent: Node, p: Vector3, silent := false) -> Explosion:
	var e := Explosion.new()
	e.position = p
	parent.add_child(e)
	e._go(silent)
	return e


func _quad(size: Vector2, shader: Shader, flat := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q: PrimitiveMesh = PlaneMesh.new() if flat else QuadMesh.new()
	q.size = size
	m.mesh = q
	var s := ShaderMaterial.new()
	s.shader = shader
	m.material_override = s
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(m)
	return m


func _puff(n: int, life: float, size: float, grow: Vector2, speed: Vector2, lift: float, spread: float) -> Mist:
	var m := Mist.new()
	var p := m._base(n, life, size, grow.x, grow.y, 1.0)
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.45
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = Vector3(0.2, lift, 0.1)
	p.damping_min = 5.0
	p.damping_max = 9.0
	m.one_shot = true
	m.explosiveness = 0.94
	m.visibility_aabb = AABB(Vector3(-12, -1, -12), Vector3(24, 20, 24))
	return m


func _go(silent: bool) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var rich: bool = Quality.p.mist
	var ground := 0.0 if silent else position.y
	Mist.mat(Color.WHITE, 0.0, 0.0) # ser till att bruset finns
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://shaders/fireball.gdshader")
	fm.set_shader_parameter("noise", Mist._noise)
	# klotet och pelaren
	for q in [[46 if rich else 22, 1.5, 2.1, Vector2(0.45, 1.7), Vector2(3.0, 11.0), 2.2, 88.0], [16 if rich else 8, 2.6, 1.9, Vector2(0.5, 2.3), Vector2(7.0, 15.0), 1.6, 20.0]]:
		var m := _puff(q[0], q[1], q[2], q[3], q[4], q[5], q[6])
		m.material_override = fm
		m.position.y = 0.5
		add_child(m)
		m.emitting = true
	# glöd och splitter
	var s := Mist.sparks()
	s.amount = 110 if rich else 45
	s.lifetime = 1.3
	s.one_shot = true
	s.explosiveness = 0.97
	s.amount_ratio = 1.0
	s.position.y = 0.4
	s.visibility_aabb = AABB(Vector3(-16, -1, -16), Vector3(32, 18, 32))
	(s.draw_pass_1 as QuadMesh).size = Vector2(0.017, 0.2)
	var sp: ParticleProcessMaterial = s.process_material
	sp.direction = Vector3.UP
	sp.spread = 84.0
	sp.initial_velocity_min = 5.0
	sp.initial_velocity_max = 19.0
	sp.inherit_velocity_ratio = 0.0
	add_child(s)
	s.emitting = true
	_ring = _quad(Vector2(17, 17), preload("res://shaders/shockwave.gdshader"), true)
	_ring.position.y = 0.06
	_ring.material_override.set_shader_parameter("noise", Mist._noise)
	_scorch = _quad(Vector2(6.4, 6.4), preload("res://shaders/scorch.gdshader"), true)
	_scorch.position.y = 0.021 - ground
	_scorch.rotation.y = randf() * TAU
	_scorch.material_override.set_shader_parameter("noise", Mist._noise)
	for i in 5 if rich else 3: # bränslet brinner på vägen
		var f := _quad(Vector2(0.95, 1.35), preload("res://shaders/flame.gdshader"))
		(f.mesh as QuadMesh).center_offset = Vector3(0, 0.62, 0)
		var a := i * TAU / 5.0 + randf()
		f.position = Vector3(cos(a), 0, sin(a)) * (0.2 + 1.3 * randf()) + Vector3.DOWN * ground
		f.material_override.set_shader_parameter("power", 1.1)
		f.set_meta("size", randf_range(0.6, 1.3))
		f.set_meta("stop", randf_range(3.0, 6.5))
		_flames.append(f)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.56, 0.22)
	_flash.omni_range = 30.0
	_flash.omni_attenuation = 1.1
	_flash.light_volumetric_fog_energy = 1.6
	_flash.position.y = 1.6
	add_child(_flash)
	if silent: # långt under gatan men i bild: grafikkortet gör allt klart före första smällen
		_flash.queue_free()
		_flash = null
	_process(0.0)


func _process(dt: float) -> void:
	_t += dt
	_ring.visible = _t < 0.6
	_ring.material_override.set_shader_parameter("life", clampf(_t / 0.6, 0.0, 1.0))
	_scorch.material_override.set_shader_parameter("fade", clampf((LIFE - _t) / 5.0, 0.0, 1.0))
	_scorch.material_override.set_shader_parameter("glow", clampf(1.0 - _t / 7.0, 0.0, 1.0))
	var burn := 0.0
	for f in _flames:
		var k := smoothstep(0.05, 0.5, _t) * clampf((f.get_meta("stop") - _t) * 0.8, 0.0, 1.0)
		f.visible = k > 0.01
		f.scale = Vector3.ONE * maxf(k * float(f.get_meta("size")), 0.01)
		burn += k / _flames.size()
	if _flash == null:
		if _t > 3.0:
			queue_free()
		return
	_flash.light_energy = 46.0 * exp(-_t * 5.5) + burn * (4.0 + 1.6 * sin(_t * 23.0) * sin(_t * 9.7))
	_flash.visible = _flash.light_energy > 0.05
	if _t > LIFE:
		queue_free()
