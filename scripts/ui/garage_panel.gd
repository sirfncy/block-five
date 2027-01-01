class_name GaragePanel
extends Control
## En spelares verkstad. Först fyra val (däck, front, mittendel, bak) med egna egenskaper.
## EXTRA PARTS öppnar rutnätet där lösa delar går att skruva dit ovanpå valen.

signal wants_test
signal ready_changed

const CATS := {"wheel": "WHEELS", "axle": "CHASSIS", "beam": "CHASSIS", "front": "FRONT", "weight": "WEIGHT", "engine": "ENGINE", "spoiler": "SPOILER", "lamp": "LIGHTS"}
## Kamerans plats för varje val: vinkel, avstånd, höjd, blickpunkt (z < 0 är framåt)
const VIEWS := {
	"tire": [1.2, 4.3, 1.15, Vector3(0, 0.1, 0)],
	"front": [2.35, 4.5, 1.5, Vector3(0, 0.2, -0.5)],
	"seat": [2.1, 4.0, 2.2, Vector3(0, 0.45, 0)],
	"rear": [0.62, 4.5, 1.7, Vector3(0, 0.25, 0.5)],
}
const ROW := 52.0 ## radhöjd i garagets lista
const TOP := 70.0

var slot: PlayerSlot
var ready_ := false
var compact := false
var _stage: Stage
var _sub: SubViewport
var _tex: TextureRect
var _cam: Camera3D
var _rig: Node3D
var _vis: CarVisual
var _ghost: CarVisual
var _ghost_box: MeshInstance3D
var _grid: MeshInstance3D
var _hud: Control
var _at := Vector3i(0, 0, 0)
var _part := 0
var _mirror := true
var _msg := ""
var _msg_t := 0.0
var _spin := 0.55
var _t := 0.0
var _hover := false
var _row := 0
var _free := false ## rutnätet öppet
var _traits := {}
var _before := {} ## egenskaperna hos delen man just bytte bort
var _shown := {} ## staplarna på väg mot _traits
var _fly: Array = [] ## delar på väg in: [nod, plats, riktning]
var _fly_t := 1.0
var _gaze_t := 0.0
var _hit: Mist
var _cam_at := [1.2, 6.5, 2.0, Vector3.ZERO]


func setup(s: PlayerSlot) -> void:
	slot = s
	clip_contents = true
	_stage = Stage.new()
	add_child(_stage)
	_sub = _stage.sub
	_rig = _stage.rig
	_cam = _stage.cam
	_tex = _stage.tex
	_vis = _stage.car
	Gore.shade(self, 0.55, 0.6)
	_ghost = CarVisual.new()
	_ghost.mat = CarVisual.paint_material(s.color())
	_rig.add_child(_ghost)
	_ghost_box = MeshInstance3D.new()
	_ghost_box.mesh = BoxMesh.new()
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.no_depth_test = true
	_ghost_box.material_override = gm
	_rig.add_child(_ghost_box)
	_grid = MeshInstance3D.new()
	_grid.mesh = ImmediateMesh.new()
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.albedo_color = Color(0.9, 0.92, 0.95, 0.2)
	_grid.material_override = lm
	_rig.add_child(_grid)
	_hit = Mist.sparks()
	_hit.one_shot = true
	_hit.emitting = false
	_hit.explosiveness = 0.95
	_hit.amount_ratio = 1.0
	var pm: ParticleProcessMaterial = _hit.process_material
	pm.direction = Vector3.UP
	pm.spread = 80.0
	_rig.add_child(_hit)
	_hud = Control.new()
	_hud.material = Brand.ink(0.55)
	_hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hud.mouse_filter = MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	add_child(_hud)
	_rebuild()


func _rebuild() -> void:
	_stage.show_car(slot.build, slot.color(), 0.0)
	_refresh_ghost()
	_fly.clear()
	_compare()


func _compare() -> void:
	_traits = RigStats.character(slot.build, pick())
	_before = {}


## Den nya delen kommer farande och slår i med gnistor.
func _fly_in() -> void:
	var kind: String = {"tire": "wheel", "seat": "core"}.get(pick(), pick())
	var parts := slot.build.all_parts()
	for i in mini(parts.size(), slot.build.fixed + 1):
		if Parts.DEFS[parts[i].id].kind != kind:
			continue
		var n: Node3D = _vis.nodes[i]
		var way: Vector3 = {"tire": Vector3(signf(n.position.x) * 1.1, 0.1, 0), "front": Vector3(0, 0.25, -1.3), "seat": Vector3(0, 1.1, 0), "rear": Vector3(0, 0.25, 1.3)}[pick()]
		_fly.append([n, n.position, way])
		n.position += way
	_fly_t = 0.0


