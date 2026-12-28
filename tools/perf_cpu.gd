extends Node
## Mäter ren CPU-kostnad för skripten (utan grafik) med fyra bilar i pc_60fps.


func _ready() -> void:
	for i in 4:
		Players.set_source(i, "bot")
	var ui := Control.new()
	ui.size = Vector2(1600, 900)
	add_child(ui)
	var r := Race.new()
	add_child(r)
	r.setup(false, ui)
	for i in 900:
		await get_tree().physics_frame
	r.swarm.front_s = r.leader().progress - 10.0
	var t := {"swarm.draw": 0, "front.draw": 0, "flush": 0, "front.step": 0, "swarm.step": 0, "fx": 0, "road": 0}
	var n := 200
	for i in n:
		var a := Time.get_ticks_usec()
		var eyes := PackedVector3Array([Vector3.ZERO, Vector3.ONE, Vector3.UP, Vector3.LEFT])
		for k in 4:
			eyes[k] = r.views[k].cam.global_position
		r.zr.begin(eyes)
		r.swarm.draw(0.016, r.zr, r.cars)
		var b := Time.get_ticks_usec(); t["swarm.draw"] += b - a; a = b
		r.front.draw(r.zr)
		b = Time.get_ticks_usec(); t["front.draw"] += b - a; a = b
		r.zr.flush()
		b = Time.get_ticks_usec(); t["flush"] += b - a; a = b
		r.front.step(0.016, r.cars, r.swarm.front_s)
		b = Time.get_ticks_usec(); t["front.step"] += b - a; a = b
		r.fx.drops._process(0.016); r.fx.shards._process(0.016)
		b = Time.get_ticks_usec(); t["fx"] += b - a; a = b
		for c in r.cars:
			r.road.check(c)
		b = Time.get_ticks_usec(); t["road"] += b - a
	print("CPU per bildruta, profil ", Quality.active)
	for k in t:
		print("  %-12s %.2f ms" % [k, t[k] / 1000.0 / n])
	get_tree().quit()
