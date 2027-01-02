extends Node
## Mäter körkänslan på en plan yta, alla sex mallarna samtidigt:  tools/drive_test.tscn (headless, --fixed-fps 60)

const GAP := 300.0
const OFF := 1500.0 ## provfältet ligger bredvid banan, som används tom i hörnprovet
var cars: Array[Car] = []
var rows := {}
var bad: Array[String] = []


func _ready() -> void:
	seed(3)
	var g := StaticBody3D.new()
	g.collision_layer = 1
	_box(g, Vector3(12000, 2, 6000), Vector3(0, -1, 0))
	for i in 6: # en lång vägg till höger om varje bil, för skrapprovet
		_box(g, Vector3(1, 4, 400), Vector3(OFF + i * GAP + 60.0, 2, 0))
	add_child(g)
	var fx := Fx.new()
	add_child(fx)
	var track := TrackPath.new()
	for n in Build.PRESETS:
		var s := PlayerSlot.new()
		s.index = cars.size() % 4
		s.source = "keyboard" if Quality.arg("pad") == "" else "gamepad"
		s.build = Build.preset(n)
		var c := Car.new()
		add_child(c)
		c.setup(s, s.build, fx, track)
		c.controls_on = true
		cars.append(c)
		rows[n] = []
	await _launch()
	await _step()
	await _tap()
	await _slide(0.45, 0.0, "kort sladd")
	await _slide(0.5, 1.6, "lång sladd")
	await _stop()
	await _scrape()
	for hand in [false, true]:
		await _corner(hand)
	print("Körkänsla")
	for n in rows if Quality.arg("all") else {}:
		print("\n%s\n   %s" % [n, "\n   ".join(rows[n])])
	print("     %s" % [bad] if bad else "  ok    alla sex mallarna svarar snabbt, sitter i kurvan och sladdar när man vill")
	print("RÖKTEST " + ("UNDERKÄNT" if bad else "GODKÄNT"))
	get_tree().quit(1 if bad else 0)


func _need(i: int, cond: bool, what: String) -> void:
	if not cond:
		bad.append("%s: %s" % [rows.keys()[i], what])


func _box(b: StaticBody3D, size: Vector3, at: Vector3) -> void:
	var s := CollisionShape3D.new()
	s.shape = BoxShape3D.new()
	s.shape.size = size
	s.position = at
	b.add_child(s)


func _note(i: int, s: String) -> void:
	rows[rows.keys()[i]].append(s)


func _put(v: float, x := 0.0, yaw := 0.0) -> void:
	for i in cars.size():
		var c := cars[i]
		c.slot.clear_input()
		c.steer = 0.0
		c.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(OFF + i * GAP + x, 0.45, 150))
		c.linear_velocity = -c.global_basis.z * v
		c.angular_velocity = Vector3.ZERO
	await _run(0.5, func(c: Car, _i: int, _t: float) -> void: c.slot.gas = 1.0 if c.speed < v else 0.0)


## Kör alla bilar t sekunder; f styr och mäter.
func _run(sec: float, f: Callable) -> void:
	for k in int(sec * 60.0):
		for i in cars.size():
			f.call(cars[i], i, k / 60.0)
		await get_tree().physics_frame


func _slip(c: Car) -> float:
	var v := c.linear_velocity
	return rad_to_deg(atan2(v.dot(c.global_basis.x), maxf(v.dot(-c.global_basis.z), 0.1)))


func _launch() -> void:
	await _put(0.0)
	var t50 := {}
	await _run(9.0, func(c: Car, i: int, t: float) -> void:
		c.slot.gas = 1.0
		if c.speed > 50.0 / 3.6 and not t50.has(i):
			t50[i] = t)
	for i in cars.size():
		_note(i, "gas: 0-50 på %.2f s, %.0f km/h efter 9 s" % [t50.get(i, 99.0), cars[i].speed * 3.6])


func _step() -> void:
	for kmh in [35.0, 65.0]:
		await _put(kmh / 3.6)
		var yaw := {}
		for i in cars.size():
			yaw[i] = []
		var on := func(c: Car, i: int, _t: float) -> void:
			c.slot.gas = 1.0 if c.speed < kmh / 3.6 else 0.0
			c.slot.steer = -1.0
			yaw[i].append(c.angular_velocity.y)
		await _run(1.5, on)
		var slip := cars.map(_slip)
		var h0 := cars.map(func(c: Car) -> Vector3: return c.linear_velocity)
		await _run(0.25, on)
		var bend := []
		for i in cars.size():
			bend.append(absf(h0[i].signed_angle_to(cars[i].linear_velocity, Vector3.UP)) * 4.0)
		var v := cars.map(func(c: Car) -> float: return c.linear_velocity.length())
		var off := {}
		var full := cars.map(func(c: Car) -> float: return c.angular_velocity.y)
		await _run(1.0, func(c: Car, i: int, t: float) -> void:
			c.slot.steer = 0.0
			if absf(c.angular_velocity.y) < 0.1 * absf(full[i]) and not off.has(i):
				off[i] = t)
		for i in cars.size():
			var up := -1.0
			var top: float = yaw[i].max()
			for k in yaw[i].size():
				if up < 0.0 and yaw[i][k] > 0.8 * yaw[i][30]:
					up = k / 60.0
			_need(i, up < 0.25 and off.get(i, 9.9) < 0.3, "trög ratt i %d km/h (%.2f / %.2f s)" % [kmh, up, off.get(i, 9.9)])
			_need(i, absf(slip[i]) < 8.0, "glider i vanlig kurva, %.0f grader" % slip[i])
			_note(i, "ratt %d km/h: svar %.2f s, släpp %.2f s, gir %.2f rad/s (topp %.2f), färden böjs %.2f g, sladd %.0f°, fart %.0f" % [kmh, up, off.get(i, 9.9), full[i], top, bend[i] * v[i] / 9.81, slip[i], v[i] * 3.6])


