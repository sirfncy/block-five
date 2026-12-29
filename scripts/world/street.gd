class_name Street
extends Node3D
## Allt som gör gatan bebodd men inte går att köra sönder: bilvrak, betonghinder, eldar,
## brandtrappor, fläktar, stuprör, ledningar, gammalt blod och regn. Ritas som MultiMesh.
## Hus som har ett eget foto i refs/ får inget fastskruvat på sig.

const MODELS := "res://assets/street/street.glb"
## Bilvrak som står halvvägs uppe på trottoaren: [s, sida]. Samma på alla datorer.
const WRECKS: Array = [[47.0, 1.0], [121.0, 1.0], [214.0, -1.0], [271.0, 1.0], [342.0, 1.0], [428.0, 1.0]]
const EL := 2.9 ## våningshöjd, samma som i facade.gdshader

static var _meshes := {}
var track: TrackPath
var fires: Array[OmniLight3D] = []
var _rng := RandomNumberGenerator.new()
var _many := {} ## "namn|ruta" -> transformer
var _rain: MultiMeshInstance3D
var _t := 0.0


static func model(id: String) -> Mesh:
	if _meshes.is_empty():
		var root: Node = load(MODELS).instantiate()
		for m in root.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(m.name)] = m.mesh
		root.free()
	return _meshes[id]


static func paint(color: Color, wet := 0.7) -> ShaderMaterial:
	var m := CarVisual.paint_material(color)
	m.set_shader_parameter("progress", 1.0)
	m.set_shader_parameter("stripes", 0.0)
	m.set_shader_parameter("wet", wet)
	return m


## Står ett vrak här? Då ska inget annat ställas på samma plats.
static func blocked(t: TrackPath, s: float, side: float) -> bool:
	for w in WRECKS:
		if w[1] == side and absf(t.delta(s, w[0])) < 4.2:
			return true
	return false


func setup(t: TrackPath) -> void:
	track = t
	_rng.seed = 505
	_wrecks()
	_corners()
	_manholes()
	_old_blood()
	_cables()
	_make_rain()


func _put(id: String, xf: Transform3D) -> void:
	var key := "%s|%d,%d" % [id, floori(xf.origin.x / 40.0), floori(xf.origin.z / 40.0)] # bitar: bara det som syns ritas
	_many.get_or_add(key, []).append(xf)


## Kallas när allt är utplacerat.
func finish() -> void:
	for key in _many.keys():
		if off(key.get_slice("|", 0)) or off("dress"):
			_many.erase(key)
	for key in _many:
		var id: String = key.get_slice("|", 0)
		var list: Array = _many[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = model(id) if id == "stupror" else Props.mesh(id, Color("ffb466") if id == "lamp_wall" else Color.BLACK)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if id == "stupror":
			mi.material_override = paint(Color("4a4f50"), 0.5)
		if id in ["lamp_wall", "manhole", "aircon", "stupror"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if id in ["lamp_wall", "manhole", "aircon", "stupror"]:
			mi.visibility_range_end = 110.0
		add_child(mi)
	_many.clear()


func _solid(xf: Transform3D, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	var pm := PhysicsMaterial.new()
	pm.friction = 0.1
	pm.bounce = 0.1
	b.physics_material_override = pm
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.transform = xf
	add_child(b)


func _wrecks() -> void:
	for w in WRECKS:
		var yaw := _rng.randf_range(-0.07, 0.07) + (PI if _rng.randf() < 0.4 else 0.0)
		var xf := Transform3D(track.basis_at(w[0]).rotated(Vector3.UP, yaw), track.point(w[0], w[1] * 8.75))
		_put("car", xf)
		_solid(xf.translated_local(Vector3(0, 0.7, 0)), Vector3(1.8, 1.4, 4.35))


## Ytterhörnen: avspärrade med betong. Bakom står vrak och brinner i tunnor.
func _corners() -> void:
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var c := Vector3(cx * (TrackPath.HALF_X - TrackPath.RADIUS), 0, cz * (TrackPath.HALF_Z - TrackPath.RADIUS))
			var at := func(deg: float, r: float) -> Vector3:
				var a := deg_to_rad(deg)
				return c + Vector3(cx * cos(a), 0, cz * sin(a)) * r
			var face := func(p: Vector3, turn: float) -> Basis: return Basis.looking_at((c - p).normalized(), Vector3.UP).rotated(Vector3.UP, turn)
			var d := 14.0
			while d <= 76.5:
				var p: Vector3 = at.call(d, TrackPath.RADIUS + 9.35 + _rng.randf_range(-0.05, 0.12))
				var xf := Transform3D(face.call(p, _rng.randf_range(-0.05, 0.05)), p)
				_put("barrier", xf)
				_solid(xf.translated_local(Vector3(0, 0.55, 0)), Vector3(1.75, 1.1, 0.44))
				d += 3.9
			var car: Vector3 = at.call(38.0, TrackPath.RADIUS + 13.2)
			_put("car", Transform3D(face.call(car, 1.25), car))
			var roof: Vector3 = at.call(56.0, TrackPath.RADIUS + 13.0)
			_put("car", Transform3D(face.call(roof, 0.6) * Basis(Vector3.BACK, PI), roof + Vector3.UP * 1.36))
			for q in [[47.0, 11.0], [24.0, 11.2]]:
				var f: Vector3 = at.call(q[0], TrackPath.RADIUS + q[1])
				_put("barrel_b", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), f))
				_fire(f + Vector3.UP * 0.86, q[0] == 47.0)
			for i in 9:
				var g: Vector3 = at.call(_rng.randf_range(18, 72), TrackPath.RADIUS + _rng.randf_range(10.3, 12.0))
				_put(["tyre", "trashbag", "crate", "barrel_a", "cardboard"][_rng.randi() % 5], Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), g + Vector3.UP * 0.01))


