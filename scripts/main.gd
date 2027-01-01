extends Node
## Flödet: LOBBY -> GARAGE (-> TESTKÖRNING) -> SPRAY -> RACE -> RESULTAT.

var _ui: CanvasLayer
var _dbg: DebugOverlay
var _screen: Node
var _race: Race
var _pause: Control
var _bench := false
var _bench_t := 0.0
var _bench_len := 40.0
var _bench_frames := PackedFloat32Array()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().disable_3d = true # all 3D ritas i spelarnas egna vyer
	get_tree().node_added.connect(Brand.ink_node)
	_ui = CanvasLayer.new()
	_ui.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_ui)
	_dbg = DebugOverlay.new()
	add_child(_dbg)
	if OS.get_name() == "Windows" and not OS.has_feature("editor"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	Net.goto.connect(_on_goto)
	Net.left.connect(_on_left)
	if "--bench" in OS.get_cmdline_user_args():
		_start_bench()
		return
	lobby()
	if Quality.arg("host") != "":
		Net.host()
	elif Quality.arg("join") != "":
		Net.join(Quality.arg("join"))


## Online: värden bestämmer vilken skärm alla ser.
func _on_goto(phase: String, d: Dictionary) -> void:
	if _pause:
		_unpause()
	match phase:
		"lobby": lobby()
		"garage": garage()
		"spray": spray()
		"race": race(false, int(Net._n(d.get("zombies"), 1, 200)))
		"results":
			var list := []
			for r in d.get("list", []):
				r["slot"] = Players.slots[int(Net._n(r.get("i"), 0, 3))]
				list.append(r)
			results(list)


func _on_left(reason: String) -> void:
	if _pause:
		_unpause()
	if not _screen is Lobby:
		lobby()
	(_screen as Lobby).open_online()
	(_screen as Lobby).panel.show_error(reason)


func _swap(n: Node) -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()
	if is_instance_valid(_race):
		_race.queue_free()
	_race = null
	_dbg.race = null
	_screen = n
	if n:
		_ui.add_child(n)


func lobby() -> void:
	Net.announce("lobby")
	var s := Lobby.new()
	s.go.connect(garage, CONNECT_ONE_SHOT)
	_swap(s)


func garage() -> void:
	if Players.active().is_empty():
		return
	Net.announce("garage")
	var s := Garage.new()
	s.test_drive.connect(func(): race(true), CONNECT_ONE_SHOT)
	s.all_ready.connect(spray, CONNECT_ONE_SHOT)
	_swap(s)


func spray() -> void:
	Net.announce("spray")
	var s := Spray.new()
	s.sprayed.connect(func(): if Net.rules(): race(false), CONNECT_ONE_SHOT)
	_swap(s)


func race(test: bool, zombies := 0) -> void:
	if Net.is_host() and not test:
		zombies = int(Quality.p.front_zombies_max)
		Net.announce("race", {"zombies": zombies})
	_swap(null)
	_race = Race.new()
	_race.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_race)
	_race.setup(test, _ui, zombies)
	Quality.settle()
	_dbg.race = _race
	_race.ended.connect(func(list: Array) -> void:
		if test:
			Players.save_rigs()
			garage()
		else:
			results(list))


func results(list: Array) -> void:
	Net.announce("results", {"list": list.map(func(r):
		var q: Dictionary = r.duplicate()
		q.erase("slot")
		return q)} if Net.is_host() else {})
	var s := Results.new()
	s.again.connect(spray, CONNECT_ONE_SHOT)
	s.garage.connect(garage, CONNECT_ONE_SHOT)
	s.lobby.connect(lobby, CONNECT_ONE_SHOT)
	s.setup(list)
	_swap(s)


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.physical_keycode:
		KEY_F3: _dbg.visible = not _dbg.visible
		KEY_F4: Quality.toggle()
		KEY_F11:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		KEY_ESCAPE: _escape()
		KEY_ENTER, KEY_KP_ENTER:
			if _pause:
				_unpause()
				get_viewport().set_input_as_handled()


func _escape() -> void:
	if _pause:
		_unpause()
		if Net.state == Net.CLIENT and not (_race and _race.test_mode):
			Net.leave()
			lobby()
			return
		if _race and _race.test_mode:
			garage()
		else:
			lobby()
	elif _screen is Lobby:
		if is_instance_valid(_screen.panel):
			_screen.panel.close()
	elif _race or Net.state == Net.CLIENT:
		if not Net.online(): # online kan ingen stoppa tiden för de andra
			get_tree().paused = true
			Sfx.stop_world()
		_pause = ColorRect.new()
		_pause.color = Color(Brand.ASPHALT, 0.86)
		_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var l := Brand.label(("LEAVE?" if Net.online() else "PAUSED") + "\n\nENTER = CONTINUE\nESC = QUIT", 48)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_pause.add_child(l)
		_ui.add_child(_pause)
	else:
		lobby()


func _unpause() -> void:
	get_tree().paused = false
	_pause.queue_free()
	_pause = null


## Prestandaprov:  spelet -- --bench    Fyra vyer, fyra botar, 40 s, skriver resultat.
func _start_bench() -> void:
	_bench = true
	if Quality.arg("bench-time") != "":
		_bench_len = maxf(8.0, float(Quality.arg("bench-time")))
	for i in 4:
		Players.set_source(i, "bot")
	Players.difficulty = "Nightmare"
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	race(false)
	_dbg.visible = true


func _process(dt: float) -> void:
	if not _bench:
		if _race and not get_tree().paused:
			Quality.watch(dt, _race.views.map(func(v): return v.sub))
		return
	_bench_t += dt
	if Quality.arg("trace") != "" and int(_bench_t) != int(_bench_t - dt):
		var ri := RenderingServer
		print("TRACE %d s: %.0f FPS, process %.1f ms, fysik %.1f ms, ritanrop %d, trianglar %.1f M, videominne %d MB, debris %d, svärm %.0f m, ute %d" % [int(_bench_t), Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, ri.get_rendering_info(ri.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), ri.get_rendering_info(ri.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, ri.get_rendering_info(ri.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, _race.fx.debris_count(), _race.leader().progress - _race.swarm.front_s, _race.cars.filter(func(c): return c.out).size()])
	if _bench_t > 5.0:
		_bench_frames.append(dt * 1000.0)
	if _bench_t < _bench_len:
		return
	_bench = false
	var a := _bench_frames.duplicate()
	a.sort()
	var sum := 0.0
	for f in a:
		sum += f
	var avg := 1000.0 * a.size() / sum
	var low := 1000.0 / a[int(a.size() * 0.99)]
	var ok := avg >= 60.0 and low >= 50.0
	var txt := "BLOCK FIVE BENCH\nprofile: %s\nscreen: %s\ngraphics card: %s\naverage: %.0f FPS\n1%% low: %.0f FPS\nresult: %s\n" % [
		Quality.active, DisplayServer.window_get_size(), RenderingServer.get_video_adapter_name(), avg, low, "PASSED" if ok else "BELOW TARGET"]
	print(txt)
	var f := FileAccess.open("user://bench_result.txt", FileAccess.WRITE)
	if f:
		f.store_string(txt)
	if OS.get_name() == "Windows":
		OS.shell_open(ProjectSettings.globalize_path("user://bench_result.txt"))
	get_tree().quit()
