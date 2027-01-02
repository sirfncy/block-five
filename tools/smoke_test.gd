extends Node
## Röktest utan fönster:  tools/smoke_test.sh
## Delar: --part=rules (regler, bygge, svärm, QR-server) eller --part=race (helt lopp) eller --part=hazards (ramper och sprängfat).

var fails := 0
var checks := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
	print(("  ok    " if cond else "  FEL   ") + what)


func _ready() -> void:
	seed(int(Quality.arg("seed")) if Quality.arg("seed") else 5)
	var part := Quality.arg("part")
	if part in ["", "rules"]:
		_profiles()
		_track()
		_rigs()
		_swarm()
		await _server()
		await _screens()
	if part in ["", "race"]:
		await _race(Quality.arg("diff") if Quality.arg("diff") else "Dusk")
	if part in ["", "hazards"]:
		await _hazards()
	print("\n%d kontroller, %d fel" % [checks, fails])
	print("RÖKTEST " + ("GODKÄNT" if fails == 0 else "UNDERKÄNT"))
	get_tree().quit(mini(fails, 1))


func _profiles() -> void:
	print("Kvalitetsprofiler")
	var a: Dictionary = Quality.profiles.draft_mac
	var b: Dictionary = Quality.profiles.pc_60fps
	ok(a.keys() == b.keys() and a.keys() == Quality.profiles.mac_60fps.keys(), "alla profiler har samma inställningar")
	ok(b.viewport_scale == 1.0 and a.viewport_scale < 1.0, "pc = full upplösning per vy, mac = nedskalad")
	ok(b.debris_max > a.debris_max and b.swarm_count > a.swarm_count, "pc har större pooler")
	ok(ProjectSettings.get_setting("physics/3d/physics_engine") == "Jolt Physics", "Jolt Physics är valt")


func _track() -> void:
	print("Banan")
	var t := TrackPath.new()
	var worst := 0.0
	for i in 200:
		var s := t.length * i / 200.0
		var l := randf_range(-6, 6)
		var p := t.project(t.point(s, l))
		worst = maxf(worst, maxf(absf(t.delta(p.x, s)), absf(p.y - l)))
	ok(worst < 0.35, "position <-> banmeter stämmer (fel max %.2f m, varv %.0f m)" % [worst, t.length])
	ok(Brand.LAPS == 5, "ett race är exakt 5 varv")


func _rigs() -> void:
	print("Byggaren")
	for n in Build.PRESETS:
		var b := Build.preset(n)
		ok(Build.PRESETS[n].keys().all(func(k): return Build.PRESETS[n][k] in Parts.SLOTS[k]) and b.connected(range(b.all_parts().size())).size() == b.all_parts().size(), "mallen %s är byggbar och hänger ihop" % n)
	var p := RigStats.of(Build.preset("SNOWPLOW"))
	var box := Build.preset("BOX KART")
	var all := range(box.all_parts().size())
	var q := RigStats.of(box, all.filter(func(i): return Parts.DEFS[box.all_parts()[i].id].kind != "front"))
	ok(p.ram_avg() > q.ram_avg() + 0.4, "plog ger mycket bättre genombrott än ingen front")
	var beam: int = box.occupancy()[Vector3i(1, 0, 2)]
	ok(box.connected(all.filter(func(i): return i != beam)).size() == all.size() - 4, "går den bärande balken av följer fronten och lyktorna med")
	_choices()
	var s := PlayerSlot.new()
	s.build = Build.preset("BOX KART")
	ok(not s.knows("top"), "stats är dolda före testkörning")
	s.learn("top")
	ok(s.knows("top") and not s.knows("brake"), "varje stat låses upp för sig")
	s.build.place("weight", Vector3i(2, 0, 8))
	ok(not s.knows("top"), "ändrat bygge = dimman tillbaka")


