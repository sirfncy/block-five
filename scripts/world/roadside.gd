class_name Roadside
extends Node3D
## Det ENDA i miljön som går sönder: stolpar, skyltar, staket, soptunnor, koner.
## Ritas som MultiMesh och krockas med enkel avståndskoll, så 200 st kostar nästan inget.

signal smashed(k: int, vel: Vector3) ## till nätverket

signal lamp_down(p: Vector3)

## chance = hur ofta platsen används, turn = vridning (sakens framsida är +Z), free = slumpad vridning
const TYPES := {
	"stolpe": {"r": 0.2, "mass": 85.0, "every": 26.0, "lat": 7.4, "sides": [1.0, -1.0]},
	"skylt": {"r": 0.25, "mass": 22.0, "every": 41.0, "lat": 7.2, "sides": [1.0], "turn": 0.25},
	"staket": {"r": 0.95, "mass": 30.0, "every": 2.05, "lat": 6.95, "sides": [1.0, -1.0]},
	"tunna": {"r": 0.38, "mass": 18.0, "every": 19.0, "lat": 7.9, "sides": [1.0, -1.0], "mesh": "bin", "turn": -PI / 2},
	"kon": {"r": 0.22, "mass": 3.0, "every": 13.0, "lat": 5.9, "sides": [1.0, -1.0], "chance": 0.75},
	"fat": {"r": 0.32, "mass": 26.0, "every": 29.0, "lat": 9.25, "sides": [1.0, -1.0], "chance": 0.6, "mesh": "barrel_a", "free": true},
	"sopor": {"r": 0.3, "mass": 6.0, "every": 4.6, "lat": 9.3, "sides": [1.0, -1.0], "chance": 0.4, "mesh": "trashbag", "free": true},
	"kartong": {"r": 0.28, "mass": 2.0, "every": 7.7, "lat": 9.0, "sides": [1.0, -1.0], "chance": 0.35, "mesh": "cardboard", "free": true},
	"elskap": {"r": 0.32, "mass": 55.0, "every": 57.0, "lat": 9.45, "sides": [1.0, -1.0], "mesh": "utility_box", "turn": -PI / 2},
	"post": {"r": 0.2, "mass": 60.0, "every": 67.0, "lat": 7.35, "sides": [1.0, -1.0], "mesh": "hydrant", "turn": -PI / 2},
}
const BUCKET := 8.0
const CHUNK := 40.0 ## ritas i bitar, så att bara det som syns kostar

var track: TrackPath
var fx: Fx
var broken := 0
var _items: Array[Dictionary] = []
var _buckets := {}
var _mm := {}
var _post: Mesh
var _shade: MultiMesh ## markskuggor, samma ordning som _items


## Var gatlyktorna på ytterkanten står (s-läge).
## x = läge längs banan, y = sida. Båda sidor, varannan gång, så att få lampor ändå sprids jämnt.
static func lamp_posts(t: TrackPath) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var late: Array[Vector2] = []
	var k := 0
	var s := 9.0
	while s < t.length - 5.0:
		for side in ([1.0, -1.0] if k % 2 == 0 else [-1.0, 1.0]):
			if not Street.blocked(t, s, side):
				(out if side == (1.0 if k % 2 == 0 else -1.0) else late).append(Vector2(s, side))
		k += 1
		s += TYPES.stolpe.every
	return out + late


