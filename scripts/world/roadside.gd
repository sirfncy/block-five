class_name Roadside
extends Node3D
## Det ENDA i miljön som går sönder: stolpar, skyltar, staket, soptunnor, koner.
## Ritas som MultiMesh och krockas med enkel avståndskoll, så 200 st kostar nästan inget.

signal smashed(k: int, vel: Vector3) ## till nätverket

const TYPES := {
	"stolpe": {"r": 0.22, "mass": 85.0, "every": 26.0, "lat": 7.4, "sides": [1.0, -1.0]},
	"skylt": {"r": 0.25, "mass": 22.0, "every": 41.0, "lat": 7.2, "sides": [1.0]},
	"staket": {"r": 0.95, "mass": 30.0, "every": 2.05, "lat": 6.95, "sides": [1.0, -1.0]},
	"tunna": {"r": 0.38, "mass": 18.0, "every": 19.0, "lat": 7.9, "sides": [1.0, -1.0]},
	"kon": {"r": 0.25, "mass": 3.0, "every": 13.0, "lat": 5.9, "sides": [1.0, -1.0]},
}
const BUCKET := 8.0

var track: TrackPath
var fx: Fx
var broken := 0
var _items: Array[Dictionary] = []
var _buckets := {}
var _mm := {}


func setup(t: TrackPath, fx_: Fx) -> void:
	track = t
	fx = fx_
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	for type in TYPES:
		var d: Dictionary = TYPES[type]
		var xf: Array[Transform3D] = []
		for side in d.sides:
			var s: float = 9.0 + (4.0 if side < 0 else 0.0)
			while s < track.length - 5.0:
				var jitter := rng.randf_range(-1.0, 1.0)
				var ok := true
				if type == "staket": # staket i sektioner längs rakorna, luckor i hörnen
					ok = not track.is_corner(s) and int(s / 16.0) % 3 == (0 if side > 0 else 1)
					jitter = 0.0
				elif type == "kon":
					ok = rng.randf() < 0.75
				if ok:
					var ss := s + jitter * 0.8
					var p := track.point(ss, side * d.lat)
					var b := track.basis_at(ss)
					if side < 0:
						b = b.rotated(Vector3.UP, PI)
					_buckets.get_or_add(int(ss / BUCKET), []).append(_items.size())
					_items.append({"type": type, "pos": p, "alive": true, "k": xf.size()})
					xf.append(Transform3D(b, p))
				s += d.every
		var mi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mesh_for(type)
		mm.instance_count = xf.size()
		for i in xf.size():
			mm.set_instance_transform(i, xf[i])
		mi.multimesh = mm
		add_child(mi)
		_mm[type] = mm


func _part(st: ArrayMesh, mesh: PrimitiveMesh, xf: Transform3D, col: Color, glow := 0.0, surface := "") -> void:
	var t := SurfaceTool.new()
	t.append_from(mesh, 0, xf)
	var m := Mats.solid("green_metal_rust", col.lightened(0.35), 0.9, 0.45) if surface == "" else Mats.solid(surface, col, 0.9)
	if glow > 0.0:
		m = StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	t.set_material(m)
	t.commit(st)


func _mesh_for(type: String) -> ArrayMesh:
	var a := ArrayMesh.new()
	var at := func(x: float, y: float, z: float) -> Transform3D: return Transform3D(Basis(), Vector3(x, y, z))
	match type: # lokalt: -Z framåt, -X pekar in mot vägen
		"stolpe":
			_part(a, CarVisual.cyl(0.07, 0.11, 5.4, 8), at.call(0, 2.7, 0), Color("3c4046"))
			_part(a, CarVisual.box(1.5, 0.08, 0.1), at.call(-0.7, 5.4, 0), Color("3c4046"))
			_part(a, CarVisual.box(0.6, 0.08, 0.22), at.call(-1.3, 5.33, 0), Color("ffb873"), 3.5)
		"skylt":
			_part(a, CarVisual.cyl(0.035, 0.035, 2.4, 6), at.call(0, 1.2, 0), Color("878d94"))
			_part(a, CarVisual.box(0.62, 0.62, 0.04), Transform3D(Basis(Vector3(0, 0, 1), PI / 4), Vector3(0, 2.3, 0.03)), Color("e8c51f"))
			_part(a, CarVisual.box(0.12, 0.36, 0.05), at.call(0, 2.3, 0.04), Brand.ASPHALT)
		"staket":
			for y in [0.35, 0.95]:
				_part(a, CarVisual.box(0.05, 0.06, 2.0), at.call(0, y, 0), Color("7d838a"))
			for z in [-0.95, -0.32, 0.32, 0.95]:
				_part(a, CarVisual.box(0.05, 1.05, 0.05), at.call(0, 0.52, z), Color("7d838a"))
		"tunna":
			_part(a, CarVisual.cyl(0.33, 0.28, 0.95, 12), at.call(0, 0.48, 0), Color("2f4a3a"))
			_part(a, CarVisual.cyl(0.36, 0.36, 0.09, 12), at.call(0, 0.98, 0), Color("22352a"))
		"kon":
			_part(a, CarVisual.cyl(0.03, 0.17, 0.62, 10), at.call(0, 0.33, 0), Brand.SPRAY[0], 0.0, "plastered_wall_05")
			_part(a, CarVisual.box(0.42, 0.04, 0.42), at.call(0, 0.02, 0), Color("22252a"))
			_part(a, CarVisual.cyl(0.085, 0.115, 0.13, 10), at.call(0, 0.4, 0), Brand.CHALK, 0.0, "concrete_wall_008")
	return a


