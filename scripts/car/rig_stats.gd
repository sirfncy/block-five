class_name RigStats
extends RefCounted
## Räknar ut hur bygget beter sig. Samma tal driver fysiken OCH siffrorna i garaget,
## så det du ser efter testkörningen är det du faktiskt kör med.

const G := 9.81
const BASE_POWER := 17000.0

var mass := 0.0
var com := Vector3.ZERO
var power := BASE_POWER
var drag := 0.7
var down := 0.0
var mu := 0.0
var roll := 0.0 ## rullmotstånd, m/s²
var guard := 0.0 ## 0..1, hur svårt zombierna har att gripa tag
var shield := 0.0 ## skydd för motorn
var wheel_hp := 0.0
var wheels: Array[Dictionary] = [] ## {i, pos, r, grip}
## En post per rutkolumn (x) sett framifrån: vilken del träffar zombien?
var front: Array[Dictionary] = []


static func of(build: Build, alive: Array = []) -> RigStats:
	var s := RigStats.new()
	var a := build.all_parts()
	if alive.is_empty():
		alive = range(a.size())
	var axles := {}
	for i in alive:
		if Parts.DEFS[a[i].id].kind == "axle":
			for n in Build.N6:
				axles[a[i].at + n] = true
	var faces := {}
	var moment := Vector3.ZERO
	var low := 0.0
	for i in alive:
		var id: String = a[i].id
		var d: Dictionary = Parts.DEFS[id]
		var c := Parts.center(id, a[i].at)
		s.mass += d.mass
		moment += c * d.mass
		s.power += d.get("power", 0.0)
		s.down += d.get("down", 0.0)
		s.drag += d.get("drag", 0.0)
		s.shield += d.get("shield", 0.0)
		s.guard = 1.0 - (1.0 - s.guard) * (1.0 - float(d.get("guard", 0.0)))
		low += d.get("low", 0.0)
		if d.kind == "wheel":
			var on_axle := false
			for cell in Parts.cells(id, a[i].at):
				on_axle = on_axle or axles.has(cell)
			s.wheels.append({"i": i, "pos": Vector3(c.x, 0.0, c.z), "r": d.r, "grip": d.grip * (1.15 if on_axle else 1.0)})
			s.roll += d.get("roll", 0.0)
			s.wheel_hp += d.hp
		for cell in Parts.cells(id, a[i].at):
			faces[Vector2i(cell.x, cell.y)] = true
	s.mass += 70.0 # föraren
	moment += Vector3(0, 0.6, 0.1) * 70.0
	s.com = moment / s.mass
	var heavy := clampf(pow(300.0 / s.mass, 0.22), 0.78, 1.08) # tunga bilar tappar väggrepp per kilo
	for w in s.wheels:
		w.grip *= heavy
	s.com.y = s.com.y * 0.35 - 0.05 - low # snäll tyngdpunkt, annars välter allt
	s.drag += faces.size() * 0.035
	for w in s.wheels:
		s.mu += w.grip
	if s.wheels:
		s.mu /= s.wheels.size()
		s.roll /= s.wheels.size()
		s.wheel_hp /= s.wheels.size()
		s.mu *= clampf(s.wheels.size() / 4.0, 0.35, 1.08)
	s._scan_front(a, alive)
	return s


func _scan_front(a: Array[Dictionary], alive: Array) -> void:
	for x in Parts.GRID.x:
		var best := -1
		var bz := 99
		for i in alive:
			for c in Parts.cells(a[i].id, a[i].at):
				if c.x == x and c.y <= 1 and c.z < bz:
					bz = c.z
					best = i
		var f := {"i": best, "ram": 0.0, "absorb": 0.0, "lift": 0.25, "snag": 0.5, "z": bz}
		if best >= 0:
			var d: Dictionary = Parts.DEFS[a[best].id]
			if d.kind == "front":
				f.merge({"ram": d.ram, "absorb": d.absorb, "lift": d.lift, "snag": d.snag}, true)
			elif d.kind == "weight":
				f.merge({"ram": 0.5, "absorb": 0.5, "snag": 0.2}, true)
			elif d.kind in ["beam", "axle"]:
				f.merge({"ram": 0.34, "absorb": 0.25, "snag": 0.4}, true)
			else:
				f.merge({"ram": 0.15, "absorb": 0.05}, true)
		front.append(f)


