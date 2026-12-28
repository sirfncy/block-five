class_name PlayerView
extends Control
## En spelares ruta: egen SubViewport, kamera och HUD. Vid eliminering låses BARA den här.

var car: Car
var slot: PlayerSlot
var race: Node
var sub: SubViewport
var cam: Camera3D
var locked := false

var _tex: TextureRect
var _crush: ColorRect
var _five: Five
var _map: MiniMap
var _hud: Control
var _shake := 0.0
var _flash := 0.0
var _lock_t := 0.0
var _toast := ""
var _toast_t := 0.0
var _look := Vector3.ZERO
var _was_back := false
var _drops: Array[Vector3] = [] ## x,y,storlek: stänk på "rutan" som tonar bort
var _drop_age: Array[float] = []


func setup(car_: Car, race_: Node, world: World3D) -> void:
	car = car_
	slot = car.slot
	race = race_
	clip_contents = true
	sub = SubViewport.new()
	sub.world_3d = world
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.handle_input_locally = false
	sub.audio_listener_enable_3d = false
	add_child(sub)
	cam = Camera3D.new()
	cam.fov = 72.0
	cam.near = 0.1
	cam.far = 260.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sub.add_child(cam)
	cam.current = true
	_tex = TextureRect.new()
	_tex.texture = sub.get_texture()
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_tex.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_tex)
	_crush = ColorRect.new()
	_crush.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/crushed.gdshader")
	m.set_shader_parameter("seed", randf() * 50.0)
	_crush.material = m
	_crush.visible = false
	add_child(_crush)
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hud.draw.connect(_draw_hud)
	add_child(_hud)
	_five = Five.new()
	add_child(_five)
	_map = MiniMap.new()
	_map.race = race
	add_child(_map)
	Quality.changed.connect(_quality)
	_quality()
	resized.connect(_resize)
	car.bumped.connect(_on_bump)
	car.part_lost.connect(_on_lost)
	car.crushed.connect(_on_crushed)
	snap()


func _quality() -> void:
	Quality.apply_viewport(sub)


## Full skärmupplösning per vy, även när gränssnittet är skalat (1440p/4K).
func _resize() -> void:
	var k := get_viewport().get_screen_transform().get_scale() if is_inside_tree() else Vector2.ONE
	sub.size = Vector2i((size * k).max(Vector2(64, 64)))
	_five.position = Vector2(18, 16)
	_five.size = Vector2(1, 1) * clampf(size.y * 0.17, 52.0, 120.0)
	var mh := clampf(size.y * 0.2, 70.0, 170.0)
	_map.size = Vector2(mh * 1.5, mh)
	_map.position = Vector2(size.x - _map.size.x - 14, 14)


func snap() -> void:
	var t := car.global_transform
	_look = t.origin
	cam.global_position = t * Vector3(0, 2.7, 6.2)
	cam.look_at(t.origin + Vector3.UP * 1.1)


func toast(s: String) -> void:
	_toast = s
	_toast_t = 2.4


func _on_bump(k: float) -> void:
	_shake = minf(1.0, _shake + k * 0.8)
	_flash = maxf(_flash, k)
	if k > 0.2:
		Phones.haptic(slot.index, "hit", k)
	if car.blood_amount > 0.0 and k < 0.75:
		for i in 2:
			_drops.append(Vector3(randf(), randf(), randf_range(3, 13)))
			_drop_age.append(0.0)


func _on_lost(n: String) -> void:
	toast("TAPPADE %s!" % n.to_upper())
	_flash = 1.0
	Phones.haptic(slot.index, "part", 1.0)


func _on_crushed() -> void:
	locked = true
	_lock_t = 0.0
	_crush.visible = true
	_map.visible = false
	Phones.haptic(slot.index, "crush", 1.0)


func _process(dt: float) -> void:
	_toast_t -= dt
	_shake = maxf(0.0, _shake - dt * 2.6)
	_flash = maxf(0.0, _flash - dt * 3.0)
	for i in range(_drops.size() - 1, -1, -1):
		_drop_age[i] += dt
		if _drop_age[i] > 3.0:
			_drops.remove_at(i)
			_drop_age.remove_at(i)
	_five.lap = race.shown_lap(car)
	_five.leader = race.leader_color()
	if locked:
		_lock_t += dt
		var m: ShaderMaterial = _crush.material
		m.set_shader_parameter("amount", smoothstep(0.0, 0.5, _lock_t))
		m.set_shader_parameter("time_in", _lock_t)
		m.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
		# kameran sjunker en gång och ligger sedan stilla: vyn är låst
		if _lock_t < 1.3:
			var t := car.get_global_transform_interpolated()
			cam.global_position = cam.global_position.lerp(t.origin + Vector3(cam.global_position.x - t.origin.x, 0, cam.global_position.z - t.origin.z).normalized() * 4.2 + Vector3.UP * 1.0, dt * 3.0)
			cam.look_at(t.origin + Vector3.UP * 0.6)
			cam.rotate_object_local(Vector3.BACK, 0.22 * smoothstep(0, 1, _lock_t))
	else:
		_chase(dt)
	_hud.queue_redraw()


