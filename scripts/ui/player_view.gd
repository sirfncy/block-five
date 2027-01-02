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
var _bob := 0.0
var _lean := 0.0 ## kameran lutar in i kurvan
var _slide := 0.0
var _drifted := false
var _hinted := false
var _into := 0.0
var _punch := 0.0 ## bilden rycker till av en smäll
var _flash := 0.0
var _lock_t := 0.0
var _toast := ""
var _toast_t := 0.0
var _look := Vector3.ZERO
var _was_back := false
var _edge: ShaderMaterial
var _lens: ShaderMaterial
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
	_lens = ShaderMaterial.new()
	_lens.shader = preload("res://shaders/view_lens.gdshader")
	_lens.set_shader_parameter("splats", preload("res://assets/blood/splats.png"))
	_tex.material = _lens
	add_child(_tex)
	_crush = ColorRect.new()
	_crush.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/crushed.gdshader")
	m.set_shader_parameter("seed", randf() * 50.0)
	m.set_shader_parameter("view", sub.get_texture())
	for k in ["lens", "lens_time", "glass"]:
		m.set_shader_parameter(k, load("res://assets/blood/%s.png" % k))
	_crush.material = m
	_crush.visible = false
	add_child(_crush)
	var edge := ColorRect.new() # blod längs kanterna när man tar smällar
	edge.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	edge.mouse_filter = MOUSE_FILTER_IGNORE
	_edge = ShaderMaterial.new()
	_edge.shader = preload("res://shaders/ui_edge.gdshader")
	_edge.set_shader_parameter("blood_tile", preload("res://assets/blood/blood_tile.png"))
	edge.material = _edge
	add_child(edge)
	_hud = Control.new()
	_hud.material = Brand.ink(0.55)
	_hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hud.draw.connect(_draw_hud)
	add_child(_hud)
	_five = Five.new()
	_five.material = Brand.ink()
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
	_lens.set_shader_parameter("wet", 1.0 if Quality.p.glow else 0.0)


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


## En sprängning i närheten: k = 0..1.
func blast(k: float) -> void:
	_shake = minf(1.3, _shake + k * 1.25)
	_punch = maxf(_punch, k * 0.8)
	if k > 0.4:
		Phones.haptic(slot.index, "hit", k)
	Players.rumble(slot, k, k, 0.5)


func _on_bump(k: float) -> void:
	_shake = minf(1.0, _shake + k * 0.8)
	_punch = maxf(_punch, k)
	_flash = maxf(_flash, k)
	if k > 0.2:
		Phones.haptic(slot.index, "hit", k)
	Players.rumble(slot, 0.3 + 0.5 * k, k, 0.12 + 0.2 * k)
	if car.blood_amount > 0.0 and k < 0.75:
		# stänk på linsen: högst tre åt gången och mest ute i kanterna, så att vägen syns
		for i in 2 if _drops.size() < 2 else (1 if _drops.size() < 3 else 0):
			var x := randf_range(-0.02, 0.24)
			_drops.append(Vector3(x if randf() < 0.5 else 1.0 - x, randf_range(0.12, 0.85), 0.16 + 0.34 * pow(randf(), 1.6)))
			_drop_age.append(0.0)


func _on_lost(n: String) -> void:
	toast("LOST: %s!" % n.to_upper())
	_flash = 1.0
	Phones.haptic(slot.index, "part", 1.0)


func _on_crushed() -> void:
	locked = true
	_lock_t = 0.0
	_crush.visible = true
	_map.visible = false
	Phones.haptic(slot.index, "crush", 1.0)
	Players.rumble(slot, 1.0, 1.0, 0.9)


