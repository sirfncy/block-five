class_name Swarm
extends Node
## Huvudsvärmen: en våg som pressar bakifrån. Fronten är ett enda tal, front_s
## (meter längs banan, samma skala som Car.progress), så den kan aldrig köras vilse.
##
## OMÖJLIG ATT VARVA: front_s hålls alltid minst (ledaren - ett varv + marginal).

const LEVELS := {
	"Block Watch": {"speed": 9.0, "lap_gain": 0.5, "surge": 1.5, "grab": 4.2, "leash": 95.0, "grace": 7.0, "front": 0.55},
	"Dusk": {"speed": 11.5, "lap_gain": 0.8, "surge": 2.5, "grab": 3.0, "leash": 70.0, "grace": 5.0, "front": 1.0},
	"Nightmare": {"speed": 13.0, "lap_gain": 1.1, "surge": 3.5, "grab": 1.9, "leash": 48.0, "grace": 3.5, "front": 1.6},
}
const LAP_MARGIN := 60.0
const START_AT := -46.0

var track: TrackPath
var level := {}
var front_s := START_AT
var speed := 0.0
var running := false
var _t := 0.0
var _net_s := 0.0
var _net := false ## online: värden bestämmer var svärmen är
var _noise := FastNoiseLite.new()
var _off := PackedFloat32Array()
var _lat := PackedFloat32Array()
var _seed := PackedFloat32Array()
var _pull := PackedFloat32Array()
var _n := 0
var _depth := 0.0


func setup(t: TrackPath, difficulty: String) -> void:
	track = t
	level = LEVELS[difficulty]
	_noise.frequency = 0.35
	Quality.changed.connect(_fill)
	_fill()


func _fill() -> void:
	_n = int(Quality.p.swarm_count)
	_depth = Quality.p.swarm_depth_m
	_off.resize(_n)
	_lat.resize(_n)
	_seed.resize(_n)
	_pull.resize(_n)
	for i in _n:
		_off[i] = pow(randf(), 1.35) * _depth # tätast längst fram
		_lat[i] = randf_range(-8.6, 8.6)
		_seed[i] = randf()
		_pull[i] = 0.0


func step(dt: float, cars: Array[Car]) -> void:
	if not running:
		return
	_t += dt
	if _net:
		_net_s += speed * dt
		front_s += speed * dt
		front_s = _net_s if absf(_net_s - front_s) > 8.0 else lerpf(front_s, _net_s, dt * 5.0)
		for c in cars:
			_press(c, dt)
		return
	var lead := -1e9
	var last := 1e9
	for c in cars:
		if c.out:
			continue
		lead = maxf(lead, c.progress)
		if not c.done():
			last = minf(last, c.progress)
	if last > 1e8:
		speed = move_toward(speed, 3.0, dt * 6.0)
		front_s += speed * dt
		return
	if _t < level.grace:
		speed = 2.0
	else:
		var lap := clampf(last / track.length, 0.0, 4.0)
		var base: float = level.speed + level.lap_gain * lap
		var want: float = base + level.surge * _noise.get_noise_1d(_t * 1.6) * 1.6
		var gap := last - front_s
		if gap > level.leash: # tappar aldrig greppet om sista bilen
			want += (gap - level.leash) * 0.45
		elif gap < 14.0 and gap > 0.0: # andas i nacken en stund innan den hugger
			want *= 0.93
		speed = move_toward(speed, want, dt * 7.0)
	front_s += speed * dt
	front_s = maxf(front_s, lead - (track.length - LAP_MARGIN - _depth))
	for c in cars:
		_press(c, dt)


func net_target(s: float, sp: float) -> void:
	_net = true
	_net_s = s
	speed = clampf(sp, 0.0, 60.0)


func _press(c: Car, dt: float) -> void:
	if c.puppet: # avgörs på spelarens egen dator
		return
	if c.out or c.done():
		c.swarm_drag = 0.0
		return
	var inside := front_s - c.progress + 1.5
	if inside > 0.0:
		var deep := clampf(inside / 7.0, 0.0, 1.0)
		c.swarm_drag = lerpf(0.12, 0.75, deep)
		c.caught = minf(1.0, c.caught + dt / float(level.grab) * lerpf(0.45, 1.25, deep) * (1.0 - 0.55 * c.guard()))
	else:
		c.swarm_drag = 0.0
		c.caught = maxf(0.0, c.caught - dt * 0.35)


func gap_to(c: Car) -> float:
	return c.progress - front_s


func draw(dt: float, zr: ZombieRenderer, cars: Array[Car]) -> void:
	var cs := PackedFloat32Array()
	var cl := PackedFloat32Array()
	var co := PackedInt32Array()
	for c in cars:
		if absf(front_s - c.progress) < _depth + 25.0:
			cs.append(c.progress)
			cl.append(c.lateral)
			co.append(int(c.out))
	var moving := clampf(speed / 9.0, 0.0, 1.0)
	var now := Time.get_ticks_msec() * 0.001
	var smooth := speed * (Engine.get_physics_interpolation_fraction() - 1.0) / Engine.physics_ticks_per_second
	for i in _n:
		var sd := _seed[i]
		var wob := sin(now * (0.7 + sd) + sd * 40.0)
		var s := front_s + smooth - _off[i] + wob * 1.6
		var lat := _lat[i] + sin(now * 0.45 + sd * 90.0) * 0.8
		var clip := ZombieRenderer.RUN if moving > 0.4 else ZombieRenderer.WALK
		var rate := 1.25 + sd * 0.5 if clip == ZombieRenderer.RUN else 0.7
		var want := 0.0
		var target_s := s
		var target_l := lat
		for k in cs.size():
			var ds := cs[k] - s
			if co[k] == 1: # välter bil: högen samlas kring den
				if absf(ds) < 11.0 and sd < 0.55:
					want = 1.0
					target_s = cs[k] + sin(sd * 71.0) * (1.5 + sd * 3.0)
					target_l = cl[k] + cos(sd * 71.0) * (1.4 + sd * 2.4)
					clip = ZombieRenderer.ATTACK
			elif ds > -3.0 and ds < 9.0 and absf(cl[k] - lat) < 5.5:
				want = 0.75
				target_l = cl[k] + (sd - 0.5) * 2.6
				if ds < 3.5:
					clip = ZombieRenderer.ATTACK
		_pull[i] = move_toward(_pull[i], want, dt * 1.6)
		s = lerpf(s, target_s, _pull[i])
		lat = lerpf(lat, target_l, _pull[i])
		if sd > 0.95 and clip != ZombieRenderer.ATTACK:
			clip = ZombieRenderer.CRAWL
		var p := track.point(s, lat)
		var d := track.dir(s)
		var yaw := atan2(-d.x, -d.z) + wob * 0.25
		var sc := 0.88 + sd * 0.3
		var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc)
		zr.add(ZombieRenderer.pick(sd), Transform3D(b, p), clip, now * rate + sd * 7.0, sd, fmod(sd * 13.0, 1.0) * 0.9)
