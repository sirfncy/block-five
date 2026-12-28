class_name SplitScreen
extends Control
## 1–4 vyer: hel, två rader, eller 2x2. Vid tre spelare visar fjärde rutan banan.

const GAP := 4.0
var views: Array[PlayerView] = []
var map: Control


func setup(list: Array[PlayerView], map_: Control) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	views = list
	map = map_
	for v in views:
		add_child(v)
	add_child(map)
	resized.connect(_layout)
	_layout.call_deferred()


func _layout() -> void:
	var z := size
	var r := rects(views.size(), z)
	for i in views.size():
		views[i].position = r[i].position
		views[i].size = r[i].size
	if views.size() == 3:
		map.position = Vector2(z.x * 0.5 + GAP * 0.5, z.y * 0.5 + GAP * 0.5)
		map.size = Vector2(z.x * 0.5, z.y * 0.5) - Vector2.ONE * GAP * 0.5
	else:
		map.visible = false


static func rects(n: int, z: Vector2) -> Array[Rect2]:
	var hx := (z.x - GAP) * 0.5
	var hy := (z.y - GAP) * 0.5
	match n:
		1: return [Rect2(Vector2.ZERO, z)]
		2: return [Rect2(0, 0, z.x, hy), Rect2(0, hy + GAP, z.x, hy)]
	return [Rect2(0, 0, hx, hy), Rect2(hx + GAP, 0, hx, hy), Rect2(0, hy + GAP, hx, hy), Rect2(hx + GAP, hy + GAP, hx, hy)]