func _tap() -> void:
	await _put(60.0 / 3.6)
	await _run(1.1, func(c: Car, _i: int, t: float) -> void:
		c.slot.gas = 1.0
		c.slot.steer = -1.0 if t < 0.1 else 0.0)
	for i in cars.size():
		_note(i, "knapptryck 0,1 s i 60: %.1f° kursändring" % rad_to_deg(cars[i].global_rotation.y))


func _slide(hand: float, hold: float, name_: String) -> void:
	await _put(60.0 / 3.6)
	var top := {}
	var back := {}
	var was := cars.map(func(c: Car) -> float: return c.linear_velocity.length())
	var mid := {}
	await _run(hand + hold + 2.0, func(c: Car, i: int, t: float) -> void:
		c.slot.steer = -1.0 if t < hand + hold else 0.0
		c.slot.handbrake = t < hand
		c.slot.gas = 1.0
		var a := absf(_slip(c))
		top[i] = maxf(top.get(i, 0.0), a)
		if absf(t - hand - hold) < 0.01:
			mid[i] = [a, c.linear_velocity.length(), c.global_rotation.y]
		if t > hand + hold and a < 4.0 and not back.has(i):
			back[i] = t - hand - hold)
	for i in cars.size():
		_need(i, top[i] > 25.0 and top[i] < 55.0 and back.get(i, 9.9) < 0.8, "%s blev %.0f grader, rak efter %.2f s" % [name_, top[i], back.get(i, 9.9)])
		_need(i, mid[i][1] > was[i] * 0.65, "%s åt upp farten" % name_)
		_note(i, "%s: mest %.0f°, %.0f° vid släpp, %.0f%% fart kvar, vred %.0f°, rak igen efter %.2f s, upp %.1f" % [name_, top[i], mid[i][0], mid[i][1] / was[i] * 100.0, rad_to_deg(mid[i][2]), back.get(i, 9.9), cars[i].global_basis.y.y])


## Banans första hörn i 70 km/h med gasen i botten hela vägen och på/av-ratt som på tangentbord.
func _corner(hand: bool) -> void:
	var t := cars[0].track
	for c in cars:
		c.collision_mask = 1
		c.slot.clear_input()
		c.steer = 0.0
		c.place(40.0, 3.0)
		c.global_position.y = 0.45
		c.linear_velocity = -c.global_basis.z * 70.0 / 3.6
	var wide := {}
	var tight := {}
	var out := {}
	await _run(7.0, func(c: Car, i: int, time: float) -> void:
		if out.has(i) or time < 0.05:
			return
		var aim := c.global_transform.affine_inverse() * t.point(c.track_s + 5.0 + c.speed * 0.45, -2.0)
		var a := atan2(aim.x, -aim.z)
		c.slot.gas = 1.0
		c.slot.steer = signf(a) if absf(a) > 0.07 else 0.0
		c.slot.handbrake = hand and c.track_s > 62.0 and c.track_s < 69.0
		if hand and c.track_s > 62.0 and c.track_s < 70.0:
			c.slot.steer = -1.0
		wide[i] = maxf(wide.get(i, -99.0), c.lateral)
		tight[i] = minf(tight.get(i, 99.0), c.lateral)
		if c.track_s > 110.0:
			out[i] = [time, c.linear_velocity.length() * 3.6])
	for i in cars.size():
		_need(i, out.has(i) and wide[i] < 8.6, "kom inte runt hörnet (%.1f m ut)" % wide[i])
		_note(i, "hörn i 70, full gas%s: %s, ytterst %.1f m, innerst %.1f m (vägg 9,8)" % [" + handbroms" if hand else "", "%.2f s, %.0f km/h ut" % out[i] if out.has(i) else "KOM INTE RUNT", wide[i], tight[i]])


func _stop() -> void:
	await _put(60.0 / 3.6)
	var from := cars.map(func(c: Car) -> Vector3: return c.global_position)
	var v0 := cars.map(func(c: Car) -> float: return c.speed)
	var at := {}
	await _run(3.0, func(c: Car, i: int, _t: float) -> void:
		c.slot.brake = 1.0 if c.speed > 1.0 and not at.has(i) else 0.0
		if c.speed <= 1.0 and not at.has(i):
			at[i] = c.global_position.distance_to(from[i]))
	for i in cars.size():
		_note(i, "broms från %.0f: %.1f m" % [v0[i] * 3.6, at.get(i, 99.0)])


func _scrape() -> void:
	for deg in [12.0, 30.0]:
		await _put(60.0 / 3.6, 56.0 - 20.0 * sin(deg_to_rad(deg)) - 2.0, -deg_to_rad(deg))
		var was := cars.map(func(c: Car) -> float: return c.linear_velocity.length())
		var n := cars.map(func(c: Car) -> int: return c.alive.size())
		var low := {}
		await _run(3.0, func(c: Car, i: int, _t: float) -> void:
			c.slot.gas = 1.0
			c.slot.steer = -0.5 if c.global_position.x > OFF + i * GAP + 56.5 else 0.0
			low[i] = minf(low.get(i, 99.0), c.linear_velocity.length()))
		for i in cars.size():
			_note(i, "vägg %d°: lägst %.0f%%, efter 3 s %.0f%% fart, kurs %.0f°, tappade %d" % [deg, low[i] / was[i] * 100.0, cars[i].linear_velocity.length() / was[i] * 100.0, rad_to_deg(cars[i].global_rotation.y), n[i] - cars[i].alive.size()])
