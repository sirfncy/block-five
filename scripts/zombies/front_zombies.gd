class_name FrontZombies
extends Node
## Framifrån-zombies: enstaka och små grupper som möter spelarna på rakor och i hörn.
## Bilens front (RigStats.front) avgör om de plöjs undan, slungas över eller fastnar.

signal launched(id: int, gen: int, z: Dictionary, car_vel: Vector3) ## till nätverket
signal vanished(id: int, gen: int)

enum { FREE, WALK, FLY, LIE }
const CELL := 14.0

var track: TrackPath
var fx: Fx
var intensity := 1.0
var spawning := false
var active := 0
var killed := 0
var remote := false ## online och inte värd: värden skapar zombierna
var cap := 0 ## samma antal på alla datorer online
var _z: Array[Dictionary] = []
var _cells := {}
var _t := 0.0


func setup(t: TrackPath, fx_: Fx, intensity_: float, cap_ := 0) -> void:
	cap = cap_
	track = t
	fx = fx_
	intensity = intensity_
	Quality.changed.connect(_fill)
	_fill()


func _fill() -> void:
	if cap and not _z.is_empty():
		return
	_z.clear()
	for i in (cap if cap else int(Quality.p.front_zombies_max)):
		_z.append({"st": FREE, "p": Vector3.ZERO, "v": Vector3.ZERO, "rot": Vector3.ZERO, "w": Vector3.ZERO,
			"yaw": 0.0, "t": 0.0, "sd": randf(), "sp": 1.0, "mass": 75.0, "s": 0.0, "gore": 0.2, "id": i, "gen": 0, "big": false, "np": Vector3.ZERO, "dead": -1})


func spawn(s: float, lat: float, big := false) -> bool:
	for z in _z:
		if z.st == FREE:
			z.st = WALK
			z.gen = (z.gen + 1) % 256
			z.p = track.point(s, lat)
			z.s = fposmod(s, track.length)
			z.yaw = randf() * TAU
			_traits(z, big)
			return true
	return false


## Utseende och tyngd räknas ut ur numret, så att alla datorer får samma zombie.
func _traits(z: Dictionary, big: bool) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(z.id * 1000 + z.gen)
	z.big = big
	z.sd = r.randf()
	z.sp = r.randf_range(0.8, 2.4)
	z.mass = 135.0 if big else r.randf_range(62.0, 88.0)
	z.gore = r.randf() * 0.5
	z.t = 0.0


func walkers() -> Array:
	return _z.filter(func(z): return z.st == WALK).map(func(z): return z.id)


func net_walker(id: int, gen: int, big: bool, p: Vector3, yaw: float) -> void:
	if id >= _z.size():
		return
	var z := _z[id]
	if z.dead == gen: # redan träffad här, värden vet det strax
		return
	if z.gen != gen or z.st != WALK:
		z.gen = gen
		z.st = WALK
		z.dead = -1
		z.p = p
		z.yaw = yaw
		z.s = track.project(p).x
		_traits(z, big)
	z.np = p


## Zombies som värden inte längre har.
func net_seen(seen: Dictionary) -> void:
	for z in _z:
		if z.st == WALK and not seen.has(z.id):
			z.st = FREE


func net_launch(id: int, gen: int, p: Vector3, v: Vector3, w: Vector3, gore: float, car_vel: Vector3) -> bool:
	if id < 0 or id >= _z.size() or _z[id].gen != gen or _z[id].st != WALK:
		return false
	var z := _z[id]
	z.p = p
	z.v = v
	z.w = w
	z.gore = gore
	z.rot = Vector3.ZERO
	z.st = FLY
	z.t = 0.0
	z.dead = gen
	fx.blood(p + Vector3.UP * 0.7, car_vel * 0.75, int(8 + car_vel.length()))
	Sfx.play("squish", 0.4)
	return true


func net_gone(id: int, gen: int) -> bool:
	if id < 0 or id >= _z.size() or _z[id].gen != gen or _z[id].st != WALK:
		return false
	_vanish(_z[id])
	return true


func _vanish(z: Dictionary) -> void:
	z.st = FREE
	z.dead = z.gen


## Testkörningen: en rad dockor att plöja igenom.
func spawn_dummies(from: float, step_: float, n: int) -> void:
	for i in n:
		spawn(from + i * step_, [-2.4, 0.0, 2.4][i % 3], i % 5 == 4)


