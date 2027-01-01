class_name RaceNet
extends Node
## Kopplar ihop samma lopp på flera datorer. Tillstånd skickas 30 ggr/s och får tappas,
## händelser (krossad, tappad del, träffad zombie) skickas säkert.

const CAR_BYTES := 53
const Z_BYTES := 9
const NO_ZOMBIES := 255

var race: Race
var stamp := 0 ## när senaste paketet från värden kom (ms)
var snaps := 0
var _seq := 0
var _last := {} ## peer -> senaste sekvensnummer
var _tick := 0


func setup(r: Race) -> void:
	race = r
	Net.race = self
	for c in r.cars:
		c.puppet = not c.slot.local()
		_wire(c)
	r.front.launched.connect(func(id: int, gen: int, z: Dictionary, v: Vector3): Net.send_event("zfly", [id, gen, z.p, z.v, z.w, z.gore, v]))
	r.front.vanished.connect(func(id: int, gen: int): Net.send_event("zgone", [id, gen]))
	r.hazards.hit.connect(func(k: int, v: Vector3): Net.send_event("boom", [k, v]))
	r.road.smashed.connect(func(k: int, v: Vector3): Net.send_event("smash", [k, v]))


func _wire(c: Car) -> void:
	var i := c.slot.index
	c.dropped.connect(func(lost: Array, v: Vector3): if not c.puppet: Net.send_event("part", [i, lost, v]))
	c.crushed.connect(func(): if not c.puppet: Net.send_event("crush", [i]))


func _exit_tree() -> void:
	if Net.race == self:
		Net.race = null


## Värden har sagt kör: nedräkningen börjar, minus tiden signalen var på väg.
func begin(delay: float) -> void:
	race.waiting = false
	race.time += delay


## En bot tar över när en spelares dator försvann.
func adopt(s: PlayerSlot) -> void:
	for c in race.cars:
		if c.slot == s:
			c.puppet = false
			c.gravity_scale = 1.0
			if not c.out:
				c.controls_on = race.time >= 0.0 and not c.done()
			race.bots.append(BotDriver.new(c, race.hazards))


func step() -> void:
	_tick += 1
	if _tick % 2 == 1:
		return
	_seq += 1
	var b := StreamPeerBuffer.new()
	b.put_u32(_seq)
	b.put_float(race.time)
	var host := Net.is_host()
	if host:
		b.put_float(race.swarm.front_s)
		b.put_float(race.swarm.speed)
	var list := race.cars.filter(func(c): return host or not c.puppet)
	b.put_u8(list.size())
	for c in list:
		_put_car(b, c)
	if host:
		if _tick % 4 == 0:
			var zs := race.front.walkers()
			b.put_u8(mini(zs.size(), 100))
			for id in zs.slice(0, 100):
				var z: Dictionary = race.front._z[id]
				b.put_u8(id)
				b.put_u8(z.gen)
				b.put_u8(int(z.big))
				b.put_16(int(z.p.x * 100.0))
				b.put_16(int(z.p.z * 100.0))
				b.put_16(int(wrapf(z.yaw, -PI, PI) * 10000.0))
		else:
			b.put_u8(NO_ZOMBIES)
	Net.send_state(b.data_array)


func _put_car(b: StreamPeerBuffer, c: Car) -> void:
	b.put_u8(c.slot.index)
	b.put_u8(int(c.slot.handbrake) | int(c.lamp_count() > 0) << 1)
	var p := c.global_position if not c.puppet else c.net_p
	var q := c.global_basis.get_rotation_quaternion() if not c.puppet else c.net_q
	var v := c.linear_velocity if not c.puppet else c.net_v
	var w := c.angular_velocity if not c.puppet else c.net_w
	for k in 3:
		b.put_float(p[k])
	for k in [q.x, q.y, q.z, q.w]:
		b.put_16(int(k * 32000.0))
	for k in 3:
		b.put_16(int(clampf(v[k], -100, 100) * 300.0))
	for k in 3:
		b.put_16(int(clampf(w[k], -30, 30) * 1000.0))
	b.put_8(int(c.steer * 100.0))
	b.put_u8(int(clampf(c.slot.gas, 0, 1) * 200.0))
	b.put_float(c.progress)
	b.put_float(c.finish_time)
	b.put_u8(int(c.blood_amount * 255.0))
	b.put_u8(c.latched)
	b.put_u16(mini(c.zombies_hit, 65535))
	b.put_float(c.radiator)
	b.put_u8(int(c.caught * 255.0))


