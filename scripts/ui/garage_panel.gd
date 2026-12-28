class_name GaragePanel
extends Control
## En spelares verkstad: rutnätsbygge med 3D-förhandsvisning och dolda stats.

signal wants_test
signal ready_changed

const CATS := {"wheel": "HJUL", "axle": "CHASSI", "beam": "CHASSI", "front": "FRONT", "weight": "VIKT", "engine": "MOTOR", "spoiler": "SPOILER", "lamp": "LYKTA"}

var slot: PlayerSlot
var ready_ := false
var compact := false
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


func setup(s: PlayerSlot) -> void:
	slot = s
	clip_contents = true
	_sub = SubViewport.new()
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sub.msaa_3d = Viewport.MSAA_4X
	add_child(_sub)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b1e21")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("aab2c4")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_sub.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50, 40, 0)
	key.light_energy = 1.3
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 14.0
	_sub.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-3, 2.2, -3)
	rim.light_color = s.color()
	rim.light_energy = 3.0
	rim.omni_range = 9.0
	_sub.add_child(rim)
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_.mesh = pm
	floor_.position.y = -0.36
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://shaders/asphalt.gdshader")
	Mats.feed(fm, "surf", "concrete_floor_worn_001")
	fm.set_shader_parameter("tint", Color("8b8f96"))
	fm.set_shader_parameter("wetness", 0.35)
	fm.set_shader_parameter("cracks", 0.0)
	floor_.material_override = fm
	_sub.add_child(floor_)
	_rig = Node3D.new()
	_rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sub.add_child(_rig)
	_vis = CarVisual.new()
	_rig.add_child(_vis)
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
	_cam = Camera3D.new()
	_cam.fov = 38.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sub.add_child(_cam)
	_tex = TextureRect.new()
	_tex.texture = _sub.get_texture()
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_tex.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_tex)
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hud.mouse_filter = MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	add_child(_hud)
	resized.connect(func():
		var k := get_viewport().get_screen_transform().get_scale()
		_sub.size = Vector2i((size * k).max(Vector2(64, 64))))
	_rebuild()


func _rebuild() -> void:
	_vis.setup(slot.build, slot.color(), 0.0)
	_refresh_ghost()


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
			say("SPEGLING " + ("PÅ" if _mirror else "AV"))
		"preset":
			slot.preset = (slot.preset + 1) % Build.PRESETS.size()
			var n: String = Build.PRESETS.keys()[slot.preset]
			slot.build = Build.preset(n)
			say("MALL: " + n)
			_vis.setup(slot.build, slot.color(), 0.0)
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
		say("MINST TRE HJUL, TACK")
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
	_vis.setup(slot.build, slot.color(), 0.0)


func _remove() -> void:
	var before := slot.build.parts.size()
	var occ := slot.build.occupancy()
	for c in Parts.cells(id(), _at): # ta bort det som markören rör vid
		if occ.get(c, 0) > 0:
			slot.build.remove_at(c)
			var m := Vector3i(Parts.GRID.x - 1 - c.x, c.y, c.z)
			if _mirror and slot.build.occupancy().get(m, 0) > 0:
				slot.build.remove_at(m)
			break
	var n := before - slot.build.parts.size()
	if n > 0:
		Sfx.play("thud", 0.5)
		if n > 2:
			say("%d DELAR FÖLL AV" % n)
		_vis.setup(slot.build, slot.color(), 0.0)
	else:
		say("INGET ATT TA BORT HÄR")


## Mus (P1): peka på rutnätet, vänsterklick sätter dit, högerklick tar bort, hjul byter del.
func _gui_input(e: InputEvent) -> void:
	if slot != Players.kb:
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
	# kameran gungar lugnt så att alla sidor syns, men framåt är alltid uppåt på skärmen
	_spin = 0.62 + sin(_t * 0.35) * (0.1 if _hover else 0.28)
	if ready_:
		_spin = _t * 0.9
	var r := 5.9 if size.x > size.y * 1.1 else 7.6
	_cam.position = Vector3(sin(_spin) * r, 3.9, cos(_spin) * r)
	_cam.look_at(Vector3(0, 0.15, 0))
	_cam.h_offset = 0.0
	_ghost.visible = not ready_
	_ghost_box.visible = not ready_
	_grid.visible = not ready_
	_hud.queue_redraw()


