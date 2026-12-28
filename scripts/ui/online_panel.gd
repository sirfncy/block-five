class_name OnlinePanel
extends Control
## Starta som värd eller anslut med rumskod. Läggs ovanpå lobbyn.

var _box: VBoxContainer
var _msg := ""
var _field: LineEdit


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Brand.theme()
	var dim := ColorRect.new()
	dim.color = Color(Brand.ASPHALT, 0.9)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	_box = VBoxContainer.new()
	_box.anchor_left = 0.24
	_box.anchor_right = 0.76
	_box.anchor_top = 0.14
	_box.anchor_bottom = 0.9
	_box.add_theme_constant_override("separation", 14)
	add_child(_box)
	Net.changed.connect(_build)
	_build()


func close() -> void:
	queue_free()


func show_error(s: String) -> void:
	_msg = s
	_build()


func _btn(text: String, f: Callable, big := false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 28 if big else 20)
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.pressed.connect(func(): Sfx.play("click", 0.6))
	b.pressed.connect(f)
	return b


func _text(s: String, size := 19, c := Brand.DIM) -> Label:
	var l := Brand.label(s, size, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(l)
	return l


func _row(list: Array) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	for c in list:
		h.add_child(c)
	_box.add_child(h)


func _code(title: String, code: String, hint: String) -> void:
	_text(title, 19)
	var l := Brand.label(code, 64, Brand.SPRAY[1])
	_row([l, _btn("KOPIERA", func(): DisplayServer.clipboard_set(code))])
	_text(hint, 17)


func _build() -> void:
	for c in _box.get_children():
		c.queue_free()
	_box.add_child(Brand.label("SPELA ONLINE", 58))
	match Net.state:
		Net.OFF:
			_text("En av er är värd, de andra ansluter med en kod. Upp till fyra spelare totalt, även flera per dator.", 20, Brand.CHALK)
			var h := _btn("STARTA SOM VÄRD", func():
				_msg = ""
				Net.host(), true)
			_box.add_child(h)
			_text("ELLER SKRIV KODEN DU FÅTT", 19)
			_field = LineEdit.new()
			_field.placeholder_text = "XXXXX-XXXXX"
			_field.custom_minimum_size = Vector2(430, 0)
			_field.max_length = 40
			_field.add_theme_font_override("font", Brand.font())
			_field.add_theme_font_size_override("font_size", 40)
			_field.text_submitted.connect(func(_s): _join())
			_row([_field, _btn("ANSLUT", _join, true)])
			h.grab_focus.call_deferred()
		Net.JOINING:
			_text("ANSLUTER…", 34, Brand.SPRAY[1])
			_box.add_child(_btn("AVBRYT", Net.leave))
		Net.HOST:
			_code("KOD PÅ SAMMA NÄTVERK", Net.code, "Koden innehåller den här datorns adress, dela den bara med dem du vill spela med.")
			if Net.tailnet_ip() != "":
				_text("KOD VIA TAILSCALE: " + Net.make_code(Net.tailnet_ip(), Net.port), 26, Brand.SPRAY[3])
			if Net.internet == "open":
				_code("KOD ÖVER INTERNET", Net.internet_code, Net.internet_msg)
			else:
				if Net.internet != "":
					_text(Net.internet_msg, 20, Brand.SPRAY[1] if Net.internet == "working" else Brand.DANGER)
				if Net.internet != "working":
					_box.add_child(_btn("ÖPPNA FÖR INTERNET", Net.open_internet))
					_text("Ber din router släppa in spelet (UDP %d) tills du slutar vara värd." % Net.port, 17)
			_text("%d ANSLUTEN DATOR" % Net.joined() if Net.joined() == 1 else "%d ANSLUTNA DATORER" % Net.joined(), 26, Brand.CHALK)
			_row([_btn("TILL LOBBYN", close, true), _btn("SLUTA VARA VÄRD", Net.leave)])
		Net.CLIENT:
			_text("ANSLUTEN. VÄRDEN STARTAR SPELET.", 30, Brand.SPRAY[3])
			_row([_btn("TILL LOBBYN", close, true), _btn("LÄMNA SPELET", Net.leave)])
	if _msg != "" and Net.state == Net.OFF:
		_text(_msg, 24, Brand.DANGER)
	if Net.state in [Net.OFF, Net.JOINING]:
		_box.add_child(_btn("TILLBAKA", func():
			if Net.state == Net.JOINING:
				Net.leave()
			close()))


func _join() -> void:
	_msg = Net.join(_field.text)
	if _msg != "":
		_build()
