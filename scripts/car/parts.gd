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
	"core": {"name": "Motorlåda", "size": Vector3i(3, 1, 4), "mass": 125.0, "hp": 420.0, "kind": "core"},
	"wheel_small": {"name": "Barnvagnshjul", "size": Vector3i(1, 1, 1), "mass": 7.0, "hp": 45.0, "kind": "wheel", "r": 0.27, "grip": 0.95, "hint": "lätt men skört"},
	"wheel_slick": {"name": "Gokart-slick", "size": Vector3i(1, 1, 1), "mass": 11.0, "hp": 60.0, "kind": "wheel", "r": 0.28, "grip": 1.32, "hint": "biter i kurvor"},
	"wheel_big": {"name": "Traktorhjul", "size": Vector3i(1, 1, 2), "mass": 28.0, "hp": 190.0, "kind": "wheel", "r": 0.42, "grip": 1.08, "hint": "tungt, tål allt"},
	"axle": {"name": "Axel", "size": Vector3i(1, 1, 1), "mass": 9.0, "hp": 130.0, "kind": "axle", "hint": "hjul intill får bättre grepp och tål mer"},
	"beam": {"name": "Balk", "size": Vector3i(1, 1, 2), "mass": 9.0, "hp": 110.0, "kind": "beam", "hint": "bygg ut chassit"},
	"beam_wide": {"name": "Tvärbalk", "size": Vector3i(3, 1, 1), "mass": 13.0, "hp": 130.0, "kind": "beam", "hint": "bred infästning"},
	"plow": {"name": "Plog", "size": Vector3i(3, 1, 1), "mass": 42.0, "hp": 330.0, "kind": "front", "ram": 0.88, "absorb": 0.6, "lift": 0.15, "snag": 0.05, "hint": "kastar dem åt sidan"},
	"wedge": {"name": "Kilramp", "size": Vector3i(3, 1, 1), "mass": 24.0, "hp": 210.0, "kind": "front", "ram": 0.8, "absorb": 0.4, "lift": 0.75, "snag": 0.05, "hint": "slungar över taket, men nosen lyfter"},
	"spikes": {"name": "Spikplanka", "size": Vector3i(3, 1, 1), "mass": 16.0, "hp": 170.0, "kind": "front", "ram": 0.66, "absorb": 0.3, "lift": 0.05, "snag": 0.6, "hint": "dödar allt, men de fastnar"},
	"bullbar": {"name": "Räckesbåge", "size": Vector3i(3, 1, 1), "mass": 20.0, "hp": 280.0, "kind": "front", "ram": 0.55, "absorb": 0.8, "lift": 0.2, "snag": 0.2, "hint": "skyddar kylare och lyktor"},
	"mattress": {"name": "Madrass", "size": Vector3i(3, 1, 1), "mass": 8.0, "hp": 120.0, "kind": "front", "ram": 0.25, "absorb": 0.97, "lift": 0.35, "snag": 0.3, "hint": "mjukt. väldigt mjukt"},
	"weight": {"name": "Betongvikt", "size": Vector3i(1, 1, 1), "mass": 48.0, "hp": 300.0, "kind": "weight", "hint": "tyngd fram håller nosen nere"},
	"booster": {"name": "Gräsklipparmotor", "size": Vector3i(1, 1, 1), "mass": 20.0, "hp": 80.0, "kind": "engine", "power": 7000.0, "hint": "mer effekt"},
	"spoiler": {"name": "Spoiler", "size": Vector3i(3, 1, 1), "mass": 8.0, "hp": 60.0, "kind": "spoiler", "down": 1.5, "hint": "marktryck i hög fart"},
	"lamp": {"name": "Strålkastare", "size": Vector3i(1, 1, 1), "mass": 3.0, "hp": 24.0, "kind": "lamp", "hint": "se dem innan de ser dig"},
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