func _land() -> void:
	Sfx.play("metal", 0.5, 1.2)
	var at := Vector3.ZERO
	for f in _fly:
		at += f[1] / _fly.size()
	_hit.position = Vector3(0, 0.1, 0) + at * 0.85
	_hit.restart()


## Vilket av de fyra valen är markerat?
func pick() -> String:
	return Parts.SLOTS.keys()[_row]


func _swap(step: int) -> void:
	var l: Array = Parts.SLOTS[pick()]
	var old := _traits
	slot.build.choose(pick(), l[posmod(l.find(slot.build.mods[pick()]) + step, l.size())])
	Sfx.play("click", 0.4, 1.1)
	_rebuild()
	_before = old
	_fly_in()
	_gaze_t = 1.8


func id() -> String:
	return Parts.ORDER[_part]


func _refresh_ghost() -> void:
	for c in _ghost.get_children():
		c.queue_free()
	var s: Vector3i = Parts.DEFS[id()].size
	_at = _at.clamp(Vector3i.ZERO, Parts.GRID - s)
	var why := slot.build.why_not(id(), _at)
	_ghost.add_child(_ghost.part_node(id(), _at))
	(_ghost_box.mesh as BoxMesh).size = Parts.extents(id()) * 1.03
	_ghost_box.position = Parts.center(id(), _at)
	(_ghost_box.material_override as StandardMaterial3D).albedo_color = Color(Brand.SPRAY[3] if why == "" else Brand.DANGER, 0.28)
	var im: ImmediateMesh = _grid.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var h := Parts.GRID.x * 0.5 * Parts.CELL
	var l := Parts.GRID.z * 0.5 * Parts.CELL
	var y := _at.y * Parts.CELL
	for x in Parts.GRID.x + 1:
		im.surface_add_vertex(Vector3(x * Parts.CELL - h, y, -l))
		im.surface_add_vertex(Vector3(x * Parts.CELL - h, y, l))
	for z in Parts.GRID.z + 1:
		im.surface_add_vertex(Vector3(-h, y, z * Parts.CELL - l))
		im.surface_add_vertex(Vector3(h, y, z * Parts.CELL - l))
	im.surface_end()


func say(s: String) -> void:
	_msg = s
	_msg_t = 1.8


func act(a: String) -> void:
	if ready_ and a not in ["done", "test"]:
		ready_ = false
		ready_changed.emit()
	if a == "mode" or (a == "mirror" and not _free) or (a == "preset" and _free):
		_free = not _free
		Sfx.play("click", 0.6)
		_refresh_ghost()
		return
	if not _free and a in ["up", "down", "left", "right", "prev", "next", "ok", "high", "low", "back"]:
		match a:
			"up", "high", "down", "low":
				_row = posmod(_row + (-1 if a in ["up", "high"] else 1), Parts.SLOTS.size())
				Sfx.play("click", 0.4, 1.3)
				_compare()
			"left", "prev": _swap(-1)
			"right", "next", "ok": _swap(1)
		return
	match a:
		"up": _at.z -= 1
		"down": _at.z += 1
		"left": _at.x -= 1
		"right": _at.x += 1
		"high": _at.y += 1
		"low": _at.y -= 1
		"prev": _part = posmod(_part - 1, Parts.ORDER.size())
		"next": _part = posmod(_part + 1, Parts.ORDER.size())
		"mirror":
			_mirror = not _mirror
			say("MIRROR " + ("ON" if _mirror else "OFF"))
		"preset":
			slot.preset = (slot.preset + 1) % Build.PRESETS.size()
			var n: String = Build.PRESETS.keys()[slot.preset]
			slot.build = Build.preset(n)
			say("TEMPLATE: " + n)
			_rebuild()
			return
		"ok": _place()
		"back": _remove()
		"test":
			if _drivable():
				wants_test.emit()
			return
		"done":
			if ready_ or _drivable():
				ready_ = not ready_
				Sfx.play("beep" if ready_ else "click", 0.7)
				ready_changed.emit()
			return
	_refresh_ghost()


func _drivable() -> bool:
	if slot.build.wheel_count() < 3:
		say("AT LEAST THREE WHEELS, PLEASE")
		return false
	return true


func _mirrored(p: Vector3i, size_x: int) -> Vector3i:
	return Vector3i(Parts.GRID.x - size_x - p.x, p.y, p.z)


