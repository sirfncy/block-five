class_name BotDriver
extends RefCounted
## Enkel förare för BOT-platser och för prestandatestet med fyra vyer.

var car: Car
var skill := 1.0
var hazards: Hazards
var _base := 0.0
var _stuck := 0.0
var _back := 0.0


func _init(c: Car, h: Hazards = null) -> void:
	car = c
	hazards = h
	skill = randf_range(0.9, 1.04)
	_base = randf_range(-2.4, 2.4)


func think(dt: float, front: FrontZombies) -> void:
	var s := car.slot
	var t := car.track
	s.handbrake = false
	if car.out or not car.controls_on:
		s.clear_input()
		return
	if _back > 0.0:
		_back -= dt
		s.gas = 0.0
		s.brake = 1.0
		s.steer = -signf(_aim(8.0, 0.0))
		return
	_stuck = _stuck + dt if absf(car.speed) < 1.2 else 0.0
	if _stuck > 1.2:
		_stuck = 0.0
		_back = 1.1
		return
	var v := maxf(car.speed, 1.0)
	var lat := _base
	var soon := t.is_corner(car.track_s + v * 0.9)
	if t.is_corner(car.track_s):
		lat = -2.6
	elif soon:
		lat = 2.4
	if car.stats.ram_avg() < 0.5: # klen front: försök väja
		for z in front._z:
			if z.st == FrontZombies.WALK:
				var ds := t.delta(z.s, car.track_s)
				if ds > 2.0 and ds < v * 1.3:
					var zl := t.project(z.p).y
					if absf(zl - lat) < 1.8:
						lat = clampf(zl + (2.4 if lat >= zl else -2.4), -5.0, 5.0)
	if hazards:
		lat = hazards.steer_clear(car.track_s, lat, v)
	s.steer = clampf(_aim(5.0 + v * 0.5, lat) * 2.6, -1.0, 1.0)
	var vc := sqrt(maxf(car.stats.mu, 0.3) * 9.81 * (TrackPath.RADIUS + 5.0)) * 0.93 * skill
	var need := 0.0
	var look := v * v / (2.0 * car.stats.mu * 9.81 * 0.75) + 3.0
	if t.is_corner(car.track_s + look) or t.is_corner(car.track_s):
		need = vc
	s.gas = 1.0
	s.brake = 0.0
	if need > 0.0 and v > need:
		s.gas = 0.0
		s.brake = clampf((v - need) * 0.35, 0.0, 1.0)


func _aim(ahead: float, lat: float) -> float:
	var target := car.track.point(car.track_s + ahead, lat)
	var l := car.global_transform.affine_inverse() * target
	return atan2(l.x, -l.z)
