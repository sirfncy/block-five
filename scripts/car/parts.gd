class_name Parts
extends RefCounted
## Delkatalogen. Lägg till en rad här så dyker delen upp i garaget.
## size = rutor (bredd, höjd, längd). Front-värden (0..1):
##   ram    = hur mycket fart du behåller genom en zombie
##   absorb = hur mycket av smällen delen äter upp innan bilen skadas
##   lift   = risk att nosen trycks upp
##   snag   = risk att kroppen fastnar i fronten och bromsar
## Övrigt: roll = rullmotstånd (m/s²), drag = luftmotstånd, down = marktryck, power = extra effekt (W),
##   guard = hur svårt zombierna har att gripa tag (0..1), shield = skydd för motorn, low = lägre tyngdpunkt (m)

const CELL := 0.42
const GRID := Vector3i(5, 3, 9)

const DEFS := {
	"core": {"name": "Box seat", "size": Vector3i(3, 1, 4), "mass": 125.0, "hp": 420.0, "kind": "core", "guard": 0.15, "hint": "planks and hope. no surprises"},
	"seat_racer": {"name": "Racer tub", "size": Vector3i(3, 1, 4), "mass": 98.0, "hp": 300.0, "kind": "core", "drag": -0.16, "low": 0.08, "shield": -0.2, "hint": "low and slippery, but they can reach you"},
	"seat_tub": {"name": "Bathtub", "size": Vector3i(3, 1, 4), "mass": 215.0, "hp": 800.0, "kind": "core", "guard": 0.3, "shield": 0.6, "drag": 0.04, "hint": "cast iron. slow to start, hard to stop"},
	"seat_cage": {"name": "Cage", "size": Vector3i(3, 1, 4), "mass": 168.0, "hp": 600.0, "kind": "core", "guard": 0.65, "shield": 0.2, "drag": 0.12, "low": -0.04, "hint": "they cannot drag you out"},
	"seat_cart": {"name": "Shopping cart", "size": Vector3i(3, 1, 4), "mass": 62.0, "hp": 200.0, "kind": "core", "shield": -0.5, "drag": 0.02, "low": -0.05, "hint": "weighs nothing, protects nothing"},
	"rear_bare": {"name": "Bare tail", "size": Vector3i(3, 1, 1), "mass": 10.0, "hp": 200.0, "kind": "rear", "guard": 0.25, "drag": -0.1, "hint": "light and smooth. nothing to hold on to"},
	"rear_twin": {"name": "Twin mowers", "size": Vector3i(3, 1, 1), "mass": 52.0, "hp": 130.0, "kind": "rear", "power": 8500.0, "hint": "two lawnmower engines, twice the noise"},
	"rear_v8": {"name": "V8 block", "size": Vector3i(3, 1, 1), "mass": 135.0, "hp": 300.0, "kind": "rear", "power": 20000.0, "drag": 0.06, "hint": "brutal power, heavy tail"},
	"rear_wing": {"name": "Big wing", "size": Vector3i(3, 2, 1), "mass": 20.0, "hp": 90.0, "kind": "rear", "down": 2.3, "hint": "glued to the road at speed"},
	"rear_spikes": {"name": "Spike tail", "size": Vector3i(3, 1, 1), "mass": 44.0, "hp": 230.0, "kind": "rear", "guard": 0.45, "hint": "grab it and lose a hand"},
	"wheel_small": {"name": "Pram wheel", "size": Vector3i(1, 1, 1), "mass": 7.0, "hp": 45.0, "kind": "wheel", "r": 0.27, "grip": 1.02, "roll": 0.0, "drag": -0.03, "hint": "light but fragile"},
	"wheel_slick": {"name": "Kart slick", "size": Vector3i(1, 1, 1), "mass": 11.0, "hp": 60.0, "kind": "wheel", "r": 0.28, "grip": 1.32, "roll": 0.15, "hint": "bites in corners"},
	"wheel_big": {"name": "Tractor wheel", "size": Vector3i(1, 1, 2), "mass": 28.0, "hp": 190.0, "kind": "wheel", "r": 0.42, "grip": 1.12, "roll": 0.3, "hint": "heavy, survives anything"},
	"wheel_stud": {"name": "Studded tire", "size": Vector3i(1, 1, 1), "mass": 17.0, "hp": 100.0, "kind": "wheel", "r": 0.3, "grip": 1.5, "roll": 0.38, "hint": "claws into wet asphalt, rolls heavy"},
	"wheel_wood": {"name": "Wagon wheel", "size": Vector3i(1, 1, 2), "mass": 16.0, "hp": 140.0, "kind": "wheel", "r": 0.42, "grip": 0.9, "roll": 0.0, "hint": "rolls forever, slides in every corner"},
	"axle": {"name": "Axle", "size": Vector3i(1, 1, 1), "mass": 9.0, "hp": 130.0, "kind": "axle", "hint": "wheels next to it grip better and last longer"},
	"beam": {"name": "Beam", "size": Vector3i(1, 1, 2), "mass": 9.0, "hp": 110.0, "kind": "beam", "hint": "extend the chassis"},
	"beam_wide": {"name": "Cross beam", "size": Vector3i(3, 1, 1), "mass": 13.0, "hp": 130.0, "kind": "beam", "hint": "wide mounting point"},
	"plow": {"name": "Plow", "size": Vector3i(3, 1, 1), "mass": 42.0, "hp": 330.0, "kind": "front", "ram": 0.88, "absorb": 0.6, "lift": 0.15, "snag": 0.05, "hint": "shoves them aside"},
	"wedge": {"name": "Wedge ramp", "size": Vector3i(3, 1, 1), "mass": 24.0, "hp": 210.0, "kind": "front", "ram": 0.8, "absorb": 0.4, "lift": 0.75, "snag": 0.05, "hint": "flings them over the roof, but the nose lifts"},
	"spikes": {"name": "Spike plank", "size": Vector3i(3, 1, 1), "mass": 16.0, "hp": 170.0, "kind": "front", "ram": 0.72, "absorb": 0.3, "lift": 0.05, "snag": 0.6, "guard": 0.3, "hint": "kills everything, but they get stuck"},
	"bullbar": {"name": "Bull bar", "size": Vector3i(3, 1, 1), "mass": 20.0, "hp": 280.0, "kind": "front", "ram": 0.55, "absorb": 0.8, "lift": 0.2, "snag": 0.2, "hint": "protects radiator and lights"},
	"mattress": {"name": "Mattress", "size": Vector3i(3, 1, 1), "mass": 8.0, "hp": 120.0, "kind": "front", "ram": 0.25, "absorb": 0.97, "lift": 0.35, "snag": 0.3, "hint": "soft. very soft"},
	"weight": {"name": "Concrete block", "size": Vector3i(1, 1, 1), "mass": 48.0, "hp": 300.0, "kind": "weight", "hint": "weight up front keeps the nose down"},
	"booster": {"name": "Lawnmower engine", "size": Vector3i(1, 1, 1), "mass": 20.0, "hp": 80.0, "kind": "engine", "power": 7000.0, "hint": "more power"},
	"spoiler": {"name": "Spoiler", "size": Vector3i(3, 1, 1), "mass": 8.0, "hp": 60.0, "kind": "spoiler", "down": 1.5, "hint": "downforce at high speed"},
	"lamp": {"name": "Headlight", "size": Vector3i(1, 1, 1), "mass": 3.0, "hp": 24.0, "kind": "lamp", "hint": "see them before they see you"},
}
## De fyra valen i garaget. Lägg till ett id här så går det att välja.
const SLOTS := {
	"tire": ["wheel_slick", "wheel_stud", "wheel_big", "wheel_wood", "wheel_small"],
	"front": ["bullbar", "plow", "wedge", "spikes", "mattress"],
	"seat": ["core", "seat_racer", "seat_tub", "seat_cage", "seat_cart"],
	"rear": ["rear_bare", "rear_twin", "rear_v8", "rear_wing", "rear_spikes"],
}
const SLOT_NAMES := {"tire": "TIRES", "front": "FRONT", "seat": "MIDDLE", "rear": "REAR"}
## Lösa extradelar, i garagets ordning
const ORDER: Array[String] = ["wheel_slick", "wheel_stud", "wheel_small", "wheel_big", "wheel_wood", "axle", "beam", "beam_wide",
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
