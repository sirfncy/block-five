class_name Street
extends Node3D
## Allt som gör gatan bebodd men inte går att köra sönder: bilvrak, betonghinder, eldar,
## brandtrappor, fläktar, stuprör, ledningar, gammalt blod och regn. Ritas som MultiMesh.
## Hus som har ett eget foto i refs/ får inget fastskruvat på sig.

const MODELS: Array[String] = ["res://assets/street/street.glb", "res://assets/street/house.glb"]
## Bilvrak som står halvvägs uppe på trottoaren: [s, sida]. Samma på alla datorer.
const WRECKS: Array = [[47.0, 1.0], [121.0, 1.0], [214.0, -1.0], [271.0, 1.0], [342.0, 1.0], [428.0, 1.0]]
const EL := 2.9 ## våningshöjd, samma som i facade.gdshader

static var _meshes := {}
var track: TrackPath
var fires: Array[OmniLight3D] = []
var _bulbs: Array[Vector3] = [] ## väggarmaturerna, starkast först
var _vents: Array[Vector3] = [] ## brunnar som det ryker ur
var _mist: Array[Mist] = []
var _bulb_lights: Array[OmniLight3D] = []
var neon: Array[OmniLight3D] = []
var _signs := 0
var _shops := 0
var _tint := {} ## samma nycklar som _many: färg per del
var _rng := RandomNumberGenerator.new()
var _many := {} ## "namn|ruta" -> transformer
var _rain: MultiMeshInstance3D
var _t := 0.0


static func model(id: String) -> Mesh:
	if _meshes.is_empty():
		for f in MODELS:
			var root: Node = load(f).instantiate()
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
	_litter()
	_make_rain()


## Sten på husen: ritas med trim.gdshader och får sin färg per del.
const STONE: Array[String] = ["omf_sten", "omf_tegel", "omf_krona", "omf_plat", "band", "list_tand", "list_enkel", "list_konsol", "hornsten", "sockel", "butik", "port", "skorsten", "takhus"]
## Räckvidd i meter för smått som inte syns på håll.
const RANGE := {"lamp_wall": 110.0, "manhole": 70.0, "aircon": 110.0, "stupror": 110.0, "skrap_a": 45.0, "skrap_b": 45.0, "skrap_c": 45.0, "parabol": 70.0, "ventil": 80.0,
	"omf_sten": 95.0, "omf_tegel": 95.0, "omf_krona": 95.0, "omf_plat": 95.0, "hornsten": 80.0, "butik": 80.0, "port": 70.0, "band": 110.0, "sockel": 55.0, "tyre": 60.0, "crate": 60.0, "cardboard": 60.0, "trashbag": 60.0}
## Det enda på husen som kastar skugga: takfoten och det som står på taket.
const CASTS: Array[String] = ["list_tand", "list_enkel", "list_konsol", "skorsten", "takhus", "fire_escape", "car", "barrier", "barrel_a", "barrel_b"]


func _put(id: String, xf: Transform3D, tint := Color.WHITE) -> void:
	var key := "%s|%d,%d" % [id, floori(xf.origin.x / 48.0), floori(xf.origin.z / 48.0)] # bitar: bara det som syns ritas
	_many.get_or_add(key, []).append(xf)
	if id in STONE:
		_tint.get_or_add(key, []).append(tint)


