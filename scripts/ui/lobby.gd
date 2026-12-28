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


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Brand.theme()
	var bg := ColorRect.new()
	bg.color = Brand.ASPHALT
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var logo := Logo.new()
	logo.show_five = true
	_at(logo, 0.05, 0.06, 0.72, 0.33)
	var sub := Brand.label(Brand.SUBTITLE, 46, Brand.SPRAY[0])
	_at(sub, 0.05, 0.36, 0.5, 0.43)
	var tag := Brand.label(Brand.TAGLINE, 22, Brand.DIM)
	_at(tag, 0.05, 0.435, 0.6, 0.48)
	_net = Brand.label("", 24, Brand.SPRAY[3])
	_at(_net, 0.05, 0.482, 0.72, 0.525)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 14)
	_at(_cards, 0.05, 0.53, 0.72, 0.76)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_at(row, 0.05, 0.81, 0.72, 0.88)
	_start = _btn("STARTA", _go)
	_start.custom_minimum_size.x = 210
	_start.add_theme_font_size_override("font_size", 30)
	_diff = _btn("", _next_diff)
	_qual = _btn("", func(): Quality.toggle())
	_online = _btn("ONLINE", open_online)
	for b in [_start, _online, _diff, _qual]:
		row.add_child(b)
	var help := Brand.label("P1: WASD ELLER PILAR, MELLANSLAG = HANDBROMS, C = TITTA BAKÅT     F3 = MÄTVÄRDEN     F11 = HELSKÄRM", 17, Brand.DIM)
	_at(help, 0.05, 0.92, 0.9, 0.96)
	# QR-panelen
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 10)
	_at(side, 0.76, 0.08, 0.95, 0.9)
	side.add_child(Brand.label("STYR MED MOBILEN", 28))
	_qr = TextureRect.new()
	_qr.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_qr.custom_minimum_size = Vector2(280, 280)
	_qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if Phones.port:
		_qr.texture = ImageTexture.create_from_image(QrCode.image(Phones.url))
	side.add_child(_qr)
	side.add_child(Brand.label(Phones.url.trim_prefix("http://") if Phones.port else "INGEN LEDIG PORT", 24, Brand.SPRAY[1]))
	var t := Brand.label("Skanna med kameran.\nMobilen måste vara på samma wifi\nsom den här datorn.", 17, Brand.DIM)
	side.add_child(t)
	_ver = Brand.label("VERSION " + Boot.title(Boot.current), 20, Brand.CHALK)
	_at(_ver, 0.76, 0.92, 0.98, 0.96)
	if Boot.current.get("notes"):
		var news := Brand.label("NYTT: " + str(Boot.current.notes), 17, Brand.DIM)
		news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		news.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_at(news, 0.76, 0.62, 0.96, 0.79)
	_upd = _btn("", Updates.act)
	_at(_upd, 0.76, 0.81, 0.97, 0.88)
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


func _process(_dt: float) -> void:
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
	_diff.text = "SVÅRIGHET: " + Players.difficulty.to_upper()
	_qual.text = "PROFIL: " + Quality.active.to_upper()
	_diff.disabled = not Net.rules()
	_start.text = "STARTA" if Net.rules() else "VÄNTAR PÅ VÄRDEN"
	_start.disabled = not Net.rules()
	match Net.state:
		Net.HOST: _net.text = "ONLINE  ·  DU ÄR VÄRD  ·  KOD %s" % (Net.internet_code if Net.internet_code else Net.code)
		Net.CLIENT: _net.text = "ONLINE  ·  ANSLUTEN TILL VÄRDEN"
		_: _net.text = ""
	for c in _cards.get_children():
		c.queue_free()
	for s in Players.slots:
		_cards.add_child(_card(s))


func _card(s: PlayerSlot) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Brand.CONCRETE if s.active() else Color("1c1f22")
	sb.set_content_margin_all(14)
	sb.border_width_top = 8
	sb.border_color = s.color() if s.active() else Color("33373d")
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(Brand.label(s.label(), 38, s.color() if s.active() else Brand.DIM))
	var what: String = {"": "LEDIG", "keyboard": "TANGENTBORD", "phone": "TELEFON", "gamepad": "HANDKONTROLL", "bot": "BOT"}[s.source if s.source != "net" else s.what]
	if not s.connected:
		what = "TAPPAD…"
	elif s.source == "net" and not s.is_bot():
		what += "  ONLINE"
	v.add_child(Brand.label(what, 21))
	var fill := Control.new()
	fill.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(fill)
	var b: Button
	if s == Players.kb:
		if s.source == "keyboard":
			b = _btn("VÄNTAR PÅ MOBIL" if Phones.p1_prefers_phone else "TA MOBIL HÄR", func():
				Phones.p1_prefers_phone = not Phones.p1_prefers_phone
				_refresh())
		elif s.source == "phone":
			b = _btn("TILLBAKA TILL TANGENTER", func():
				Phones.p1_prefers_phone = false
				Players.set_source(s.index, "keyboard"))
	elif not Net.rules():
		pass # bara värden lägger till botar
	elif s.source == "":
		b = _btn("+ BOT", func(): Players.set_source(s.index, "bot"))
	elif s.source == "bot":
		b = _btn("TA BORT", func(): Players.set_source(s.index, ""))
	if b:
		b.add_theme_font_size_override("font_size", 16)
		v.add_child(b)
	return p
