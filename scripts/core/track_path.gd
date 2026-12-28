class_name TrackPath
extends RefCounted
## Mittlinjen runt kvarteret: rektangel med rundade hörn. All logik (varv, svärm,
## zombies, staket) mäter i "s" = meter längs banan. Byt mått här, inget annat rivs.

const HALF_X := 85.0
const HALF_Z := 50.0
const RADIUS := 16.0
const ROAD_HALF := 6.5
const WALL := 9.8 ## avstånd mittlinje -> husfasad
const STEP := 1.0

var length := 0.0
var _segs: Array[Dictionary] = []
var _pos := PackedVector3Array()
var _dir := PackedVector3Array()
var _n := 0


func _init() -> void:
	# Start mitt på södra raksträckan, kör österut, vänstersvängar runt kvarteret.
	var p := Vector3(0, 0, HALF_Z)
	var d := Vector3(1, 0, 0)
	var sx := HALF_X - RADIUS
	var sz := HALF_Z - RADIUS
	for l in [sx, -1.0, sz * 2.0, -1.0, sx * 2.0, -1.0, sz * 2.0, -1.0, sx]:
		if l > 0.0:
			_segs.append({"arc": false, "s": length, "len": l, "p": p, "d": d})
			p += d * l
			length += l
		else:
			var left := Vector3.UP.cross(d)
			var c := p + left * RADIUS
			var al := RADIUS * PI / 2.0
			_segs.append({"arc": true, "s": length, "len": al, "c": c, "r0": p - c, "d": d})
			p = c + (p - c).rotated(Vector3.UP, PI / 2.0)
			d = d.rotated(Vector3.UP, PI / 2.0)
			length += al
	_n = int(ceil(length / STEP))
	for i in _n + 1:
		var a := _exact(minf(i * STEP, length - 0.0001))
		_pos.append(a[0])
		_dir.append(a[1])


func _exact(s: float) -> Array:
	for g in _segs:
		if s <= g.s + g.len:
			var t: float = s - g.s
			if not g.arc:
				return [g.p + g.d * t, g.d]
			var a := t / RADIUS
			return [g.c + (g.r0 as Vector3).rotated(Vector3.UP, a), (g.d as Vector3).rotated(Vector3.UP, a)]
	return [_segs[0].p, _segs[0].d]


## Position på banan. lateral > 0 = till höger i färdriktningen (ytterkant).
func point(s: float, lateral := 0.0) -> Vector3:
	s = fposmod(s, length)
	var i := int(s / STEP)
	var f := s / STEP - i
	var j := mini(i + 1, _n)
	var d := _dir[i].lerp(_dir[j], f)
	return _pos[i].lerp(_pos[j], f) + Vector3(-d.z, 0, d.x) * lateral


func dir(s: float) -> Vector3:
	return _dir[int(fposmod(s, length) / STEP)]


func is_corner(s: float) -> bool:
	s = fposmod(s, length)
	for g in _segs:
		if s <= g.s + g.len:
			return g.arc
	return false


## Vector2(s, lateral) för närmaste punkt på mittlinjen.
func project(p: Vector3) -> Vector2:
	var best := 1e9
	var out := Vector2.ZERO
	for g in _segs:
		var s := 0.0
		var lat := 0.0
		var dist := 0.0
		if g.arc:
			var v: Vector3 = p - g.c
			v.y = 0
			var a := (g.r0 as Vector3).signed_angle_to(v, Vector3.UP)
			a = clampf(a, 0.0, PI / 2.0)
			s = a * RADIUS
			var on: Vector3 = g.c + (g.r0 as Vector3).rotated(Vector3.UP, a)
			dist = Vector2(p.x - on.x, p.z - on.z).length()
			lat = v.length() - RADIUS
		else:
			var v2: Vector3 = p - g.p
			s = clampf(v2.dot(g.d), 0.0, g.len)
			var on2: Vector3 = g.p + g.d * s
			dist = Vector2(p.x - on2.x, p.z - on2.z).length()
			lat = v2.dot((g.d as Vector3).cross(Vector3.UP))
		if dist < best:
			best = dist
			out = Vector2(fposmod(g.s + s, length), lat)
	return out


## Kortaste skillnad a-b runt varvet, i [-L/2, L/2].
func delta(a: float, b: float) -> float:
	return wrapf(a - b, -length * 0.5, length * 0.5)


func basis_at(s: float) -> Basis:
	return Basis.looking_at(dir(s), Vector3.UP)