## data = opålitlig: längd, index, ägare och tal kontrolleras.
func receive(data: PackedByteArray, from: int) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var host := Net.is_host()
	if data.size() < (9 if host else 18):
		return
	var seq := b.get_u32()
	if seq <= _last.get(from, 0):
		return # gammalt paket
	_last[from] = seq
	var t := b.get_float()
	var delay := Net.rtt(from) * 0.0005
	if not host:
		var fs := b.get_float()
		var sp := b.get_float()
		if is_finite(fs) and is_finite(sp) and is_finite(t) and not race.waiting:
			stamp = Time.get_ticks_msec()
			snaps += 1
			race.swarm.net_target(fs + sp * delay, sp)
			var off := t + delay - race.time
			race.time += off if absf(off) > 0.5 else off * 0.08
	var n := b.get_u8()
	if n > 4 or b.get_available_bytes() < n * CAR_BYTES:
		return
	for i in n:
		_get_car(b, from, delay)
	if not host and b.get_available_bytes() > 0:
		var nz := b.get_u8()
		if nz != NO_ZOMBIES and b.get_available_bytes() >= nz * Z_BYTES:
			var seen := {}
			for i in nz:
				var id := b.get_u8()
				var gen := b.get_u8()
				var big := b.get_u8() == 1
				var x := b.get_16() * 0.01
				var zz := b.get_16() * 0.01
				seen[id] = true
				race.front.net_walker(id, gen, big, Vector3(x, 0, zz), b.get_16() * 0.0001)
			race.front.net_seen(seen)


func _get_car(b: StreamPeerBuffer, from: int, delay: float) -> void:
	var i := b.get_u8()
	b.get_u8()
	var p := Vector3(b.get_float(), b.get_float(), b.get_float())
	var q := Quaternion(b.get_16(), b.get_16(), b.get_16(), b.get_16())
	var v := Vector3(b.get_16(), b.get_16(), b.get_16()) / 300.0
	var w := Vector3(b.get_16(), b.get_16(), b.get_16()) / 1000.0
	var st := b.get_8() * 0.01
	var gas := b.get_u8() / 200.0
	var prog := b.get_float()
	var fin := b.get_float()
	var blood := b.get_u8() / 255.0
	var latched := b.get_u8()
	var hits := b.get_u16()
	var rad := b.get_float()
	var caught := b.get_u8() / 255.0
	var c := car(i)
	if c == null or not c.puppet or (Net.is_host() and c.slot.peer != from):
		return
	if not (p.is_finite() and is_finite(prog) and is_finite(fin) and is_finite(rad)) or q.length_squared() < 1.0 or p.length() > 500.0:
		return
	c.net_pose(p, q.normalized(), v, w, clampf(st, -1, 1), delay)
	c.slot.gas = clampf(gas, 0, 1)
	c.net_progress = prog
	if fin >= 0.0 and c.finish_time < 0.0:
		c.finish_time = fin
	if absf(blood - c.blood_amount) > 0.02:
		c.blood_amount = blood
		c.visual.blood(blood)
	c.latched = latched
	c.zombies_hit = hits
	c.radiator = clampf(rad, 0, 100)
	c.caught = caught


func car(i: int) -> Car:
	for c in race.cars:
		if c.slot.index == i:
			return c
	return null


## true = giltig, värden skickar vidare till övriga.
func event(kind: String, d: Array, from: int) -> bool:
	var need := {"part": 3, "crush": 1, "zfly": 7, "zgone": 2, "smash": 2, "boom": 2}
	if not need.has(kind) or d.size() != need[kind]:
		return false
	if kind in ["part", "crush"]:
		var c := car(int(Net._n(d[0], 0, 3)))
		if c == null or not c.puppet or (Net.is_host() and c.slot.peer != from):
			return false
		if kind == "crush":
			c.crush()
			if Net.is_host():
				race.pile_on(c)
			return true
		if not d[1] is Array or not _vec(d[2]):
			return false
		var lost: Array = d[1].filter(func(k): return k is int and k > 0 and c.alive.has(k))
		if lost.is_empty():
			return false
		c.drop(lost, d[2])
		return true
	if not d[0] is int:
		return false
	match kind:
		"boom":
			return _vec(d[1]) and race.hazards.net_hit(d[0], d[1])
		"zfly":
			if not (d[1] is int and _vec(d[2]) and _vec(d[3]) and _vec(d[4]) and _vec(d[6])):
				return false
			return race.front.net_launch(d[0], d[1], d[2], d[3], d[4], Net._n(d[5], 0, 1), d[6])
		"zgone":
			return d[1] is int and race.front.net_gone(d[0], d[1])
		"smash":
			return _vec(d[1]) and race.road.net_smash(d[0], d[1])
	return false


static func _vec(v: Variant) -> bool:
	return v is Vector3 and v.is_finite() and v.length() < 1000.0
