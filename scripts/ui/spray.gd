class_name Spray
extends Control
## Färgval och sprayschablon precis före start: bilen OCH nedre delen av BLOCK FIVE lackas.

signal sprayed

const TIME := 1.5
var _items: Array[Dictionary] = []
var _logo: Logo
var _hold := 0.0
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Gore.wall(self, 1.5)
	Gore.drips(self, 0.22)
	_logo = Logo.new()
	_logo.anchor_left = 0.1
	_logo.anchor_right = 0.9
	_logo.anchor_top = 0.06
	_logo.anchor_bottom = 0.4
	add_child(_logo)
	var list := Players.active()
	for i in list.size():
		var s := list[i]
		if s.local():
			s.sprayed = false
		var sub := SubViewport.new()
		sub.own_world_3d = true
		sub.transparent_bg = true
		sub.msaa_3d = Viewport.MSAA_4X
		sub.size = Vector2i(720, 520)
		add_child(sub)
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		var sky := Sky.new()
		var sm := PanoramaSkyMaterial.new()
		sm.panorama = preload("res://assets/sky/festival_island_dusk_2k.hdr")
		sky.sky_material = sm
		env.sky = sky
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.7
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_exposure = 1.35
		var cam := Camera3D.new()
		cam.environment = env
		cam.fov = 28 if list.size() < 4 else 22
		cam.position = Vector3(-4.6, 2.5, -5.4)
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		sub.add_child(cam)
		cam.look_at(Vector3(0, 0.3, 0))
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-45, 200, 0)
		sun.light_energy = 1.7
		sun.light_color = Color("ffe0bd")
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 14.0
		sub.add_child(sun)
		var car := CarVisual.new()
		sub.add_child(car)
		car.setup(s.build, s.color(), 0.0)
		car.settle(s.build)
		var tex := TextureRect.new()
		tex.texture = sub.get_texture()
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.anchor_left = float(i) / list.size()
		tex.anchor_right = float(i + 1) / list.size()
		tex.anchor_top = 0.42
		tex.anchor_bottom = 0.86
		add_child(tex)
		tex.resized.connect(func():
			var k := get_viewport().get_screen_transform().get_scale()
			sub.size = Vector2i((tex.size * k).max(Vector2(64, 64))))
		var l := Brand.label("", 24)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.anchor_left = tex.anchor_left
		l.anchor_right = tex.anchor_right
		l.anchor_top = 0.87
		l.anchor_bottom = 0.96
		add_child(l)
		_items.append({"slot": s, "car": car, "label": l, "p": 0.0, "go": false, "bot": 0.6 + i * 0.3})
	Players.menu.connect(_menu)
	Phones.set_screen("spray")
	_update()


func _menu(s: PlayerSlot, a: String) -> void:
	for it in _items:
		if it.slot != s or it.go or not s.local():
			continue
		if a in ["left", "right", "prev", "next"]:
			_shift(it, 1 if a in ["right", "next"] else -1)
		elif a in ["ok", "done", "up"]:
			_go(it)
	_update()


## Nästa färg som ingen annan har. Två bilar kan aldrig få samma.
func _shift(it: Dictionary, d: int) -> void:
	it.slot.set_meta("claim", Time.get_ticks_msec())
	var taken := _items.filter(func(o): return o != it).map(func(o): return o.slot.color_id)
	var c: int = it.slot.color_id
	for k in 5:
		c = posmod(c + d, 5)
		if not c in taken:
			break
	it.slot.color_id = c
	it.car.mat.set_shader_parameter("spray", it.slot.color())
	Phones.tell_slot(it.slot.index)
	Sfx.play("click", 0.6)


func _go(it: Dictionary) -> void:
	it.go = true
	if it.slot.local():
		it.slot.sprayed = true
	Sfx.play("spray", 0.8)
	Phones.haptic(it.slot.index, "hit", 0.3)


func _update() -> void:
	for it in _items:
		var s: PlayerSlot = it.slot
		var help := "◀ %s ▶   %s" % [Brand.SPRAY_NAMES[s.color_id], "MELLANSLAG = SPRAYA" if s.source == "keyboard" else "OK = SPRAYA"]
		it.label.text = "%s  %s" % [s.label(), Brand.SPRAY_NAMES[s.color_id] if it.go or not s.human() or not s.local() else help]
		it.label.add_theme_color_override("font_color", s.color())


func _process(dt: float) -> void:
	_t += dt
	var done := true
	for it in _items:
		if it.slot.color_id != it.get("shown", -1): # färgen kan bytas från en annan dator
			it.shown = it.slot.color_id
			it.car.mat.set_shader_parameter("spray", it.slot.color())
			_update()
		if it.slot.source == "net" and not it.slot.is_bot() and it.slot.sprayed and not it.go:
			_go(it)
			_update()
		if it.slot.is_bot() and not it.go and _t > it.bot:
			_go(it)
			_update()
		if _t > 25.0 and not it.go: # ingen får blockera starten
			_go(it)
			_update()
		if it.go:
			it.p = minf(1.0, it.p + dt / TIME)
			it.car.spray(it.p)
		it.car.rotation.y = sin(_t * 0.6) * 0.25
		done = done and it.p >= 1.0
	_logo.sprayed = _items.map(func(it): return {"color": it.slot.color(), "progress": it.p})
	if done:
		_hold += dt
		if _hold > 0.9:
			set_process(false)
			sprayed.emit()