func _tx(p: Vector2, s: String, sz: float, c := Brand.CHALK, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	_hud.draw_string_outline(Brand.font(), p, s, al, w, int(sz), 5, Color(Brand.ASPHALT, 0.8))
	_hud.draw_string(Brand.font(), p, s, al, w, int(sz), c)


func _draw_hud() -> void:
	var z := _hud.size
	var u := clampf(z.y / 700.0, 0.62, 1.4)
	var col := slot.color()
	_hud.draw_rect(Rect2(0, 0, z.x, 6 * u), col)
	_tx(Vector2(20, 46 * u), slot.label(), 40 * u, col)
	_tx(Vector2(20 + 62 * u, 46 * u), "GARAGE", 40 * u)
	# vald del
	var d: Dictionary = Parts.DEFS[id()]
	_tx(Vector2(20, 80 * u), "◀ %s ▶" % CATS[d.kind], 17 * u, Brand.DIM)
	_tx(Vector2(20, 112 * u), d.name.to_upper(), 31 * u, Brand.CHALK)
	_tx(Vector2(20, 136 * u), d.hint, 17 * u, Brand.DIM)
	# dolda siffror
	var rep := RigStats.of(slot.build).report()
	var w := minf(230.0 * u, z.x * 0.36)
	var x := z.x - w - 20
	var y := 40 * u
	for k in rep:
		var known := slot.knows(k)
		_tx(Vector2(x, y), rep[k].name, 16 * u, Brand.CHALK if known else Brand.DIM)
		_tx(Vector2(x, y), rep[k].value if known else "???", 16 * u, Brand.CHALK if known else Brand.DIM, HORIZONTAL_ALIGNMENT_RIGHT, w)
		_hud.draw_rect(Rect2(x, y + 7 * u, w, 7 * u), Color("33373d"))
		if known:
			_hud.draw_rect(Rect2(x, y + 7 * u, w * rep[k].bar, 7 * u), col)
		else: # dimma: schablonrutor istället för stapel
			for i in 12:
				_hud.draw_rect(Rect2(x + w * i / 12.0, y + 7 * u, w / 24.0, 7 * u), Color("454a52"))
		y += 38 * u
	if not rep.keys().all(func(k): return slot.knows(k)):
		_tx(Vector2(x, y), "TESTKÖR FÖR ATT SE SIFFRORNA", 14 * u, Brand.SPRAY[1], HORIZONTAL_ALIGNMENT_RIGHT, w)
	if _msg_t > 0.0:
		_tx(Vector2(0, z.y * 0.68), _msg, 26 * u, Brand.SPRAY[1], HORIZONTAL_ALIGNMENT_CENTER, z.x)
	if ready_:
		_tx(Vector2(0, z.y * 0.8), "KLAR", 70 * u, col, HORIZONTAL_ALIGNMENT_CENTER, z.x)
	elif slot.source == "keyboard":
		_tx(Vector2(20, z.y - 46 * u), "WASD FLYTTA    R/F HÖJD    Q/E BYT DEL    MELLANSLAG SÄTT DIT    X TA BORT    MUS FUNKAR OCKSÅ", 15 * u, Brand.DIM)
		_tx(Vector2(20, z.y - 22 * u), "M SPEGLA    P MALL    T TESTKÖR    ENTER KLAR", 15 * u, Brand.CHALK)
	elif slot.source == "gamepad":
		_tx(Vector2(20, z.y - 22 * u), "A SÄTT DIT   B TA BORT   LB/RB DEL   L3/R3 HÖJD   Y MALL   BACK TESTKÖR   START KLAR", 15 * u, Brand.DIM)
	else:
		_tx(Vector2(20, z.y - 22 * u), "BYGG MED MOBILEN", 15 * u, Brand.DIM)