func step(dt: float, cars: Array[Car], wave_s: float) -> void:
	_t += dt
	if spawning:
		for c in cars:
			if not c.out and not c.done():
				_ahead(c)
	active = 0
	for z in _z:
		if z.st == FREE:
			continue
		active += 1
		match z.st:
			WALK: _walk(z, dt, cars, wave_s)
			FLY: _fly(z, dt)
			LIE:
				z.t += dt
				if z.t > 9.0:
					z.st = FREE


## Varje 14-metersruta framför en bil slår tärning en gång per passage.
func _ahead(c: Car) -> void:
	var cell := int(floor((c.progress + 78.0) / CELL))
	if cell < 5 or _t - _cells.get(cell % int(track.length / CELL), -99.0) < 9.0:
		return
	_cells[cell % int(track.length / CELL)] = _t
	var s := cell * CELL
	var corner := track.is_corner(s)
	var chance := (0.42 if corner else 0.3) * intensity * (1.0 + 0.12 * c.lap())
	if randf() > chance:
		return
	var group := 1
	if randf() < 0.45:
		group = randi_range(2, 3 + int(intensity * 1.5))
	var lat := randf_range(-4.5, 4.5) if not corner else randf_range(-5.0, 1.0)
	for i in group:
		spawn(s + randf_range(-2.5, 2.5), clampf(lat + randf_range(-2.2, 2.2), -5.8, 5.8), randf() < 0.1)


func _walk(z: Dictionary, dt: float, cars: Array[Car], wave_s: float) -> void:
	z.t += dt
	var near: Car = null
	var best := 1e9
	var ahead_all := true
	for c in cars:
		if c.out:
			continue
		if track.delta(z.s, c.track_s) > -14.0 or c.progress > 1e8:
			ahead_all = false
		var d: float = c.global_position.distance_squared_to(z.p)
		if d < best:
			best = d
			near = c
	if near == null:
		return
	# alla har passerat, eller vågen har svalt den
	if not remote and z.t > 2.0 and (ahead_all and best > 900.0 or absf(track.delta(fposmod(wave_s, track.length), z.s)) < 3.0):
		z.st = FREE
		return
	var to: Vector3 = near.global_position - z.p
	to.y = 0
	var dist := to.length()
	var sp: float = z.sp * (2.1 if dist < 14.0 else 1.0)
	if dist > 0.5:
		var want := atan2(-to.x, -to.z)
		z.yaw = lerp_angle(z.yaw, want, dt * 3.0)
	z.p += Vector3(-sin(z.yaw), 0, -cos(z.yaw)) * sp * dt
	if remote:
		z.np += Vector3(-sin(z.yaw), 0, -cos(z.yaw)) * sp * dt
		z.p = z.p.lerp(z.np, minf(1.0, dt * 6.0))
	z.s = track.project(z.p).x
	for c in cars:
		if not c.out and not c.puppet and c.global_position.distance_squared_to(z.p) < 9.0:
			_touch(z, c)
			if z.st != WALK:
				return


func _touch(z: Dictionary, c: Car) -> void:
	var l: Vector3 = c.global_transform.affine_inverse() * (z.p + Vector3(0, 0.5, 0))
	var nose: float = (minf(c.stats.front[1].z, minf(c.stats.front[2].z, c.stats.front[3].z)) - Parts.GRID.z * 0.5) * Parts.CELL
	if absf(l.x) > 1.35 or l.z < nose - 0.45 or l.z > 2.2 or absf(l.y) > 1.6:
		return
	var v := c.linear_velocity
	var sp := v.length()
	var at: Vector3 = z.p + Vector3(0, 0.9, 0)
	if l.z < nose + 0.9 and c.speed > 1.0:
		var res := c.zombie_front_hit(l.x, c.speed, z.mass)
		var side := signf(l.x + randf_range(-0.2, 0.2))
		var r := c.global_basis.x * side
		match res:
			"latch":
				_vanish(z)
				vanished.emit(z.id, z.gen)
				Sfx.play("zombie_attack", 0.8)
			"over":
				z.v = v * 0.42 + Vector3.UP * (3.5 + sp * 0.28) + r * 0.8
				_launch(z, v)
			_:
				z.v = v * randf_range(0.8, 1.05) + r * (2.0 + sp * 0.22) + Vector3.UP * (1.8 + sp * 0.12)
				_launch(z, v)
		fx.blood(at, v * 0.75, int(8 + sp * 1.1))
		if sp > 6.0:
			killed += 1
		Sfx.play("squish", clampf(sp / 14.0, 0.25, 1.0))
		Sfx.play("thud", clampf(sp / 18.0, 0.15, 0.9), 0.8)
	elif sp > 3.0: # sidoträff
		z.v = c.global_basis.x * signf(l.x) * 3.0 + v * 0.4 + Vector3.UP * 2.0
		_launch(z, v)
		fx.blood(at, v * 0.4, 6)
		Sfx.play("thud", 0.4)
	elif c.latched < 4 and z.t > 1.0: # bilen står nästan still: de hugger tag
		c.latched += 1
		_vanish(z)
		vanished.emit(z.id, z.gen)
		c.bumped.emit(0.3)
		Sfx.play("zombie_attack", 0.8)