func _fire(p: Vector3, lit: bool) -> void:
	if off("fire"):
		return
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.95, 1.35)
	q.center_offset = Vector3(0, 0.62, 0)
	m.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/flame.gdshader")
	m.material_override = sm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = p
	add_child(m)
	if lit:
		var o := OmniLight3D.new()
		o.position = p + Vector3.UP * 0.9
		o.light_color = Color("ff7a26")
		o.omni_range = 19.0
		o.light_energy = 6.0
		o.light_volumetric_fog_energy = 1.3
		add_child(o)
		fires.append(o)


func _process(dt: float) -> void:
	_t += dt
	for i in fires.size():
		var x := _t * 7.0 + i * 13.0
		fires[i].light_energy = 6.0 + 1.6 * sin(x) * sin(x * 0.61 + 1.0) + 0.9 * sin(x * 2.7)


func _manholes() -> void:
	var s := 17.0
	while s < track.length - 8.0:
		var p := track.point(s, _rng.randf_range(-4.0, 4.0))
		_put("manhole", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), p + Vector3(0, -0.055, 0)))
		s += _rng.randf_range(24.0, 38.0)


## Blod från tidigare lopp: fläckar och släpspår på vägen.
func _old_blood() -> void:
	if off("blood"):
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	mm.mesh = pm
	mm.instance_count = 46
	for i in 46:
		var z := _rng.randf_range(1.6, 5.2)
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(z, 1, z))
		mm.set_instance_transform(i, Transform3D(b, track.point(_rng.randf() * track.length, _rng.randf_range(-6.0, 6.0)) + Vector3.UP * (0.016 + i * 0.0001)))
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Workshop.blood("splats", Vector2(2, 2))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for i in 10:
		var s := (i + _rng.randf()) * track.length / 10.0
		var drag := PlaneMesh.new()
		drag.size = Vector2(_rng.randf_range(4.0, 8.0), _rng.randf_range(0.9, 1.5))
		_stain(drag, "brush", Vector2(1, 4), Vector2(0, i % 4), Transform3D(track.basis_at(s).rotated(Vector3.UP, PI / 2 + _rng.randf_range(-0.6, 0.6)), track.point(s, _rng.randf_range(-4.5, 4.5)) + Vector3.UP * 0.022))


func _stain(mesh: Mesh, tex: String, cells: Vector2, cell: Vector2, xf: Transform3D) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Workshop.blood(tex, cells, cell)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.transform = xf
	add_child(m)


## Hängande ledningar tvärs över gatan.
func _cables() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := 12.0
	while s < track.length - 10.0:
		if not track.is_corner(s):
			var y := _rng.randf_range(6.8, 9.0)
			for k in _rng.randi_range(1, 3):
				_cable(st, track.point(s + _rng.randf_range(-2, 2), -9.8) + Vector3.UP * (y + k * 0.25), track.point(s + _rng.randf_range(-2, 2), 9.8) + Vector3.UP * (y + _rng.randf_range(-0.6, 0.6)), _rng.randf_range(0.7, 1.7))
		s += _rng.randf_range(13.0, 24.0)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("0c0d0f")
	mat.roughness = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _cable(st: SurfaceTool, a: Vector3, b: Vector3, sag: float) -> void:
	const N := 14
	var side := (b - a).cross(Vector3.UP).normalized()
	var ring := [Vector3.UP * 0.018, side * 0.016 - Vector3.UP * 0.01, -side * 0.016 - Vector3.UP * 0.01]
	for i in N:
		var p: Array[Vector3] = []
		for j in 2:
			var u := float(i + j) / N
			p.append(a.lerp(b, u) + Vector3.DOWN * sag * 4.0 * u * (1.0 - u))
		for k in 3:
			var r0: Vector3 = ring[k]
			var r1: Vector3 = ring[(k + 1) % 3]
			for v in [p[0] + r0, p[1] + r0, p[0] + r1, p[0] + r1, p[1] + r0, p[1] + r1]:
				st.add_vertex(v)