func _choices() -> void:
	var whole := true
	var saved := true
	var shown := {}
	for t in Parts.SLOTS.tire:
		for f in Parts.SLOTS.front:
			for m in Parts.SLOTS.seat:
				for r in Parts.SLOTS.rear:
					var b := Build.from_list([["mods", t, f, m, r]])
					var occ := {}
					var n := 0
					for q in b.all_parts():
						for c in Parts.cells(q.id, q.at):
							occ[c] = true
							n += 1
					whole = whole and occ.size() == n and b.connected(range(b.all_parts().size())).size() == b.all_parts().size() and RigStats.of(b).top_speed() > 15.0
					saved = saved and Build.from_list(JSON.parse_string(JSON.stringify(b.to_list()))).key() == b.key()
					shown[b.key()] = true
	ok(whole, "alla kombinationer av däck, front, mittendel och bak går ihop och rullar")
	ok(saved and shown.size() == 625, "625 olika bilar överlever att sparas och skickas")
	var odd := []
	for k in Parts.SLOTS:
		for id in Parts.SLOTS[k]:
			var b := Build.preset("BOX KART")
			b.choose(k, id)
			var v := RigStats.character(b, k).values()
			if id != "core" and (v.max() < 0.1 or v.min() > -0.1): # lådan är den neutrala
				odd.append(id)
	ok(odd.is_empty(), "varje val är bättre på något och sämre på något %s" % [odd])
	var b := Build.preset("BOX KART")
	ok(b.place("booster", Vector3i(2, 0, 8)) and b.place("lamp", Vector3i(2, 1, 7)), "lösa delar går att skruva dit")
	b.choose("rear", "rear_wing")
	var hidden := b.parts.size() - b.fixed
	b.choose("rear", "rear_bare")
	ok(hidden == 1 and b.parts.size() - b.fixed == 2, "en lös del som inte får plats göms och kommer tillbaka")
	ok(not b.remove_at(Vector3i(1, 0, 7)) and b.remove_at(Vector3i(2, 0, 8)), "bara lösa delar går att skruva av i rutnätet")
	var old := Build.from_list([["wheel_big", 0, 0, 1], ["plow", 1, 0, 0], ["booster", 1, 0, 7]])
	ok(old.mods == {"tire": "wheel_big", "front": "plow", "seat": "core", "rear": "rear_twin"}, "gamla sparade bilar översätts")
	Build.from_list([["mods", 1, null, "x", []], ["lamp", "a", 1, 1], [], "x", ["core", 0, 0, 0]])
	Build.from_list(["mods", {}])


func _swarm() -> void:
	print("Svärmen")
	var t := TrackPath.new()
	for d in Swarm.LEVELS:
		var w := Swarm.new()
		w.setup(t, d)
		w.running = true
		var fast := Car.new()
		var slow := Car.new()
		slow.progress = 5.0
		var gap := 0.0
		for i in 60 * 120: # en fuskbil i 200 km/h mot en som står still
			fast.progress += 55.0 / 60.0
			w.step(1.0 / 60.0, [fast, slow] as Array[Car])
			gap = maxf(gap, fast.progress - w.front_s)
		ok(gap < t.length, "%s: går inte att varva (störst ledning %.0f av %.0f m)" % [d, gap, t.length])
		ok(slow.caught >= 1.0, "%s: den som står still blir tagen" % d)
		fast.free()
		slow.free()
		w.free()


func _server() -> void:
	print("QR-servern")
	ok(Phones.port > 0, "servern lyssnar på " + Phones.url)
	ok(QrCode.encode(Phones.url).size() >= 21, "QR-kod skapad")
	var whole := 0
	for n in Phones.PICS: # alla bilder ska komma fram hela
		var http := HTTPRequest.new()
		add_child(http)
		http.request("http://127.0.0.1:%d/%s.webp" % [Phones.port, n])
		var res: Array = await http.request_completed
		if res[1] == 200 and res[3].size() > 1000 and res[3] == FileAccess.get_file_as_bytes(Phones.WEB + n + ".bin"):
			whole += 1
		http.queue_free()
	ok(whole == Phones.PICS.size(), "mobilens bilder skickas hela (%d av %d)" % [whole, Phones.PICS.size()])
	var ws := WebSocketPeer.new()
	ws.connect_to_url("ws://127.0.0.1:%d" % (Phones.port + 1))
	Players.set_source(1, "")
	var got := {}
	var seq := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2500:
		ws.poll()
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			if seq == 0:
				ws.send_text(JSON.stringify({"t": "hello", "token": "roktest-token-1"}))
			seq += 1
			if seq != 20: # tappa ett paket med flit
				ws.send_text(JSON.stringify({"t": "i", "s": seq, "x": 0.5, "g": 1, "b": 0, "h": 1, "ts": 1, "r": 12}))
			while ws.get_available_packet_count():
				var m: Dictionary = JSON.parse_string(ws.get_packet().get_string_from_utf8())
				got[m.t] = m
		await get_tree().process_frame
		OS.delay_msec(8)
	ok(got.has("slot") and got.slot.p == 2, "telefonen får plats P2 (P1 behåller tangentbordet)")
	ok(is_equal_approx(Players.slots[1].steer, 0.5) and Players.slots[1].gas == 1.0 and Players.slots[1].handbrake, "ratt, gas och drift når spelet")
	ok(got.has("a"), "RTT-svar skickas")
	var c := Phones.client_for(1)
	ok(not c.is_empty() and Phones.drop_rate(c) > 0.0, "tappat paket upptäcks via sekvensnummer")
	ws.send_text("{trasig json")
	ws.send_text(JSON.stringify({"t": "i", "s": "x", "x": [1], "g": null}))
	ws.close()
	for i in 40:
		ws.poll()
		await get_tree().process_frame
		OS.delay_msec(8)
	ok(Players.slots[1].source == "phone" and not Players.slots[1].connected and Players.slots[1].gas == 0.0 and not Players.slots[1].handbrake, "tappad kontakt: platsen hålls och gasen släpps")
	Players.set_source(1, "")


