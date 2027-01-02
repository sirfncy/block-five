class_name Race
extends Node3D
## Ett lopp (exakt fem varv) eller en testkörning. Äger värld, bilar, svärm och vyer.

signal ended(results: Array)

var _skid := [0.0, 0.0, 0.0, 0.0]

const TEST_TIME := 60.0
static var AUTOPILOT := Quality.arg("autopilot") != "" ## bara för test
const TASKS := {"top": "FULL THROTTLE", "brake": "BRAKE HARD", "grip": "CORNER HARD", "tough": "CRASH", "front": "PLOW 3 ZOMBIES"}

var test_mode := false
var track := TrackPath.new()
var world: BlockWorld
var fx: Fx
var road: Roadside
var hazards: Hazards
var swarm: Swarm
var front: FrontZombies
var zr: ZombieRenderer
var cars: Array[Car] = []
var bots: Array[BotDriver] = []
var views: Array[PlayerView] = []
var split: SplitScreen
var time := -3.6
var net: RaceNet ## bara online
var waiting := false ## online: väntar på att alla datorer laddat banan
var _wait_t := 0.0
var ended_flag := false
var _end_t := 0.0
var _count := 4
var _learn := {}
var _phone_t := 0.0
var _groan := 0.0


func setup(test: bool, ui: Node, zombies := 0) -> void:
	test_mode = test
	var online := Net.online() and not test
	world = BlockWorld.new()
	add_child(world)
	world.setup(track)
	fx = Fx.new()
	add_child(fx)
	road = Roadside.new()
	add_child(road)
	road.setup(track, fx)
	road.lamp_down.connect(world.lamp_out)
	zr = ZombieRenderer.new()
	add_child(zr)
	swarm = Swarm.new()
	add_child(swarm)
	swarm.setup(track, Players.difficulty)
	front = FrontZombies.new()
	add_child(front)
	front.setup(track, fx, swarm.level.front, zombies)
	front.remote = online and not Net.is_host()
	var list := Players.active()
	if test:
		list = list.filter(func(s): return s.human() and s.local())
	hazards = Hazards.new()
	add_child(hazards)
	hazards.setup(self)
	for i in list.size():
		var c := Car.new()
		c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		add_child(c)
		c.setup(list[i], list[i].build, fx, track)
		c.place(-7.0 - 5.0 * (i / 2), -2.5 if i % 2 == 0 else 2.5)
		cars.append(c)
		_learn[c] = {"gas": 0.0, "from": 0.0, "g": 0.0}
		c.bumped.connect(func(k: float) -> void: if test_mode and k > 0.22 and c.zombies_hit == 0 or k > 0.45: _learned(c, "tough"))
		if list[i].source == "bot" or (AUTOPILOT and list[i].local()):
			bots.append(BotDriver.new(c, hazards))
	split = SplitScreen.new()
	ui.add_child(split)
	for c in cars: # online får bara den här datorns spelare en ruta
		if online and (c.slot.is_bot() or not c.slot.local()):
			continue
		var v := PlayerView.new()
		views.append(v)
		split.add_child(v)
		v.setup(c, self, get_world_3d())
		split.remove_child(v)
	var map := MiniMap.new()
	map.race = self
	split.setup(views, map)
	for c in cars:
		c.views = views.size()
		c.looks()
		c.landed.connect(func(t: float) -> void:
			for v in views:
				if v.car == c and t > 0.55 and not c.out:
					v.toast("AIR TIME %.1f S" % t))
	Phones.set_screen("race")
	Sfx.music("race_165" if not test else "menu_100")
	if test:
		time = -1.5
		_count = 1
		front.spawn_dummies(48.0, 8.5, 12)
	elif not front.remote:
		for i in 3: # några väntar redan runt första hörnet
			front.spawn(62.0 + i * 5.0, randf_range(-4, 4))
	if online:
		waiting = true
		net = RaceNet.new()
		add_child(net)
		net.setup(self)
		Net.tell_loaded()


## Värden startar när alla laddat klart, eller efter 12 s.
func _wait(dt: float) -> void:
	_wait_t += dt
	if Net.is_host() and _wait_t > 0.5 and (Net.all_loaded() or _wait_t > 12.0):
		Net.start_race()
		waiting = false