func check(car: Car) -> void:
	var v := car.linear_velocity
	if v.length() < 1.5:
		return
	var inv := car.global_transform.affine_inverse()
	var b := int(car.track_s / BUCKET)
	for bb in [b - 1, b, b + 1]:
		for k in _buckets.get(bb, []):
			var it: Dictionary = _items[k]
			if not it.alive:
				continue
			var l: Vector3 = inv * (it.pos + Vector3(0, 0.3, 0))
			var r: float = TYPES[it.type].r
			if absf(l.x) < 1.0 + r and l.z > -2.0 - r and l.z < 1.9 + r and absf(l.y) < 1.3:
				_smash(k, car, l)


func _smash(k: int, car: Car, l: Vector3) -> void:
	var it := _items[k]
	var m: float = TYPES[it.type].mass
	var v := car.linear_velocity
	_break(k, v)
	smashed.emit(k, v)
	var ram := car.stats.ram_avg()
	var loss: float = v.length() * m / (car.mass + m) * (1.0 - ram * 0.7)
	car.apply_central_impulse(-v.normalized() * loss * car.mass)
	if m > 15.0:
		car.impact(l, loss * 1.6 + v.length() * 0.12)


## Någon annan körde på den.
func net_smash(k: int, v: Vector3) -> bool:
	if k < 0 or k >= _items.size() or not _items[k].alive:
		return false
	_break(k, v)
	return true


func _break(k: int, v: Vector3) -> void:
	var it := _items[k]
	it.alive = false
	broken += 1
	var mm: MultiMesh = _mm[it.type]
	var xf := mm.get_instance_transform(it.k)
	mm.set_instance_transform(it.k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
	var out := v * 0.8 + Vector3(randf_range(-2, 2), randf_range(2, 5), randf_range(-2, 2))
	match it.type:
		"stolpe":
			fx.debris_box(xf.translated_local(Vector3(0, 2.8, 0)), Vector3(0.16, 5.2, 0.16), Color("3c4046"), v * 0.45 + Vector3.UP * 2.0)
			fx.debris_box(xf.translated_local(Vector3(-1.2, 5.3, 0)), Vector3(0.6, 0.1, 0.24), Color("ffb873"), v * 0.3)
			fx.glass(xf.origin + Vector3(0, 4.5, 0), v * 0.3, 16)
			Sfx.play("glass", 0.8)
			Sfx.play("metal", 1.0, 0.6)
		"skylt":
			fx.debris_box(xf.translated_local(Vector3(0, 2.2, 0)), Vector3(0.62, 0.62, 0.05), Color("e8c51f"), out)
			fx.debris_box(xf.translated_local(Vector3(0, 1.1, 0)), Vector3(0.07, 2.2, 0.07), Color("878d94"), v * 0.6)
			Sfx.play("metal", 0.8, 1.2)
		"staket":
			fx.debris_box(xf.translated_local(Vector3(0, 0.6, 0)), Vector3(0.06, 0.9, 1.9), Color("7d838a"), out)
			Sfx.play("metal", 0.6, 1.4)
		"tunna":
			fx.debris_box(xf.translated_local(Vector3(0, 0.55, 0)), Vector3(0.6, 0.9, 0.6), Color("2f4a3a"), out)
			fx.debris_box(xf.translated_local(Vector3(0, 1.0, 0)), Vector3(0.6, 0.06, 0.6), Color("22352a"), out * 1.2)
			Sfx.play("thud", 0.8)
		"kon":
			fx.debris_box(xf.translated_local(Vector3(0, 0.35, 0)), Vector3(0.22, 0.6, 0.22), Brand.SPRAY[0], out * 1.1)
			Sfx.play("thud", 0.35, 1.8)


func alive_count() -> int:
	return _items.filter(func(i): return i.alive).size()
