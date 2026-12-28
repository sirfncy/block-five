class_name DebugOverlay
extends CanvasLayer
## F3: allt du behöver för att avgöra om 60 FPS håller. Uppdateras fyra ggr/s.

var race: Race
var _l: Label
var _box: PanelContainer
var _t := 0.0
var _net_ms := 0
var frames := PackedFloat32Array() ## sista ~10 s i ms


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.06, 0.86)
	sb.set_content_margin_all(10)
	_box.add_theme_stylebox_override("panel", sb)
	_box.position = Vector2(12, 150)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_l = Label.new()
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Menlo", "Consolas", "monospace"])
	_l.add_theme_font_override("font", f)
	_l.add_theme_font_size_override("font_size", 14)
	_l.add_theme_color_override("font_color", Color("cfe9dc"))
	_box.add_child(_l)
	add_child(_box)
	visible = false


func low1() -> float:
	if frames.size() < 50:
		return 0.0
	var a := frames.duplicate()
	a.sort()
	return 1000.0 / a[int(a.size() * 0.99)]


func _process(dt: float) -> void:
	frames.append(dt * 1000.0)
	if frames.size() > 1200:
		frames = frames.slice(600)
	_t += dt
	if not visible or _t < 0.25:
		return
	_t = 0.0
	var o := PackedStringArray()
	o.append("VERSION      " + Boot.title(Boot.current))
	o.append("PROFIL       %s" % Quality.active)
	o.append("FPS          %d   (1%% lägst %d)" % [Engine.get_frames_per_second(), low1()])
	o.append("FYSIK        %.1f ms" % (Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0))
	o.append("DRAW CALLS   %d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if is_instance_valid(race) and not race.views.is_empty():
		var v := race.views[0].sub.size
		o.append("VYER         %d x %dx%d @ %d%%" % [race.views.size(), v.x, v.y, roundi(Quality.scale * 100)])
		var gpu := 0.0
		var cpu := 0.0
		for w in race.views:
			var rid := w.sub.get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(rid, true)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		o.append("RITA ALLA    gpu %s   cpu %.1f ms   (mål < 14)" % ["%.1f ms" % gpu if gpu > 0.0 else "–", cpu])
		o.append("DEBRIS       %d / %d" % [race.fx.debris_count(), int(Quality.p.debris_max)])
		o.append("BLOD / GLAS  %d / %d" % [race.fx.drops.live, race.fx.shards.live])
		o.append("FRONT-ZOMB   %d / %d" % [race.front.active, int(Quality.p.front_zombies_max)])
		o.append("SVÄRM LOD    nära %d  långt %d" % [race.zr.near_count, race.zr.far_count])
		o.append("SVÄRM FART   %.1f m/s" % race.swarm.speed)
	if Net.online():
		o.append("")
		o.append("NÄT          %s   ut %.1f kB/s" % ["värd" if Net.is_host() else "ansluten", Net.bytes_out / 1024.0 / maxf(0.25, (Time.get_ticks_msec() - _net_ms) / 1000.0)])
		Net.bytes_out = 0
		_net_ms = Time.get_ticks_msec()
		for id in multiplayer.get_peers():
			o.append("DATOR %-6d rtt %d ms   tapp %.1f %%" % [id % 100000, Net.rtt(id), Net.loss(id) * 100.0])
	o.append("")
	o.append("     KÄLLA        RTT   JITTER   DROP")
	for s in Players.slots:
		if not s.active():
			continue
		var c := Phones.client_for(s.index)
		if c.is_empty():
			o.append("%s   %-10s     –        –      –%s" % [s.label(), s.source, "" if s.connected else "  TAPPAD"])
		else:
			o.append("%s   %-8s %4d ms  %4.1f ms  %4.1f %%" % [s.label(), s.source, c.rtt, c.jitter, Phones.drop_rate(c) * 100.0])
	_l.text = "\n".join(o)
