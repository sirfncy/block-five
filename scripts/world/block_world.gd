class_name BlockWorld
extends Node3D
## Bygger kvarteret: mark, trottoarer, oförstörbara hus, ljus och startportal.

var track: TrackPath
var sun: DirectionalLight3D
var env: Environment
var street: Street
var storm: Storm
var gantry5: Array[MeshInstance3D] = [] ## de fem strecken i portalens 5:a
var _wet: Array[ShaderMaterial] = []
var _lamps: Array[Light3D] = []
var _dark: Array[Vector3] = [] ## stolpar som körts ner
var slots: Array[String] = [] ## alla fotoplatser, används av refs-verktyget


func setup(t: TrackPath) -> void:
	track = t
	Mirror.clear()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	street = Street.new()
	add_child(street)
	street.setup(t)
	_ground()
	_road()
	_houses()
	_towers()
	_light()
	_gantry()
	street.finish()
	street.probes()
	Quality.changed.connect(_apply_quality)
	Quality.trimmed.connect(_effects)
	_apply_quality()
	storm = Storm.new()
	add_child(storm)
	storm.setup(self)
	var mirror := Mirror.new()
	add_child(mirror)
	mirror.setup(self)


const ROAD_LAYER := 1 << 18 ## det bilarnas markljus lyser på


