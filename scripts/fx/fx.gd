class_name Fx
extends Node3D
## Allt skräp med tak från kvalitetsprofilen: debris-kroppar, blod, glas, fläckar.

var drops: ShardPool
var bursts: BloodBurst
var shards: ShardPool
var decals: DecalPool
var _bodies: Array[RigidBody3D] = []
var _until: Array[float] = []
var _head := 0
var _time := 0.0


func _ready() -> void:
	Quality.changed.connect(_build)
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()
	_bodies.clear()
	_until.clear()
	_head = 0
	drops = ShardPool.new()
	add_child(drops)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.34, 0.012, 0.014)
	bm.roughness = 0.06
	var sp := SphereMesh.new()
	sp.radius = 0.5
	sp.height = 1.0
	sp.radial_segments = 6
	sp.rings = 3
	drops.setup(int(Quality.p.blood_drops_max), sp, bm, 2.2, 0.0, true)
	drops.on_land = func(p: Vector3, s: float) -> void:
		if s > 0.034 and randf() < 0.6:
			decals.stamp(p, s * randf_range(7.0, 15.0))
	bursts = BloodBurst.new()
	add_child(bursts)
	bursts.setup(14 if int(Quality.p.blood_drops_max) < 200 else 56)
	shards = ShardPool.new()
	add_child(shards)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.75, 0.9, 0.95)
	gm.metallic = 0.6
	gm.roughness = 0.08
	gm.emission_enabled = true
	gm.emission = Color(0.35, 0.42, 0.45)
	var pr := PrismMesh.new()
	pr.size = Vector3(1, 1.4, 0.12)
	shards.setup(int(Quality.p.glass_max), pr, gm, 7.0, 0.35, false)
	decals = DecalPool.new()
	add_child(decals)
	decals.setup(int(Quality.p.blood_decals_max))
	for i in int(Quality.p.debris_max):
		var b := RigidBody3D.new()
		b.collision_layer = 4
		b.collision_mask = 1
		b.mass = 8.0
		b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		b.add_child(cs)
		var holder := Node3D.new()
		b.add_child(holder)
		add_child(b)
		_bodies.append(b)
		_until.append(0.0)
		_park(i)


func _park(i: int) -> void:
	var b := _bodies[i]
	b.freeze = true
	b.visible = false
	b.process_mode = Node.PROCESS_MODE_DISABLED
	b.global_position = Vector3(0, -40, 0)
	for c in b.get_child(1).get_children():
		c.queue_free()
	_until[i] = 0.0


func _physics_process(dt: float) -> void:
	_time += dt
	for i in _bodies.size():
		if _until[i] > 0.0 and _until[i] < _time:
			_park(i)


func _take(xf: Transform3D, size: Vector3, vel: Vector3) -> Node3D:
	var i := _head
	_head = (_head + 1) % _bodies.size()
	_park(i)
	var b := _bodies[i]
	(b.get_child(0).shape as BoxShape3D).size = size.max(Vector3.ONE * 0.06)
	b.process_mode = Node.PROCESS_MODE_INHERIT
	b.visible = true
	b.global_transform = xf.orthonormalized()
	b.reset_physics_interpolation()
	b.freeze = false
	b.linear_velocity = vel
	b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	_until[i] = _time + float(Quality.p.debris_lifetime) * randf_range(0.8, 1.2)
	return b.get_child(1)


## En bildel som lossnar: kopiera utseendet och låt den flyga.
func debris_part(src: Node3D, size: Vector3, vel: Vector3) -> void:
	var h := _take(src.global_transform, size * 0.9, vel)
	for m in src.find_children("*", "MeshInstance3D", true, false):
		if m.mesh is QuadMesh: # bakljus och lågor slocknar
			continue
		var c := MeshInstance3D.new()
		c.mesh = m.mesh
		c.material_override = m.material_override
		c.transform = src.global_transform.affine_inverse() * m.global_transform
		var v: Variant = m.get_instance_shader_parameter("part_offset")
		if v != null:
			c.set_instance_shader_parameter("part_offset", v)
		h.add_child(c)


## En hel sak som slits loss, med sina egna material.
func debris_mesh(xf: Transform3D, mesh: Mesh, vel: Vector3, spin := 1.0) -> void:
	var box := mesh.get_aabb()
	var h := _take(xf.translated_local(box.get_center()), box.size * 0.9, vel)
	(h.get_parent() as RigidBody3D).angular_velocity *= spin
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = -box.get_center()
	h.add_child(m)


func debris_box(xf: Transform3D, size: Vector3, color: Color, vel: Vector3, emissive := false) -> void:
	var h := _take(xf, size, vel)
	var m := MeshInstance3D.new()
	m.mesh = CarVisual.box(size.x, size.y, size.z)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = emissive
	mat.emission = color
	m.material_override = mat
	h.add_child(m)


func blood(at: Vector3, vel: Vector3, n: int) -> void:
	if int(Quality.p.blood_drops_max) < 200:
		n = int(ceil(n * 0.4))
	else:
		n = int(n * 1.5)
	for i in n:
		var r := Vector3(randfn(0, 1), absf(randfn(0.6, 0.8)), randfn(0, 1)) * 2.4
		# många små droppar, få stora
		drops.emit(at + r * 0.06, vel * randf_range(0.25, 1.05) + r, 0.012 + 0.05 * pow(randf(), 2.6))
	var side := Vector3(randfn(0, 1), absf(randfn(0.8, 0.6)), randfn(0, 1))
	var k := clampf(n / 24.0, 0.35, 1.3)
	bursts.burst(at, vel * 0.7 + side * 1.6, randf_range(0.8, 1.3) * k, 0.0)
	if n > 7:
		bursts.burst(at + side * 0.12, vel * 0.45 - side * 1.3, randf_range(0.7, 1.1) * k, 0.0)
		bursts.burst(at, vel * 0.5 + Vector3.UP, randf_range(1.2, 1.8) * k, 1.0)
	decals.stamp(at + vel * 0.12, randf_range(1.1, 2.3), vel)


func glass(at: Vector3, vel: Vector3, n: int) -> void:
	for i in n:
		var r := Vector3(randfn(0, 1), absf(randfn(0.8, 0.6)), randfn(0, 1)) * 2.2
		shards.emit(at + r * 0.08, vel * randf_range(0.2, 0.8) + r, randf_range(0.03, 0.1))


func debris_count() -> int:
	var n := 0
	for t in _until:
		n += int(t > 0.0)
	return n