func setup(t: TrackPath, fx_: Fx) -> void:
	track = t
	fx = fx_
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	for type in TYPES:
		var d: Dictionary = TYPES[type]
		var parts := {} # bit -> transformer
		for side in d.sides:
			var s: float = 9.0 + (4.0 if side < 0 else 0.0)
			while s < track.length - 5.0:
				var jitter := rng.randf_range(-1.0, 1.0)
				var ok := true
				if type == "staket": # staket i sektioner längs rakorna, luckor i hörnen
					ok = not track.is_corner(s) and int(s / 16.0) % 3 == (0 if side > 0 else 1)
					jitter = 0.0
				elif type == "stolpe":
					jitter = 0.0
				elif d.has("chance"):
					ok = rng.randf() < d.chance
				if d.lat > 8.5 and track.is_corner(s) and side > 0:
					ok = false # där står betonghindren
				if ok and not Street.blocked(track, s, side):
					var ss := s + jitter * 0.8
					var p := track.point(ss, side * d.lat)
					var b := track.basis_at(ss)
					if side < 0:
						b = b.rotated(Vector3.UP, PI)
					b = b.rotated(Vector3.UP, rng.randf() * TAU if d.has("free") else float(d.get("turn", 0.0)))
					_buckets.get_or_add(int(ss / BUCKET), []).append(_items.size())
					var bit: Array = parts.get_or_add(int(ss / CHUNK), [])
					_items.append({"type": type, "pos": p, "alive": true, "b": b, "k": bit.size(), "bit": int(ss / CHUNK)})
					bit.append(Transform3D(b, p))
				s += d.every
		var mesh := _mesh_for(type)
		for bit in parts:
			var xf: Array = parts[bit]
			var mi := MultiMeshInstance3D.new()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = xf.size()
			for i in xf.size():
				mm.set_instance_transform(i, xf[i])
			mi.multimesh = mm
			mi.layers = 2 if type == "stolpe" else 3 # 2 = syns i speglingarna. Bara 2: skymmer inte sin egen lampa
			if d.mass < 10.0:
				mi.visibility_range_end = 90.0
			add_child(mi)
			_mm["%s%d" % [type, bit]] = mm
	_shadows()


func _shadows() -> void:
	_shade = Contact.multi(_items.size(), self)
	for i in _items.size():
		var it := _items[i]
		var r: float = TYPES[it.type].r
		var size := Vector2.ONE * r * 3.4 if it.type != "staket" else Vector2(0.5, 2.4)
		_shade.set_instance_transform(i, Contact.under(it.b, it.pos, size))
		_shade.set_instance_custom_data(i, Color(0.4 if it.type == "staket" else 0.72, 0.0, 0.0, 0.0))


func _mesh_for(type: String) -> Mesh:
	if TYPES[type].has("mesh"):
		return Props.mesh(TYPES[type].mesh)
	var a: ArrayMesh = Street.model(type).duplicate() # behåller förenklingarna för avstånd
	a.surface_set_material(0, Street.paint({"stolpe": Color("27332f"), "skylt": Color("e8b410"), "staket": Color("2b3134"), "kon": Color("ff4a12")}[type]))
	if type == "stolpe": # glaset under armaturen
		a.shadow_mesh = null # den har bara en yta
		var t := SurfaceTool.new()
		t.append_from(CarVisual.box(0.5, 0.03, 0.2), 0, Transform3D(Basis(), Vector3(-1.5, 5.965, 0)))
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("ffc98a")
		m.emission_enabled = true
		m.emission = Color("ffb066")
		m.emission_energy_multiplier = 7.0
		t.set_material(m)
		t.commit(a)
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
	_shade.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
	broken += 1
	var mm: MultiMesh = _mm["%s%d" % [it.type, it.bit]]
	var xf := mm.get_instance_transform(it.k)
	mm.set_instance_transform(it.k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
	var out := v * 0.8 + Vector3(randf_range(-2, 2), randf_range(2, 5), randf_range(-2, 2))
	var mesh := mm.mesh
	match it.type:
		"stolpe":
			mesh = _dead_post(mesh)
			fx.debris_mesh(xf, mesh, v * 0.4 + Vector3.UP * 1.5, 0.12)
			fx.glass(xf.translated_local(Vector3(-1.4, 5.6, 0)).origin, v * 0.3, 18)
			lamp_down.emit(xf.translated_local(Vector3(-1.45, 0, 0)).origin)
			Sfx.play("glass", 0.8)
			Sfx.play("metal", 1.0, 0.6)
			return
		"skylt", "staket", "tunna":
			Sfx.play("metal", 0.7, 1.3)
		"fat", "elskap", "post":
			Sfx.play("metal", 0.9, 0.8)
		_:
			Sfx.play("thud", 0.4, 1.6)
	fx.debris_mesh(xf, mesh, out, 1.0 if TYPES[it.type].mass < 25.0 else 0.5)


## Samma stolpe men med släckt lampa.
func _dead_post(src: Mesh) -> Mesh:
	if _post == null:
		var a := ArrayMesh.new()
		a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(0))
		a.surface_set_material(0, src.surface_get_material(0))
		_post = a
	return _post


func alive_count() -> int:
	return _items.filter(func(i): return i.alive).size()