## Kallas när allt är utplacerat.
func finish() -> void:
	const FOOT := {"car": Vector2(2.6, 5.4), "barrier": Vector2(2.5, 1.2), "barrel_b": Vector2(1.2, 1.2), "barrel_a": Vector2(1.2, 1.2), "tyre": Vector2(1.1, 1.1), "trashbag": Vector2(1.1, 1.1), "crate": Vector2(1.2, 1.2), "cardboard": Vector2(1.0, 1.0)}
	var feet := []
	for key in _many:
		var kind: String = key.get_slice("|", 0)
		if FOOT.has(kind):
			for xf in _many[key]:
				feet.append(Contact.under(xf.basis, xf.origin, FOOT[kind]))
	var sh := Contact.multi(feet.size(), self)
	for i in feet.size():
		sh.set_instance_transform(i, feet[i])
		sh.set_instance_custom_data(i, Color(0.85, 1.0, 0.0, 0.0))
	for key in _many.keys():
		if off(key.get_slice("|", 0)) or off("dress"):
			_many.erase(key)
	for key in _many:
		var id: String = key.get_slice("|", 0)
		var list: Array = _many[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var own: bool = id in STONE or id in ["stupror", "antenn", "ventil", "parabol", "skrap_a", "skrap_b", "skrap_c"]
		mm.mesh = model(id) if own else Props.mesh(id, Color("ffb466") if id == "lamp_wall" else Color.BLACK)
		mm.use_custom_data = id in STONE
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
			if id in STONE:
				mm.set_instance_custom_data(i, _tint[key][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if id in STONE:
			mi.material_override = Mats.trim("red_brick_03", Color.WHITE, 1.9, true) if id == "skorsten" else Mats.trim("concrete_wall_008", Color.WHITE, 1.6, true)
		elif own:
			mi.material_override = paint(Color("4a4f50"), 0.5)
		if not id in CASTS:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = RANGE.get(id, 0.0)
		add_child(mi)
	_many.clear()
	_tint.clear()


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
		if _vents.size() * 60.0 < s:
			_vents.append(p)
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
	mi.material_override = Mirror.feed(Workshop.blood("splats", Vector2(2, 2)))
	mi.layers |= BlockWorld.ROAD_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for i in 10: # någon har släpats: utdragna stänk som blir tunnare
		var s := (i + _rng.randf()) * track.length / 10.0
		var l := _rng.randf_range(-4.5, 4.5)
		var turn := _rng.randf_range(-0.35, 0.35)
		for k in 4:
			var drag := PlaneMesh.new()
			drag.size = Vector2(1.25 - k * 0.2, 3.4 + k * 0.5)
			var b := track.basis_at(s).rotated(Vector3.UP, turn + _rng.randf_range(-0.06, 0.06))
			_stain(drag, "splats", Vector2(2, 2), Vector2(_rng.randi() % 2, _rng.randi() % 2), Transform3D(b, track.point(s, l) + b.z * k * 1.5 + Vector3.UP * (0.022 + k * 0.0004)), true)


func _stain(mesh: Mesh, tex: String, cells: Vector2, cell: Vector2, xf: Transform3D, on_road := false) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Workshop.blood(tex, cells, cell)
	if on_road:
		Mirror.feed(m.material_override)
		m.layers |= BlockWorld.ROAD_LAYER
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


## Skräp som blåst ihop längs kantsten och husväggar.
func _litter() -> void:
	if off("litter"):
		return
	var s := 3.0
	while s < track.length:
		for l in [[6.1, 0.012], [9.35, 0.0]]:
			if _rng.randf() < 0.42:
				var side := -1.0 if _rng.randf() < 0.5 else 1.0
				var b := track.basis_at(s).rotated(Vector3.UP, PI * 0.5 + (PI if _rng.randf() < 0.5 else 0.0) + _rng.randf_range(-0.1, 0.1))
				_put(["skrap_a", "skrap_b", "skrap_c"][_rng.randi() % 3], Transform3D(b, track.point(s, side * (l[0] + _rng.randf_range(-0.15, 0.1))) + Vector3.UP * l[1]))
		s += _rng.randf_range(4.0, 8.0)


## Husets lister, tak, skyltar och prylar. mid = husets mitt vid marken, b: +Z ut från väggen, +X längs den.
func dress(mid: Vector3, b: Basis, wid: float, hgt: float, plan: Dictionary, rng: RandomNumberGenerator) -> void:
	var cols: int = plan.cols
	var rows: int = plan.rows
	var ew := wid / cols
	var stone: Color = plan.wall[3]
	var win: Vector4 = plan.style[0]
	var at := func(x: float, y: float, z: float, k := Vector3.ONE) -> Transform3D: return Transform3D(b * Basis.from_scale(k), mid + b.x * x + Vector3.UP * y + b.z * z)
	var kx := ew / 3.25
	# taket
	var crown: String = {"sten": "list_tand", "krona": "list_konsol", "tegel": "list_enkel", "plat": "list_enkel"}[plan.name]
	for i in cols:
		var x := (i + 0.5 - cols * 0.5) * ew
		_put(crown, at.call(x, hgt - 0.28, 0.0, Vector3(kx * 1.002, 1, 1)), stone)
		if plan.name in ["sten", "krona"]:
			_put("band", at.call(x, EL + 0.02, 0.0, Vector3(kx * 1.002, 1, 1)), stone)
		if plan.kinds[0][i] == FacadeLibrary.BLANK:
			_put("sockel", at.call(x, 0.0, 0.0, Vector3(kx, 1, 1)), stone)
	for i in rng.randi_range(1, 2):
		_put("skorsten", at.call(rng.randf_range(-0.42, 0.42) * wid, hgt - 0.1, rng.randf_range(-5.0, -1.2)), Color("b5a69c"))
	if rng.randf() < 0.55:
		_put("takhus", at.call(rng.randf_range(-0.3, 0.3) * wid, hgt - 0.1, rng.randf_range(-6.0, -4.5)), Color("8e8f8c"))
	for i in rng.randi_range(1, 3):
		_put("antenn", at.call(rng.randf_range(-0.45, 0.45) * wid, hgt - 0.1, rng.randf_range(-3.0, -0.7)))
	for i in rng.randi_range(2, 4):
		_put("ventil", at.call(rng.randf_range(-0.45, 0.45) * wid, hgt - 0.05, rng.randf_range(-4.0, -0.8)))
	for x in [-wid * 0.5 + 0.25, wid * 0.5 - 0.25]: # stuprör och hörnkedjor i husets kanter
		for i in rows:
			_put("stupror", at.call(x, i * EL, 0.13))
			if plan.name in ["sten", "krona"]:
				_put("hornsten", at.call(x * (1.0 - 0.12 / absf(x)), i * EL, 0.0), stone)
	var stair := -99.0
	if hgt > 13.0 and rng.randf() < 0.6:
		stair = (rng.randi_range(2, cols - 2) - cols * 0.5) * ew
		_put("fire_escape", at.call(stair, EL + 0.25, 0.72))
	# varje fönster får sin omfattning
	var sx := (win.z - win.x) * ew / 1.55
	var sy := (win.w - win.y) * EL / 1.62
	for r in range(1, rows):
		for i in cols:
			if plan.kinds[r][i] != FacadeLibrary.BLANK:
				_put(plan.style[2], at.call((i + 0.5 - cols * 0.5) * ew, (r + win.y) * EL, 0.0, Vector3(sx, sy, 1)), stone)
	var signs := {} # fönsterkanter där det hänger en skylt
	for i in cols:
		var x := (i + 0.5 - cols * 0.5) * ew
		match plan.kinds[0][i]:
			FacadeLibrary.DOOR:
				_put("port", at.call(x, 0.0, 0.0), stone)
				_put("lamp_wall", at.call(x + 1.25, 2.1, 0.09))
				_bulbs.push_front(mid + b.x * (x + 1.25) + Vector3.UP * 2.15 + b.z * 0.42)
			FacadeLibrary.SHOP, FacadeLibrary.SHUTTER:
				_put("butik", at.call(x, 0.0, 0.0, Vector3(kx * 0.99, 1, 1)), stone)
				if rng.randf() < 0.55:
					_shop_name(at.call(x, 2.52, 0.135), rng)
				if rng.randf() < 0.24:
					_awning(at.call(x, 0.0, 0.1), rng)
				elif rng.randf() < 0.4 and signs.size() < 2 and i < cols - 1 and absf(x + ew * 0.5 - stair) > 4.0:
					signs[i + 1] = true
					_neon(at.call(x + ew * 0.5, 4.35, 0.1), rng)
	for i in range(1, cols):
		var x := (i - cols * 0.5) * ew
		if absf(x - stair) > 3.6:
			for r in range(1, rows):
				var q := rng.randf()
				if r == 1 and i in signs:
					continue
				if q < 0.1:
					_put("aircon", at.call(x, r * EL + rng.randf_range(0.5, 1.3), 0.22))
				elif q < 0.15:
					_put("parabol", at.call(x, r * EL + rng.randf_range(0.8, 1.6), 0.02))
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


func _letters(text: String, height: float, mat: Material, xf: Transform3D, pitch := 0.0) -> void:
	var t := TextMesh.new()
	t.text = text
	t.font = Brand.font()
	t.font_size = 64
	t.pixel_size = height / 46.0
	t.depth = 0.02
	t.curve_step = 3.0
	if pitch > 0.0: # en bokstav per rad
		t.line_spacing = pitch / t.pixel_size - t.font.get_height(t.font_size)
	var m := MeshInstance3D.new()
	m.mesh = t
	m.material_override = mat
	m.transform = xf
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 65.0
	add_child(m)


## Butikens namn i lösa bokstäver, de flesta släckta.
func _shop_name(xf: Transform3D, rng: RandomNumberGenerator) -> void:
	var m := StandardMaterial3D.new()
	var c: Color = [Color("c9c2b0"), Color("7d1a14"), Color("23302b"), Color("b88a2c"), Color("1d2f4a")][rng.randi() % 5]
	m.albedo_color = c * 0.55
	m.roughness = 0.75
	if rng.randf() < 0.4:
		m = _tube(NEON[_shops % NEON.size()]).duplicate()
		m.emission_energy_multiplier = 1.5 # små bokstäver: starkare än så går de inte att läsa
	_shops += 1
	_letters(["HARDWARE", "GROCERY", "TOBACCO", "BARBER", "CYCLES", "PAWN SHOP", "LAUNDRY", "SHOE REPAIR", "BAKERY", "CLOCKMAKER", "RADIO TV"][rng.randi() % 11], 0.27, m, xf)


func _awning(xf: Transform3D, rng: RandomNumberGenerator) -> void:
	var m := MeshInstance3D.new()
	m.mesh = model("markis")
	var mat := paint([Color("5e1512"), Color("1f3a2e"), Color("6b5a3a"), Color("22304a")][rng.randi() % 4], 0.6)
	mat.set_shader_parameter("stripes", 0.0)
	m.material_override = mat
	m.transform = xf
	m.visibility_range_end = 100.0
	add_child(m)


const NEON: Array[Color] = [Color("ff2412"), Color("18d8ff"), Color("ff9a2e"), Color("ff2a78"), Color("46ff86"), Color("ffb45c"), Color("4f86ff")]
var _tubes := {}
var _tube_mesh: ArrayMesh


func _tube(c: Color) -> StandardMaterial3D:
	if not _tubes.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c * 0.3
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 3.2
		_tubes[c] = m
	return _tubes[c]


## Alla åtta rören runt en skylt som ett enda föremål.
func _frame() -> ArrayMesh:
	if _tube_mesh == null:
		var st := SurfaceTool.new()
		for sd in [-1.0, 1.0]:
			for z in [0.45, 1.11]:
				st.append_from(CarVisual.box(0.03, 2.3, 0.03), 0, Transform3D(Basis.IDENTITY, Vector3(sd * 0.13, 0, z)))
			for y in [1.15, -1.15]:
				st.append_from(CarVisual.box(0.03, 0.03, 0.69), 0, Transform3D(Basis.IDENTITY, Vector3(sd * 0.13, y, 0.78)))
		_tube_mesh = st.commit()
	return _tube_mesh


## Lysande skylt rakt ut från väggen. Den färgar regnet och speglas i pölarna.
func _neon(xf: Transform3D, rng: RandomNumberGenerator) -> void:
	var names := ["BAR", "CINEMA", "HOTEL", "DINER", "GRILL", "PIZZA"]
	var word: String = names[_signs % names.size()]
	var c: Color = NEON[_signs % NEON.size()]
	_signs += 1
	var box := MeshInstance3D.new()
	box.mesh = model("skyltlada")
	box.material_override = paint(Color("1b1d20"), 0.6)
	box.transform = xf
	add_child(box)
	var m := StandardMaterial3D.new()
	m.albedo_color = c * 0.3
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 4.2
	var tube := MeshInstance3D.new() # lysrör runt kanten, i en annan färg
	tube.mesh = _frame()
	tube.material_override = _tube(NEON[(_signs + 2) % NEON.size()])
	tube.transform = xf
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tube.visibility_range_end = 75.0
	add_child(tube)
	var step := 2.05 / word.length()
	for sd in [-1.0, 1.0]:
		_letters("\n".join(word.split("")), minf(step * 0.82, 0.55), m, xf * Transform3D(Basis(Vector3.UP, sd * PI / 2), Vector3(sd * 0.11, 0, 0.78)), step)
	var o := OmniLight3D.new()
	o.position = xf * Vector3(0, -0.3, 1.0)
	o.light_color = c
	o.light_energy = 5.0
	o.omni_range = 10.0
	o.light_specular = 0.0 # själva skylten speglas redan i vägen (mirror.gd)
	o.light_volumetric_fog_energy = 0.7
	o.distance_fade_enabled = true
	o.distance_fade_begin = 34.0
	o.distance_fade_length = 15.0
	add_child(o)
	neon.append(o)


static func off(what: String) -> bool:
	return what in Quality.arg("off").split(",")


func _make_rain() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	mm.mesh = q
	mm.instance_count = 4200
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
	_rain.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_rain)


func _emit(m: Mist, at: Vector3) -> void:
	m.position = at
	add_child(m)
	_mist.append(m)


func apply_quality() -> void:
	if Quality.p.mist and _mist.is_empty():
		for v in _vents:
			_emit(Mist.steam(), v)
		for o in fires:
			_emit(Mist.smoke(), o.position + Vector3.UP * 0.7)
			_emit(Mist.embers(), o.position)
	for m in _mist:
		m.visible = Quality.p.mist
		m.emitting = Quality.p.mist
	_rain.multimesh.visible_instance_count = int(Quality.p.rain_drops)
	_rain.visible = int(Quality.p.rain_drops) > 0
	for o in fires:
		o.visible = int(Quality.p.street_lights) > 0
	for i in neon.size():
		var every := maxi(1, ceili(float(neon.size()) / maxf(float(Quality.p.street_lights), 1.0))) # få lampor: jämnt runt banan
		neon[i].visible = i % every == 0 and int(Quality.p.street_lights) > 0 and not off("neon")
	for o in _bulb_lights:
		o.queue_free()
	_bulb_lights.clear()
	for i in 0 if off("bulbs") else mini(_bulbs.size(), int(Quality.p.street_lights)):
		var o := OmniLight3D.new()
		o.position = _bulbs[i]
		o.light_color = Color("ffa85c")
		o.light_energy = 2.1
		o.omni_range = 4.5
		o.omni_attenuation = 1.3
		o.light_volumetric_fog_energy = 0.0
		o.distance_fade_enabled = true
		o.distance_fade_begin = 24.0
		o.distance_fade_length = 15.0
		add_child(o)
		_bulb_lights.append(o)


## Speglingar: en kub per gatubit, ritad en gång. Pölarna visar husen även utan SSR.
func probes() -> void:
	if off("probes"):
		return
	for m in get_parent().find_children("*", "GeometryInstance3D", true, false):
		if m != _rain:
			var road: int = m.layers & BlockWorld.ROAD_LAYER
			(m as GeometryInstance3D).layers = (2 | road) if road else 3 # gatan har sin egen spegel (mirror.gd)
	var n := 18
	for i in n:
		var s := track.length * (i + 0.5) / n
		var r := ReflectionProbe.new()
		r.update_mode = ReflectionProbe.UPDATE_ONCE
		r.size = Vector3(21.0, 50.0, track.length / n + 8.0)
		r.origin_offset = Vector3(0, -13.0, 0) # öga två meter över marken. Rutan går ner under gatan, annars tonas den bort just där
		r.box_projection = not track.is_corner(s)
		if track.is_corner(s):
			r.size = Vector3(46, 50, 46)
		r.max_distance = 90.0
		r.cull_mask = 2
		r.reflection_mask = 0xFFFFF & ~(BlockWorld.ROAD_LAYER | 2) if not off("mirror") else 0xFFFFF
		r.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		r.blend_distance = 4.0
		r.transform = Transform3D(track.basis_at(s), track.point(s) + Vector3.UP * 15.0)
		add_child(r)
