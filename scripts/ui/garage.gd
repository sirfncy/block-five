class_name Garage
extends Control
## Alla mänskliga spelare bygger samtidigt. Botar är alltid klara.

signal test_drive
signal all_ready
signal leave

var panels: Array[GaragePanel] = []
var _wait: Label
var _gone := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Brand.theme()
	var bg := ColorRect.new()
	bg.color = Brand.ASPHALT
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	for s in Players.active():
		if not s.human() or not s.local():
			continue
		s.ready = false
		var p := GaragePanel.new()
		add_child(p)
		p.setup(s)
		p.wants_test.connect(func():
			Players.save_rigs()
			test_drive.emit())
		p.ready_changed.connect(_check)
		panels.append(p)
	_wait = Brand.label("", 24, Brand.SPRAY[1])
	_wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wait.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_wait.anchor_left = 0.0
	_wait.anchor_right = 1.0
	_wait.offset_left = 0
	_wait.offset_right = 0
	_wait.offset_top = -92
	add_child(_wait)
	resized.connect(_layout)
	_layout.call_deferred()
	Players.menu.connect(_menu)
	Phones.set_screen("garage")
	Sfx.music("menu_100")


func _layout() -> void:
	var r := SplitScreen.rects(panels.size(), size)
	for i in panels.size():
		panels[i].position = r[i].position
		panels[i].size = r[i].size


func _menu(s: PlayerSlot, a: String) -> void:
	for p in panels:
		if p.slot == s:
			p.act(a)


func _check() -> void:
	for p in panels:
		p.slot.ready = p.ready_
	if panels.all(func(p): return p.ready_):
		Players.save_rigs()


## Online väntar alla på alla. Bara värden (eller lokalt spel) går vidare.
func _process(_dt: float) -> void:
	if _gone:
		return
	var left := Players.active().filter(func(s): return s.human() and not s.ready)
	var mine_ready := panels.all(func(p): return p.ready_)
	_wait.text = ""
	if left.is_empty() and Net.rules():
		_gone = true
		all_ready.emit()
	elif mine_ready:
		_wait.text = "WAITING FOR " + ", ".join(left.map(func(s): return s.label())) if left else "THE HOST IS STARTING…"
