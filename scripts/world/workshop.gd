class_name Workshop
extends Node3D
## Verkstaden där lådbilarna byggs. Används i lobbyn, garaget och sprayrummet.
## Bilen står i origo med nosen mot -Z. Kameran håller sig på +X/+Z-sidan.

var env := Environment.new()
var key: SpotLight3D
var _lamp: Node3D
var _tube: OmniLight3D
var _tube_mat: StandardMaterial3D
var _t := randf() * 10.0
var _rng := RandomNumberGenerator.new()


static func blood(tex: String, cells := Vector2.ONE, cell := Vector2.ZERO) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/blood_decal.gdshader")
	m.set_shader_parameter("splats", load("res://assets/blood/%s.png" % tex))
	m.set_shader_parameter("cells", cells)
	m.set_shader_parameter("cell", cell)
	return m


func _ready() -> void:
	_rng.seed = 5
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_environment()
	_room()
	_back_wall()
	_left_wall()
	_clutter()
	_lights()


func _environment() -> void:
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("050607")
	var sky := Sky.new()
	var sm := PanoramaSkyMaterial.new()
	sm.panorama = preload("res://assets/sky/festival_island_dusk_2k.hdr")
	sm.energy_multiplier = 0.32
	sky.sky_material = sm
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8f8c92")
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.5
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.25
	env.glow_bloom = 0.04
	env.ssao_enabled = Quality.p.ssao
	env.ssao_intensity = 2.6
	env.ssil_enabled = Quality.p.ssil
	env.ssr_enabled = Quality.p.ssr
	env.volumetric_fog_enabled = Quality.p.volumetric_fog
	env.volumetric_fog_density = 0.017
	env.volumetric_fog_albedo = Color("cfc6ba")
	env.volumetric_fog_length = 24.0
	env.volumetric_fog_ambient_inject = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _mesh(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	add_child(m)
	return m


func _quad(mat: Material, pos: Vector3, size: Vector2, yaw := 0.0, roll := 0.0) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var m := _mesh(q, mat, pos, Vector3(0, yaw, roll))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _put(id: String, pos: Vector3, yaw := 0.0, roll := 0.0, pitch := 0.0) -> MeshInstance3D:
	var n := Props.node(id, pos, yaw)
	n.rotation = Vector3(pitch, yaw, roll)
	add_child(n)
	return n


func _kart(id: String, pos: Vector3, rot := Vector3.ZERO, color := Brand.SPRAY[0], painted := 0.0) -> void:
	var m := CarVisual.paint_material(color)
	m.set_shader_parameter("progress", painted)
	m.set_shader_parameter("blood", 0.3)
	_mesh(CarVisual.model(id), m, pos, rot).set_instance_shader_parameter("part_offset", Vector4(0, 0.6, 0, 0))


func _room() -> void:
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://shaders/asphalt.gdshader")
	Mats.feed(fm, "surf", "concrete_floor_worn_001")
	fm.set_shader_parameter("ground", Mats.GROUND)
	fm.set_shader_parameter("tint", Color("8f877c"))
	fm.set_shader_parameter("wetness", 0.16)
	fm.set_shader_parameter("cracks", 0.25)
	var pm := PlaneMesh.new()
	pm.size = Vector2(16, 16)
	_mesh(pm, fm, Vector3(2, 0, 2))
	var brick := Mats.solid("factory_brick", Color("8f8a86"), 2.2)
	var plaster := Mats.solid("plastered_wall_05", Color("6d716f"), 2.4)
	_mesh(CarVisual.box(16, 5, 0.3), brick, Vector3(2, 2.5, -5.65))
	_mesh(CarVisual.box(0.3, 5, 16), brick, Vector3(-5.65, 2.5, 2))
	_mesh(CarVisual.box(0.3, 5, 16), plaster, Vector3(9.6, 2.5, 2))
	_mesh(CarVisual.box(16, 5, 0.3), plaster, Vector3(2, 2.5, 9.6))
	_mesh(CarVisual.box(16, 0.2, 16), Mats.solid("corrugated_iron_02", Color("3d4042"), 5.0, 0.4), Vector3(2, 4.6, 2))
	var steel := Mats.solid("green_metal_rust", Color("6f757a"), 1.2, 0.5)
	for x in [-3.4, 0.6, 4.6]: # takbalkar
		_mesh(CarVisual.box(0.16, 0.3, 16), steel, Vector3(x, 4.25, 2))
	_mesh(CarVisual.box(16, 0.24, 0.2), steel, Vector3(2, 4.0, -5.3))
	# målad sockel
	_mesh(CarVisual.box(16, 1.1, 0.02), Mats.solid("green_metal_rust", Color("5a6a62"), 2.4, 0.1), Vector3(2, 0.55, -5.49))
	_mesh(CarVisual.box(0.02, 1.1, 16), Mats.solid("green_metal_rust", Color("5a6a62"), 2.4, 0.1), Vector3(-5.49, 0.55, 2))


func _back_wall() -> void:
	# jalusiport som något försökt ta sig in genom
	for i in 3:
		var s := Props.node("shutter" if i == 1 else "shutter_clean", Vector3(1.0 + (i - 1) * 1.03, 0.0, -5.33))
		s.scale.y = 1.18
		add_child(s)
	_quad(blood("hand"), Vector3(0.45, 1.55, -5.19), Vector2(0.62, 0.62), 0, 0.2)
	_quad(blood("hand"), Vector3(1.25, 1.25, -5.19), Vector2(0.58, 0.58), 0, -0.35)
	_quad(blood("splats", Vector2(2, 2), Vector2(1, 0)), Vector3(1.75, 1.7, -5.185), Vector2(2.0, 2.0), 0, 0.6)
	var gap := StandardMaterial3D.new() # ljus som läcker in under porten
	gap.albedo_color = Color.BLACK
	gap.emission_enabled = true
	gap.emission = Color("ff3a1c")
	gap.emission_energy_multiplier = 3.0
	_mesh(CarVisual.box(3.0, 0.035, 0.02), gap, Vector3(1.0, 0.02, -5.2))
	var l := Label3D.new()
	l.text = "INGEN BROMS"
	l.font = Brand.font()
	l.font_size = 190
	l.pixel_size = 0.0042
	l.outline_size = 0
	l.modulate = Color(Brand.SPRAY[0], 0.85)
	l.shaded = true
	l.position = Vector3(-2.7, 3.2, -5.48)
	l.rotation.z = 0.06
	add_child(l)
	# arbetsbänk och verktygstavla
	_put("table", Vector3(-2.2, 0, -4.95))
	_put("table", Vector3(-3.36, 0, -4.95))
	_put("vice", Vector3(-1.85, 0.8, -4.85), 0.3)
	_put("toolbox", Vector3(-2.5, 0.8, -4.95), -0.25)
	_put("spraycan", Vector3(-2.95, 0.8, -4.75), 0.6)
	_put("spraycan", Vector3(-3.15, 0.8, -4.9), 2.0)
	_put("drill_press", Vector3(-3.7, 0.8, -5.0), 0.2)
	_mesh(CarVisual.box(2.5, 1.15, 0.03), Mats.solid("plywood", Color("8a7a63"), 1.5), Vector3(-2.7, 2.05, -5.45))
	var hung := [["pipe_wrench", -3.7, 2.15, 0.1], ["machete", -3.4, 2.05, 0.05], ["hatchet", -3.08, 2.2, -0.1], ["crowbar", -2.8, 2.1, 0.08],
		["sledge", -2.45, 2.0, 0.03], ["bat", -2.05, 2.0, 0.0], ["gas_mask", -1.72, 1.98, 0.0]]
	for h in hung:
		var n := _put(h[0], Vector3(h[1], h[2], -5.37), PI / 2 if h[0] in ["machete", "hatchet", "crowbar"] else 0.0)
		n.rotation.z += h[3]
		if h[0] == "bat":
			n.rotation = Vector3(PI / 2, 0, 0)
	_put("medical_box", Vector3(-0.95, 1.7, -5.42), 0, 0, PI / 2)
	_quad(blood("splats", Vector2(2, 2), Vector2(0, 1)), Vector3(-3.0, 2.2, -5.425), Vector2(1.3, 1.3), 0, 1.0)
	_put("shelves", Vector3(4.6, 0, -5.05))
	for q in [["jerrycan", 3.85, 1.55, 0.2], ["jerrycan", 4.3, 1.55, 0.35], ["cardboard", 5.1, 1.2, 0.1], ["crate_plastic", 3.95, 2.31, 0.0], ["cardboard", 5.2, 2.31, -0.2], ["toolbox", 4.6, 2.31, 0.3]]:
		_put(q[0], Vector3(q[1], q[2], -5.02), q[3])


func _left_wall() -> void:
	_put("welder", Vector3(-4.8, 0, -3.3), 1.1)
	_put("generator", Vector3(-4.7, 0, -1.7), 1.45)
	for i in 5: # däckstapel
		_put("tyre", Vector3(-4.6 + _rng.randf_range(-0.04, 0.04), 0.09 + i * 0.165, -0.45 + _rng.randf_range(-0.04, 0.04)), _rng.randf() * TAU, 0, PI / 2)
	_kart("wheel_big", Vector3(-4.95, 0.42, 0.55), Vector3(0, 0.25, 0.16))
	_kart("wheel_slick", Vector3(-4.9, 0.28, 1.25), Vector3(0, 0.1, 0.12))
	_kart("plow", Vector3(-4.75, 0.3, 2.6), Vector3(0, PI / 2, 0), Brand.SPRAY[1], 1.0)
	_put("barrel_a", Vector3(-4.7, 0, 3.9), 0.4)
	_put("barrel_b", Vector3(-4.0, 0, 4.4), 1.4)
	_put("hand_truck", Vector3(-5.1, 0, -2.55), 1.3)
	_mesh(CarVisual.box(0.04, 0.05, 6.0), Mats.solid("plywood", Color("8a7a63"), 1.5), Vector3(-5.3, 2.0, 0.5))
	for i in 3: # delar på väggen
		_kart(["spikes", "bullbar", "spoiler"][i], Vector3(-5.2, 1.9 + 0.25 * (i % 2), -1.2 + i * 1.9), Vector3(0, PI / 2, 0), Brand.SPRAY[[3, 0, 4][i]], [0.0, 1.0, 1.0][i])
	var drip := blood("drips")
	_quad(drip, Vector3(-5.47, 3.05, -2.9), Vector2(2.6, 1.3), PI / 2)
	var l := Label3D.new()
	l.text = "NOTHING\nSURVIVES"
	l.font = Brand.font()
	l.font_size = 190
	l.pixel_size = 0.0042
	l.outline_size = 0
	l.line_spacing = -40
	l.modulate = Color(Brand.CHALK, 0.75)
	l.shaded = true
	l.position = Vector3(-5.48, 3.15, 1.0)
	l.rotation = Vector3(0, PI / 2, -0.05)
	add_child(l)


func _clutter() -> void:
	_put("tool_chest", Vector3(-2.75, 0, -2.7), 0.7)
	_put("propane", Vector3(-1.2, 0, -4.9), 0.3)
	_put("propane", Vector3(-0.8, 0, -5.0), 2.3)
	_put("crate", Vector3(3.2, 0, -3.9), 1.2)
	_put("cardboard", Vector3(3.3, 0.46, -3.9), 0.3)
	_put("tyre", Vector3(2.9, 0.29, -4.95), 0.15, 0, -0.2)
	_put("rim", Vector3(2.75, 0.19, -4.6), 0.5, 0, -0.35)
	_put("trashbag", Vector3(5.6, 0, -3.8), 0.4)
	_put("trashbag", Vector3(6.1, 0, -4.4), 2.2)
	_put("jerrycan", Vector3(-1.95, 0, -2.2), 0.5)
	_kart("booster", Vector3(-3.4, 0.25, -1.4), Vector3(0, 0.8, 0))
	_kart("weight", Vector3(-3.0, 0.21, 2.2), Vector3(0, 0.4, 0))
	_put("crowbar", Vector3(1.9, 0.03, -1.9), 0.9, PI / 2)
	_put("pipe_wrench", Vector3(-1.6, 0.03, 1.2), 0.3, 0, PI / 2)
	# blod och släpspår på golvet
	for s in [[Vector3(1.6, 0.012, -3.6), 2.6, 0.4, Vector2(0, 0)], [Vector3(-2.3, 0.014, 0.4), 1.7, 2.0, Vector2(1, 1)], [Vector3(2.6, 0.016, 1.3), 1.2, 1.0, Vector2(0, 1)]]:
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * s[1]
		_mesh(pm, blood("splats", Vector2(2, 2), s[3]), s[0], Vector3(0, s[2], 0))
	var line := StandardMaterial3D.new() # nötta gula linjer runt platsen där bilen står
	line.albedo_color = Color(0.62, 0.42, 0.04, 0.42)
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.roughness = 0.7
	for q in [[0, -2.2, 3.4, 0.09], [0, 2.2, 3.4, 0.09], [-1.7, 0, 0.09, 4.5], [1.7, 0, 0.09, 4.5]]:
		_mesh(CarVisual.box(q[2], 0.004, q[3]), line, Vector3(q[0], 0.004, q[1]))
	var drag := PlaneMesh.new()
	drag.size = Vector2(3.6, 0.7)
	_mesh(drag, blood("brush", Vector2(1, 4), Vector2(0, 1)), Vector3(1.35, 0.01, -3.7), Vector3(0, -PI / 2 - 0.12, 0))


func _lights() -> void:
	_lamp = Node3D.new()
	_lamp.position = Vector3(0.4, 4.3, -0.2)
	add_child(_lamp)
	var shade := Props.node("lamp_hang", Vector3.ZERO, 0.0, Color("ffcf94"))
	shade.scale = Vector3.ONE * 1.25
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.add_child(shade)
	key = SpotLight3D.new()
	key.position = Vector3(0, -1.55, 0)
	key.rotation.x = -PI / 2
	key.light_color = Color("ffd7a3")
	key.light_energy = 7.5
	key.light_specular = 0.5
	key.light_size = 0.1
	key.spot_range = 9.0
	key.spot_angle = 68.0
	key.spot_attenuation = 0.55 # hjälmen är nära lampan: jämnare ljus
	key.shadow_enabled = Quality.p.shadows
	key.shadow_blur = 1.4
	_lamp.add_child(key)
	# lysrör på väggen, flimrar
	var tube := Props.node("tube", Vector3(-2.7, 2.85, -5.3), 0.0, Color("cfe6ff"))
	tube.rotation.x = PI / 2
	tube.scale = Vector3(1.7, 1.7, 1.7)
	add_child(tube)
	_tube = _omni(Vector3(-2.7, 2.75, -4.9), Color("bcd8ff"), 3.2, 6.0)
	_omni(Vector3(1.0, 0.3, -4.9), Color("ff3a1c"), 1.6, 3.6)
	_omni(Vector3(-4.6, 2.6, 1.4), Color("ff9a55"), 2.2, 5.5)
	_omni(Vector3(3.2, 2.0, 3.6), Color("ffc79a"), 1.5, 7.0)
	var fill := DirectionalLight3D.new() # svagt kallt motljus som ritar bilens kanter
	fill.rotation_degrees = Vector3(-24, 205, 0)
	fill.light_color = Color("b4c6e6")
	fill.light_energy = 0.4
	add_child(fill)


func _omni(pos: Vector3, col: Color, energy: float, range_: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_color = col
	o.light_energy = energy
	o.omni_range = range_
	add_child(o)
	return o


func _process(dt: float) -> void:
	_t += dt
	_lamp.rotation = Vector3(sin(_t * 0.9) * 0.035, 0, sin(_t * 0.7 + 1.0) * 0.045)
	var on := 1.0
	if fmod(_t, 7.3) < 0.5:
		on = 0.15 if fmod(_t * 13.0, 1.0) < 0.5 else 1.0
	_tube.light_energy = 3.2 * on
