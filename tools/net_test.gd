extends Node
## Nätverksprov utan fönster, startas av tools/net_test.sh i tre processer:
## värd, klient A och klient B (som försvinner mitt i loppet).

var role := Quality.arg("role")
var out := Quality.arg("out")
var main: Node
var fails := 0
var samples := {}
var _next := 0.0
var _left := ""


func ok(cond: bool, what: String) -> void:
	fails += int(not cond)
	print(("  ok    " if cond else "  FEL   ") + role + ": " + what)


func until(f: Callable, t: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < t * 1000.0:
		if f.call():
			return true
		await get_tree().process_frame
	return f.call()


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	Net.left.connect(func(r): _left = r)
	if role == "host":
		ok(Net.host(), "värd startad, kod " + Net.code)
		var a := Net.parse(Net.make_code("85.230.17.9", 5078))
		ok(a == {"ip": "85.230.17.9", "port": 5078}, "rumskod fram och tillbaka")
		var bad := Net.make_code("85.230.17.9", 5078).replace("-", "").reverse()
		ok(Net.parse("HEJ") == {} and Net.parse("") == {} and Net.parse("1.2.3.4").port == 5077, "trasig kod avvisas, vanlig adress går bra " + bad)
		FileAccess.open(out + "/port", FileAccess.WRITE).store_string(str(Net.port))
		ok(await until(func(): return Net.joined() == 2, 12), "två datorer anslöt")
		Players.set_source(3, "bot")
	else:
		await until(func(): return FileAccess.file_exists(out + "/port"), 10)
		await get_tree().create_timer(0.5 if role == "a" else 1.0).timeout
		var why := Net.join(Net.make_code("127.0.0.1", int(FileAccess.get_file_as_string(out + "/port"))))
		ok(why == "" and await until(func(): return Net.state == Net.CLIENT, 8), "ansluten med kod " + _left)
		ok(Players.kb.index > 0 and await until(func(): return Players.slots[0].source == "net", 3), "tangentbordet blev %s, värden är P1" % Players.kb.label())
	ok(await until(func(): return Players.active().size() == 4, 5), "alla ser fyra platser")
	if role == "a": # eget bygge och samma färg som värden: ska rättas
		Players.kb.build = Build.preset("SNOWPLOW")
		Players.kb.build.place("spoiler", Vector3i(1, 1, 7))
		Players.kb.build.choose("tire", "wheel_wood")
	if role == "host":
		await get_tree().create_timer(0.4).timeout
		main.garage()
	await until(func(): return main._screen is Garage, 6)
	await get_tree().create_timer(0.3).timeout
	Players.menu.emit(Players.kb, "done")
	ok(await until(func(): return main._screen is Spray, 6), "garaget klart hos alla, vidare till sprayning")
	await get_tree().create_timer(0.2).timeout
	if role == "a":
		Players.menu.emit(Players.kb, "right")
	Players.menu.emit(Players.kb, "ok")
	ok(await until(func(): return main._race != null, 8), "loppet laddas")
	var r: Race = main._race
	ok(await until(func(): return not r.waiting, 14), "gemensam start")
	var cols := Players.slots.map(func(s): return s.color_id)
	samples["builds"] = Players.slots.map(func(s): return s.build.key())
	samples["colors"] = cols
	ok(r.views.size() == 1 and r.views[0].slot == Players.kb, "bara min egen vy visas")
	samples["t"] = {}
	var hit := false
	while r.time < 18.0 and not r.ended_flag:
		await get_tree().physics_frame
		if not is_instance_valid(r):
			break
		if r.time >= _next:
			_next = floorf(r.time * 4.0) / 4.0 + 0.25
			_sample(r)
		if role == "host" and not hit and r.time > 6.0: # alltid minst två trasiga saker att jämföra
			hit = true
			for k in [3, 40]:
				if r.road._items[k].alive:
					r.road._smash(k, r.cars[0], Vector3(0, 0, -1))
		if role == "b" and r.time > 9.0:
			break
	_save()
	if role == "b":
		Net.leave()
		await get_tree().process_frame
		ok(Players.active().size() == 1 and Players.kb.index == 0, "lämnade, tillbaka till lokalt spel som P1")
		await _done()
		return
	if is_instance_valid(r) and not r.cars[Players.kb.index].out:
		r.cars[Players.kb.index].crush()
	ok(await until(func(): return main._screen is Results, 12), "resultatskärm hos alla")
	samples["broken"] = r.road.broken if is_instance_valid(r) else -1
	if role == "host":
		ok(Players.slots.filter(func(s): return s.source == "bot").size() == 2, "bot tog över den försvunna spelaren")
		ok(Net.joined() == 1, "en klient kvar")
		await get_tree().create_timer(0.6).timeout
		Net.leave()
		await get_tree().create_timer(0.3).timeout
	else:
		ok(await until(func(): return _left != "", 10), "värden slutade: " + _left)
		await get_tree().process_frame
		ok(main._screen is Lobby and Net.state == Net.OFF and Players.kb.index == 0, "tillbaka i lobbyn")
	await _done()


var _lit := false


func _sample(r: Race) -> void:
	if role == "a" and r.time > 4.0 and not _lit: # klienten tänder två fat, de ska smälla hos alla
		_lit = true
		for k in [5, 13]:
			r.hazards.light(k, Vector3(3, 0, 0))
			r.hazards.hit.emit(k, Vector3(3, 0, 0))
	var d := {}
	for c in r.cars:
		var p := c.global_position
		d[str(c.slot.index)] = [p.x, p.y, p.z, c.progress, c.alive.size(), int(c.puppet), c.speed, int(c.out)]
	samples.t["%.2f" % (floorf(r.time * 4.0) / 4.0)] = {"time": r.time, "cars": d, "front": r.swarm.front_s, "z": r.front.walkers().size(), "broken": r.road.broken, "booms": r.hazards.booms, "killed": r.front.killed}


func _save() -> void:
	FileAccess.open(out + "/" + role + ".json", FileAccess.WRITE).store_string(JSON.stringify(samples))


func _done() -> void:
	print("%s KLAR, %d fel" % [role, fails])
	await get_tree().process_frame
	get_tree().quit(mini(fails, 1))
