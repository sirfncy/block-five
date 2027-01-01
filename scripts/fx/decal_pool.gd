class_name DecalPool
extends MultiMeshInstance3D
## Blodpölar på asfalten: platta fyrkanter med fläckshader, fast tak.

var cap := 0
var _head := 0


func setup(cap_: int) -> void:
	cap = cap_
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = cap
	multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/blood_decal.gdshader")
	m.set_shader_parameter("splats", preload("res://assets/blood/splats.png"))
	material_override = Mirror.feed(m)
	layers = BlockWorld.ROAD_LAYER # på vägen gäller gatans egen spegel, inte sonderna
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 60, 400))
	for i in cap:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))


func stamp(at: Vector3, size: float, along := Vector3.ZERO) -> void:
	var b := Basis(Vector3.UP, randf() * TAU)
	size *= 1.7 # stänken har luft runt sig i bilden
	var sc := Vector3(size, 1, size)
	if along.length_squared() > 4.0:
		b = Basis.looking_at(Vector3(along.x, 0, along.z).normalized(), Vector3.UP)
		sc.z *= 1.0 + minf(along.length() * 0.12, 2.2)
	multimesh.set_instance_transform(_head, Transform3D(b.scaled_local(sc), Vector3(at.x, 0.022 + _head * 0.00004, at.z)))
	multimesh.set_instance_custom_data(_head, Color(randf(), randf(), 0, 0))
	_head = (_head + 1) % cap