## Zombierna kastar sig över en krossad bil.
func pile_on(c: Car) -> void:
	for k in 6:
		front.spawn(c.track_s + randf_range(-2.5, 2.5), c.lateral + randf_range(-2.5, 2.5))


func _physics_process(dt: float) -> void:
	if waiting:
		_wait(dt)
		return
	time += dt
	if time < 0.0 and not test_mode:
		var n := int(ceil(-time))
		if n < _count and n <= 3:
			_count = n
			Sfx.play("beep")
	if _count > 0 and time >= 0.0:
		_count = 0
		Sfx.play("go")
		for c in cars:
			c.controls_on = true
		if not test_mode:
			swarm.running = true
			front.spawning = not front.remote
	for b in bots:
		b.think(dt, front)
	swarm.step(dt, cars)
	front.step(dt, cars, swarm.front_s)
	hazards.step(dt, cars)
	for c in cars:
		if c.out or c.puppet:
			continue
		road.check(c)
		if test_mode:
			_test_step(c, dt)
			continue
		if not c.done() and c.progress >= track.length * Brand.LAPS:
			c.finish_time = time
			c.controls_on = false
			c.slot.clear_input()
			c.linear_damp = 0.6
			Sfx.play("go")
		elif time > 1.0 and (c.caught >= 1.0 or c.stuck >= 1.0):
			if not front.remote:
				pile_on(c)
			c.crush()
			Phones.send_hud(c.slot.index, {"out": true, "s": "CRUSHED"})
	_audio(dt)
	if net:
		net.step()
	if not front.remote:
		_check_end(dt)
	_phone_t += dt
	if _phone_t > 0.5:
		_phone_t = 0.0
		for c in cars:
			if c.slot.source == "phone" and not c.out:
				Phones.send_hud(c.slot.index, {"s": status_text(c) if test_mode else "LAP %d/5   %s" % [c.lap(), place_text(c)]})


func _process(dt: float) -> void:
	var eyes := PackedVector3Array()
	for v in views:
		eyes.append(v.cam.global_position)
	zr.begin(eyes)
	for c in cars:
		if c.visible:
			var cp: Vector3 = c.get_global_transform_interpolated().origin
			zr.shade(c.global_basis, cp, Vector2(2.7, 4.6), 0.85 * clampf(1.6 - cp.y, 0.0, 1.0) * absf(c.global_basis.y.y), 1.0)
	if not test_mode:
		swarm.draw(dt, zr, cars)
	front.draw(zr)
	zr.flush()
	var lead := leader()
	world.show_lap(0 if time < 0.0 or test_mode else lead.lap(), lead.slot.color(), Five.pulse(Time.get_ticks_msec() * 0.001))


func leader() -> Car:
	return ranking()[0]


func leader_color() -> Color:
	return leader().slot.color()


func ranking() -> Array[Car]:
	var r := cars.duplicate()
	r.sort_custom(func(a: Car, b: Car) -> bool:
		if a.done() != b.done():
			return a.done()
		if a.done():
			return a.finish_time < b.finish_time
		if a.out != b.out:
			return b.out
		return a.progress > b.progress)
	return r


func shown_lap(c: Car) -> int:
	return 0 if time < 0.0 or test_mode else c.lap()


func place_text(c: Car) -> String:
	if test_mode:
		return "TEST DRIVE"
	return nth(ranking().find(c) + 1) if cars.size() > 1 else ""


func status_text(c: Car) -> String:
	if test_mode:
		var left := []
		for k in TASKS:
			if not c.slot.knows(k):
				left.append(TASKS[k])
		return "LEFT: " + "  ·  ".join(left) if left else "ALL TESTED – BACK TO THE GARAGE"
	if c.done():
		return "FINISHED  %s" % clock(c.finish_time)
	return clock(maxf(time, 0.0)) # varvet visas av 5:an i hörnet


static func nth(n: int) -> String:
	return "%d%s" % [n, ["ST", "ND", "RD", "TH"][clampi(n - 1, 0, 3)]]


static func clock(t: float) -> String:
	return "%d:%04.1f" % [int(t / 60.0), fmod(t, 60.0)]