func _chase(dt: float) -> void:
	var t := car.get_global_transform_interpolated()
	var fwd := -t.basis.z
	fwd.y = 0
	if fwd.length() < 0.2:
		fwd = car.track.dir(car.track_s)
	fwd = fwd.normalized()
	var v := car.linear_velocity
	v.y = 0
	var heading := (fwd + v.normalized() * clampf(v.length() / 25.0, 0.0, 0.5) * (1.0 if v.dot(fwd) > 0 else 0.0)).normalized()
	var k := clampf(car.speed / 28.0, 0.0, 1.0)
	var back: bool = race.time < -1.3 or (slot == Players.kb and slot.source == "keyboard" and Input.is_physical_key_pressed(KEY_C))
	if back: # nedräkningen visar vad som väntar bakom dig, C tittar bakåt under loppet
		cam.global_position = t.origin + fwd * 4.6 + Vector3.UP * 1.9
		_look = t.origin - fwd * 6.0 + Vector3.UP * 0.9
		cam.look_at(_look)
		_was_back = true
		return
	if _was_back:
		_was_back = false
		snap()
	var want := t.origin - heading * lerpf(4.9, 6.0, k) + Vector3.UP * lerpf(2.5, 2.35, k)
	var pr := car.track.project(want)
	if absf(pr.y) > TrackPath.WALL - 0.6 and not car.track.is_corner(pr.x):
		want = car.track.point(pr.x, signf(pr.y) * (TrackPath.WALL - 0.6)) + Vector3.UP * want.y
	var w := 1.0 - exp(-dt * 9.0)
	cam.global_position = cam.global_position.lerp(want, w)
	_look = _look.lerp(t.origin + heading * 4.0 + Vector3.UP * 0.9, 1.0 - exp(-dt * 14.0))
	if cam.global_position.distance_squared_to(_look) > 0.1:
		cam.look_at(_look)
	cam.fov = lerpf(cam.fov, lerpf(68.0, 86.0, k), dt * 4.0)
	if _shake > 0.0:
		var a := _shake * _shake * 0.05
		cam.rotate_object_local(Vector3.RIGHT, randf_range(-a, a))
		cam.rotate_object_local(Vector3.BACK, randf_range(-a, a))


