class_name Car
extends RigidBody3D
## Lådbilen: egen raycast-fjädring och däckmodell på en RigidBody, så att vilket
## bygge som helst (3, 4 eller 8 hjul, snett lastat) går att köra.

signal bumped(strength: float) ## 0..1, till skärmskak och telefonernas kantblink
signal part_lost(part_name: String)
signal crushed
signal landed(air: float) ## sekunder i luften
signal dropped(lost: Array, vel: Vector3) ## index i all_parts(), till nätverket

const HUB_UP := 0.35
const TRAVEL := 0.12
const SAG := 0.06
const GEARS: Array[float] = [8.5, 14.5, 21.0, 32.0] ## m/s där varje växel varvar ut

var slot: PlayerSlot
var build: Build
var stats: RigStats
var visual: CarVisual
var fx: Fx
var track: TrackPath

var alive: Array = []
var hp := {}
var radiator := 100.0
var speed := 0.0
var steer := 0.0
var grounded := 0
var progress := 0.0 ## meter sedan start, ökar över varven
var track_s := 0.0
var lateral := 0.0
var latched := 0 ## zombies som hänger i fronten
var stuck := 0.0 ## 0..1, full = överväldigad
var swarm_drag := 0.0 ## sätts av svärmen, 0..1
var caught := 0.0 ## 0..1, sätts av svärmen
var out := false
var controls_on := false
var finish_time := -1.0
var blood_amount := 0.0
var zombies_hit := 0

## Online: puppet = bilen körs på en annan dator, här följer den bara efter.
var puppet := false
var net_p := Vector3.ZERO
var net_q := Quaternion()
var net_v := Vector3.ZERO
var net_w := Vector3.ZERO
var net_progress := 0.0
var _net_t := 0.0
var _net_steer := 0.0
var _net_delay := 0.0

var _spin := {}
var _headlight: SpotLight3D
var views := 1 ## rutor på skärmen, sätts av loppet
var _beam: SpotLight3D ## lyser bara på vägen: där stryker strålkastaren för flackt för att synas
var _spray: Mist
var _sparks: Mist
var _smoke: Mist
var _tail_light: OmniLight3D
var _key: OmniLight3D ## himlens ljus på bilen själv, så att den syns mot den mörka vägen
var _fire := 0.0 ## lågorna ur avgasrören
var _was_gas := 0.0
var _v_was := Vector3.ZERO
var _acc := Vector3.ZERO ## utjämnad acceleration i bilens riktningar, g
var _bump_cd := 0.0
var _flip_t := 0.0
var _latch_t := 0.0
var _lat_g := 0.0
var _air := 0.0
var drift := 0.0 ## 0..1, sladden som föraren själv startat med handbromsen
var slip := 0.0 ## vinkeln mellan nosen och färden, + = nosen pekar till vänster om färden
var rpm := 0.25 ## motorns varvtal 0..1, följer växlarna
var scrub := 0.0 ## 0..1, framdäcken skrapar för att man svänger mer än greppet räcker
var _gear := 0
var _drift_on := false
var _drift_dir := 1.0 ## +1 = vänsterkurva
var _drift_t := 0.0
var _kick := 0.0 ## sekunder kvar av knuffen ut ur en lång sladd
var _tilt := Vector2.ZERO ## karossens lutning: x = nos, y = sida
var _sus := {} ## hjulens fjädringsläge innan karossens lutning räknats bort
var _tumble := 0.0 ## nyss sprängd: ingen hjälp i luften
var _drags := false ## kedjorna på taggsvansen släpar i marken
var top_seen := 0.0
var _shapes: Array[CollisionShape3D] = []


