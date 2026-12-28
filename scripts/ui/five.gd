class_name Five
extends Control
## Varvräknaren "5". lap 0 = före start (vit). Varv 1–4: avklarade streck slocknar och
## spricker, resten bär ledarens färg. Varv 5: pulserar rött och flimrar.

const SEG: Array = [
	[[0.0, 0.0], [1.0, 0.0], [0.93, 0.18], [0.0, 0.18]],
	[[0.0, 0.205], [0.3, 0.205], [0.3, 0.395], [0.0, 0.395]],
	[[0.0, 0.42], [0.84, 0.42], [1.0, 0.51], [1.0, 0.6], [0.0, 0.6]],
	[[0.68, 0.625], [1.0, 0.625], [1.0, 0.795], [0.68, 0.795]],
	[[0.0, 0.82], [1.0, 0.82], [0.85, 1.0], [0.0, 1.0]],
]
const CRACKS: Array = [
	[[0.2, -0.02], [0.27, 0.06], [0.23, 0.1], [0.31, 0.19]], [[-0.02, 0.27], [0.1, 0.31], [0.17, 0.28], [0.3, 0.35]],
	[[0.5, 0.41], [0.46, 0.5], [0.53, 0.54], [0.49, 0.62]], [[0.69, 0.69], [0.82, 0.73], [0.9, 0.7], [1.02, 0.75]],
	[[0.36, 0.81], [0.42, 0.9], [0.37, 0.94], [0.44, 1.02]],
]

var lap := 0
var leader := Brand.CHALK
var _t := 0.0


## Hur starkt 5:an lyser just nu på varv 5 (delas med portalen på banan).
static func pulse(t: float) -> float:
	var p := 0.55 + 0.45 * sin(t * 7.5)
	if fmod(t * 1.7, 1.0) < 0.09 or fmod(t * 2.3 + 0.4, 1.0) < 0.05:
		p *= 0.15
	return p


func _process(dt: float) -> void:
	_t += dt
	queue_redraw()


func _draw() -> void:
	var h := size.y
	var w := minf(size.x, h * 0.72)
	draw_five(self, Rect2(0, 0, w, h), lap, leader, _t)


static func draw_five(ci: CanvasItem, r: Rect2, lap_: int, leader_: Color, t: float) -> void:
	for i in 5:
		var c := Brand.CHALK
		var gone := false
		if lap_ >= Brand.LAPS:
			c = Brand.DANGER.darkened(0.65).lerp(Brand.DANGER.lightened(0.15), pulse(t))
		elif lap_ > 0:
			gone = i < lap_ - 1
			c = Color("3d4148") if gone else leader_
		var p := PackedVector2Array()
		for q in SEG[i]:
			p.append(r.position + Vector2(q[0], q[1]) * r.size)
		ci.draw_colored_polygon(p, c)
		if gone or lap_ >= Brand.LAPS:
			var k := PackedVector2Array()
			for q in CRACKS[i]:
				k.append(r.position + Vector2(q[0], q[1]) * r.size)
			ci.draw_polyline(k, Brand.ASPHALT, maxf(2.0, r.size.y * 0.022))