func _text(p: Vector2, s: String, sz: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	_hud.draw_string_outline(Brand.font(), p, s, align, w, sz, maxi(4, sz / 6), Color(Brand.ASPHALT, 0.85))
	_hud.draw_string(Brand.font(), p, s, align, w, sz, c)


func _draw_hud() -> void:
	var z := _hud.size
	var u := clampf(z.y / 450.0, 0.7, 1.8)
	var col := slot.color()
	for i in _drops.size():
		var d := _drops[i]
		_hud.draw_circle(Vector2(d.x * z.x, d.y * z.y + _drop_age[i] * 6.0), d.z * u, Color(0.3, 0.0, 0.01, 0.75 * (1.0 - _drop_age[i] / 3.0)))
	_hud.draw_rect(Rect2(Vector2.ZERO, z), col, false, 4.0 * u)
	if locked:
		_draw_locked(z, u)
		return
	if _flash > 0.02:
		for i in 6:
			_hud.draw_rect(Rect2(Vector2.ONE * i * 5 * u, z - Vector2.ONE * i * 10 * u), Color(1, 0.1, 0.05, _flash * 0.35 * (1.0 - i / 6.0)), false, 5.0 * u)
	var fx := _five.size.x * 0.72 + 30.0
	_text(Vector2(fx, 40 * u), "%s  %s" % [slot.label(), race.place_text(car)], int(28 * u), col)
	_text(Vector2(fx, 66 * u), race.status_text(car), int(18 * u), Brand.CHALK)
	# fart
	_text(Vector2(z.x - 210 * u, z.y - 24 * u), "%d" % roundi(absf(car.speed) * 3.6), int(54 * u), Brand.CHALK, HORIZONTAL_ALIGNMENT_RIGHT, 140 * u)
	_text(Vector2(z.x - 62 * u, z.y - 26 * u), "KM/H", int(17 * u), Brand.DIM)
	# svärmen
	if race.swarm.running:
		var gap: float = race.swarm.gap_to(car)
		var close := clampf(1.0 - gap / 70.0, 0.0, 1.0)
		var bw := minf(300.0 * u, z.x * 0.4)
		var r := Rect2(z.x * 0.5 - bw * 0.5, z.y - 30 * u, bw, 9 * u)
		_hud.draw_rect(r, Color(Brand.ASPHALT, 0.8))
		_hud.draw_rect(Rect2(r.position, Vector2(bw * close, r.size.y)), Brand.SPRAY[1].lerp(Brand.DANGER, close))
		_text(r.position + Vector2(0, -8 * u), "SVÄRMEN %d M" % maxi(0, roundi(gap)), int(17 * u), Brand.CHALK.lerp(Brand.DANGER, close), HORIZONTAL_ALIGNMENT_CENTER, bw)
	var danger := maxf(car.caught, car.stuck)
	if danger > 0.05:
		var bl := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02)
		var msg := "DE HAR DIG! GASA!" if car.caught >= car.stuck else "FASTKÖRD!"
		_text(Vector2(0, z.y * 0.32), msg, int(38 * u), Brand.DANGER.lerp(Brand.CHALK, bl), HORIZONTAL_ALIGNMENT_CENTER, z.x)
		_hud.draw_rect(Rect2(z.x * 0.3, z.y * 0.35, z.x * 0.4, 8 * u), Color(Brand.ASPHALT, 0.8))
		_hud.draw_rect(Rect2(z.x * 0.3, z.y * 0.35, z.x * 0.4 * danger, 8 * u), Brand.DANGER)
	# skick
	var y := z.y - 22 * u
	_bar(Vector2(20 * u, y), "KYLARE", car.radiator / 100.0, u)
	var fi: int = car.stats.front[2].i
	var fr := 0.0 if fi <= 0 else clampf(car.hp[fi] / float(Parts.DEFS[car.build.all_parts()[fi].id].hp), 0, 1)
	_bar(Vector2(20 * u, y - 26 * u), "FRONT", fr, u)
	if car.latched > 0:
		_text(Vector2(20 * u, y - 52 * u), "%d HÄNGER FAST – RYCK I RATTEN" % car.latched, int(16 * u), Brand.SPRAY[1])
	if race.swarm.running and car.lamp_count() == 0:
		_text(Vector2(20 * u, y - 72 * u), "INGA LYKTOR", int(15 * u), Brand.DIM)
	if slot.source == "phone" and not slot.connected:
		_text(Vector2(0, z.y * 0.2), "TELEFONEN TAPPADE KONTAKTEN – ÅTERANSLUTER", int(22 * u), Brand.SPRAY[1], HORIZONTAL_ALIGNMENT_CENTER, z.x)
	if _toast_t > 0.0:
		_text(Vector2(0, z.y * 0.24), _toast, int(26 * u), Color(Brand.SPRAY[0], minf(1.0, _toast_t)), HORIZONTAL_ALIGNMENT_CENTER, z.x)
	var big: String = race.big_text(car)
	if big != "":
		_text(Vector2(0, z.y * 0.52), big, int(110 * u), Brand.CHALK, HORIZONTAL_ALIGNMENT_CENTER, z.x)


func _bar(p: Vector2, name_: String, v: float, u: float) -> void:
	_text(p, name_, int(15 * u), Brand.CHALK if v > 0.3 else Brand.DANGER)
	var r := Rect2(p + Vector2(66 * u, -11 * u), Vector2(90, 9) * u)
	_hud.draw_rect(r, Color(Brand.ASPHALT, 0.8))
	_hud.draw_rect(Rect2(r.position, Vector2(r.size.x * v, r.size.y)), Brand.SPRAY[3] if v > 0.5 else (Brand.SPRAY[1] if v > 0.25 else Brand.DANGER))


func _draw_locked(z: Vector2, u: float) -> void:
	if _lock_t < 0.7:
		return
	_text(Vector2(0, z.y * 0.5), "KROSSAD", int(84 * u), Brand.CHALK, HORIZONTAL_ALIGNMENT_CENTER, z.x)
	_text(Vector2(0, z.y * 0.5 + 34 * u), "%s – VARV %d AV 5 – %d ZOMBIES MED I FALLET" % [slot.label(), car.lap(), car.zombies_hit], int(20 * u), slot.color(), HORIZONTAL_ALIGNMENT_CENTER, z.x)