func _process(dt: float) -> void:
	_toast_t -= dt
	if not locked and (car.drift > 0.4 or car.kicked()):
		Players.rumble(slot, 0.35 if car.kicked() else 0.16, 0.0, 0.1)
	_shake = maxf(0.0, _shake - dt * 2.6)
	_flash = maxf(0.0, _flash - dt * 3.0)
	for i in range(_drops.size() - 1, -1, -1):
		_drop_age[i] += dt
		if _drop_age[i] > 3.5:
			_drops.remove_at(i)
			_drop_age.remove_at(i)
	_five.lap = race.shown_lap(car)
	_drifted = _drifted or car.drift > 0.5
	if not _drifted and not _hinted and _toast_t < -0.4 and slot.human() and race.time > 4.0 and car.speed > 9.0 and not car.out:
		if not car.track.is_corner(car.track_s) and car.track.is_corner(car.track_s + 26.0):
			_hinted = true
			toast({"keyboard": "HOLD SPACE + STEER TO DRIFT", "gamepad": "HOLD B + STEER TO DRIFT"}.get(slot.source, "HOLD DRIFT + STEER IN THE CORNER"))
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
	_edge.set_shader_parameter("flash", _flash)
	var dv := PackedVector4Array()
	var cv := PackedFloat32Array()
	for i in 3:
		var on := i < _drops.size()
		dv.append(Vector4(_drops[i].x, _drops[i].y + _drop_age[i] * _drop_age[i] * 0.006, _drops[i].z * 1.25, _drop_age[i]) if on else Vector4.ZERO)
		cv.append(int(_drops[i].x * 97.0 + 97.0) % 4 if on else 0)
	_lens.set_shader_parameter("drop", dv)
	_lens.set_shader_parameter("cell", cv)
	_lens.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	_lens.set_shader_parameter("speed", clampf(absf(car.speed) / 28.0, 0.0, 1.0))
	_edge.set_shader_parameter("hurt", 0.0 if locked else clampf(1.0 - car.radiator / 55.0, 0.0, 1.0))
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
	_slide = lerpf(_slide, car.drift, 1.0 - exp(-dt * 5.0))
	# i en sladd följer kameran färden, så att man ser bilen från sidan och vägen dit man är på väg
	var heading := (fwd + v.normalized() * lerpf(clampf(v.length() / 25.0, 0.0, 0.5), 1.7, _slide) * (1.0 if v.dot(fwd) > 0 else 0.0)).normalized()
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
	var want := t.origin - heading * lerpf(4.3, 5.1, k) + Vector3.UP * lerpf(2.15, 2.0, k)
	var pr := car.track.project(want)
	if absf(pr.y) > TrackPath.WALL - 0.6 and not car.track.is_corner(pr.x):
		want = car.track.point(pr.x, signf(pr.y) * (TrackPath.WALL - 0.6)) + Vector3.UP * want.y
	var w := 1.0 - exp(-dt * 9.0)
	cam.global_position = cam.global_position.lerp(want, w)
	# titta in i kurvan
	_into = lerpf(_into, car.steer * k * 1.1, 1.0 - exp(-dt * 4.0))
	_look = _look.lerp(t.origin + heading * 4.0 + heading.cross(Vector3.UP) * _into + Vector3.UP * 0.9, 1.0 - exp(-dt * 14.0))
	if cam.global_position.distance_squared_to(_look) > 0.1:
		cam.look_at(_look)
	_punch = maxf(0.0, _punch - dt * 4.0)
	cam.fov = lerpf(cam.fov, lerpf(66.0, 84.0, k) + 3.0 * _slide + (7.0 if car.kicked() else 0.0) - 7.0 * _punch, 1.0 - exp(-dt * (4.0 + 14.0 * _punch)))
	_lean = lerpf(_lean, clampf(car.angular_velocity.y * car.speed * 0.0026, -0.05, 0.05), 1.0 - exp(-dt * 5.0))
	cam.rotate_object_local(Vector3.BACK, _lean)
	var rough := smoothstep(0.35, 1.0, k) * 0.0011 # vägen känns i hög fart
	cam.rotate_object_local(Vector3.RIGHT, sin(_bob * 47.0) * rough + sin(_bob * 31.0) * rough)
	_bob += dt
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
	_hud.draw_rect(Rect2(Vector2.ZERO, z), Color(col, 0.9), false, 3.0 * u)
	if locked:
		_draw_locked(z, u)
		return
	var fx := _five.size.x * 0.72 + 30.0
	Gore.stroke(_hud, Rect2(fx - 12 * u, 13 * u, 62 * u, 36 * u), slot.index, col, true)
	_hud.draw_string(Brand.font(), Vector2(fx, 41 * u), slot.label(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(28 * u), Color("0d0d0e"))
	_text(Vector2(fx + 56 * u, 41 * u), race.place_text(car), int(28 * u), Brand.CHALK)
	_text(Vector2(fx, 66 * u), race.status_text(car), int(18 * u), Brand.CHALK)
	# fart
	Gore.stroke(_hud, Rect2(z.x - 196 * u, z.y - 74 * u, 190 * u, 62 * u), 1, Color(0.05, 0.045, 0.05, 0.72), true)
	_text(Vector2(z.x - 210 * u, z.y - 24 * u), "%d" % roundi(absf(car.speed) * 3.6), int(54 * u), Brand.CHALK, HORIZONTAL_ALIGNMENT_RIGHT, 140 * u)
	_text(Vector2(z.x - 62 * u, z.y - 26 * u), "KM/H", int(17 * u), Brand.DIM)
	# svärmen
	if race.swarm.running:
		var gap: float = race.swarm.gap_to(car)
		var close := clampf(1.0 - gap / 70.0, 0.0, 1.0)
		var bw := minf(300.0 * u, z.x * 0.4)
		var r := Rect2(z.x * 0.5 - bw * 0.5, z.y - 36 * u, bw, 24 * u)
		Gore.stroke(_hud, r, 0, Color(0.05, 0.045, 0.05, 0.8), true)
		var beat := 1.0 + 0.35 * close * absf(sin(Time.get_ticks_msec() * 0.001 * lerpf(2.0, 9.0, close)))
		Gore.stroke(_hud, r, 0, Color(beat, beat, beat), false, 0.04 + 0.96 * close)
	var danger := maxf(car.caught, car.stuck)
	if danger > 0.05:
		var bl := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02)
		var msg := "THEY HAVE YOU! FLOOR IT!" if car.caught >= car.stuck else "STUCK!"
		_text(Vector2(0, z.y * 0.32), msg, int(38 * u), Brand.DANGER.lerp(Brand.CHALK, bl), HORIZONTAL_ALIGNMENT_CENTER, z.x)
		var dr := Rect2(z.x * 0.3, z.y * 0.335, z.x * 0.4, 30 * u)
		Gore.stroke(_hud, dr, 2, Color(0.05, 0.045, 0.05, 0.8), true)
		Gore.stroke(_hud, dr, 2, Color.WHITE, false, danger)
	# skick
	var y := z.y - 22 * u
	_bar(Vector2(20 * u, y), "ENGINE", car.radiator / 100.0, u)
	var fi: int = car.stats.front[2].i
	var fr := 0.0 if fi <= 0 else clampf(car.hp[fi] / float(Parts.DEFS[car.build.all_parts()[fi].id].hp), 0, 1)
	_bar(Vector2(20 * u, y - 26 * u), "FRONT", fr, u)
	if car.latched > 0:
		_text(Vector2(20 * u, y - 52 * u), "%d HANGING ON – JERK THE WHEEL" % car.latched, int(16 * u), Brand.SPRAY[1])
	if race.swarm.running and car.lamp_count() == 0:
		_text(Vector2(20 * u, y - 72 * u), "NO LIGHTS", int(15 * u), Brand.DIM)
	if slot.source == "phone" and not slot.connected:
		_text(Vector2(0, z.y * 0.2), "PHONE LOST CONNECTION – RECONNECTING", int(22 * u), Brand.SPRAY[1], HORIZONTAL_ALIGNMENT_CENTER, z.x)
	if _toast_t > 0.0:
		_text(Vector2(0, z.y * 0.24), _toast, int(26 * u), Color(Brand.SPRAY[0], minf(1.0, _toast_t)), HORIZONTAL_ALIGNMENT_CENTER, z.x)
	var big: String = race.big_text(car)
	if big != "":
		var by := z.y * (0.37 if race.time < 0.0 and not race.test_mode else 0.52) # nedräkningen får inte skymma föraren
		var bw2 := maxf((110.0 + 52.0 * big.length()) * u, 330.0 * u)
		Gore.stroke(_hud, Rect2(z.x * 0.5 - bw2 * 0.5, by - 98 * u, bw2, 124 * u), big.length())
		_text(Vector2(0, by), big, int(110 * u), Brand.CHALK, HORIZONTAL_ALIGNMENT_CENTER, z.x)


