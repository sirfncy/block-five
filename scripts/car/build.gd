class_name Build
extends RefCounted
## En ritning: fyra val (däck, front, mittendel, bak) som blir delar på rutnätet, plus lösa
## extradelar. Mittendelen sitter alltid fast, allt annat kan slås av.

const N6: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]

## De fyra valen + eventuella lösa extradelar
const PRESETS := {
	"BOX KART": {"tire": "wheel_slick", "front": "bullbar", "seat": "core", "rear": "rear_bare"},
	"SNOWPLOW": {"tire": "wheel_big", "front": "plow", "seat": "seat_tub", "rear": "rear_v8"},
	"ROCKET": {"tire": "wheel_slick", "front": "wedge", "seat": "seat_racer", "rear": "rear_twin"},
	"HEDGEHOG": {"tire": "wheel_stud", "front": "spikes", "seat": "seat_cage", "rear": "rear_spikes"},
	"SALE": {"tire": "wheel_small", "front": "mattress", "seat": "seat_cart", "rear": "rear_twin"},
	"STAGECOACH": {"tire": "wheel_wood", "front": "bullbar", "seat": "core", "rear": "rear_wing"},
}

var mods := {} ## val -> del-id
var extra: Array[Dictionary] = [] ## lösa delar spelaren satt dit, {id, at}
var parts: Array[Dictionary] = [] ## allt utom mittendelen: valens delar först, sedan de lösa som får plats
var fixed := 0 ## så många av delarna hör till valen


static func preset(name_: String) -> Build:
	var b := Build.new()
	b.mods = PRESETS[name_].duplicate()
	b.compose()
	return b


## Listan kan komma från en sparfil eller en annan dator, så allt kontrolleras.
static func from_list(list: Array) -> Build:
	var b := Build.new()
	b.mods = PRESETS["BOX KART"].duplicate()
	var rows := list
	if list and list[0] is Array and list[0].size() == 5 and list[0][0] is String and list[0][0] == "mods":
		var k := Parts.SLOTS.keys()
		for i in 4:
			if list[0][i + 1] is String and list[0][i + 1] in Parts.SLOTS[k[i]]:
				b.mods[k[i]] = list[0][i + 1]
		rows = list.slice(1)
	else: # bygge från före 0.7: behåll däck, front och bakdel så gott det går
		rows = []
		for r in list:
			if not (r is Array and r.size() == 4 and r[0] is String):
				continue
			for k in ["tire", "front"]:
				if r[0] in Parts.SLOTS[k]:
					b.mods[k] = r[0]
			if r[0] in ["booster", "spoiler"]:
				b.mods.rear = {"booster": "rear_twin", "spoiler": "rear_wing"}[r[0]]
	for r in rows:
		if r is Array and r.size() == 4 and r[0] is String and r[0] in Parts.ORDER and range(1, 4).all(func(i): return r[i] is float or r[i] is int):
			b.extra.append({"id": r[0], "at": Vector3i(int(r[1]), int(r[2]), int(r[3]))})
	b.compose()
	return b


func to_list() -> Array:
	var out := [["mods"] + Parts.SLOTS.keys().map(func(k): return mods[k])]
	for q in parts.slice(fixed):
		out.append([q.id, q.at.x, q.at.y, q.at.z])
	return out


func choose(slot: String, id: String) -> void:
	mods[slot] = id
	compose()


## Gör delar av valen. Lösa delar som inte får plats göms men minns till nästa val.
func compose() -> void:
	parts.clear()
	var long: bool = Parts.DEFS[mods.tire].size.z > 1
	for at in [Vector3i(0, 0, 2 if long else 3), Vector3i(4, 0, 2 if long else 3), Vector3i(0, 0, 6), Vector3i(4, 0, 6)]:
		parts.append({"id": mods.tire, "at": at})
	for q in [["beam_wide", 1, 0, 2], [mods.front, 1, 0, 1], ["lamp", 1, 1, 2], ["lamp", 3, 1, 2], [mods.rear, 1, 0, 7]]:
		parts.append({"id": q[0], "at": Vector3i(q[1], q[2], q[3])})
	fixed = parts.size()
	var left := extra.duplicate()
	var more := true
	while more: # en del kan behöva en annan att sitta fast i
		more = false
		for e in left.duplicate():
			if why_not(e.id, e.at) == "":
				parts.append(e)
				left.erase(e)
				more = true


func key() -> String:
	var l := []
	for r in to_list():
		l.append(str(r))
	l.sort()
	return str(l).md5_text()


func all_parts() -> Array[Dictionary]:
	var a: Array[Dictionary] = [{"id": mods.get("seat", "core"), "at": Parts.CORE_AT}]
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
	extra = parts.slice(fixed)
	return true


func remove_at(c: Vector3i) -> bool:
	var i: int = occupancy().get(c, 0)
	if i <= fixed: # tomt, mittendelen eller något som hör till valen
		return false
	parts.remove_at(i - 1)
	prune()
	extra = parts.slice(fixed)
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
