class_name BloodBurst
extends MultiMeshInstance3D
## Blod i luften vid en träff: trasiga sjok som slits isär och en kort dimma. Ett ritanrop, fast tak.

var _head := 0
var _now := 0.0
var _mat: ShaderMaterial


func setup(cap: int) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = cap
	multimesh = mm
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/blood_burst.gdshader")
	_mat.set_shader_parameter("splats", preload("res://assets/blood/splats.png"))
	material_override = _mat
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 60, 400))
	for i in cap:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, -50, 0)))
		mm.set_instance_custom_data(i, Color(-99, 0.1, 0, 0))


## mist = 0 sjok av vätska, 1 = fin dimma
func burst(at: Vector3, vel: Vector3, size: float, mist: float) -> void:
	# farten ligger i transformens axel X, storleken i Y: shadern vänder själv ytan mot kameran
	multimesh.set_instance_transform(_head, Transform3D(Basis(vel, Vector3(0, size, 0), Vector3.BACK), at))
	multimesh.set_instance_custom_data(_head, Color(_now, randf_range(0.55, 0.8) if mist > 0.5 else randf_range(0.3, 0.45), randf(), mist))
	_head = (_head + 1) % multimesh.instance_count


func _process(dt: float) -> void:
	_now += dt
	_mat.set_shader_parameter("now", _now)
