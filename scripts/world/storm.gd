class_name Storm
extends Node3D
## Oväder: blixten lyser upp himlen och gatan, syns över hustaken och följs av åska.
## Bara utseende med egen slump: påverkar varken lopp eller onlinespel.

const PULSES := [[0.0, 1.0], [0.34, 0.55]] ## två mjuka pulser per nedslag, aldrig fler (snabbt blinkande kan ge anfall)
const FADE := 0.16

var world: BlockWorld
var _rng := RandomNumberGenerator.new()
var _next := 9.0
var _t := 99.0
var _power := 1.0
var _thunder := -1.0
var _sky0: float
var _sun0: float
var _col0: Color
var _bolt := MeshInstance3D.new()


func setup(w: BlockWorld) -> void:
	world = w
	_rng.randomize()
	_sky0 = w.env.background_energy_multiplier
	_sun0 = w.sun.light_energy
	_col0 = w.sun.light_color
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/bolt.gdshader")
	_bolt.material_override = m
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_bolt.visible = false
	add_child(_bolt)


func _process(dt: float) -> void:
	_next -= dt
	if _next <= 0.0:
		_next = _rng.randf_range(13.0, 30.0)
		strike()
	if _thunder > 0.0:
		_thunder -= dt
		if _thunder <= 0.0:
			Sfx.play("thunder", 0.35 + 0.4 * _power, 1.0)
	if _t > 2.0:
		return
	_t += dt
	show_at(_t)


## Ljusstyrkan t sekunder efter nedslaget.
func show_at(t: float) -> void:
	var f := 0.0
	for p in PULSES:
		if t >= p[0]:
			f = maxf(f, p[1] * exp(-(t - p[0]) / FADE))
	f = 0.0 if t > 2.0 else f * _power
	world.env.background_energy_multiplier = _sky0 * (1.0 + 0.85 * f)
	world.sun.light_energy = _sun0 + (2.6 if world.sun.shadow_enabled else 1.2) * f
	world.sun.light_color = _col0.lerp(Color("dfe8ff"), minf(f * 2.0, 1.0))
	_bolt.visible = f > 0.03
	(_bolt.material_override as ShaderMaterial).set_shader_parameter("power", f)


func strike(at := Vector3.INF, power := -1.0) -> void:
	_t = 0.0
	_power = power if power > 0.0 else _rng.randf_range(0.45, 1.0)
	_thunder = 0.5 + (1.0 - _power) * 3.5 # svagare blixt = längre bort = senare åska
	if at == Vector3.INF:
		var a := _rng.randf() * TAU
		at = Vector3(cos(a), 0, sin(a)) * _rng.randf_range(190.0, 260.0)
	_bolt.mesh = _build(at)


func _build(at: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_branch(st, at + Vector3(_rng.randf_range(-30, 30), 190, _rng.randf_range(-30, 30)), at, 1.3, 0)
	return st.commit()


## Midpunktsförskjuten linje med några tunnare grenar.
func _branch(st: SurfaceTool, a: Vector3, b: Vector3, width: float, depth: int) -> void:
	var pts: Array[Vector3] = [a, b]
	var off := a.distance_to(b) * 0.16
	for k in 5:
		var out: Array[Vector3] = [pts[0]]
		for i in pts.size() - 1:
			out.append((pts[i] + pts[i + 1]) * 0.5 + Vector3(_rng.randf_range(-off, off), _rng.randf_range(-off, off) * 0.4, _rng.randf_range(-off, off)))
			out.append(pts[i + 1])
		pts = out
		off *= 0.52
	for i in pts.size() - 1:
		var w0 := width * (1.0 - 0.6 * i / pts.size())
		var w1 := width * (1.0 - 0.6 * (i + 1) / pts.size())
		for side: Vector3 in [Vector3.RIGHT, Vector3.BACK]: # korsade band syns från alla fyra vyerna
			var q := [[pts[i], -w0, 0.0], [pts[i], w0, 1.0], [pts[i + 1], w1, 1.0], [pts[i], -w0, 0.0], [pts[i + 1], w1, 1.0], [pts[i + 1], -w1, 0.0]]
			for v: Array in q:
				st.set_uv(Vector2(v[2], depth))
				st.add_vertex(v[0] + side * float(v[1]) * 2.2)
		if depth < 2 and i > 3 and i < pts.size() - 6 and _rng.randf() < (0.16 if depth == 0 else 0.07):
			var dir := Vector3(_rng.randf_range(-1, 1), -0.9, _rng.randf_range(-1, 1)).normalized()
			_branch(st, pts[i], pts[i] + dir * _rng.randf_range(25, 60), width * 0.5, depth + 1)
