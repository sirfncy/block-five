extends Node
## Tar bilder av alla lägen till build/shots/. Öppnar ett fönster (behövs för att rita 3D).

const OUT := "res://build/shots/"
var main: Node


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + n + ".png")


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	AudioServer.set_bus_mute(0, true)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.4)
	var r: Race
	if not Quality.arg("only") in ["hero", "solo", "crush", "boom", "drift"]:
		Players.set_source(1, "bot")
		await wait(0.2)
		await shot("1_lobby")
		Net.host()
		main._screen.open_online()
		await wait(0.3)
		await shot("1b_online")
		Net.leave()
		main.lobby()
		await wait(0.2)
		Updates.next = {"version": "0.2.0", "name": "NÄSTA STOPP"}
		Updates.state = "ready"
		await wait(0.2)
		await shot("1c_uppdatering")
		Updates.state = ""
		if Quality.arg("only") == "lobby":
			get_tree().quit()
			return
		main.garage()
		await wait(1.3)
		await shot("2_garage")
		if Quality.arg("only") == "garage":
			for k in ["front", "mitten", "bak"]:
				Players.menu.emit(Players.kb, "down")
				for j in (2 if k == "mitten" else 1):
					Players.menu.emit(Players.kb, "right")
				await wait(1.3)
				await shot("2_garage_" + k)
			Players.menu.emit(Players.kb, "mode")
			await wait(1.3)
			await shot("2_garage_extra")
			for i in range(1, 4):
				Players.set_source(i, "phone")
				Players.slots[i].connected = true
			main.garage()
			for i in range(1, 4):
				for j in i:
					Players.menu.emit(Players.slots[i], "down")
			await wait(1.5)
			await shot("2_garage_fyra")
			get_tree().quit()
			return
		for i in 4:
			Players.set_source(i, "bot")
		main.spray()
		await wait(1.9)
		await shot("3_spray")
	if not Quality.arg("only") in ["hero", "solo", "boom", "drift"]:
		for i in 4:
			Players.set_source(i, "bot")
		main.race(false)
		await wait(1.6)
		await shot("4_nedrakning")
		await wait(7.0)
		r = main._race
		r.swarm.front_s = r.cars[2].progress + 2.0
		await wait(0.8)
		await shot("5_svarm")
		r.cars[1].crush()
		await wait(0.35)
		await shot("6a_smallen")
		await wait(2.65)
		await shot("6_krossad")
		main._dbg.visible = true
		for c in r.cars:
			c.progress += r.track.length * 4
		r.swarm.front_s += r.track.length * 4
		await wait(0.6)
		await shot("7_varv5")
		main._dbg.visible = false
	Players.set_source(0, "bot")
	for i in [1, 2, 3]:
		Players.set_source(i, "")
	main.race(false)
	await wait(6.6)
	await shot("8_solo")
	if Quality.arg("only") == "crush":
		# träffar mitt i bild, i olika skeden
		var c0: Car = main._race.cars[0]
		for i in 3:
			main._race.fx.blood(c0.global_position - c0.global_basis.z * (4.0 + i * 2.5) + Vector3(i * 1.6 - 1.6, 1.0, 0), c0.linear_velocity * 0.75, 22)
			await wait(0.07)
		await shot("8b_traff")
		main._race.cars[0].crush()
		await wait(3.6)
		await shot("6b_krossad_solo")
		get_tree().quit()
		return
	if Quality.arg("only") == "drift": # en sladd genom första hörnet
		r = main._race
		var d := r.cars[0]
		r.bots.clear()
		r.front.spawning = false
		r.swarm.front_s = -60.0
		d.slot.source = "phone" # en människa, så att tipset visas
		r.hazards._told[r.views[0]] = true # tunntipset ska inte ligga i vägen
		d.place(38.0, 3.0)
		d.linear_velocity = -d.global_basis.z * 19.0
		r.views[0].snap()
		var n := 0
		for k in 60 * 4:
			d.slot.gas = 1.0
			var on := d.track_s > 62.0
			d.slot.handbrake = on and d.track_s < 69.0
			d.slot.steer = -1.0 if on and d.global_rotation.y < 0.1 and d.track_s < 92.0 else 0.0
			await get_tree().physics_frame
			if d.track_s > [60.0, 70.0, 77.0, 85.0, 94.0, 1e9][n]:
				print("SLADD %d: %.0f grader, %.0f km/h, varv %.2f, lutning %s" % [n, rad_to_deg(d.slip), d.speed * 3.6, d.rpm, d._tilt])
				await shot("14_sladd_%d" % n)
				n += 1
		# sladdtipset inför andra hörnet, för den som inte har sladdat än
		r.views[0]._drifted = false
		r.views[0]._hinted = false
		d.slot.handbrake = false
		d.slot.steer = 0.0
		var s := 100.0
		while not r.track.is_corner(s):
			s += 1.0
		d.place(s - 52.0, -1.0)
		d.linear_velocity = -d.global_basis.z * 15.0
		r.views[0].snap()
		await wait(2.2)
		print("TIPS visat: %s" % r.views[0]._hinted)
		await shot("14_tips")
		get_tree().quit()
		return
	if Quality.arg("only") == "boom":
		r = main._race
		var c := r.cars[0]
		r.swarm.front_s = c.progress - 60.0
		var go := func(at: Vector2, back: float, sp: float) -> void:
			c.place(at.x - back, at.y)
			c.linear_velocity = -c.global_basis.z * sp
			for k in 6:
				r.front.spawn(at.x + 1.0 + k * 0.7, at.y + [-2.5, 2.2, -1.6, 3.0, -3.4, 1.0][k])
			r.views[0].snap()
		go.call(Hazards.RAMPS[1], 22.0, 17.0)
		await wait(1.5)
		await shot("10_ramp")
		r.bots.clear()
		c.slot.clear_input()
		go.call(Hazards.BOMBS[3], 15.0, 2.0)
		await wait(1.5)
		for q in [["lugnt", -1], ["första smällen", 5], ["andra smällen", 3]]: # bildtid: hackar det när det smäller?
			if q[1] >= 0:
				go.call(Hazards.BOMBS[q[1]], 12.0, 2.0)
				await wait(1.0)
				r.hazards.light(q[1], Vector3.ZERO, c, 0.05)
			var ms: Array[float] = []
			var last := Time.get_ticks_usec()
			for k in 70:
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				ms.append((now - last) / 1000.0)
				last = now
			ms.sort()
			print("BILDTID %s: median %.1f ms, värsta %.1f / %.1f / %.1f ms" % [q[0], ms[35], ms[69], ms[68], ms[67]])
		go.call(Hazards.BOMBS[3], 15.0, 2.0)
		await wait(0.5)
		r.hazards.light(3, Vector3.ZERO, c, 0.05)
		for k in 5:
			await wait([0.1, 0.06, 0.16, 0.45, 1.6][k])
			await shot("11_small_%d" % k)
		go.call(Hazards.BOMBS[13], 1.5, 5.0)
		r.hazards.light(13, Vector3.ZERO, c, 0.05)
		await wait(0.5)
		await shot("12_kast")
		c.place(Hazards.BOMBS[10].x - 30.0, 0.0)
		c.linear_velocity = Vector3.ZERO
		r.swarm.front_s = Hazards.BOMBS[10].x - 3.0
		r.views[0].snap()
		await wait(0.3)
		r.hazards.light(10, Vector3.ZERO, c, 0.05)
		await wait(0.4)
		await shot("13_svarm")
		get_tree().quit()
		return
	# affischbild: bakåtvy med svärmen i hasorna, utan mätare
	r = main._race
	Players.set_source(0, "keyboard")
	for c in r.views[0].get_children():
		if c is Control and c != r.views[0]._tex:
			c.visible = false
	var key := InputEventKey.new()
	key.physical_keycode = KEY_C
	key.pressed = true
	Input.parse_input_event(key)
	Players.kb.gas = 1.0
	r.swarm.front_s = r.cars[0].progress - 7.0
	await wait(0.35)
	await shot("hero")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	main.results(main._race.results())
	await wait(0.4)
	await shot("9_resultat")
	var four := []
	for i in 4:
		Players.slots[i].build = Build.preset(Build.PRESETS.keys()[i])
		four.append({"slot": Players.slots[i], "done": i < 2, "time": 161.4 + i * 7.3, "lap": 5 - i, "hits": [14, 31, 1, 9][i], "lost": [0, 2, 7, 1][i], "progress": 2565.0 - i * 400.0})
	main.results(four)
	await wait(0.6)
	await shot("9b_resultat4")
	get_tree().quit()