func setup(slot_: PlayerSlot, build_: Build, fx_: Fx, track_: TrackPath) -> void:
	slot = slot_
	build = build_
	fx = fx_
	track = track_
	collision_layer = 2
	collision_mask = 1 | 2
	contact_monitor = true
	max_contacts_reported = 6
	can_sleep = false
	angular_damp = 1.2
	linear_damp = 0.0
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	var pm := PhysicsMaterial.new()
	pm.friction = 0.12
	pm.bounce = 0.15
	physics_material_override = pm
	visual = CarVisual.new()
	add_child(visual)
	visual.setup(build, slot.color())
	visual.mat.set_shader_parameter("wet", 0.8)
	var a := build.all_parts()
	alive = range(a.size())
	for i in alive:
		hp[i] = Parts.DEFS[a[i].id].hp
		_spin[i] = 0.0
	_headlight = SpotLight3D.new()
	_headlight.position = Vector3(0, 0.75, -1.6)
	_headlight.rotation_degrees = Vector3(-7.5, 0, 0)
	_headlight.spot_range = 48.0
	_headlight.spot_attenuation = 0.65 # jämnare: bränner inte ut bilen framför
	_headlight.light_specular = 0.45
	_headlight.spot_angle = 34.0
	_headlight.light_color = Color("fff0cf")
	_headlight.shadow_blur = 1.4
	_headlight.shadow_bias = 0.06
	# bilen skymmer inte sina egna lyktor
	var own := 1 << (9 + slot.index)
	for m in visual.find_children("*", "GeometryInstance3D", true, false):
		m.layers = own
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_headlight.shadow_caster_mask = 0xFFFFF & ~own
	_beam = SpotLight3D.new()
	_beam.position = Vector3(0, 3.2, -1.0) # högt upp: bara vägen ser det
	_beam.rotation_degrees = Vector3(-17, 0, 0)
	_beam.spot_range = 42.0
	_beam.spot_attenuation = 0.8
	_beam.spot_angle = 27.0
	_beam.spot_angle_attenuation = 1.6
	_beam.light_color = Color("ffe9bd")
	_beam.light_specular = 0.25
	_beam.light_volumetric_fog_energy = 0.0
	_beam.light_cull_mask = BlockWorld.ROAD_LAYER
	add_child(_beam)
	_tail_light = OmniLight3D.new()
	_tail_light.light_specular = 0.06
	_tail_light.position = Vector3(0, 0.45, 1.75)
	_tail_light.omni_range = 5.5
	_tail_light.omni_attenuation = 1.3
	_tail_light.light_color = Color(1.0, 0.06, 0.03)
	add_child(_tail_light)
	_key = OmniLight3D.new()
	_key.position = Vector3(-1.5, 2.9, 2.6)
	_key.omni_range = 7.0
	_key.omni_attenuation = 0.8
	_key.light_color = Color("c8dcff")
	_key.light_energy = 1.7
	_key.light_size = 0.6
	_key.light_volumetric_fog_energy = 0.0
	_key.light_cull_mask = own
	add_child(_key)
	Quality.changed.connect(looks)
	Quality.trimmed.connect(looks)
	looks()
	add_child(_headlight)
	_refresh()


func looks() -> void:
	_headlight.shadow_enabled = Quality.p.headlight_shadows
	_headlight.light_volumetric_fog_energy = 1.8 if Quality.p.headlight_shadows else 1.0
	if Quality.p.mist and _spray == null:
		_spray = Mist.wheels()
		_spray.position = Vector3(0, 0.12, 1.1)
		add_child(_spray)
		_sparks = Mist.sparks()
		_sparks.position = Vector3(0, 0.03, 1.3)
		add_child(_sparks)
		_smoke = Mist.overheat()
		_smoke.position = Vector3(0, 0.75, 0.75)
		add_child(_smoke)
	_tail_light.visible = Quality.p.street_lights >= 16
	_key.visible = _tail_light.visible
	# kostar 3 FPS med fyra vyer på en Mac: där får den vanliga strålkastaren räcka
	_beam.visible = Quality.p.street_lights >= 16 or views < 2
	if _spray:
		for m in [_sparks, _smoke]:
			m.visible = Quality.p.mist
			m.emitting = Quality.p.mist
		_spray.visible = Quality.p.mist
		_spray.emitting = Quality.p.mist


## Karossen kränger i kurvan, niger på gas och dyker på broms. Hjulen står kvar på vägen.
func _lean(dt: float) -> void:
	var want := Vector2(clampf(-_acc.z, -1.0, 1.0) * 0.028, clampf(_acc.x, -1.3, 1.3) * 0.038)
	if grounded == 0 and not puppet or out:
		want = Vector2.ZERO
	_tilt = _tilt.lerp(want, 1.0 - exp(-dt * 8.0))
	visual.rotation = Vector3(_tilt.x, 0, _tilt.y)
	for w in stats.wheels:
		if _sus.has(w.i):
			visual.nodes[w.i].position.y = _sus[w.i] + w.pos.z * _tilt.x - w.pos.x * _tilt.y