func big_text(c: Car) -> String:
	if test_mode:
		return "TEST DRIVE!" if time < 0.8 else ""
	if waiting:
		return "WAITING…"
	if time < 0.0:
		return str(mini(3, int(ceil(-time))))
	if time < 0.9:
		return "GO!"
	if c.done():
		return nth(ranking().find(c) + 1) + " PLACE"
	return ""


func _learned(c: Car, k: String) -> void:
	if not test_mode or c.slot.knows(k):
		return
	c.slot.learn(k)
	Sfx.play("beep", 0.7, 1.6)
	var r: Dictionary = RigStats.of(c.build).report()[k]
	for v in views:
		if v.car == c:
			v.toast("%s: %s" % [r.name, r.value])


## Testkörningen låser upp varje siffra först när du faktiskt provat den.
func _test_step(c: Car, dt: float) -> void:
	var m: Dictionary = _learn[c]
	m.gas = m.gas + dt if c.slot.gas > 0.7 else 0.0
	if c.speed > c.stats.top_speed() * 0.8 or m.gas > 5.0:
		_learned(c, "top")
	if c.slot.brake > 0.5 or c.slot.handbrake:
		m.from = maxf(m.from, c.speed)
		if m.from > 9.0 and c.speed < m.from * 0.45:
			_learned(c, "brake")
	else:
		m.from = 0.0
	m.g = m.g + dt if c.lateral_g() > 0.5 and c.speed > 6.0 else maxf(0.0, m.g - dt)
	if m.g > 0.6:
		_learned(c, "grip")
	if c.zombies_hit >= 3:
		_learned(c, "front")
	if c.stuck >= 1.0:
		c.stuck = 0.0


func _check_end(dt: float) -> void:
	if ended_flag or time < 1.0:
		return
	var over := false
	if test_mode:
		over = time > TEST_TIME
		if not over:
			over = cars.all(func(c): return TASKS.keys().all(func(k): return c.slot.knows(k)))
	else:
		var humans := cars.filter(func(c): return c.slot.human())
		var watch: Array = humans if humans else cars
		over = watch.all(func(c): return c.out or c.done())
	if over:
		_end_t += dt
		if _end_t > (2.5 if test_mode else 5.0):
			ended_flag = true
			ended.emit(results())


func results() -> Array:
	var out := []
	for c in ranking():
		out.append({"i": c.slot.index, "slot": c.slot, "done": c.done(), "time": c.finish_time, "lap": c.lap(), "progress": c.progress, "hits": c.zombies_hit, "lost": c.build.parts.size() + 1 - c.alive.size()})
	return out


func _audio(dt: float) -> void:
	Sfx.outdoors = true
	Sfx.rain(0.3)
	var near := 1e9
	for i in cars.size():
		var c := cars[i]
		var far := 1.0
		if c.puppet: # andras motorer hörs bara på nära håll
			far = 0.0
			for v in views:
				far = maxf(far, 1.0 - v.car.global_position.distance_to(c.global_position) / 45.0)
		Sfx.engine(i, 0.0 if c.out or c.done() else far * (0.16 + 0.2 * c.slot.gas) / sqrt(cars.size()), 0.5 + 1.25 * c.rpm, c.motor())
		var side := absf(c.linear_velocity.dot(c.global_basis.x))
		_skid[i] = lerpf(_skid[i], 0.0 if c.out or c.global_position.y > 1.2 else maxf(smoothstep(1.2, 5.0, side), smoothstep(0.35, 1.0, c.scrub) * 0.45), 1.0 - exp(-dt * 12.0))
		Sfx.skid(i, far * 0.34 * _skid[i] / sqrt(cars.size()), 0.8 + side * 0.03)
		if not c.out and not c.puppet:
			near = minf(near, swarm.gap_to(c))
	if swarm.running:
		Sfx.horde(clampf(1.0 - near / 75.0, 0.06, 0.9))
		_groan -= dt
		if _groan < 0.0:
			_groan = randf_range(0.35, 1.6)
			Sfx.play("zombie", clampf(1.0 - near / 90.0, 0.08, 0.6), randf_range(0.6, 1.1))
		if not ended_flag and leader().lap() >= Brand.LAPS:
			Sfx.music("race_final_180")


func _exit_tree() -> void:
	Sfx.stop_world()
	if is_instance_valid(split):
		split.queue_free()
