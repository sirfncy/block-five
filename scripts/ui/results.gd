class_name Results
extends Control

signal again
signal garage
signal lobby


func setup(list: Array) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Brand.theme()
	Gore.wall(self)
	Gore.drips(self, 0.34)
	var logo := Logo.new()
	logo.sprayed = list.map(func(r): return {"color": r.slot.color(), "progress": 1.0})
	logo.anchor_left = 0.3
	logo.anchor_right = 0.7
	logo.anchor_top = 0.045
	logo.anchor_bottom = 0.19
	add_child(logo)
	var v := VBoxContainer.new()
	v.anchor_left = 0.18
	v.anchor_right = 0.82
	v.anchor_top = 0.35
	v.anchor_bottom = 0.93
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var alive := list.filter(func(r): return r.done).size()
	v.add_child(Brand.label("INGEN ÖVERLEVDE" if alive == 0 else "%d ÖVERLEVDE" % alive, 52, Brand.DANGER if alive == 0 else Brand.CHALK))
	for i in list.size():
		var r: Dictionary = list[i]
		var box := PanelContainer.new()
		var sb := Gore.panel(r.slot.color())
		sb.set_content_margin_all(7)
		sb.content_margin_left = 18
		box.add_theme_stylebox_override("panel", sb)
		var h := HBoxContainer.new()
		box.add_child(h)
		h.add_theme_constant_override("separation", 26)
		var a := Brand.label("%d" % (i + 1), 44, r.slot.color())
		a.custom_minimum_size.x = 46
		h.add_child(a)
		var n := Brand.label("%s%s" % [r.slot.label(), "  BOT" if r.slot.is_bot() else ""], 32)
		n.custom_minimum_size.x = 150
		h.add_child(n)
		var t := Brand.label("I MÅL  %s" % Race.clock(r.time) if r.done else "KROSSAD PÅ VARV %d" % r.lap, 28, Brand.CHALK if r.done else Brand.DANGER)
		t.custom_minimum_size.x = 340
		h.add_child(t)
		h.add_child(Brand.label("%d zombies   %d tappade delar" % [r.hits, r.lost], 22, Color("a39d99")))
		v.add_child(box)
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	if not Net.rules():
		row.add_child(Brand.label("VÄNTAR PÅ VÄRDEN…", 30, Brand.SPRAY[1]))
	for b in [["KÖR IGEN", again], ["GARAGET", garage], ["LOBBYN", lobby]] if Net.rules() else []:
		var q := Button.new()
		q.text = b[0]
		q.add_theme_font_size_override("font_size", 28)
		q.pressed.connect(func(): b[1].emit())
		row.add_child(q)
	if Net.rules():
		row.get_child(0).grab_focus.call_deferred()
	Players.menu.connect(func(s: PlayerSlot, act: String) -> void:
		if s.source in ["phone", "gamepad"] and Net.rules():
			if act in ["ok", "done"]:
				again.emit()
			elif act in ["left", "right", "back"]:
				garage.emit())
	Phones.set_screen("results")
	Sfx.music("menu_100")