## Växlarna: varvet stiger genom växeln och faller när nästa går i.
func _shift(gas: float, dt: float) -> void:
	var v := absf(speed)
	if _gear < GEARS.size() - 1 and v > GEARS[_gear] * 0.97:
		_gear += 1
	elif _gear > 0 and v < GEARS[_gear - 1] * 0.8:
		_gear -= 1
	var want := clampf(v / GEARS[_gear], 0.0, 1.0) * 0.78 + 0.1 * gas + 0.14
	if grounded == 0 and not puppet or drift > 0.3: # hjulen släpper: motorn rusar
		want += 0.16 * gas
	rpm = lerpf(rpm, minf(want, 1.15), 1.0 - exp(-dt * 11.0))


## Vattenröken följer farten, och bara när bilen har marken under sig.
func _process(dt: float) -> void:
	_alive(dt)
	if _spray and _spray.visible:
		_spray.amount_ratio = 0.0 if global_position.y > 1.2 else clampf((linear_velocity.length() - 3.0) / 16.0 * (0.6 + 0.4 * smoothstep(0.08, 0.4, absf(slip))), 0.0, 1.0)


## Föraren, bakljusen, lågorna, gnistorna och röken. Fungerar även för bilar från andra datorer,
## som bara berättar hur de rör sig.
func _alive(dt: float) -> void:
	if dt <= 0.0:
		return
	var v := linear_velocity
	var a := global_basis.inverse() * ((v - _v_was) / dt / RigStats.G).limit_length(3.0)
	_v_was = v
	_acc = _acc.lerp(a, 1.0 - exp(-dt * 6.0))
	var gas := slot.gas if controls_on and not puppet else clampf(-_acc.z * 3.0, 0.0, 1.0)
	var braking := slot.brake > 0.05 or slot.handbrake if controls_on and not puppet else _acc.z > 0.25
	if out:
		gas = 0.0
		braking = false
	visual.look = Vector3.ZERO
	if out or latched > 0 or caught > 0.15: # något har tag i bilen: titta dit
		visual.look = Vector3(0.6 * sin(Time.get_ticks_msec() * 0.002), 0.3, -3.0 if latched > 0 and caught < 0.15 else 4.0)
	visual.drive(steer, _acc.x, _acc.z, dt)
	_lean(dt)
	_shift(gas, dt)
	# släpper man gasen i fart smäller det i avgasröret
	if _was_gas > 0.6 and gas < 0.3 and absf(speed) > 7.0 and visual.pipes > 0 and _fire < 0.3:
		_fire = 1.0
		Sfx.play("backfire", 0.3 if visual.pipes > 2 else 0.2, 1.0 if visual.pipes > 4 else 1.3)
	_was_gas = gas if absf(gas - _was_gas) > 0.05 else _was_gas
	var idle := 0.0
	if visual.pipes > 2: # de stora motorerna eldar hela tiden på full gas
		idle = gas * (0.2 if visual.pipes > 4 else 0.1) * (0.6 + 0.8 * randf())
	_fire = maxf(_fire - dt * 5.0, idle)
	var glow := 0.0 if out else (1.0 if braking else 0.34)
	visual.lights(glow, _fire)
	_tail_light.light_energy = 0.35 * glow + 1.5 * (1.0 if braking else 0.0) * glow + 3.0 * _fire
	_tail_light.light_color = Color(1.0, 0.06, 0.03).lerp(Color(1.0, 0.45, 0.12), clampf(_fire * 1.6, 0.0, 1.0))
	if _sparks and _sparks.visible:
		var n := grounded if not puppet else 4
		var scrape := 0.0
		if n > 0 and global_position.y < 1.2:
			if stats.wheels.size() < build.wheel_count():
				scrape = 1.0
			elif _drags:
				scrape = 0.16
		_sparks.amount_ratio = scrape * clampf((absf(speed) - 4.0) / 12.0, 0.0, 1.0)
		_smoke.amount_ratio = clampf(1.0 - radiator / 50.0, 0.0, 1.0)


func _refresh() -> void:
	_drags = alive.any(func(i): return build.all_parts()[i].id == "rear_spikes")
	stats = RigStats.of(build, alive)
	mass = stats.mass
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = stats.com
	inertia = Vector3(1.4, 1.5, 0.9) * mass * 0.75
	for c in _shapes:
		c.queue_free()
	_shapes.clear()
	var a := build.all_parts()
	for i in alive:
		var wheel: bool = Parts.DEFS[a[i].id].kind == "wheel"
		var e := Parts.extents(a[i].id) * (0.8 if wheel else 0.98)
		if wheel:
			e.y = 0.22
		_shape(Parts.center(a[i].id, a[i].at) + Vector3(0, 0.06, 0), e)
	_shape(Vector3(0, 0.8, 0.12), Vector3(0.4, 0.75, 0.4))
	var lamps := lamp_count()
	_headlight.light_energy = 0.0 if lamps == 0 else (2.2 + 1.2 * lamps) * (0.25 if out else 1.0)
	_beam.light_energy = 80.0 * lamps * (0.15 if out else 1.0)