func _place() -> void:
	var why := slot.build.why_not(id(), _at)
	if why != "":
		say(why)
		Sfx.play("click", 0.4, 0.5)
		return
	slot.build.place(id(), _at)
	var m := _mirrored(_at, Parts.DEFS[id()].size.x)
	if _mirror and m != _at:
		slot.build.place(id(), m)
	Sfx.play("metal", 0.5, 1.2)
	_stage.show_car(slot.build, slot.color(), 0.0)


func _remove() -> void:
	var before := slot.build.parts.size()
	var occ := slot.build.occupancy()
	var bolted := false
	for c in Parts.cells(id(), _at): # ta bort det som markören rör vid
		if occ.has(c) and occ[c] <= slot.build.fixed:
			bolted = true
		elif occ.has(c):
			slot.build.remove_at(c)
			var m := Vector3i(Parts.GRID.x - 1 - c.x, c.y, c.z)
			if _mirror:
				slot.build.remove_at(m)
			break
	var n := before - slot.build.parts.size()
	if n > 0:
		Sfx.play("thud", 0.5)
		if n > 2:
			say("%d PARTS FELL OFF" % n)
		_stage.show_car(slot.build, slot.color(), 0.0)
	else:
		say("CHANGE THAT ONE IN THE PARTS LIST" if bolted else "NOTHING TO REMOVE HERE")


## Mus (P1): peka på rutnätet, vänsterklick sätter dit, högerklick tar bort, hjul byter del.
func _gui_input(e: InputEvent) -> void:
	if slot != Players.kb:
		return
	if not _free:
		if e is InputEventMouseButton and e.pressed:
			var u := _u()
			var row := int((e.position.y / u - TOP) / ROW)
			var on: bool = e.position.x < 330.0 * u and e.position.y > TOP * u and row < 4
			match e.button_index:
				MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
					if on and row != _row:
						_row = row
						_compare()
						Sfx.play("click", 0.4, 1.3)
					elif on:
						act("right" if e.button_index == MOUSE_BUTTON_LEFT else "left")
				MOUSE_BUTTON_WHEEL_UP: act("left")
				MOUSE_BUTTON_WHEEL_DOWN: act("right")
		return
	if e is InputEventMouseMotion:
		_hover = true
		var k := Vector2(_sub.size) / size
		var inv := _rig.global_transform.affine_inverse()
		var o := inv * _cam.project_ray_origin(e.position * k)
		var d := inv.basis * _cam.project_ray_normal(e.position * k)
		var y := (_at.y + 0.5) * Parts.CELL
		if absf(d.y) > 0.001 and (y - o.y) / d.y > 0.0:
			var p := o + d * ((y - o.y) / d.y)
			var s: Vector3i = Parts.DEFS[id()].size
			var c := Vector3i(roundi(p.x / Parts.CELL + Parts.GRID.x * 0.5 - s.x * 0.5), _at.y, roundi(p.z / Parts.CELL + Parts.GRID.z * 0.5 - s.z * 0.5))
			c = c.clamp(Vector3i.ZERO, Parts.GRID - s)
			if c != _at:
				_at = c
				_refresh_ghost()
	elif e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT: act("ok")
			MOUSE_BUTTON_RIGHT: act("back")
			MOUSE_BUTTON_WHEEL_UP: act("prev")
			MOUSE_BUTTON_WHEEL_DOWN: act("next")


func _process(dt: float) -> void:
	_t += dt
	_msg_t -= dt
	_gaze_t -= dt
	_stage.gaze = {"tire": Vector3(1.2, 0.2, -0.6), "front": Vector3(0, 0.3, -1.9), "seat": Vector3(0.3, 0.2, -0.4), "rear": Vector3(0.7, 0.3, 1.6)}[pick()] if _gaze_t > 0.0 else Vector3.ZERO
	_stage.steer = 0.75 if not _free and pick() == "tire" else 0.25
	if _fly_t < 1.0:
		_fly_t = minf(1.0, _fly_t + dt / 0.24)
		for f in _fly:
			f[0].position = f[1] + f[2] * (1.0 - _fly_t * _fly_t)
		if _fly_t >= 1.0 and not _fly.is_empty():
			_land()
	elif _fly_t < 3.0: # hela bilen gungar till
		_fly_t += dt * 4.0
		_vis.rotation.x = sin((_fly_t - 1.0) * 9.0) * 0.018 * maxf(0.0, 1.0 - (_fly_t - 1.0) * 0.5)
	for t in _traits:
		_shown[t] = lerpf(_shown.get(t, 0.0), _traits[t], 1.0 - exp(-dt * 11.0))
	# i rutnätet är framåt alltid uppåt på skärmen, annars visar kameran det valda från rätt håll
	var wide := size.x > size.y * 1.1
	var to: Array = [0.62 + sin(_t * 0.35) * (0.1 if _hover else 0.28), 5.9 if wide else 7.6, 3.3, Vector3(0, 0.15, 0)]
	if ready_:
		to = [0.75 + sin(_t * 0.6) * 0.5, 5.9 if wide else 7.6, 1.7, Vector3(0, 0.15, 0)]
	elif not _free:
		to = VIEWS[pick()].duplicate()
		to[0] += sin(_t * 0.4) * 0.16
		to[1] *= 1.25 if wide else 1.7
	var k := 1.0 - exp(-dt * 5.0)
	for i in 4:
		_cam_at[i] = lerp(_cam_at[i], to[i], k)
	_cam.position = Vector3(sin(_cam_at[0]) * _cam_at[1], _cam_at[2], cos(_cam_at[0]) * _cam_at[1])
	_cam.look_at(_cam_at[3])
	_cam.h_offset = lerpf(_cam.h_offset, -0.55 if wide and not _free and not ready_ else 0.0, k)
	var grid := _free and not ready_
	_ghost.visible = grid
	_ghost_box.visible = grid
	_grid.visible = grid
	_hud.queue_redraw()