func _bar(p: Vector2, name_: String, v: float, u: float) -> void:
	_text(p, name_, int(15 * u), Brand.CHALK if v > 0.3 else Brand.DANGER)
	var r := Rect2(p + Vector2(60 * u, -16 * u), Vector2(112, 20) * u)
	Gore.stroke(_hud, r, 3, Color(0.05, 0.045, 0.05, 0.8), true)
	if v > 0.0:
		Gore.stroke(_hud, r, 3, Brand.CHALK if v > 0.5 else (Brand.SPRAY[1] if v > 0.25 else Brand.DANGER), true, 0.05 + 0.95 * v)


func _draw_locked(z: Vector2, u: float) -> void:
	if _lock_t < 0.7:
		return
	# texten dunkar in: stor och genomskinlig först, sedan på plats
	var grow := smoothstep(0.0, 1.0, (_lock_t - 0.7) / 0.18)
	var big := int(84 * u * lerpf(1.7, 1.0, grow))
	_hud.draw_string(Brand.font(), Vector2(3 * u, z.y * 0.5 + 5 * u), "CRUSHED", HORIZONTAL_ALIGNMENT_CENTER, z.x, big, Color(0, 0, 0, 0.6 * grow))
	_text(Vector2(0, z.y * 0.5), "CRUSHED", big, Color(Brand.CHALK, grow), HORIZONTAL_ALIGNMENT_CENTER, z.x)
	if grow < 1.0:
		return
	_text(Vector2(0, z.y * 0.5 + 52 * u), "%s – LAP %d OF 5 – TOOK %d %s DOWN WITH YOU" % [slot.label(), car.lap(), car.zombies_hit, "ZOMBIE" if car.zombies_hit == 1 else "ZOMBIES"], int(20 * u), Brand.CHALK, HORIZONTAL_ALIGNMENT_CENTER, z.x)
