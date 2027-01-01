class_name Hazards
extends Node3D
## Sprängfat och ramper på vägen.
## Fatet har stubin: kör du på det i fart smäller det BAKOM dig, kryper du fram smäller det under dig.
## Platserna är fasta, så alla datorer online har samma. Bara träffen skickas.

signal hit(k: int, vel: Vector3) ## till nätverket

const RADIUS := 7.5
const FUSE := 0.55
const REST := 24.0 ## så länge tills ett nytt fat står där
## Samma mått som i tools/build_hazards.py
const RAMP := Vector3(3.2, 0.95, 3.6)
## [meter längs banan, sidled]. Raksträckorna är 444-69, 94-162, 187-325 och 350-418.
const BOMBS: Array[Vector2] = [
	Vector2(44, 3.9), Vector2(45.2, 4.9),
	Vector2(144, -3.2), Vector2(145, -4.1), Vector2(146.2, -3.1),
	Vector2(205, 2.6), Vector2(206, 3.6),
	Vector2(259, -1.1), Vector2(259.4, 0.0), Vector2(259, 1.1),
	Vector2(309, -3.9), Vector2(310.2, -3.0),
	Vector2(392, 1.0), Vector2(393, 2.0),
	Vector2(466, -2.9), Vector2(467, -3.9),
]
const RAMPS: Array[Vector2] = [Vector2(112, 2.7), Vector2(250, 0.0), Vector2(364, -2.9)]

var race: Race
var track: TrackPath
var fx: Fx
var booms := 0
var _told := {} ## spelare som fått veta vad faten gör
var _b: Array[Dictionary] = []
var _glow: ShaderMaterial
var _t := 0.0
static var _paint := {}


static func model(id: String) -> Mesh:
	var root: Node = load("res://assets/karts/hazards.glb").instantiate()
	var m: Mesh = null
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if String(n.name) == id:
			m = n.mesh
	root.free()
	return m


static func paint(c: Color) -> Material:
	if not _paint.has(c):
		_paint[c] = Street.paint(c)
	return _paint[c]


func setup(r: Race) -> void:
	race = r
	track = r.track
	fx = r.fx
	_glow = ShaderMaterial.new()
	_glow.shader = preload("res://shaders/tail_glow.gdshader")
	var mesh := model("bomb")
	for s in BOMBS:
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.material_override = paint(Color("d8180c"))
		n.layers = 3
		n.visibility_range_end = 150.0
		var p := track.point(s.x, s.y)
		n.transform = Transform3D(track.basis_at(s.x).rotated(Vector3.UP, sin(s.x * 7.0) * 0.35), p)
		add_child(n)
		var g := MeshInstance3D.new() # mottagaren blinkar: farorna ska synas i tid
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 0.95
		g.mesh = q
		g.material_override = _glow
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.position = Vector3(0, 1.0, 0.1)
		n.add_child(g)
		_b.append({"n": n, "p": p, "home": n.transform, "s": s.x, "lat": s.y, "on": true, "t": 99.0, "v": Vector3.ZERO, "car": null})
	var rm := model("ramp")
	for s in RAMPS:
		var n := MeshInstance3D.new()
		n.mesh = rm
		n.material_override = paint(Color("e0a512"))
		n.layers = 3
		n.transform = Transform3D(track.basis_at(s.x), track.point(s.x, s.y))
		add_child(n)
		var body := StaticBody3D.new()
		var pm := PhysicsMaterial.new()
		pm.friction = 0.1
		body.physics_material_override = pm
		var cs := CollisionShape3D.new()
		var sh := ConvexPolygonShape3D.new()
		var w := RAMP.x * 0.5
		sh.points = PackedVector3Array([Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(-w, RAMP.y, -RAMP.z), Vector3(w, RAMP.y, -RAMP.z), Vector3(-w, -0.2, 0), Vector3(w, -0.2, 0), Vector3(-w, -0.2, -RAMP.z), Vector3(w, -0.2, -RAMP.z)])
		cs.shape = sh
		body.add_child(cs)
		n.add_child(body)
	for s in [track.length - 55.0, 45.0]: # en åt varje håll som kameran tittar före start
		Explosion.at(self, track.point(s) + Vector3.DOWN * 22.0, true)


func _process(dt: float) -> void:
	_t += dt
	_glow.set_shader_parameter("power", 1.5 if fmod(_t, 0.7) < 0.16 else 0.12)


