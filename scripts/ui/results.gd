class_name Results
extends Control

signal again
signal garage
signal lobby

var _stage: Stage
var _t := 0.0


func setup(list: Array) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Brand.theme()
	_stage = Stage.new()
	add_child(_stage)
	if not list.is_empty():
		var top: Dictionary = list[0]
		_stage.show_car(top.slot.build, top.slot.color(), 1.0, 0.55 if top.done else 1.0)
	Gore.shade(self, 0.97, 0.7)
	Gore.drips(self, 0.3)
	var logo := Logo.new()
	logo.sprayed = list.map(func(r): return {"color": r.slot.color(), "progress": 1.0})
	logo.anchor_left = 0.035
	logo.anchor_right = 0.4
	logo.anchor_top = 0.055
	logo.anchor_bottom = 0.21
	add_child(logo)
	var v := VBoxContainer.new()
	v.anchor_left = 0.04
	v.anchor_right = 0.6
	v.anchor_top = 0.35
	v.anchor_bottom = 0.93
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var alive := list.filter(func(r): return r.done).size()
	v.add_child(Brand.label("NOBODY SURVIVED" if alive == 0 else "%d SURVIVED" % alive, 52, Brand.DANGER if alive == 0 else Brand.CHALK))
	var won := awards(list)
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
		n.custom_minimum_size.x = 130
		h.add_child(n)
		var t := Brand.label("FINISHED  %s" % Race.clock(r.time) if r.done else "CRUSHED ON LAP %d" % r.lap, 28, Brand.CHALK if r.done else Brand.DANGER)
		t.custom_minimum_size.x = 310
		h.add_child(t)
		var info := VBoxContainer.new()
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_theme_constant_override("separation", -4)
		if won[i] != "":
			info.add_child(Brand.label(won[i], 24, Brand.SPRAY[1]))
		info.add_child(Brand.label("%d %s   %d %s" % [r.hits, "zombie" if r.hits == 1 else "zombies", r.lost, "part lost" if r.lost == 1 else "parts lost"], 20, Color("b5aeaa")))
		h.add_child(info)
		v.add_child(box)
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	if not Net.rules():
		row.add_child(Brand.label("WAITING FOR HOST…", 30, Brand.SPRAY[1]))
	for b in [["RACE AGAIN", again], ["GARAGE", garage], ["LOBBY", lobby]] if Net.rules() else []:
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


## Högst en utmärkelse per spelare. Den som är ensam om något får den.
static func awards(list: Array) -> Array[String]:
	var out: Array[String] = []
	out.resize(list.size())
	out.fill("")
	if list.size() < 2:
		return out
	for a: Array in [["hits", "MOST ZOMBIES"], ["lost", "BIGGEST WRECK"]]:
		var best := 0
		for r in list:
			best = maxi(best, r[a[0]])
		var who := range(list.size()).filter(func(i: int) -> bool: return list[i][a[0]] == best)
		if best > 0 and who.size() == 1 and out[who[0]] == "":
			out[who[0]] = a[1]
	for i in list.size():
		if out[i] == "" and list[i].done and list[i].lost == 0:
			out[i] = "NOT A SCRATCH"
	return out


func _ready() -> void:
	_process(0.0)


func _process(dt: float) -> void:
	_t += dt
	_stage.orbit(0.62 + sin(_t * 0.14) * 0.22, 6.6, 1.25, Vector3(0, 0.55, 0), -2.05)