func _tx(p: Vector2, s: String, sz: float, c := Brand.CHALK, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	_hud.draw_string_outline(Brand.font(), p, s, al, w, int(sz), 5, Color(Brand.ASPHALT, 0.8))
	_hud.draw_string(Brand.font(), p, s, al, w, int(sz), c)


func _u() -> float:
	return clampf(size.y / 700.0, 0.62, 1.4)


## De fyra valen och vad det markerade valet betyder.
func _draw_picks(u: float) -> void:
	var col := slot.color()
	var i := 0
	for k in Parts.SLOTS:
		var y := (TOP + i * ROW) * u
		var on := i == _row
		Gore.stroke(_hud, Rect2(10, y - (9 if on else 0) * u, (322 if on else 286) * u, (ROW + (11 if on else -5)) * u), i, col if on else Color(0.07, 0.065, 0.07, 0.88), true)
		var ink := Color("0d0d0e") if on else Brand.CHALK
		var at := Vector2(28 * u, y + 15 * u)
		_hud.draw_string(Brand.font(), at, Parts.SLOT_NAMES[k], HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * u), Color(ink, 0.75))
		var name_: String = Parts.DEFS[slot.build.mods[k]].name.to_upper()
		_hud.draw_string(Brand.font(), at + Vector2(0, 24 * u), ("◀ %s ▶" % name_) if on else name_, HORIZONTAL_ALIGNMENT_LEFT, -1, int(25 * u), ink)
		if on: # vilken i ordningen
			var n: int = Parts.SLOTS[k].size()
			for j in n:
				_hud.draw_rect(Rect2(at.x + (48 + j * 11) * u, at.y - 9 * u, 8 * u, 8 * u), Color(ink, 0.9 if Parts.SLOTS[k][j] == slot.build.mods[k] else 0.28))
		i += 1
	var y := (TOP + 4 * ROW + 18) * u
	_tx(Vector2(20, y), Parts.DEFS[slot.build.mods[pick()]].hint, 17 * u, Brand.CHALK)
	# staplar åt höger = bättre än de andra alternativen, åt vänster = sämre
	var x := 96 * u
	var w := 180 * u
	_hud.draw_rect(Rect2(10, y + 10 * u, 284 * u, (_traits.size() * 23 + 10) * u), Color(0.02, 0.015, 0.015, 0.72))
	for k in _traits:
		y += 23 * u
		var v: float = _shown.get(k, _traits[k])
		_tx(Vector2(20, y + 6 * u), k, 16 * u, Brand.CHALK)
		_hud.draw_rect(Rect2(x, y - 1 * u, w, 2 * u), Color(0.3, 0.28, 0.29))
		var l := absf(v) * w * 0.5
		if l > 1.5 * u:
			_hud.draw_rect(Rect2(x + w * 0.5 - (l if v < 0.0 else 0.0), y - 5 * u, l, 10 * u), Brand.SPRAY[3] if v > 0.0 else Brand.DANGER)
		_hud.draw_rect(Rect2(x + w * 0.5 - u, y - 8 * u, 2 * u, 16 * u), Brand.CHALK)
		if _before.has(k) and absf(_before[k] - _traits[k]) > 0.04: # där den förra delen låg
			_hud.draw_rect(Rect2(x + w * 0.5 * (1.0 + _before[k]) - 1.5 * u, y - 7 * u, 3 * u, 14 * u), Brand.SPRAY[1])