func step(dt: float, cars: Array[Car]) -> void:
	for v in race.views:
		if not _told.has(v) and race.time > 1.0 and _b.any(func(b): return b.on and absf(track.delta(b.s, v.car.track_s) - 22.0) < 6.0):
			_told[v] = true
			v.toast("RED BARRELS BLOW UP. HIT THEM FAST!")
	for k in _b.size():
		var b := _b[k]
		if b.on:
			for c in cars:
				if not c.puppet and not c.out and c.linear_velocity.length() > 1.5 and c.global_position.distance_squared_to(b.p) < 12.0:
					var l: Vector3 = c.global_transform.affine_inverse() * (b.p + Vector3(0, 0.4, 0))
					if absf(l.x) < 1.25 and l.z > -2.3 and l.z < 2.1 and absf(l.y) < 1.05:
						var v := c.linear_velocity
						light(k, v, c)
						hit.emit(k, v)
						c.apply_central_impulse(-v * 0.05 * c.mass)
						c.bumped.emit(0.25)
						break
			continue
		b.t += dt
		if b.t < FUSE:
			b.v.y -= 9.8 * dt
			b.n.position += b.v * dt
			b.n.position.y = maxf(b.n.position.y, 0.0)
			b.n.rotate_object_local(Vector3.RIGHT, -7.0 * dt)
		elif b.n.visible:
			_boom(k)
		elif b.t > REST and not cars.any(func(c): return c.global_position.distance_squared_to(b.p) < 900.0) and absf(track.delta(fposmod(race.swarm.front_s, track.length), b.s)) > 30.0:
			b.on = true
			b.n.transform = b.home
			b.n.visible = true


## Stubinen är tänd. by = bilen som körde på, null om den körs på en annan dator.
func light(k: int, v: Vector3, by: Car = null, fuse := FUSE) -> void:
	var b := _b[k]
	b.on = false
	b.t = FUSE - fuse
	b.car = by
	var side: Vector3 = track.basis_at(b.s).x * (1.0 if b.lat > 0.0 else -1.0)
	b.v = v * 0.12 + side * 1.6 + Vector3.UP * 2.6
	Sfx.play("metal", 0.8, 0.8)
	Sfx.play("spray", 0.8, 1.7) # stubinen fräser


## En annan dators bil körde på fatet.
func net_hit(k: int, v: Vector3) -> bool:
	if k < 0 or k >= _b.size() or (not _b[k].on and _b[k].t < 4.0):
		return false
	_b[k].n.transform = _b[k].home
	_b[k].n.visible = true
	light(k, v.limit_length(40.0))
	return true


func _boom(k: int) -> void:
	var b := _b[k]
	b.n.visible = false
	booms += 1
	var p: Vector3 = b.n.position
	Explosion.at(self, p + Vector3.UP * 0.3)
	for i in 6: # fatet i bitar
		var r := Vector3(randfn(0, 1), absf(randfn(0.9, 0.5)), randfn(0, 1))
		fx.debris_box(Transform3D(Basis.from_euler(r), p + Vector3.UP * 0.6 + r * 0.2), Vector3(randf_range(0.15, 0.4), 0.02, randf_range(0.15, 0.45)), Color(0.13, 0.03, 0.02), r * 7.0)
	var near := 1e9
	for v in race.views:
		near = minf(near, v.car.global_position.distance_to(p))
		v.blast(clampf(1.15 - v.car.global_position.distance_to(p) / 38.0, 0.0, 1.0))
	Sfx.play("boom", clampf(1.35 - near / 90.0, 0.15, 1.3))
	for c in race.cars:
		c.blast(p, RADIUS)
	race.swarm.blast(p, RADIUS + 2.5)
	# zombierna räknas av den dator vars bil tände fatet
	var by: Car = b.car
	if by:
		var n: int = race.front.blast(p, RADIUS) # svärmens storlek följer grafiken, så den ger inga poäng
		by.zombies_hit += n
		for v in race.views:
			if v.car == by and race.swarm.last_blast > 3:
				v.toast("BOOM! THE HORDE FALLS BACK")
			elif v.car == by and n > 0:
				v.toast("BOOM! %d ZOMBIE%s" % [n, "" if n == 1 else "S"])
	for j in _b.size(): # grannfaten följer med
		var o := _b[j]
		if o.on and o.p.distance_to(p) < 3.6:
			light(j, Vector3.ZERO, by, 0.12 + 0.05 * (j % 3))


## Var ska en bot hålla sig? Ramper tas mitt i, fat rundas.
func steer_clear(s: float, lat: float, v: float) -> float:
	for r in RAMPS:
		var ds := track.delta(r.x, s)
		if ds > -3.0 and ds < v * 1.5 + 4.0 and absf(r.y - lat) < 2.9:
			return r.y if v > 11.0 or ds < 6.0 else r.y + (3.4 if lat >= r.y else -3.4)
	for b in _b:
		if b.on:
			var ds := track.delta(b.s, s)
			if ds > 0.5 and ds < v * 1.3 + 3.0 and absf(b.lat - lat) < 1.9:
				return b.lat + (2.3 if lat >= b.lat else -2.3)
	return lat
