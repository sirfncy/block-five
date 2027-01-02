class_name Lobby
extends Control
## Startskärm: logga, fyra platser, QR-kod, svårighet och kvalitetsprofil.

signal go

var _cards: HBoxContainer
var _diff: Button
var _qual: Button
var _qr: TextureRect
var _start: Button
var _net: Label
var _online: Button
var panel: OnlinePanel
var _ver: Label
var _upd: Button
var _stage: Stage
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Brand.theme()
	_stage = Stage.new()
	add_child(_stage)
	Gore.shade(self)
	Gore.drips(self, 0.3, 0.3)
	var logo := Logo.new()
	_at(logo, 0.035, 0.07, 0.56, 0.3)
	var tag := Brand.label(Brand.TAGLINE, 21, Color("b9b4b0"))
	_at(tag, 0.045, 0.445, 0.5, 0.485)
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 12)
	_at(menu, 0.04, 0.505, 0.27, 0.76)
	_start = _btn("START", _go)
	_start.add_theme_font_size_override("font_size", 40)
	_diff = _btn("", _next_diff)
	_qual = _btn("", func(): Quality.toggle())
	_online = _btn("PLAY ONLINE", open_online)
	for b in [_start, _online, _diff, _qual]:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		menu.add_child(b)
	_net = Brand.label("", 24, Brand.SPRAY[3])
	_at(_net, 0.3, 0.725, 0.75, 0.765)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 14)
	_at(_cards, 0.04, 0.785, 0.745, 0.935)
	var help := Brand.label("P1: WASD OR ARROWS, SPACE + STEER = DRIFT, C = LOOK BACK     F3 = STATS     F11 = FULLSCREEN", 16, Color("8d8884"))
	_at(help, 0.045, 0.952, 0.9, 0.985)
	# QR-panelen
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 10)
	_at(side, 0.79, 0.12, 0.965, 0.7)
	side.add_child(Brand.label("USE YOUR PHONE", 28))
	_qr = TextureRect.new()
	_qr.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_qr.custom_minimum_size = Vector2(250, 250)
	_qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if Phones.port:
		_qr.texture = ImageTexture.create_from_image(QrCode.image(Phones.url))
	var frame := PanelContainer.new()
	var fb := StyleBoxFlat.new()
	fb.bg_color = Color("ece7df")
	fb.set_content_margin_all(6)
	fb.shadow_color = Color(0, 0, 0, 0.6)
	fb.shadow_size = 18
	frame.add_theme_stylebox_override("panel", fb)
	frame.size_flags_horizontal = SIZE_SHRINK_BEGIN
	frame.add_child(_qr)
	side.add_child(frame)
	side.add_child(Brand.label(Phones.url.trim_prefix("http://") if Phones.port else "NO FREE PORT", 24, Brand.SPRAY[1]))
	var t := Brand.label("Scan with your camera.\nThe phone must be on the same\nWi-Fi as this computer.", 19, Color("ded6ca"))
	side.add_child(t)
	_ver = Brand.label("VERSION " + Boot.title(Boot.current), 20, Brand.CHALK)
	_at(_ver, 0.79, 0.952, 0.98, 0.985)
	if Boot.current.get("notes"):
		var news := Brand.label("NEW: " + _short(str(Boot.current.notes)), 18, Color("ded6ca"))
		news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		news.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_at(news, 0.79, 0.76, 0.97, 0.935)
	_upd = _btn("", Updates.act)
	_at(_upd, 0.79, 0.67, 0.97, 0.735)
	Updates.poke()
	Players.roster_changed.connect(_refresh)
	Phones.clients_changed.connect(_refresh)
	Quality.changed.connect(_refresh)
	Net.changed.connect(_refresh)
	Players.menu.connect(_menu)
	_refresh()
	_start.grab_focus()
	Phones.set_screen("lobby")
	Sfx.music("menu_100")


## Hela meningar, så många som får plats ovanför versionsnumret.
static func _short(s: String) -> String:
	var out := ""
	for m in s.split(". ", false):
		var more: String = out + (" " if out else "") + m.trim_suffix(".") + "."
		if more.length() > 185:
			break
		out = more
	return out if out else s.left(180) + "…"