## Hur tungt nosen vilar på marken: 0 = nosen flyger, 1 = nosen är nedspikad.
func nose_weight() -> float:
	return clampf(0.5 - com.z * 0.8, 0.0, 1.0) * clampf(mass / 380.0, 0.4, 1.4)


func top_speed() -> float:
	if wheels.size() < 2:
		return 0.0
	var lo := 0.0
	var hi := 60.0
	for k in 24:
		var v := (lo + hi) * 0.5
		if power * 0.85 / maxf(v, 0.1) > drag * v * v + 0.025 * mass * G + roll * mass:
			lo = v
		else:
			hi = v
	return lo


func ram_avg() -> float:
	return (front[1].ram + front[2].ram + front[3].ram) / 3.0


func corner() -> float:
	return mu * (1.0 + down * 256.0 / (mass * G))


func tough() -> float:
	var a := 0.0
	for f in front.slice(1, 4):
		a += f.absorb
	return clampf(a / 3.0 * 0.4 + minf(mass / 700.0, 1.0) * 0.3 + minf(wheel_hp / 190.0, 1.0) * 0.15 + shield * 0.15, 0.0, 1.0)


## Andel av farten som är kvar efter en vuxen zombie i 60 km/h
func keep() -> float:
	return 1.0 - 75.0 / (mass + 75.0) * 2.1 * (1.0 - ram_avg())


## Acceleration i 30 km/h, m/s²
func accel() -> float:
	var v := 8.3
	return minf(minf(power * 0.85 / v, mass * 8.0), mu * mass * G) / mass - drag * v * v / mass - roll


## Sex egenskaper som går att jämföra mellan valen. Ett steg i TRAITS = full stapel.
const TRAITS := {"SPEED": 14.0, "ACCEL": 2.6, "GRIP": 0.32, "ARMOR": 0.2, "RAM": 0.16, "ESCAPE": 0.4}


func traits() -> Dictionary:
	return {"SPEED": top_speed() * 3.6, "ACCEL": accel(), "GRIP": corner(), "ARMOR": tough(), "RAM": keep(), "ESCAPE": guard}


## Vad betyder just det här valet? -1..1 per egenskap, jämfört med snittet av alternativen i samma val,
## räknat på den bil spelaren faktiskt byggt.
static func character(build: Build, slot: String) -> Dictionary:
	var mine := RigStats.of(build).traits()
	var mean := {}
	var b := Build.new()
	b.extra = build.extra
	for id in Parts.SLOTS[slot]:
		b.mods = build.mods.duplicate()
		b.choose(slot, id)
		var t := RigStats.of(b).traits()
		for k in t:
			mean[k] = mean.get(k, 0.0) + t[k] / Parts.SLOTS[slot].size()
	for k in mine:
		mine[k] = clampf((mine[k] - mean[k]) / TRAITS[k], -1.0, 1.0)
	return mine


## De fem stats som är dolda tills man testkört. value = text, bar = 0..1
func report() -> Dictionary:
	var top := top_speed()
	var brake := pow(60.0 / 3.6, 2) / (2.0 * maxf(mu, 0.05) * G * 0.95)
	return {
		"top": {"name": "TOP SPEED", "value": "%d km/h" % roundi(top * 3.6), "bar": clampf((top - 14.0) / 18.0, 0.03, 1.0)},
		"brake": {"name": "BRAKES 60-0", "value": "%.1f m" % brake, "bar": clampf(1.0 - (brake - 9.0) / 12.0, 0.03, 1.0)},
		"grip": {"name": "CORNERING", "value": "%.2f g" % corner(), "bar": clampf((corner() - 0.6) / 1.1, 0.03, 1.0)},
		"tough": {"name": "TOUGHNESS", "value": "%d %%" % roundi(tough() * 100), "bar": clampf(tough(), 0.03, 1.0)},
		"front": {"name": "FRONT BREAKTHROUGH", "value": "%d %% speed kept" % roundi(keep() * 100), "bar": clampf((keep() - 0.6) / 0.4, 0.03, 1.0)},
	}