func _shape(pos: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	add_child(cs)
	_shapes.append(cs)


## 0..1: hur svårt det är att dra ut föraren ur det som är kvar av bilen.
func guard() -> float:
	return stats.guard if stats else 0.0


## Den bakdel som hörs, så länge den sitter kvar.
func motor() -> String:
	return build.mods.get("rear", "") if visual.pipes > 2 and alive.any(func(i): return Parts.DEFS[build.all_parts()[i].id].kind == "rear") else ""


func lamp_count() -> int:
	var a := build.all_parts()
	return alive.filter(func(i): return Parts.DEFS[a[i].id].kind == "lamp").size()


func place(s: float, lat: float) -> void:
	track_s = fposmod(s, track.length)
	progress = s
	global_transform = Transform3D(track.basis_at(s), track.point(s, lat) + Vector3(0, 0.6, 0))
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()


func kicked() -> bool:
	return _kick > 0.0


func lap() -> int:
	return clampi(int(floor(progress / track.length)) + 1, 1, Brand.LAPS)


func done() -> bool:
	return finish_time >= 0.0


func power_factor() -> float:
	return lerpf(0.35, 1.0, radiator / 100.0)


## Läge från nätet. delay = halva svarstiden i sekunder.
func net_pose(p: Vector3, q: Quaternion, v: Vector3, w: Vector3, st: float, delay: float) -> void:
	net_p = p
	net_q = q
	net_v = v
	net_w = w
	_net_steer = st
	_net_delay = delay
	_net_t = 0.0


## Dra kroppen mot där den andra datorns bil är just nu. Den är fortfarande en fysisk
## kropp, så att man kan krocka med den.
func _follow(dt: float) -> void:
	gravity_scale = 0.0
	_net_t += dt
	var age := minf(_net_t + _net_delay, 0.25)
	if net_p != Vector3.ZERO:
		var goal := net_p + net_v * age
		var turn := Quaternion(net_w.normalized(), net_w.length() * age) * net_q if net_w.length() > 0.01 else net_q
		var err := goal - global_position
		if err.length() > 6.0:
			global_transform = Transform3D(Basis(turn), goal)
			reset_physics_interpolation()
			err = Vector3.ZERO
		var dq := (turn * global_basis.get_rotation_quaternion().inverse()).normalized()
		if dq.w < 0.0:
			dq = -dq
		var ang := 2.0 * acos(clampf(dq.w, -1.0, 1.0))
		var ax := Vector3(dq.x, dq.y, dq.z)
		var moving := net_v if _net_t < 0.6 else Vector3.ZERO # tappad kontakt: stanna
		linear_velocity = moving + (err * 9.0).limit_length(25.0)
		angular_velocity = net_w + (ax.normalized() * ang * 9.0 if ang > 0.002 else Vector3.ZERO)
	var pr := track.project(global_position)
	track_s = pr.x
	lateral = pr.y
	progress = net_progress + maxf(0.0, net_v.dot(track.dir(pr.x))) * age
	speed = net_v.dot(-global_basis.z)
	steer = lerpf(steer, _net_steer, 0.3)
	_read_slip(net_v)
	var wheel_ang := steer * lerpf(0.58, 0.15, clampf(absf(speed) / 26.0, 0.0, 1.0))
	for w in stats.wheels:
		var node: Node3D = visual.nodes[w.i]
		var hub := to_global(Vector3(w.pos.x, HUB_UP, w.pos.z)).y
		_sus[w.i] = clampf(HUB_UP - hub + w.r, -TRAVEL + 0.02, TRAVEL + 0.1)
		_roll(w.i, w.r, speed, dt)
		if w.pos.z < stats.com.z:
			node.rotation.y = -wheel_ang


func _physics_process(dt: float) -> void:
	if puppet:
		_follow(dt)
		return
	var pr := track.project(global_position)
	progress += track.delta(pr.x, track_s)
	track_s = pr.x
	lateral = pr.y
	_bump_cd = maxf(0.0, _bump_cd - dt)
	if global_position.y < -4.0:
		var keep := progress
		place(track_s, 0.0)
		progress = keep
	_drive(dt)
	if not out:
		_flip_check(dt)
		_latch_update(dt)


func _drive(dt: float) -> void:
	var b := global_basis
	var fwd := -b.z
	var v := linear_velocity
	speed = v.dot(fwd)
	scrub = 0.0
	top_seen = maxf(top_seen, speed)
	var gas := 0.0
	var brake := 0.0
	var hand := false
	var want := 0.0
	if controls_on and not out:
		gas = slot.gas
		brake = slot.brake
		hand = slot.handbrake
		want = slot.steer
	# snabbt på, ännu snabbare av. Trögare i hög fart så att ett knapptryck räcker för att byta fil
	steer = move_toward(steer, want, dt * (9.0 if absf(want) < absf(steer) or want * steer < 0.0 else lerpf(7.5, 2.8, clampf(absf(speed) / 24.0, 0.0, 1.0))))
	_read_slip(v)
	_drift_step(dt, gas, hand, v)
	var ang := steer * lerpf(0.58, 0.15, clampf(absf(speed) / 26.0, 0.0, 1.0))
	var steer_fwd := fwd.rotated(b.y, -ang)
	var n := stats.wheels.size()
	grounded = 0
	var space := get_world_3d().direct_space_state
	var com_g := to_global(center_of_mass)
	var reverse := brake > 0.05 and speed < 1.0
	var drive := 0.0
	if reverse:
		drive = -brake * mass * 4.0 * clampf(1.0 + speed / 8.0, 0.0, 1.0)
	elif gas > 0.0:
		drive = gas * minf(stats.power * power_factor() * 0.85 / maxf(absf(speed), 2.5), mass * 8.0)
	var lat_sum := 0.0
	for w in stats.wheels:
		var i: int = w.i
		var reach: float = HUB_UP + w.r + TRAVEL
		var from := to_global(Vector3(w.pos.x, HUB_UP, w.pos.z))
		var q := PhysicsRayQueryParameters3D.create(from, from - b.y * reach, 1)
		var h := space.intersect_ray(q)
		var node: Node3D = visual.nodes[i]
		if h.is_empty() or h.normal.dot(b.y) < 0.4:
			_sus[i] = lerpf(_sus.get(i, 0.0), -TRAVEL + 0.02, 0.2)
			_roll(i, w.r, speed, dt)
			continue
		grounded += 1
		var dist := from.distance_to(h.position)
		var comp := reach - dist
		_sus[i] = lerpf(_sus.get(i, 0.0), HUB_UP - dist + w.r, 0.5)
		var rel: Vector3 = h.position - com_g
		var vp := v + angular_velocity.cross(rel)
		var share := mass / n
		var k := share * RigStats.G / SAG
		var load_ := maxf(0.0, comp * k - vp.dot(b.y) * 0.9 * sqrt(k * share))
		load_ = minf(load_, share * 60.0)
		apply_force(b.y * load_, h.position - global_position)
		var front: bool = w.pos.z < stats.com.z
		var wf: Vector3 = steer_fwd if front else fwd
		var ws := wf.cross(b.y)
		var grip: float = w.grip * (clampf(n / 4.0, 0.35, 1.08)) * (minf(load_, share * 14.0) + stats.down * speed * speed / n)
		if hand and not front:
			grip *= 0.5
		var fx_ := drive / n
		if brake > 0.05 and speed >= 1.0:
			fx_ = -brake * grip
		if hand and not front:
			fx_ = -signf(speed) * grip * minf(1.0, absf(speed))
		if gas < 0.05 and brake < 0.05 and not hand:
			fx_ -= clampf(speed, -1.0, 1.0) * share * 0.5
		fx_ = clampf(fx_, -grip, grip)
		var lat_max := sqrt(maxf(grip * grip - fx_ * fx_ * 0.6, grip * grip * 0.2))
		var fy := clampf(-vp.dot(ws) * share * 16.0, -lat_max, lat_max)
		lat_sum += absf(fy)
		var at: Vector3 = h.position + b.y * (w.r + 0.02) # nära tyngdpunkten = välter inte i varje kurva
		apply_force(wf * fx_ + ws * fy, at - global_position)
		_roll(i, w.r, vp.dot(wf), dt)
		if front:
			node.rotation.y = -ang
	_tumble = maxf(0.0, _tumble - dt)
	if grounded == 0 and global_position.y > 0.25:
		_air += dt
		if _tumble <= 0.0 and not out and b.y.y > 0.2: # håll hjulen nedåt i hoppet
			apply_torque((b.y.cross(Vector3.UP) * 9.0 - (angular_velocity - b.y * angular_velocity.dot(b.y)) * 3.0) * inertia.x)
	elif grounded >= 2:
		if _air > 0.3:
			bumped.emit(clampf(_air * 0.45, 0.15, 0.6))
			Sfx.play("thud", clampf(_air, 0.3, 1.0), 0.7)
			landed.emit(_air)
		_air = 0.0
	_lat_g = lat_sum / maxf(mass * RigStats.G, 1.0)
	var flat := Vector3(v.x, 0, v.z)
	apply_central_force(-flat * flat.length() * stats.drag - flat * mass * 0.012)
	if grounded > 0 and flat.length() > 0.5:
		apply_central_force(-flat.normalized() * mass * stats.roll)
	if grounded > 0:
		apply_central_force(-b.y * stats.down * speed * speed * 0.6)
		# nosen följer ratten, men aldrig snabbare än däcken orkar böja färden
		var bite := stats.mu * RigStats.G * (1.0 + stats.down * speed * speed / maxf(mass * RigStats.G, 1.0))
		var turn := bite / maxf(absf(speed), 3.0)
		var ask := -speed * tan(ang) / 1.9
		var want_yaw := clampf(ask, -turn * 1.06, turn * 1.06)
		# mer ratt än grepp: framdäcken skrapar av fart, så att man kommer runt även utan att bromsa
		scrub = clampf((absf(ask) / turn - 1.3) * 0.6, 0.0, 1.0) * (1.0 - drift)
		apply_central_force(-flat.normalized() * mass * bite * 0.62 * scrub)
		if speed > 4.0: # rätar upp sig själv när bakvagnen släpper
			want_yaw -= 3.5 * signf(slip) * maxf(absf(slip) - 0.07, 0.0)
		if drift > 0.0:
			var into := clampf(-steer * _drift_dir, -1.0, 1.0)
			var goal := _drift_dir * (0.4 + 0.2 * into + (0.12 if hand else 0.0))
			want_yaw = lerpf(want_yaw, _drift_dir * turn * (0.85 + 0.25 * into) + 4.5 * (goal - slip), drift)
			# sladden ska svänga minst lika bra som greppet, och inte äta upp farten
			var go := flat.normalized()
			var in_ := Vector3(go.z, 0, -go.x) * _drift_dir
			var side := absf(sin(slip))
			apply_central_force((in_ * (1.0 - cos(slip) + 0.14 * maxf(into, 0.0)) + go * side * 0.8 * gas) * bite * mass * drift * grounded / maxf(n, 1))
		apply_torque(b.y * (want_yaw - angular_velocity.dot(b.y)) * inertia.y * 9.0)
		if _kick > 0.0:
			_kick -= dt
			apply_central_force(fwd * mass * 5.0)
	# klängande kroppar och svärm bromsar
	var hold := latched * 170.0 * (1.0 - guard()) + swarm_drag * mass * 9.0
	if hold > 0.0 and flat.length() > 0.5:
		apply_central_force(-flat.normalized() * minf(hold, mass * flat.length() * 4.0))


func _read_slip(v: Vector3) -> void:
	var along := v.dot(-global_basis.z)
	slip = atan2(v.dot(global_basis.x), along) if along > 2.5 else 0.0


## Handbroms + ratt startar en sladd. Den håller så länge man gasar och svänger in i den,
## rätar upp sig när man släpper ratten och ger en knuff framåt om den var lång.
func _drift_step(dt: float, gas: float, hand: bool, v: Vector3) -> void:
	var fast := v.length()
	if not _drift_on:
		if hand and absf(steer) > 0.25 and speed > 7.0 and grounded >= 2:
			_drift_on = true
			_drift_dir = -signf(steer)
			_drift_t = 0.0
	else:
		_drift_t += dt
		var into := -steer * _drift_dir
		var lost := fast < 5.5 or grounded < 2 or absf(slip) > 1.25 or out
		if lost or (not hand and (into < 0.12 or gas < 0.2)):
			_drift_on = false
			if not lost and gas > 0.5 and _drift_t > 0.75:
				_kick = minf(_drift_t * 0.28, 0.5)
				_fire = 1.0
				Sfx.play("backfire", 0.45, 0.9)
	drift = move_toward(drift, 1.0 if _drift_on else 0.0, dt * (9.0 if _drift_on else 5.0))


func _roll(i: int, r: float, v: float, dt: float) -> void:
	if visual.wheel_nodes.has(i):
		(visual.wheel_nodes[i] as Node3D).rotate_x(-v / r * dt)


func lateral_g() -> float:
	return _lat_g


func _flip_check(dt: float) -> void:
	var up := global_basis.y.y
	if up < 0.35 and linear_velocity.length() < 5.0:
		_flip_t += dt
		if _flip_t > 1.6:
			_flip_t = 0.0
			var keep := progress
			var lat := clampf(lateral, -5.0, 5.0)
			place(track_s, lat)
			progress = keep
			impact(Vector3(0, 0.4, 0), 6.0)
	else:
		_flip_t = 0.0
	var trying := controls_on and (slot.gas > 0.3 or slot.brake > 0.3 or up < 0.35)
	if trying and linear_velocity.length() < 1.4:
		stuck = minf(1.0, stuck + dt / 6.0)
	else:
		stuck = maxf(0.0, stuck - dt * 0.6)


func _latch_update(dt: float) -> void:
	if latched <= 0:
		return
	# fart och ryck i ratten skakar loss dem
	_latch_t -= dt * (1.0 + absf(steer) * 1.5 + clampf(speed / 14.0, 0.0, 1.5))
	if _latch_t <= 0.0:
		latched -= 1
		_latch_t = 1.1


## Träff av zombie. x = sidled i bilens koordinater, closing = stängningsfart m/s.
## Fronten avgör allt. Returnerar "fling", "over" eller "latch".
func zombie_front_hit(x: float, closing: float, zmass: float) -> String:
	var col := clampi(int(floor(x / Parts.CELL + Parts.GRID.x * 0.5)), 0, Parts.GRID.x - 1)
	var f: Dictionary = stats.front[col]
	var fwd := -global_basis.z
	var loss: float = closing * zmass / (mass + zmass) * 2.1 * (1.0 - f.ram)
	apply_central_impulse(-fwd * minf(loss, maxf(speed, 0.0)) * mass)
	apply_torque_impulse(global_basis.y * -x * loss * mass * 0.12)
	var kj := 0.5 * zmass * closing * closing / 1000.0
	var through: float = 1.0 - f.absorb
	if f.i > 0:
		var soft := 0.3 if Parts.DEFS[build.all_parts()[f.i].id].kind == "wheel" else 1.0
		_hurt(f.i, kj * (2.0 + 5.0 * through) * soft)
	if col >= 1 and col <= 3:
		radiator = maxf(0.0, radiator - kj * through * 0.75 * (1.0 - stats.shield * 0.6))
	var a := build.all_parts()
	for i in alive.duplicate():
		if Parts.DEFS[a[i].id].kind == "lamp" and absi(a[i].at.x - col) <= 1:
			_hurt(i, kj * through * randf() * 1.6)
	var lift: float = f.lift * closing * 0.13 * (1.0 - 0.75 * minf(stats.nose_weight(), 1.0))
	if lift > 0.25:
		apply_impulse(Vector3.UP * lift * mass * 0.5, global_basis * Vector3(0, 0, -1.6))
	zombies_hit += 1
	blood_amount = minf(1.0, blood_amount + 0.05)
	visual.blood(blood_amount)
	bumped.emit(clampf(loss / 6.0 + 0.12, 0.0, 1.0))
	if (closing < 4.0 or randf() < f.snag * (1.0 - closing / 32.0) * (1.0 - guard() * 0.5)) and latched < 6:
		latched += 1
		_latch_t = maxf(_latch_t, 1.4)
		return "latch"
	return "over" if randf() < f.lift else "fling"


## Smäll mot vägg, bil eller stolpe. dv = fartändring i m/s.
func impact(local_at: Vector3, dv: float, sharp := 1.0) -> void:
	if dv < 2.0:
		return
	var a := build.all_parts()
	var best := -1
	var bd := 1e9
	for i in alive:
		if i == 0:
			continue
		var d := Parts.center(a[i].id, a[i].at).distance_squared_to(local_at)
		if d < bd:
			bd = d
			best = i
	var absorb: float = 0.1 if best < 0 else Parts.DEFS[a[best].id].get("absorb", 0.1)
	var dmg := (dv - 1.5) * (dv - 1.5) * 1.05 * sharp
	if best >= 0:
		_hurt(best, dmg * (1.0 - absorb * 0.75))
	if local_at.z < -0.6:
		radiator = maxf(0.0, radiator - dmg * (1.0 - absorb) * 0.16 * (1.0 - stats.shield * 0.6))
	bumped.emit(clampf(dv / 11.0, 0.1, 1.0))
	Sfx.play("metal", clampf(dv / 12.0, 0.15, 1.0), 0.8)
	if dv > 7.0:
		Sfx.play("thud", 0.9, 0.7)


## Sprängning. Bara den dator som kör bilen räknar.
func blast(at: Vector3, r: float) -> void:
	if puppet:
		return
	var d := global_position + Vector3.UP * 0.3 - at
	var k := 1.0 - d.length() / r
	if k <= 0.0:
		return
	var flat := Vector3(d.x, 0, d.z).normalized()
	_tumble = 1.3 * k
	apply_central_impulse((flat * 8.0 * k + Vector3.UP * 8.5 * k * k) * mass)
	apply_torque_impulse(Vector3.UP.cross(flat) * inertia.x * 4.5 * k * k)
	if out:
		return
	latched = 0 # de som hängde där gör det inte längre
	caught *= 1.0 - k
	var l := global_transform.affine_inverse() * (at - Vector3.UP * 0.2)
	impact(l, 12.0 * k - 1.0)
	radiator = maxf(0.0, radiator - 30.0 * k * k)
	var a := build.all_parts()
	var by_near := alive.filter(func(i): return i > 0)
	by_near.sort_custom(func(i: int, j: int) -> bool: return Parts.center(a[i].id, a[i].at).distance_squared_to(l) < Parts.center(a[j].id, a[j].at).distance_squared_to(l))
	for i in by_near.slice(0, 3):
		_hurt(i, 85.0 * k * k)


func _hurt(i: int, dmg: float) -> void:
	if i <= 0 or not alive.has(i):
		return
	hp[i] -= dmg
	if hp[i] <= 0.0:
		_detach(i)


func _detach(i: int) -> void:
	alive.erase(i)
	var keep := build.connected(alive)
	var lost: Array = [i]
	for j in alive.duplicate():
		if not keep.has(j):
			alive.erase(j)
			lost.append(j)
	drop(lost, linear_velocity)


## Delarna lossnar synligt. Körs även för bilar från andra datorer.
func drop(lost: Array, vel: Vector3) -> void:
	var a := build.all_parts()
	for j in lost:
		alive.erase(j)
		var n: Node3D = visual.nodes[j]
		var d: Dictionary = Parts.DEFS[a[j].id]
		fx.debris_part(n, Parts.extents(a[j].id), vel + Vector3(randf_range(-3, 3), randf_range(2, 6), randf_range(-3, 3)))
		n.visible = false
		if d.kind == "lamp":
			fx.glass(n.global_position, vel, 14)
			Sfx.play("glass", 0.7)
		part_lost.emit(d.name)
	Sfx.play("metal", 1.0, 0.6)
	_refresh()
	dropped.emit(lost, vel)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _bump_cd > 0.0 or out or puppet:
		return
	for c in state.get_contact_count():
		var dv := state.get_contact_impulse(c).length() / mass
		if dv < 2.0:
			continue
		var at := state.transform.affine_inverse() * state.get_contact_local_position(c)
		if at.y < 0.02 and absf(state.get_contact_local_normal(c).y) > 0.7:
			continue # landning på mage
		var other := state.get_contact_collider_object(c)
		var sharp := 1.0
		if other is Car:
			sharp = 1.3 + 1.4 * other.stats.ram_avg()
		_bump_cd = 0.18
		impact.call_deferred(at, dv, sharp)
		return


## Överväldigad: bilen vältes, vyn låses av PlayerView.
func crush() -> void:
	if out:
		return
	out = true
	controls_on = false
	latched = 0
	var side := 1.0 if randf() > 0.5 else -1.0
	angular_damp = 0.4
	apply_central_impulse(Vector3(0, 4.6, 0) * mass)
	apply_torque_impulse(global_basis.z * side * inertia.z * 5.5 + global_basis.x * inertia.x * 0.8)
	blood_amount = 1.0
	visual.blood(1.0)
	fx.glass(global_position + Vector3.UP * 0.8, linear_velocity, 40)
	fx.blood(global_position + Vector3.UP, linear_velocity * 0.4, 40)
	var a := build.all_parts()
	var loose := alive.filter(func(i): return i > 0 and Parts.DEFS[a[i].id].kind in ["wheel", "lamp", "front", "spoiler", "rear"])
	loose.shuffle()
	for i in loose.slice(0, 0 if puppet else 3):
		if alive.has(i):
			_detach(i)
	_refresh() # lyktorna tynar
	Sfx.play("crush", 1.4, 0.9)
	Sfx.play("glass", 1.0, 0.7)
	Sfx.play("zombie_attack", 1.0, 0.7)
	crushed.emit()