func _draw_hud() -> void:
	var z := _hud.size
	var u := _u()
	var col := slot.color()
	_hud.draw_rect(Rect2(0, 0, z.x, 4 * u), col)
	Gore.stroke(_hud, Rect2(8, 8 * u, 84 * u, 48 * u), slot.index, col, true)
	_hud.draw_string(Brand.font(), Vector2(24, 46 * u), slot.label(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(38 * u), Color("0d0d0e"))
	_tx(Vector2(22 + 78 * u, 46 * u), "GARAGE", 40 * u)
	if _free: # vald lös del
		var d: Dictionary = Parts.DEFS[id()]
		_tx(Vector2(20, 80 * u), "EXTRA PARTS   ◀ %s ▶" % CATS[d.kind], 17 * u, Brand.DIM)
		_tx(Vector2(20, 112 * u), d.name.to_upper(), 31 * u, Brand.CHALK)
		_tx(Vector2(20, 136 * u), d.hint, 17 * u, Brand.DIM)
	elif not ready_:
		_draw_picks(u)
	# dolda siffror
	var rep := RigStats.of(slot.build).report()
	var w := minf(230.0 * u, z.x * 0.36)
	var x := z.x - w - 20
	var y := 40 * u
	_hud.draw_rect(Rect2(x - 16, 8 * u, w + 36, (44 + 38 * rep.size()) * u), Color(0.02, 0.015, 0.015, 0.72)) # mörk botten så att siffrorna syns mot porten
	for k in rep:
		var known := slot.knows(k)
		_tx(Vector2(x, y), rep[k].name, 16 * u, Brand.CHALK if known else Color("a8a099"))
		_tx(Vector2(x, y), rep[k].value if known else "???", 16 * u, Brand.CHALK if known else Color("a8a099"), HORIZONTAL_ALIGNMENT_RIGHT, w)
		Gore.stroke(_hud, Rect2(x - 4 * u, y + 3 * u, w + 8 * u, 15 * u), 1, Color(0.16, 0.15, 0.16, 0.9), true)
		if known:
			Gore.stroke(_hud, Rect2(x - 4 * u, y + 3 * u, w + 8 * u, 15 * u), 2, Color.WHITE, false, rep[k].bar)
		else: # dimma: schablonrutor istället för stapel
			for i in 12:
				_hud.draw_rect(Rect2(x + w * i / 12.0, y + 7 * u, w / 24.0, 7 * u), Color("454a52"))
		y += 38 * u
	if not rep.keys().all(func(k): return slot.knows(k)):
		_tx(Vector2(x, y), "TEST DRIVE TO SEE THE NUMBERS", 14 * u, Brand.SPRAY[1], HORIZONTAL_ALIGNMENT_RIGHT, w)
	if _msg_t > 0.0:
		_tx(Vector2(0, z.y * 0.68), _msg, 26 * u, Brand.SPRAY[1], HORIZONTAL_ALIGNMENT_CENTER, z.x)
	if ready_:
		Gore.stroke(_hud, Rect2(z.x * 0.5 - 190 * u, z.y * 0.8 - 74 * u, 380 * u, 98 * u), 3)
		_tx(Vector2(0, z.y * 0.8), "READY", 70 * u, Brand.CHALK, HORIZONTAL_ALIGNMENT_CENTER, z.x)
	else:
		var help: Array = {
			"keyboard": ["W/S CHOOSE    A/D CHANGE    MOUSE WORKS TOO", "P TEMPLATE    B EXTRA PARTS    T TEST DRIVE    ENTER READY",
				"WASD MOVE    R/F HEIGHT    Q/E PART    SPACE PLACE    X REMOVE    M MIRROR", "B DONE WITH EXTRAS    T TEST DRIVE    ENTER READY"],
			"gamepad": ["D-PAD CHOOSE AND CHANGE", "Y TEMPLATE   X EXTRA PARTS   BACK TEST DRIVE   START READY",
				"A PLACE   B REMOVE   LB/RB PART   L3/R3 HEIGHT   X MIRROR", "Y DONE WITH EXTRAS   BACK TEST DRIVE   START READY"],
		}.get(slot.source, ["", "BUILD WITH YOUR PHONE", "", "BUILD WITH YOUR PHONE"])
		var o := 2 if _free else 0
		_tx(Vector2(20, z.y - 46 * u), help[o], 15 * u, Color("a8a099"))
		_tx(Vector2(20, z.y - 22 * u), help[o + 1], 15 * u, Brand.CHALK)
