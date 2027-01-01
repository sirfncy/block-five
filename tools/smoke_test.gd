extends Node
## Röktest utan fönster:  tools/smoke_test.sh
## Delar: --part=rules (regler, bygge, svärm, QR-server) eller --part=race (helt lopp).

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
		var b := Build.new()
		var good := true
		for r in Build.PRESETS[n]:
			good = good and b.why_not(r[0], Vector3i(r[1], r[2], r[3]), false) == ""
			b.parts.append({"id": r[0], "at": Vector3i(r[1], r[2], r[3])})
		ok(good and b.connected(range(b.all_parts().size())).size() == b.all_parts().size(), "mallen %s är byggbar och hänger ihop" % n)
	var p := RigStats.of(Build.preset("SNOWPLOW"))
	var bare := Build.preset("BOX KART")
	bare.remove_at(Vector3i(1, 0, 1))
	var q := RigStats.of(bare)
	ok(p.ram_avg() > q.ram_avg() + 0.4, "plog ger mycket bättre genombrott än ingen front")
	var c := Build.preset("BOX KART")
	c.remove_at(Vector3i(1, 0, 2))
	ok(c.parts.size() < 7, "tar man bort en bärande balk faller fronten av")
	var s := PlayerSlot.new()
	s.build = Build.preset("BOX KART")
	ok(not s.knows("top"), "stats är dolda före testkörning")
	s.learn("top")
	ok(s.knows("top") and not s.knows("brake"), "varje stat låses upp för sig")
	s.build.place("weight", Vector3i(2, 0, 7))
	ok(not s.knows("top"), "ändrat bygge = dimman tillbaka")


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
				ws.send_text(JSON.stringify({"t": "i", "s": seq, "x": 0.5, "g": 1, "b": 0, "ts": 1, "r": 12}))
			while ws.get_available_packet_count():
				var m: Dictionary = JSON.parse_string(ws.get_packet().get_string_from_utf8())
				got[m.t] = m
		await get_tree().process_frame
		OS.delay_msec(8)
	ok(got.has("slot") and got.slot.p == 2, "telefonen får plats P2 (P1 behåller tangentbordet)")
	ok(is_equal_approx(Players.slots[1].steer, 0.5) and Players.slots[1].gas == 1.0, "ratt och gas når spelet")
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
	ok(Players.slots[1].source == "phone" and not Players.slots[1].connected and Players.slots[1].gas == 0.0, "tappad kontakt: platsen hålls och gasen släpps")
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
			for a in ["next", "prev", "high", "low", "up", "ok", "back", "mirror", "preset", "ok"]:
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
