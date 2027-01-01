class_name Parts
extends RefCounted
## Delkatalogen. Lägg till en rad här så dyker delen upp i garaget.
## size = rutor (bredd, höjd, längd). Front-värden (0..1):
##   ram    = hur mycket fart du behåller genom en zombie
##   absorb = hur mycket av smällen delen äter upp innan bilen skadas
##   lift   = risk att nosen trycks upp
##   snag   = risk att kroppen fastnar i fronten och bromsar

const CELL := 0.42
const GRID := Vector3i(5, 3, 9)

const DEFS := {
	"core": {"name": "Engine crate", "size": Vector3i(3, 1, 4), "mass": 125.0, "hp": 420.0, "kind": "core"},
	"wheel_small": {"name": "Pram wheel", "size": Vector3i(1, 1, 1), "mass": 7.0, "hp": 45.0, "kind": "wheel", "r": 0.27, "grip": 0.95, "hint": "light but fragile"},
	"wheel_slick": {"name": "Kart slick", "size": Vector3i(1, 1, 1), "mass": 11.0, "hp": 60.0, "kind": "wheel", "r": 0.28, "grip": 1.32, "hint": "bites in corners"},
	"wheel_big": {"name": "Tractor wheel", "size": Vector3i(1, 1, 2), "mass": 28.0, "hp": 190.0, "kind": "wheel", "r": 0.42, "grip": 1.08, "hint": "heavy, survives anything"},
	"axle": {"name": "Axle", "size": Vector3i(1, 1, 1), "mass": 9.0, "hp": 130.0, "kind": "axle", "hint": "wheels next to it grip better and last longer"},
	"beam": {"name": "Beam", "size": Vector3i(1, 1, 2), "mass": 9.0, "hp": 110.0, "kind": "beam", "hint": "extend the chassis"},
	"beam_wide": {"name": "Cross beam", "size": Vector3i(3, 1, 1), "mass": 13.0, "hp": 130.0, "kind": "beam", "hint": "wide mounting point"},
	"plow": {"name": "Plow", "size": Vector3i(3, 1, 1), "mass": 42.0, "hp": 330.0, "kind": "front", "ram": 0.88, "absorb": 0.6, "lift": 0.15, "snag": 0.05, "hint": "shoves them aside"},
	"wedge": {"name": "Wedge ramp", "size": Vector3i(3, 1, 1), "mass": 24.0, "hp": 210.0, "kind": "front", "ram": 0.8, "absorb": 0.4, "lift": 0.75, "snag": 0.05, "hint": "flings them over the roof, but the nose lifts"},
	"spikes": {"name": "Spike plank", "size": Vector3i(3, 1, 1), "mass": 16.0, "hp": 170.0, "kind": "front", "ram": 0.66, "absorb": 0.3, "lift": 0.05, "snag": 0.6, "hint": "kills everything, but they get stuck"},
	"bullbar": {"name": "Bull bar", "size": Vector3i(3, 1, 1), "mass": 20.0, "hp": 280.0, "kind": "front", "ram": 0.55, "absorb": 0.8, "lift": 0.2, "snag": 0.2, "hint": "protects radiator and lights"},
	"mattress": {"name": "Mattress", "size": Vector3i(3, 1, 1), "mass": 8.0, "hp": 120.0, "kind": "front", "ram": 0.25, "absorb": 0.97, "lift": 0.35, "snag": 0.3, "hint": "soft. very soft"},
	"weight": {"name": "Concrete block", "size": Vector3i(1, 1, 1), "mass": 48.0, "hp": 300.0, "kind": "weight", "hint": "weight up front keeps the nose down"},
	"booster": {"name": "Lawnmower engine", "size": Vector3i(1, 1, 1), "mass": 20.0, "hp": 80.0, "kind": "engine", "power": 7000.0, "hint": "more power"},
	"spoiler": {"name": "Spoiler", "size": Vector3i(3, 1, 1), "mass": 8.0, "hp": 60.0, "kind": "spoiler", "down": 1.5, "hint": "downforce at high speed"},
	"lamp": {"name": "Headlight", "size": Vector3i(1, 1, 1), "mass": 3.0, "hp": 24.0, "kind": "lamp", "hint": "see them before they see you"},
}
## Ordningen i garaget
const ORDER: Array[String] = ["wheel_slick", "wheel_small", "wheel_big", "axle", "beam", "beam_wide",
	"plow", "wedge", "spikes", "bullbar", "mattress", "weight", "booster", "spoiler", "lamp"]

const CORE_AT := Vector3i(1, 0, 3)
const DRIVER_CELLS: Array[Vector3i] = [Vector3i(2, 1, 4), Vector3i(2, 1, 5)]


## Bilens lokala koordinat för mitten av en del. -Z är framåt.
static func center(id: String, at: Vector3i) -> Vector3:
	var s: Vector3i = DEFS[id].size
	return Vector3((at.x + s.x * 0.5 - GRID.x * 0.5) * CELL, (at.y + s.y * 0.5) * CELL, (at.z + s.z * 0.5 - GRID.z * 0.5) * CELL)


static func extents(id: String) -> Vector3:
	return Vector3(DEFS[id].size) * CELL


static func cells(id: String, at: Vector3i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var s: Vector3i = DEFS[id].size
	for x in s.x:
		for y in s.y:
			for z in s.z:
				out.append(at + Vector3i(x, y, z))
	return out
