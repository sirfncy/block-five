class_name Mist
extends GPUParticles3D
## Vattenrök bakom hjulen, ånga ur brunnar, rök och gnistor från eldarna. Bara när profilen har "mist".

static var _noise: NoiseTexture2D


static func mat(tint: Color, base_light: float, through: float, soft := 0.6) -> ShaderMaterial:
	if _noise == null:
		var f := FastNoiseLite.new()
		f.frequency = 0.02
		f.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.noise = f
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/mist.gdshader")
	m.set_shader_parameter("noise", _noise)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("base_light", base_light)
	m.set_shader_parameter("through", through)
	m.set_shader_parameter("soft_m", soft)
	return m


func _base(n: int, life: float, size: float, from: float, to: float, alpha: float) -> ParticleProcessMaterial:
	amount = n
	lifetime = life
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	layers = 1
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	draw_pass_1 = q
	var p := ParticleProcessMaterial.new()
	p.angle_min = -180.0
	p.angle_max = 180.0
	var c := Curve.new()
	c.add_point(Vector2(0, from))
	c.add_point(Vector2(1, to))
	var ct := CurveTexture.new()
	ct.curve = c
	p.scale_curve = ct
	p.scale_min = 0.7
	p.scale_max = 1.25
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.12, Color(1, 1, 1, alpha))
	g.add_point(0.5, Color(1, 1, 1, alpha * 0.55))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	p.color_ramp = gt
	process_material = p
	return p


## Vattnet som däcken river upp.
static func wheels() -> Mist:
	var m := Mist.new()
	var p := m._base(240, 0.75, 1.0, 0.3, 2.3, 0.2)
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.85, 0.05, 0.15)
	p.direction = Vector3(0, 0.55, 1)
	p.spread = 14.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 6.0
	p.inherit_velocity_ratio = 0.35
	p.gravity = Vector3(0, -1.6, 0)
	p.damping_min = 1.0
	p.damping_max = 2.5
	m.material_override = mat(Color(0.7, 0.76, 0.82), 0.06, 1.0, 0.35)
	m.material_override.set_shader_parameter("torn", 1.4)
	m.visibility_aabb = AABB(Vector3(-6, -1, -4), Vector3(12, 6, 22))
	m.amount_ratio = 0.0
	return m


## Duschen i badkaret.
static func shower() -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = 70
	g.lifetime = 0.34
	g.local_coords = false
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	g.visibility_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 3, 7))
	var q := QuadMesh.new()
	q.size = Vector2(0.006, 0.075)
	g.draw_pass_1 = q
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.06
	p.direction = Vector3(0, -1, -0.12)
	p.spread = 9.0
	p.initial_velocity_min = 1.4
	p.initial_velocity_max = 1.9
	p.inherit_velocity_ratio = 0.86 # fartvinden tar resten
	p.particle_flag_align_y = true
	g.process_material = p
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.84, 0.92, 0.38)
	m.roughness = 0.1
	m.metallic_specular = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	g.material_override = m
	return g


## Gnistor när metall släpar i asfalten.
static func sparks() -> Mist:
	var m := Mist.new()
	var p := m._base(70, 0.5, 1.0, 1.0, 0.4, 1.0)
	(m.draw_pass_1 as QuadMesh).size = Vector2(0.014, 0.14)
	p.angle_min = 0.0
	p.angle_max = 0.0
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.4, 0.01, 0.1)
	p.direction = Vector3(0, 0.45, 1)
	p.spread = 24.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 6.5
	p.inherit_velocity_ratio = 0.3
	p.gravity = Vector3(0, -9.0, 0)
	p.particle_flag_align_y = true
	var s := StandardMaterial3D.new()
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	s.disable_fog = true
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.vertex_color_use_as_albedo = true
	s.albedo_color = Color(6.0, 2.6, 0.7)
	m.material_override = s
	m.visibility_aabb = AABB(Vector3(-4, -1, -3), Vector3(8, 4, 16))
	m.amount_ratio = 0.0
	return m


## Motorn kokar: mörk rök som växer när kylaren är slut.
static func overheat() -> Mist:
	var m := Mist.new()
	var p := m._base(60, 1.5, 1.0, 0.3, 2.6, 0.4)
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	p.direction = Vector3(0, 1, 0.3)
	p.spread = 14.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.7
	p.inherit_velocity_ratio = 0.45
	p.gravity = Vector3(0.1, 0.5, 0)
	p.damping_min = 0.5
	p.damping_max = 1.5
	m.material_override = mat(Color(0.16, 0.155, 0.16), 0.03, 0.7, 0.4)
	m.visibility_aabb = AABB(Vector3(-5, -1, -4), Vector3(10, 7, 20))
	m.amount_ratio = 0.0
	return m


static func steam() -> Mist:
	var m := Mist.new()
	var p := m._base(26, 4.5, 1.0, 0.5, 3.4, 0.2)
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.22
	p.direction = Vector3.UP
	p.spread = 9.0
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.3
	p.gravity = Vector3(0.12, 0.05, 0.06)
	m.material_override = mat(Color(0.75, 0.79, 0.84), 0.05, 1.0, 0.8)
	m._far(8.0, 75.0)
	return m


static func smoke() -> Mist:
	var m := Mist.new()
	var p := m._base(34, 6.0, 1.0, 0.6, 4.6, 0.42)
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.18
	p.direction = Vector3.UP
	p.spread = 7.0
	p.initial_velocity_min = 1.4
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0.22, 0.1, 0.1)
	m.material_override = mat(Color(0.09, 0.085, 0.085), 0.03, 0.6, 0.8)
	m._far(14.0, 110.0)
	return m


## Glöd som stiger ur eldarna.
static func embers() -> Mist:
	var m := Mist.new()
	var p := m._base(28, 2.6, 0.03, 1.0, 0.3, 1.0)
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.22
	p.direction = Vector3.UP
	p.spread = 22.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0.3, 0.3, 0.1)
	p.turbulence_enabled = true
	p.turbulence_noise_strength = 1.4
	p.turbulence_noise_scale = 1.6
	var s := StandardMaterial3D.new()
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	s.disable_fog = true
	s.vertex_color_use_as_albedo = true
	s.albedo_color = Color(5.0, 1.7, 0.35)
	m.material_override = s
	m._far(7.0, 60.0)
	return m


func _far(high: float, meters: float) -> void:
	visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, high, 8))
	visibility_range_end = meters
	visibility_range_end_margin = 10.0
	visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	preprocess = lifetime