## Fasadens prylar. mid = husets mitt vid marken, b: +Z ut från väggen, +X längs den.
func dress(mid: Vector3, b: Basis, wid: float, hgt: float, rng: RandomNumberGenerator) -> void:
	var cols := int(floor(wid / 3.2))
	var ew := wid / cols
	var rows := int(floor(hgt / EL))
	var at := func(x: float, y: float, z: float) -> Transform3D: return Transform3D(b, mid + b.x * x + Vector3.UP * y + b.z * z)
	for x in [-wid * 0.5 + 0.25, wid * 0.5 - 0.25]: # stuprör i husets kanter
		for i in int(ceil(hgt / EL)):
			var y := i * EL
			if y + EL <= hgt + 0.3:
				_put("stupror", at.call(x, y, 0.13))
	var stair := -99.0
	if hgt > 13.0 and rng.randf() < 0.6:
		stair = (rng.randi_range(2, cols - 2) - cols * 0.5) * ew
		_put("fire_escape", at.call(stair, EL + 0.25, 0.72))
	for i in range(1, cols):
		var x := (i - cols * 0.5) * ew
		if absf(x - stair) > 3.6:
			for r in range(1, rows):
				if rng.randf() < 0.13:
					_put("aircon", at.call(x, r * EL + rng.randf_range(0.5, 1.3), 0.22))
		if i % 3 == 1:
			_put("lamp_wall", at.call(x, 2.25, 0.09))
	if rng.randf() < 0.5: # någon försökte ta sig in
		var hx := rng.randf_range(-wid * 0.4, wid * 0.4)
		var q := QuadMesh.new()
		q.size = Vector2(0.42, 0.42)
		for i in rng.randi_range(2, 4):
			var xf: Transform3D = at.call(hx + rng.randf_range(-0.8, 0.8), rng.randf_range(0.9, 1.7), 0.045)
			xf.basis = xf.basis.rotated(b.z, rng.randf_range(-0.5, 0.5))
			_stain(q, "hand", Vector2.ONE, Vector2.ZERO, xf)
		var big := QuadMesh.new()
		big.size = Vector2.ONE * rng.randf_range(1.8, 3.0)
		_stain(big, "splats", Vector2(2, 2), Vector2(rng.randi() % 2, rng.randi() % 2), at.call(hx + rng.randf_range(-1.5, 1.5), 1.5, 0.04))


static func off(what: String) -> bool:
	return what in Quality.arg("off").split(",")


func _make_rain() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	mm.mesh = q
	mm.instance_count = 2600
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
	mm.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 60, 400))
	_rain = MultiMeshInstance3D.new()
	_rain.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/rain.gdshader")
	_rain.material_override = m
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.layers = 1
	add_child(_rain)


func apply_quality() -> void:
	_rain.multimesh.visible_instance_count = int(Quality.p.rain_drops)
	_rain.visible = int(Quality.p.rain_drops) > 0
	for o in fires:
		o.visible = int(Quality.p.street_lights) > 0


## Speglingar: en kub per gatubit, ritad en gång. Pölarna visar husen även utan SSR.
func probes() -> void:
	if off("probes"):
		return
	for m in get_parent().find_children("*", "GeometryInstance3D", true, false):
		if m != _rain:
			(m as GeometryInstance3D).layers = 3
	var n := 18
	for i in n:
		var s := track.length * (i + 0.5) / n
		var r := ReflectionProbe.new()
		r.update_mode = ReflectionProbe.UPDATE_ONCE
		r.size = Vector3(21.0, 40.0, track.length / n + 8.0)
		r.origin_offset = Vector3(0, -18.0, 0) # öga två meter över marken
		r.box_projection = not track.is_corner(s)
		if track.is_corner(s):
			r.size = Vector3(46, 40, 46)
		r.max_distance = 90.0
		r.cull_mask = 2
		r.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		r.blend_distance = 4.0
		r.transform = Transform3D(track.basis_at(s), track.point(s) + Vector3.UP * 20.0)
		add_child(r)
