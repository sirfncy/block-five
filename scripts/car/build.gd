class_name Build
extends RefCounted
## En ritning: lista med delar på rutnätet. Motorlådan sitter alltid fast.

const N6: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]

const PRESETS := {
	"BOX KART": [["wheel_slick", 0, 0, 3], ["wheel_slick", 4, 0, 3], ["wheel_slick", 0, 0, 6], ["wheel_slick", 4, 0, 6],
		["beam_wide", 1, 0, 2], ["bullbar", 1, 0, 1], ["lamp", 1, 1, 2], ["lamp", 3, 1, 2]],
	"SNOWPLOW": [["beam", 1, 0, 1], ["beam", 3, 0, 1], ["wheel_big", 0, 0, 1], ["wheel_big", 4, 0, 1], ["wheel_big", 0, 0, 6], ["wheel_big", 4, 0, 6],
		["plow", 1, 0, 0], ["weight", 2, 0, 2], ["booster", 1, 0, 7], ["booster", 3, 0, 7], ["lamp", 1, 1, 2], ["lamp", 3, 1, 2]],
	"ROCKET": [["beam_wide", 1, 0, 2], ["axle", 0, 0, 3], ["axle", 4, 0, 3], ["wheel_slick", 0, 0, 2], ["wheel_slick", 4, 0, 2],
		["wheel_slick", 0, 0, 6], ["wheel_slick", 4, 0, 6], ["wedge", 1, 0, 1], ["booster", 1, 0, 7], ["booster", 2, 0, 7], ["booster", 3, 0, 7],
		["spoiler", 1, 1, 7], ["lamp", 2, 1, 2]],
	"HEDGEHOG": [["beam", 1, 0, 1], ["beam", 3, 0, 1], ["wheel_slick", 0, 0, 2], ["wheel_slick", 4, 0, 2], ["wheel_big", 0, 0, 5], ["wheel_big", 4, 0, 5],
		["spikes", 1, 0, 0], ["bullbar", 1, 1, 1], ["weight", 2, 0, 2], ["booster", 2, 0, 7], ["lamp", 1, 1, 3], ["lamp", 3, 1, 3]],
}

var parts: Array[Dictionary] = [] ## {id, at}


static func preset(name_: String) -> Build:
	var b := Build.new()
	for r in PRESETS[name_]:
		b.parts.append({"id": r[0], "at": Vector3i(r[1], r[2], r[3])})
	return b


static func from_list(list: Array) -> Build:
	var b := Build.new()
	for r in list:
		if r is Array and r.size() == 4 and Parts.DEFS.has(r[0]) and r[0] != "core":
			b.place(r[0], Vector3i(int(r[1]), int(r[2]), int(r[3])), false)
	b.prune()
	return b


func to_list() -> Array:
	var out := []
	for q in parts:
		out.append([q.id, q.at.x, q.at.y, q.at.z])
	return out


func key() -> String:
	var l := []
	for r in to_list():
		l.append(str(r))
	l.sort()
	return str(l).md5_text()


func all_parts() -> Array[Dictionary]:
	var a: Array[Dictionary] = [{"id": "core", "at": Parts.CORE_AT}]
	a.append_array(parts)
	return a


## cell -> index i all_parts()
func occupancy() -> Dictionary:
	var occ := {}
	var a := all_parts()
	for i in a.size():
		for c in Parts.cells(a[i].id, a[i].at):
			occ[c] = i
	return occ


## Tom sträng = går bra, annars en förklaring som visas i garaget.
func why_not(id: String, at: Vector3i, need_contact := true) -> String:
	var d: Dictionary = Parts.DEFS[id]
	var occ := occupancy()
	var touch := false
	for c in Parts.cells(id, at):
		if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= Parts.GRID.x or c.y >= Parts.GRID.y or c.z >= Parts.GRID.z:
			return "OUTSIDE THE FRAME"
		if occ.has(c):
			return "OCCUPIED"
		if c in Parts.DRIVER_CELLS:
			return "THAT IS YOUR SEAT"
		for n in N6:
			if occ.has(c + n):
				touch = true
	if d.kind == "wheel" and at.y != 0:
		return "WHEELS GO ON THE BOTTOM"
	if need_contact and not touch:
		return "MUST BE ATTACHED TO SOMETHING"
	return ""


func place(id: String, at: Vector3i, need_contact := true) -> bool:
	if why_not(id, at, need_contact) != "":
		return false
	parts.append({"id": id, "at": at})
	return true


func remove_at(c: Vector3i) -> bool:
	var i: int = occupancy().get(c, 0)
	if i == 0: # motorlådan eller tomt
		return false
	parts.remove_at(i - 1)
	prune()
	return true


## Ta bort allt som inte längre hänger ihop med motorlådan.
func prune() -> Array[Dictionary]:
	var keep := connected(range(all_parts().size()))
	var gone: Array[Dictionary] = []
	for i in range(parts.size() - 1, -1, -1):
		if not keep.has(i + 1):
			gone.append(parts[i])
			parts.remove_at(i)
	return gone


## Vilka av delarna i `alive` (index i all_parts) sitter ihop med motorlådan?
func connected(alive: Array) -> Dictionary:
	var a := all_parts()
	var occ := {}
	for i in alive:
		for c in Parts.cells(a[i].id, a[i].at):
			occ[c] = i
	var seen := {0: true}
	var stack := [0]
	while stack:
		var i: int = stack.pop_back()
		for c in Parts.cells(a[i].id, a[i].at):
			for n in N6:
				var j: int = occ.get(c + n, -1)
				if j >= 0 and not seen.has(j):
					seen[j] = true
					stack.append(j)
	return seen


func wheel_count() -> int:
	return parts.filter(func(q): return Parts.DEFS[q.id].kind == "wheel").size()