func _screens() -> void:
	print("Skärmarna")
	for s in [Lobby, Garage, Spray]:
		var n: Control = s.new()
		add_child(n)
		for i in 5:
			await get_tree().process_frame
		if n is Garage:
			var before := Players.slots[0].build.to_list()
			for a in ["down", "next", "down", "ok", "down", "prev", "preset", "mode", "next", "prev", "high", "low", "up", "ok", "back", "mirror", "down", "mode", "up", "right"]:
				Players.menu.emit(Players.slots[0], a)
			await get_tree().process_frame
			Players.slots[0].build = Build.from_list(before)
		var full := get_viewport().get_visible_rect().size
		ok(n.size.is_equal_approx(full), "%s fyller skärmen (%s)" % [(s as Script).get_global_name(), n.size])
		n.queue_free()
		await get_tree().process_frame


func _race(diff: String) -> void:
	print("Helt lopp med fyra botar, " + diff)
	Players.difficulty = diff
	for i in 4:
		Players.set_source(i, "bot")
		Players.slots[i].build = Build.preset(Build.PRESETS.keys()[i])
	var ui := Control.new()
	ui.size = Vector2(1600, 900)
	add_child(ui)
	var r := Race.new()
	add_child(r)
	r.setup(false, ui)
	var done := [false]
	r.ended.connect(func(_l): done[0] = true)
	var laps := {}
	var peak_front := 0
	var peak_debris := 0
	var max_gap := -1e9
	var top := 0.0
	var t0 := Time.get_ticks_msec()
	# speltiden är kravet. Klocktiden fångar bara en hängning: en upptagen dator får vara långsam
	while not done[0] and r.time < 420.0 and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().physics_frame
		peak_front = maxi(peak_front, r.front.active)
		peak_debris = maxi(peak_debris, r.fx.debris_count())
		max_gap = maxf(max_gap, r.leader().progress - r.swarm.front_s)
		for c in r.cars:
			top = maxf(top, c.speed)
			if not c.out and int(c.progress / r.track.length) > laps.get(c, 0):
				laps[c] = int(c.progress / r.track.length)
				print("     %s varv %d klart vid %.1f s" % [c.slot.label(), laps[c], r.time])
	for x in r.results():
		print("     %s  %s  %.0f m  zombies %d  tappade delar %d" % [x.slot.label(), "MÅL %.1f s" % x.time if x.done else "krossad varv %d" % x.lap, x.progress, x.hits, x.lost])
	print("     topp %.0f km/h, trasiga objekt %d, front-zombies max %d, debris max %d, dödade %d, största gap %.0f m, %.1f s speltid på %.1f s" % [
		top * 3.6, r.road.broken, peak_front, peak_debris, r.front.killed, max_gap, r.time, (Time.get_ticks_msec() - t0) / 1000.0])
	ok(done[0], "loppet tog slut av sig självt")
	ok(laps.size() >= 1, "minst en bil klarade ett varv")
	ok(r.road.broken > 0 and r.front.killed > 0, "objekt gick sönder och zombies plöjdes")
	ok(peak_debris <= int(Quality.p.debris_max) and peak_front <= int(Quality.p.front_zombies_max), "pooltaken hölls")
	ok(max_gap < r.track.length, "svärmen blev aldrig varvad")
	var sp := r.split
	ok(sp.size.is_equal_approx(ui.size) and r.views[3].size.x > ui.size.x * 0.49, "fyra vyer delar skärmen, var och en %s" % r.views[3].size)
	for v in r.views:
		ok(v.locked == v.car.out, "%s vy låst = %s" % [v.slot.label(), v.locked])
	r.queue_free()