func _process(dt: float) -> void:
	_t += dt
	_stage.orbit(0.75 + sin(_t * 0.16) * 0.22, 5.6, 1.15 + sin(_t * 0.11) * 0.15, Vector3(0, 0.42, 0), -0.25)
	_upd.visible = Updates.state != ""
	_upd.disabled = Updates.state == "loading"
	_upd.text = Updates.text()


func _at(c: Control, l: float, t: float, r: float, b: float) -> void:
	c.anchor_left = l
	c.anchor_top = t
	c.anchor_right = r
	c.anchor_bottom = b
	add_child(c)


func _btn(text: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func(): Sfx.play("click", 0.6))
	b.pressed.connect(f)
	return b


func _go() -> void:
	if Net.rules():
		go.emit()


func open_online() -> void:
	if not is_instance_valid(panel):
		panel = OnlinePanel.new()
		add_child(panel)
		panel.tree_exited.connect(func(): if is_inside_tree(): _start.grab_focus.call_deferred())


func _next_diff() -> void:
	if not Net.rules():
		return
	var k := Swarm.LEVELS.keys()
	Players.difficulty = k[(k.find(Players.difficulty) + 1) % k.size()]
	_refresh()


func _menu(s: PlayerSlot, a: String) -> void:
	if (s.source == "phone" or s.source == "gamepad") and not is_instance_valid(panel):
		match a:
			"ok", "done": _go()
			"left", "right": _next_diff()


func _refresh() -> void:
	_diff.text = "DIFFICULTY: " + Players.difficulty.to_upper()
	_qual.text = "GRAPHICS: " + str(Quality.p.label)
	_diff.disabled = not Net.rules()
	_start.text = "START" if Net.rules() else "WAITING FOR HOST"
	_start.disabled = not Net.rules()
	match Net.state:
		Net.HOST: _net.text = "ONLINE  ·  YOU ARE HOSTING  ·  CODE %s" % (Net.internet_code if Net.internet_code else Net.code)
		Net.CLIENT: _net.text = "ONLINE  ·  CONNECTED TO HOST"
		_: _net.text = ""
	var me: PlayerSlot = Players.slots[0]
	_stage.show_car(me.build, me.color(), 1.0, 0.42)
	for c in _cards.get_children():
		c.queue_free()
	for s in Players.slots:
		_cards.add_child(_card(s))


func _card(s: PlayerSlot) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Gore.panel(s.color() if s.active() else Color("3a3638")))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	var name_ := Brand.label(s.label(), 34, Color("0d0d0e") if s.active() else Brand.DIM)
	name_.remove_theme_color_override("font_shadow_color")
	name_.custom_minimum_size.x = 118
	if s.active(): # spelarens sprayfärg som penseldrag bakom namnet
		var sb := Gore.box(s.index, s.color())
		sb.content_margin_left = 18
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		name_.add_theme_stylebox_override("normal", sb)
	name_.size_flags_horizontal = SIZE_SHRINK_BEGIN
	v.add_child(name_)
	var what: String = {"": "OPEN", "keyboard": "KEYBOARD", "phone": "PHONE", "gamepad": "GAMEPAD", "bot": "BOT"}[s.source if s.source != "net" else s.what]
	if not s.connected:
		what = "LOST…"
	elif s.source == "net" and not s.is_bot():
		what += "  ONLINE"
	v.add_child(Brand.label(what, 20, Brand.CHALK if s.active() else Brand.DIM))
	var fill := Control.new()
	fill.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(fill)
	var b: Button
	if s == Players.kb:
		if s.source == "keyboard":
			b = _btn("WAITING FOR PHONE" if Phones.p1_prefers_phone else "USE PHONE HERE", func():
				Phones.p1_prefers_phone = not Phones.p1_prefers_phone
				_refresh())
		elif s.source == "phone":
			b = _btn("BACK TO KEYBOARD", func():
				Phones.p1_prefers_phone = false
				Players.set_source(s.index, "keyboard"))
	elif not Net.rules():
		pass # bara värden lägger till botar
	elif s.source == "":
		b = _btn("+ BOT", func(): Players.set_source(s.index, "bot"))
	elif s.source == "bot":
		b = _btn("REMOVE", func(): Players.set_source(s.index, ""))
	if b:
		b.add_theme_font_size_override("font_size", 16)
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		v.add_child(b)
	return p
