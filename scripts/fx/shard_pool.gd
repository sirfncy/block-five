class_name ShardPool
extends MultiMeshInstance3D
## Billiga flygande bitar (blod, glas). En draw call, fast tak, äldst återanvänds.

var cap := 0
var live := 0
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _age := PackedFloat32Array()
var _size := PackedFloat32Array()
var _head := 0
var _life := 1.0
var _bounce := 0.0
var _stretch := false
var on_land: Callable


func setup(cap_: int, mesh: Mesh, mat: Material, life: float, bounce: float, stretch: bool) -> void:
	cap = cap_
	_life = life
	_bounce = bounce
	_stretch = stretch
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = cap
	multimesh = mm
	material_override = mat
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 60, 400))
	_pos.resize(cap)
	_vel.resize(cap)
	_age.resize(cap)
	_size.resize(cap)
	_age.fill(1e9)
	for i in cap:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))


func emit(at: Vector3, vel: Vector3, size: float) -> void:
	_pos[_head] = at
	_vel[_head] = vel
	_size[_head] = size
	_age[_head] = 0.0
	_head = (_head + 1) % cap


func _process(dt: float) -> void:
	live = 0
	for i in cap:
		if _age[i] > _life:
			continue
		_age[i] += dt
		if _age[i] > _life:
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
			continue
		live += 1
		var v := _vel[i]
		var p := _pos[i]
		if v == Vector3.ZERO:
			continue
		v.y -= 14.0 * dt
		p += v * dt
		if p.y < 0.03:
			p.y = 0.03
			if on_land.is_valid():
				on_land.call(p, _size[i])
				_age[i] = _life
			if absf(v.y) < 1.2 or _bounce == 0.0:
				v = Vector3.ZERO
			else:
				v = Vector3(v.x * 0.5, -v.y * _bounce, v.z * 0.5)
		_vel[i] = v
		_pos[i] = p
		var b: Basis
		if _stretch and v.length_squared() > 0.5:
			b = Basis.looking_at(v, Vector3.UP if absf(v.normalized().y) < 0.99 else Vector3.RIGHT).scaled_local(Vector3(1, 1, 1.0 + v.length() * 0.22))
		else:
			b = Basis(Vector3(0.4, 0.8, 0.3).normalized(), _age[i] * 9.0 + i) if v != Vector3.ZERO else Basis(Vector3.UP, i)
		multimesh.set_instance_transform(i, Transform3D(b.scaled_local(Vector3.ONE * _size[i]), p))
