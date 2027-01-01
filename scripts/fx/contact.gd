class_name Contact
extends RefCounted
## Markskuggor: en platt mörk fläck per sak. Kostar nästan inget men gör att allt står på gatan.

static var _mat: ShaderMaterial


static func multi(count: int, parent: Node) -> MultiMesh:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/contact.gdshader")
		_mat.render_priority = -1 # under blodet
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 60, 400))
	parent.add_child(mi)
	return mm


## Fläcken under en sak med måtten size, vriden som b.
static func under(b: Basis, p: Vector3, size: Vector2) -> Transform3D:
	var x := Vector3(b.x.x, 0, b.x.z).normalized()
	if x == Vector3.ZERO:
		x = Vector3.RIGHT
	return Transform3D(Basis(x * size.x, Vector3.UP, x.cross(Vector3.UP) * size.y), Vector3(p.x, 0.015, p.z))