func _mesh(mesh: Mesh, mat: Material, pos: Vector3, parent: Node = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
	return m


func _solid(pos: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.position = pos
	var pm := PhysicsMaterial.new()
	pm.friction = 0.1
	pm.bounce = 0.1
	b.physics_material_override = pm
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	add_child(b)


func _asphalt(surface: String, tint: Color, slab := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/asphalt.gdshader")
	Mats.feed(m, "surf", surface)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("slab", slab)
	m.set_shader_parameter("rain", 1.0)
	_wet.append(Mirror.feed(m))
	m.set_shader_parameter("ground", Mats.GROUND)
	m.set_shader_parameter("walls", Vector4(TrackPath.HALF_X - TrackPath.WALL, TrackPath.HALF_Z - TrackPath.WALL, TrackPath.HALF_X + TrackPath.WALL, TrackPath.HALF_Z + TrackPath.WALL))
	return m


func _ground() -> void:
	_solid(Vector3(0, -1, 0), Vector3(400, 2, 400))
	var p := PlaneMesh.new()
	p.size = Vector2(320, 260)
	_mesh(p, _asphalt("concrete_floor_worn_001", Color("a5a7a8"), 1.0), Vector3(0, -0.01, 0)).layers |= ROAD_LAYER


## Ett band längs banan mellan två sidlägen.
func ribbon(a: float, b: float, y: float, from := 0.0, to := -1.0, step := 1.0) -> ArrayMesh:
	if to < 0.0:
		to = track.length
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(1, int(ceil((to - from) / step)))
	for i in n + 1:
		var s := lerpf(from, to, float(i) / n)
		for l in [a, b]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(s, l))
			st.add_vertex(track.point(s, l) + Vector3(0, y, 0))
	for i in n:
		var k := i * 2
		for j in [k, k + 2, k + 1, k + 1, k + 2, k + 3]:
			st.add_index(j)
	return st.commit()


## Kantsten med rundad framkant och riktiga skarvar.
func _kerb(l: float, side: float) -> ArrayMesh:
	const PROF: Array = [[-0.13, 0.0], [-0.125, 0.045], [-0.1, 0.06], [0.1, 0.066], [0.17, 0.0]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := int(ceil(track.length / 1.0))
	for k in PROF.size() - 1:
		var a: Array = PROF[k]
		var b: Array = PROF[k + 1]
		var nn := Vector2(a[1] - b[1], b[0] - a[0]).normalized()
		for i in n:
			var q := []
			for s in [track.length * i / n, track.length * (i + 1) / n]:
				for p in [a, b]:
					q.append(track.point(s, l + side * p[0]) + Vector3.UP * p[1])
			for j in ([0, 2, 1, 1, 2, 3] if side > 0.0 else [0, 1, 2, 1, 3, 2]):
				var s2: float = track.length * (i + j / 2) / n
				var o2 := track.point(s2, 1.0) - track.point(s2)
				st.set_normal((o2 * nn.x * side + Vector3.UP * nn.y).normalized())
				st.set_uv(Vector2(s2, 0.0))
				st.add_vertex(q[j])
	return st.commit()


func _paint(c: Color, wear: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/road_paint.gdshader")
	m.set_shader_parameter("ground", Mats.GROUND)
	m.set_shader_parameter("surf_arm", Mats.tex("asphalt_pit_lane", "arm"))
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("wear", wear)
	Mirror.feed(m)
	return m


func _flat(c: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, alpha)
	m.roughness = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## Vägmålning: sliten, så att asfalten syns igenom.
func _road() -> void:
	var w := TrackPath.ROAD_HALF
	var road := _asphalt("asphalt_pit_lane", Color("d3d6da"))
	road.set_shader_parameter("lanes", 1.0)
	_mesh(ribbon(-w, w, 0.004), road, Vector3.ZERO).layers |= ROAD_LAYER
	for side in [-1.0, 1.0]: # kantsten, bara utseende så att hjulen inte fastnar
		_mesh(_kerb(side * w, side), Mats.trim("concrete_wall_008", Color("a8a8a4"), 1.1, false, 1.0), Vector3.ZERO).layers |= ROAD_LAYER
	var paint := _paint(Color("b9b8b0"), 0.5)
	var edge := _paint(Color("a8842c"), 0.9)
	for side in [-1.0, 1.0]:
		_mesh(ribbon(side * (w - 0.42) - 0.05, side * (w - 0.42) + 0.05, 0.011), edge, Vector3.ZERO).layers |= ROAD_LAYER
	var s := 4.0
	while s < track.length - 6.0: # streckad mittlinje
		_mesh(ribbon(-0.08, 0.08, 0.012, s, s + 3.0), paint, Vector3.ZERO).layers |= ROAD_LAYER
		s += 9.0
	for i in 13: # startruta
		for j in 2:
			var l := -w + i * (w * 2.0 / 13.0)
			var col := Brand.CHALK if (i + j) % 2 == 0 else Brand.ASPHALT
			_mesh(ribbon(l, l + w * 2.0 / 13.0, 0.014, j * 0.8, (j + 1) * 0.8), _paint(col, 0.2), Vector3.ZERO).layers |= ROAD_LAYER
	# övergångsställen vid hörnen
	for c in [TrackPath.HALF_X - TrackPath.RADIUS - 5.0]:
		for i in 9:
			var l2 := -w + 0.5 + i * 1.4
			_mesh(ribbon(l2, l2 + 0.6, 0.012, c, c + 3.0), paint, Vector3.ZERO).layers |= ROAD_LAYER


func _houses() -> void:
	var hx := TrackPath.HALF_X
	var hz := TrackPath.HALF_Z
	var w := TrackPath.WALL
	var depth := 9.0
	# Innerkvarteret: fyra fasader runt ett massivt block
	var ix := hx - w
	var iz := hz - w
	_solid(Vector3(0, 10, 0), Vector3(ix * 2, 20, iz * 2))
	_row("syd_inne", Vector3(-ix, 0, iz), Vector3(1, 0, 0), ix * 2, Vector3(0, 0, 1), 9.0)
	_row("ost_inne", Vector3(ix, 0, iz), Vector3(0, 0, -1), iz * 2, Vector3(1, 0, 0), 9.0)
	_row("norr_inne", Vector3(ix, 0, -iz), Vector3(-1, 0, 0), ix * 2, Vector3(0, 0, -1), 9.0)
	_row("vast_inne", Vector3(-ix, 0, -iz), Vector3(0, 0, 1), iz * 2, Vector3(-1, 0, 0), 9.0)
	# Ytterkvarteren
	var ox := hx + w
	var oz := hz + w
	_solid(Vector3(0, 10, oz + depth * 0.5), Vector3(ox * 2 + depth * 2, 20, depth))
	_solid(Vector3(0, 10, -oz - depth * 0.5), Vector3(ox * 2 + depth * 2, 20, depth))
	_solid(Vector3(ox + depth * 0.5, 10, 0), Vector3(depth, 20, oz * 2 + depth * 2))
	_solid(Vector3(-ox - depth * 0.5, 10, 0), Vector3(depth, 20, oz * 2 + depth * 2))
	_row("syd_ute", Vector3(ox, 0, oz), Vector3(-1, 0, 0), ox * 2, Vector3(0, 0, -1), depth)
	_row("ost_ute", Vector3(ox, 0, -oz), Vector3(0, 0, 1), oz * 2, Vector3(-1, 0, 0), depth)
	_row("norr_ute", Vector3(-ox, 0, -oz), Vector3(1, 0, 0), ox * 2, Vector3(0, 0, 1), depth)
	_row("vast_ute", Vector3(-ox, 0, oz), Vector3(0, 0, -1), oz * 2, Vector3(1, 0, 0), depth)


## Högre hus i kvarteren bakom, halvt försvunna i diset.
func _towers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 11:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / 11.0
		var p := Vector3(cos(a) * (TrackPath.HALF_X + rng.randf_range(48, 85)), 0, sin(a) * (TrackPath.HALF_Z + rng.randf_range(48, 80)))
		var size := Vector3(rng.randf_range(16, 26), 2.9 * rng.randi_range(8, 16) + 0.7, rng.randf_range(14, 20))
		var plan := FacadeLibrary.plan(rng.randi(), Vector2(size.x, size.y))
		var body := _mesh(CarVisual.box(size.x, size.y, size.z), Mats.trim(plan.wall[0], plan.wall[2].darkened(0.3), plan.wall[1]), p + Vector3.UP * size.y * 0.5)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in 4:
			var wide := size.x if k % 2 == 0 else size.z
			var n := Vector3(0, 0, 1).rotated(Vector3.UP, k * PI / 2)
			if n.dot(p) > 0.0:
				continue # baksidan syns aldrig
			var q := QuadMesh.new()
			q.size = Vector2(wide, size.y)
			var pl := FacadeLibrary.plan(rng.randi(), q.size)
			pl.wall = plan.wall
			pl.style = plan.style
			var f := _mesh(q, FacadeLibrary.material("", q.size, pl), p + n * ((size.z if k % 2 == 0 else size.x) * 0.5 + 0.03) + Vector3.UP * size.y * 0.5)
			f.basis = Basis.looking_at(-n, Vector3.UP)
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## En rad hus. Varje hus = en fotoplats (slot) som kan få en egen textur.
func _row(name_: String, start: Vector3, along: Vector3, total: float, normal: Vector3, depth: float) -> void:
	var n := maxi(2, roundi(total / 26.0))
	var wid := total / n
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name_)
	for i in n:
		var slot := "%s_%02d" % [name_, i + 1]
		slots.append(slot)
		var hgt := 2.9 * rng.randi_range(3, 6) + 0.7
		var mid := start + along * (wid * (i + 0.5))
		var q := QuadMesh.new()
		q.size = Vector2(wid, hgt)
		var plan := FacadeLibrary.plan(rng.randi(), Vector2(wid, hgt))
		var f := _mesh(q, FacadeLibrary.material(slot, Vector2(wid, hgt), plan), mid + normal * 0.02 + Vector3(0, hgt * 0.5, 0))
		f.basis = Basis.looking_at(-normal, Vector3.UP)
		f.name = slot
		# kropp bakom fasaden: tak och gavlar
		if not FacadeLibrary.used.has(slot):
			street.dress(mid, f.basis, wid, hgt, plan, rng)
		var body := _mesh(CarVisual.box(wid, hgt - 0.05, depth), Mats.trim(plan.wall[0], plan.wall[2].darkened(0.25), plan.wall[1]), mid - normal * (depth * 0.5) + Vector3(0, hgt * 0.5, 0))
		body.basis = f.basis
		if rng.randf() < 0.45:
			_graffiti(mid + normal * 0.14 + along * rng.randf_range(-wid * 0.3, wid * 0.3) + Vector3(0, 1.7, 0), f.basis, rng)


## Sprejat på väggen: en rad ur graffiti.png.
func _graffiti(pos: Vector3, b: Basis, rng: RandomNumberGenerator) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/graffiti.gdshader")
	m.set_shader_parameter("tags", preload("res://assets/street/graffiti.png"))
	m.set_shader_parameter("ground", Mats.GROUND)
	m.set_shader_parameter("row", float(rng.randi() % 8))
	m.set_shader_parameter("seed", rng.randf())
	m.set_shader_parameter("color", [Color("d8d4c8"), Color("b31a12"), Color("e8e4d8"), Color("cfc43a"), Color("c2531a"), Color("2f5f9e")][rng.randi() % 6])
	var q := QuadMesh.new()
	q.size = Vector2(8.0, 1.333) * rng.randf_range(0.9, 1.35)
	var g := _mesh(q, m, pos)
	g.basis = b.rotated(b.z, rng.randf_range(-0.05, 0.05))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _light() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/sky.gdshader")
	sm.set_shader_parameter("pano", preload("res://assets/sky/festival_island_dusk_2k.hdr"))
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.sky_rotation = Vector3(0, 2.2, 0)
	env.background_energy_multiplier = 0.34 # sen skymning
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.82
	env.ambient_light_color = Color("7f8aa8")
	env.ambient_light_energy = 1.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 2.15
	env.tonemap_white = 6.0
	env.fog_light_color = Color("3c4556")
	env.fog_density = 0.0065
	env.fog_sky_affect = 0.3
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.4
	env.ssil_radius = 4.0
	env.ssr_max_steps = 40
	env.ssr_fade_out = 1.2
	env.volumetric_fog_density = 0.011
	env.volumetric_fog_albedo = Color("b9c4d6")
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_ambient_inject = 0.25
	env.volumetric_fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.94
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_color = Color("a9bede") # sista himmelsljuset
	sun.light_energy = 0.42
	sun.light_angular_distance = 2.0
	sun.light_volumetric_fog_energy = 0.3
	sun.shadow_blur = 2.5
	sun.shadow_normal_bias = 3.0 # annars randiga fönster när blixten lyser
	sun.directional_shadow_pancake_size = 70.0 # hustaken ligger långt bakom kameran men skuggar ändå gatan
	sun.directional_shadow_blend_splits = true
	add_child(sun)


## Det som Quality kan stänga av mitt i ett lopp utan att något byggs om.
func _effects() -> void:
	env.ssil_enabled = Quality.p.ssil
	env.ssr_max_steps = int(Quality.p.ssr_steps)
	for i in _lamps.size():
		if is_instance_valid(_lamps[i]):
			_lamps[i].shadow_enabled = i < int(Quality.p.lamp_shadows)


## Riktiga gatlampor (bara pc-profilen): utan skuggor, billiga i Forward+.
func _apply_quality() -> void:
	env.glow_enabled = Quality.p.glow
	env.fog_enabled = Quality.p.fog
	env.ssao_enabled = Quality.p.ssao
	env.ssil_enabled = Quality.p.ssil
	env.ssr_enabled = Quality.p.ssr
	env.volumetric_fog_enabled = Quality.p.volumetric_fog
	sun.shadow_enabled = Quality.p.shadows
	for m in _wet:
		m.set_shader_parameter("detail", Quality.p.detail)
	sun.light_angular_distance = 2.0 if int(Quality.p.shadow_quality) > 1 else 0.0 # mjuka skuggor med få prov ger ett prickmönster
	sun.directional_shadow_max_distance = Quality.p.shadow_distance
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if int(Quality.p.shadow_quality) == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	for l in _lamps:
		l.queue_free()
	_lamps.clear()
	street.apply_quality()
	var posts := Roadside.lamp_posts(track)
	var n := mini(int(Quality.p.street_lights), posts.size())
	var ring := posts.size() / 2
	for j in n:
		var i := int(j * ring / float(n)) if n < ring else j # få lampor: varannan stolpe, runt hela banan
		var at: Vector3 = track.point(posts[i].x, posts[i].y * (Roadside.TYPES.stolpe.lat - 1.45))
		if _dark.any(func(q: Vector3) -> bool: return q.distance_to(at) < 3.0):
			continue
		var o: Light3D
		if int(Quality.p.lamp_shadows) > 0: # käglor med riktiga skuggor
			var sp := SpotLight3D.new()
			sp.spot_range = 19.0
			sp.spot_angle = 68.0
			sp.spot_angle_attenuation = 0.7
			sp.rotation_degrees.x = -90.0
			sp.distance_fade_shadow = 26.0
			sp.shadow_blur = 1.6
			sp.shadow_bias = 0.05
			sp.shadow_caster_mask = 0xFFFFF & ~2
			o = sp
		else:
			var om := OmniLight3D.new()
			om.omni_range = 17.0
			o = om
		o.position = at + Vector3(0, 5.7, 0)
		o.light_color = Color("ffb066")
		o.light_specular = 0.22 # långa stråk i den våta gatan
		o.light_energy = 17.0 if o is SpotLight3D else 6.0
		o.light_size = 0.12
		o.light_volumetric_fog_energy = 1.0 if o is SpotLight3D else 1.6
		o.distance_fade_enabled = true
		o.distance_fade_begin = 52.0 if o is SpotLight3D else 70.0
		add_child(o)
		_lamps.append(o)
	_effects()


## En stolpe har körts ner: lampan slocknar.
func lamp_out(p: Vector3) -> void:
	_dark.append(p)
	for l in _lamps:
		if Vector2(l.position.x - p.x, l.position.z - p.z).length() < 3.0:
			l.visible = false


func _gantry() -> void:
	var g := Node3D.new()
	g.position = track.point(0.4)
	g.basis = track.basis_at(0.4)
	add_child(g)
	var steel := Street.paint(Color("30343a"))
	for sd in [-1.0, 1.0]:
		_mesh(Street.model("portal"), steel, Vector3(sd * 8.4, 0, 0), g)
	_mesh(Street.model("balk"), steel, Vector3.ZERO, g)
	var t := Label3D.new()
	t.text = "BLOCK        FIVE"
	t.font = Brand.font()
	t.font_size = 200
	t.pixel_size = 0.0062
	t.outline_size = 0
	t.modulate = Brand.CHALK
	t.position = Vector3(0, 6.2, 0.275)
	g.add_child(t)
	# 5:an i fem streck: topp, vänster upp, mitten, höger ner, botten
	for r in [[0.0, 0.95, 1.4, 0.34], [-0.53, 0.5, 0.34, 0.62], [0.0, 0.05, 1.4, 0.34], [0.53, -0.42, 0.34, 0.62], [0.0, -0.88, 1.4, 0.34]]:
		var m := StandardMaterial3D.new()
		m.albedo_color = Brand.CHALK
		m.emission_enabled = true
		m.emission = Brand.CHALK
		gantry5.append(_mesh(CarVisual.box(r[2], r[3], 0.25), m, Vector3(r[0], 6.3 + r[1], 0.35), g))


## lap 0 = före start. Samma regler som HUD-siffran.
func show_lap(lap: int, leader: Color, pulse: float) -> void:
	for i in 5:
		var m: StandardMaterial3D = gantry5[i].material_override
		var c := Brand.CHALK
		if lap >= Brand.LAPS:
			c = Brand.DANGER * (0.35 + 0.65 * pulse)
		elif lap > 0:
			c = leader if i >= lap - 1 else Brand.CONCRETE
		m.albedo_color = c
		m.emission = c
		m.emission_energy_multiplier = 0.15 if (lap > 0 and lap < 5 and i < lap - 1) else 1.6