## Sprängning: alla inom räckhåll slits iväg. Ger antalet.
func blast(at: Vector3, r: float) -> int:
	var n := 0
	for z in _z:
		var d: Vector3 = z.p - at
		if z.st != WALK or d.length() > r:
			continue
		n += 1
		d.y = 0.0
		var k := 1.0 - d.length() / r
		z.v = d.normalized() * (4.0 + 12.0 * k) + Vector3.UP * (4.0 + 7.0 * k)
		_launch(z, z.v)
		z.gore = 1.0
		fx.blood(z.p + Vector3.UP * 0.8, z.v * 0.7, 18)
		killed += 1
	if n:
		Sfx.play("squish", 1.0, 0.8)
	return n


func _launch(z: Dictionary, car_vel: Vector3) -> void:
	z.dead = z.gen
	z.st = FLY
	z.t = 0.0
	z.gore = maxf(z.gore, randf_range(0.45, 0.7))
	z.rot = Vector3.ZERO
	z.w = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))
	z.p.y += 0.2
	launched.emit(z.id, z.gen, z, car_vel)


func _fly(z: Dictionary, dt: float) -> void:
	z.t += dt
	z.v.y -= 15.0 * dt
	z.p += z.v * dt
	z.rot += z.w * dt
	if z.p.y <= 0.18:
		z.p.y = 0.18
		if z.v.y < -4.0:
			fx.blood(z.p, Vector3(z.v.x, 0, z.v.z) * 0.3, 5)
		if absf(z.v.y) < 3.0 and Vector2(z.v.x, z.v.z).length() < 2.5:
			z.st = LIE
			z.t = 0.0
			z.rot = Vector3(PI / 2 * (1 if z.sd > 0.5 else -1), z.rot.y, 0)
		z.v = Vector3(z.v.x * 0.62, -z.v.y * 0.25, z.v.z * 0.62)
		z.w *= 0.5
	# husväggar stoppar kroppar
	var pr := track.project(z.p)
	if absf(pr.y) > TrackPath.WALL - 0.4 and not track.is_corner(pr.x):
		z.p = track.point(pr.x, signf(pr.y) * (TrackPath.WALL - 0.45)) + Vector3(0, z.p.y, 0)
		z.v *= Vector3(0.2, 1, 0.2)


func draw(zr: ZombieRenderer) -> void:
	var now := Time.get_ticks_msec() * 0.001
	for z in _z:
		if z.st == FREE:
			continue
		var sc: float = 1.22 if z.mass > 100.0 else 0.9 + z.sd * 0.2
		var b: Basis
		var clip := ZombieRenderer.WALK
		var ph: float = z.sd * 5.0
		var o: Vector3 = z.p
		if z.st == WALK:
			b = Basis(Vector3.UP, z.yaw)
			clip = ZombieRenderer.RUN if z.sp > 1.7 else ZombieRenderer.WALK
			ph += now * (0.6 + z.sp * 0.3)
		else:
			b = Basis.from_euler(Vector3(z.rot.x, z.yaw + z.rot.y, z.rot.z))
			clip = ZombieRenderer.ATTACK
			o -= b * Vector3(0, 0.8 * sc, 0) # snurra kring magen
			o.y += 0.0 if z.st == LIE else 0.8
		zr.add(ZombieRenderer.pick(z.sd), Transform3D(b.scaled(Vector3.ONE * sc), o), clip, ph, z.sd, z.gore)