## Ramperna och faten med riktig fysik: sex mallar i olika fart.
func _hazards() -> void:
	print("Ramper och sprängfat")
	for i in 4:
		Players.set_source(i, "bot")
	var ui := Control.new()
	ui.size = Vector2(1600, 900)
	add_child(ui)
	var air := {}
	var bad := []
	var names := Build.PRESETS.keys()
	for round_ in 2:
		for i in 4:
			Players.slots[i].build = Build.preset(names[(round_ * 3 + i) % names.size()])
		var r := Race.new()
		add_child(r)
		r.setup(false, ui)
		r.bots.clear()
		r.time = 1.0
		await get_tree().physics_frame
		r.front.spawning = false
		var bombs := r.hazards._b # ramperna provas för sig, utan fat i landningen
		r.hazards._b = []
		for sp in [7.0, 13.0, 20.0]:
			for i in 4: # en bil per ramp, i tur och ordning
				var c := r.cars[i]
				var ramp: Vector2 = Hazards.RAMPS[i % 3]
				r.swarm.front_s = -400.0
				r.swarm.running = false
				for o in r.cars:
					o.place(20.0 + 6.0 * o.slot.index, -5.0)
				c.place(ramp.x - 9.0, ramp.y)
				c.caught = 0.0
				c.stuck = 0.0
				var n := c.alive.size()
				var peak := [0.0]
				var f := func(t: float) -> void: peak[0] = maxf(peak[0], t)
				c.landed.connect(f)
				c.slot.steer = 0.0
				c.linear_velocity = -c.global_basis.z * sp
				var from := c.progress
				for k in 60 * 3:
					c.slot.gas = 1.0 if c.speed < sp else 0.0
					c.linear_velocity = c.linear_velocity if c.grounded == 0 or k > 30 else c.linear_velocity.normalized() * maxf(c.linear_velocity.length(), sp * 0.95)
					await get_tree().physics_frame
				c.landed.disconnect(f)
				air[sp] = maxf(air.get(sp, 0.0), peak[0])
				if c.progress - from < 14.0 or c.global_basis.y.y < 0.5 or n - c.alive.size() > 1:
					bad.append("%s %d m/s: %.0f m, upp %.1f, tappade %d" % [names[(round_ * 3 + i) % names.size()], sp, c.progress - from, c.global_basis.y.y, n - c.alive.size()])
		r.hazards._b = bombs
		print("     lufttid %s" % [air])
		if round_ == 1:
			for q in [[20.0, 0], [13.0, 2], [5.0, 5]]:
				var c := r.cars[0]
				var b: Vector2 = Hazards.BOMBS[q[1]]
				for o in r.cars:
					o.place(20.0 + 6.0 * o.slot.index + 200.0, -5.0)
				c.place(b.x - 7.0, b.y)
				var n := c.alive.size()
				var was := r.hazards.booms
				r.front.spawn(b.x - 2.0, b.y - 2.5)
				c.linear_velocity = -c.global_basis.z * float(q[0])
				var gap := 0.0
				var high := 0.0
				for k in 60 * 3:
					c.slot.gas = 1.0 if c.speed < q[0] else 0.0
					var had := r.hazards.booms
					await get_tree().physics_frame
					if r.hazards.booms > had and gap == 0.0:
						gap = c.global_position.distance_to(track_point(r, b))
					high = maxf(high, c.global_position.y)
				print("     fat i %d m/s: smällar %d, avstånd %.1f m, kast %.1f m, tappade delar %d, dödade %d" % [q[0], r.hazards.booms - was, gap, high, n - c.alive.size(), r.front.killed])
				ok(r.hazards.booms > was, "fatet smäller i %d m/s" % q[0])
			r.swarm.running = true
			r.swarm.front_s = Hazards.BOMBS[10].x - 2.0
			var f0 := r.swarm.front_s
			r.hazards.light(10, Vector3.ZERO)
			for k in 40:
				await get_tree().physics_frame
			ok(r.swarm.front_s < f0 - 5.0, "en smäll kastar svärmen bakåt (%.1f m)" % (f0 - r.swarm.front_s))
		r.queue_free()
		await get_tree().process_frame
	ok(bad.is_empty(), "alla kommer över ramperna på hjulen %s" % [bad])
	ok(air[20.0] > 0.6 and air[7.0] < air[20.0], "fart ger längre hopp")
	ui.queue_free()


func track_point(r: Race, b: Vector2) -> Vector3:
	return r.track.point(b.x, b.y)
