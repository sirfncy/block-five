class_name MiniMap
extends Control
## Kvarteret uppifrån: bilar i sina sprayfärger och svärmen som röd orm.

var race: Node
var _line := PackedVector2Array()


func _process(_dt: float) -> void:
	queue_redraw()


func _p(s: float) -> Vector2:
	var w: Vector3 = race.track.point(s)
	var k := minf(size.x / 210.0, size.y / 140.0)
	return size * 0.5 + Vector2(w.x, w.z) * k


func _draw() -> void:
	var big := size.x > 500
	draw_rect(Rect2(Vector2.ZERO, size), Color(Brand.ASPHALT, 1.0 if big else 0.62))
	var th := 14.0 if big else 6.0
	_line.clear()
	var s := 0.0
	while s <= race.track.length + 4.0:
		_line.append(_p(s))
		s += 4.0
	draw_polyline(_line, Color("454a52"), th)
	if race.swarm.running:
		var h := PackedVector2Array()
		for i in 12:
			h.append(_p(race.swarm.front_s - i * 5.0))
		draw_polyline(h, Brand.DANGER, th)
	draw_line(_p(0) + Vector2(0, -th), _p(0) + Vector2(0, th), Brand.CHALK, 2.0)
	for c in race.cars:
		var q := _p(c.track_s)
		draw_circle(q, th * 0.75, Brand.ASPHALT)
		draw_circle(q, th * 0.55, c.slot.color() if not c.out else Brand.DIM)
