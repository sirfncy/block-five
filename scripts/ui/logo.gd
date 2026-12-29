class_name Logo
extends Control
## BLOCK FIVE i egna schablonbokstäver med Zombie Run i blod över nederkanten.
## sprayed[] färgar nedre delen, en färg per spelare.

const T := 0.27
const GLYPHS := {
	"B": [[[0, 0], [.27, 0], [.27, 1], [0, 1]], [[.32, 0], [.6, 0], [.7, .1], [.7, .4], [.62, .47], [.43, .47], [.43, .19], [.32, .19]], [[.43, .52], [.62, .52], [.72, .6], [.72, .9], [.62, 1], [.32, 1], [.32, .81], [.43, .81]]],
	"L": [[[0, 0], [.27, 0], [.27, 1], [0, 1]], [[.32, .8], [.66, .8], [.66, 1], [.32, 1]]],
	"O": [[[.1, 0], [.33, 0], [.33, .19], [.27, .19], [.27, .81], [.33, .81], [.33, 1], [.1, 1], [0, .9], [0, .1]], [[.38, 0], [.62, 0], [.72, .1], [.72, .9], [.62, 1], [.38, 1], [.38, .81], [.45, .81], [.45, .19], [.38, .19]]],
	"C": [[[.1, 0], [.33, 0], [.33, .19], [.27, .19], [.27, .81], [.33, .81], [.33, 1], [.1, 1], [0, .9], [0, .1]], [[.38, 0], [.6, 0], [.7, .1], [.7, .33], [.44, .33], [.44, .19], [.38, .19]], [[.44, .67], [.7, .67], [.7, .9], [.6, 1], [.38, 1], [.38, .81], [.44, .81]]],
	"K": [[[0, 0], [.27, 0], [.27, 1], [0, 1]], [[.32, .4], [.5, 0], [.78, 0], [.57, .47], [.32, .47]], [[.32, .53], [.57, .53], [.79, 1], [.51, 1], [.32, .61]]],
	"F": [[[0, 0], [.27, 0], [.27, 1], [0, 1]], [[.32, 0], [.68, 0], [.68, .19], [.32, .19]], [[.32, .41], [.6, .41], [.6, .6], [.32, .6]]],
	"I": [[[0, 0], [.27, 0], [.27, 1], [0, 1]]],
	"V": [[[0, 0], [.27, 0], [.39, .62], [.39, 1], [.25, 1]], [[.44, .62], [.55, 0], [.82, 0], [.58, 1], [.44, 1]]],
	"E": [[[0, 0], [.27, 0], [.27, 1], [0, 1]], [[.32, 0], [.68, 0], [.68, .19], [.32, .19]], [[.32, .41], [.62, .41], [.62, .6], [.32, .6]], [[.32, .81], [.68, .81], [.68, 1], [.32, 1]]],
}

var show_five := false
var lap := 0
var leader := Brand.CHALK
var sprayed: Array = [] ## [{color, progress}] fördelas över ordets bredd
var script_on := true ## visa "Zombie Run"
var _t := 0.0
var _run: TextureRect


func _init() -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ui_worn.gdshader")
	m.set_shader_parameter("grunge", preload("res://assets/blood/grunge.png"))
	m.set_shader_parameter("blood_tile", preload("res://assets/blood/blood_tile.png"))
	material = m
	mouse_filter = MOUSE_FILTER_IGNORE
	_run = TextureRect.new()
	_run.texture = Gore.TITLE
	_run.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_run.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_run)


## Bokstävernas ruta: x, y, bredd (utan 5:an), höjd.
func word() -> Rect2:
	var total := text_width(Brand.TITLE) + (1.5 if show_five else 0.0)
	var h := minf(size.y, size.x / (total + Brand.SLANT))
	return Rect2((size.x - total * h) * 0.5, (size.y - h) * 0.5, text_width(Brand.TITLE) * h, h)


func _process(dt: float) -> void:
	_t += dt
	var w := word()
	_run.visible = script_on
	# skriften hänger över bokstävernas nederkant och är lite bredare än ordet
	_run.size = Vector2(w.size.x * 0.96, w.size.x * 0.48)
	_run.position = Vector2(w.position.x + w.size.x * 0.05, w.position.y + w.size.y * 0.98 - _run.size.y * 0.46)
	queue_redraw()


static func text_width(s: String) -> float:
	var x := 0.0
	for ch in s:
		x += 0.42 if ch == " " else _gw(ch) + 0.075
	return x


static func _gw(ch: String) -> float:
	var m := 0.0
	for poly in GLYPHS[ch]:
		for p in poly:
			m = maxf(m, p[0])
	return m


func _draw() -> void:
	var text := Brand.TITLE
	var total := text_width(text) + (1.5 if show_five else 0.0)
	var h := minf(size.y, size.x / (total + Brand.SLANT))
	var x0 := (size.x - total * h) * 0.5
	var y0 := (size.y - h) * 0.5
	# luta runt mitten: x' = x - SLANT * (y - mitten)
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(-Brand.SLANT, 1), Vector2(Brand.SLANT * (y0 + h * 0.5), 0)))
	var x := x0
	var full := text_width(text) * h
	var edge := y0 + h * 0.56
	for ch in text:
		if ch == " ":
			x += 0.42 * h
			continue
		for poly in GLYPHS[ch]:
			var p := PackedVector2Array()
			for q in poly:
				p.append(Vector2(x + q[0] * h, y0 + q[1] * h))
			draw_colored_polygon(p, Brand.CHALK)
			_spray_poly(p, x0, full, edge, h)
		x += (_gw(ch) + 0.075) * h
	_drips(x0, full, y0 + h, h)
	if show_five:
		Five.draw_five(self, Rect2(x + 0.42 * h, y0 - 0.17 * h, 0.96 * h, 1.34 * h), lap, leader, _t)


## Färga delen av bokstaven under en taggig sprejkant.
func _spray_poly(p: PackedVector2Array, x0: float, full: float, edge: float, h: float) -> void:
	var n := sprayed.size()
	for i in n:
		var pr: float = sprayed[i].progress
		if pr <= 0.0:
			continue
		var a := x0 + full * i / n
		var b := a + full / n * minf(pr * 1.02, 1.0)
		var mask := PackedVector2Array([Vector2(b, edge + h), Vector2(a, edge + h)])
		var k := 0
		var sx := a
		while sx < b:
			mask.append(Vector2(sx, edge + sin(sx * 0.21 + i) * h * 0.035 + sin(sx * 0.83) * h * 0.018))
			sx += h * 0.05
			k += 1
		mask.append(Vector2(b, edge))
		for piece in Geometry2D.intersect_polygons(p, mask):
			if piece.size() >= 3 and not Geometry2D.triangulate_polygon(piece).is_empty():
				draw_colored_polygon(piece, sprayed[i].color)


func _drips(x0: float, full: float, base: float, h: float) -> void:
	var n := sprayed.size()
	for i in n:
		var pr: float = sprayed[i].progress
		if pr < 0.6:
			continue
		for d in 4:
			var u := fposmod(sin((i * 9 + d) * 12.9898) * 43758.5, 1.0)
			var px := x0 + full * (i + 0.08 + u * 0.84) / n
			var ln := h * (0.05 + 0.2 * fposmod(u * 7.3, 1.0)) * (pr - 0.6) / 0.4
			draw_rect(Rect2(px, base - 2, h * 0.018, ln), sprayed[i].color)
			draw_circle(Vector2(px + h * 0.009, base - 2 + ln), h * 0.014, sprayed[i].color)
