extends Node
## Studiobilder till build/shots/. --what=cars|parts|props|shop|zombies|street

func _ready() -> void:
	if Quality.arg("what") == "street":
		await _street()
		return
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("17191c")
	var sky := Sky.new()
	var sm := PanoramaSkyMaterial.new()
	sm.panorama = preload("res://assets/sky/festival_island_dusk_2k.hdr")
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.3
	env.ssao_enabled = true
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for r in [[Vector3(-38, 30, 0), Color("ffe2c0"), 1.7], [Vector3(-20, -140, 0), Color("9cc0ff"), 0.9]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = r[0]
		l.light_color = r[1]
		l.light_energy = r[2]
		l.shadow_enabled = true
		add_child(l)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	fl.mesh = pm
	fl.material_override = Mats.solid("concrete_floor_worn_001", Color("777777"), 3.0)
	add_child(fl)
	var cam := Camera3D.new()
	cam.fov = 30
	add_child(cam)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	if Quality.arg("what") == "zombies": # närbilder på alla fyra modellerna
		var zr := ZombieRenderer.new()
		add_child(zr)
		for i in 8:
			await get_tree().process_frame
			zr.begin(PackedVector3Array([Vector3.ZERO]))
			for m in 4:
				for q in 3: # framifrån, från sidan, bakifrån
					var z := Transform3D(Basis(Vector3.UP, PI + q * 1.9), Vector3(m * 1.35 - 2.0, 0, -q * 1.7))
					zr.add(m, z, q % 2, 0.3 + m * 0.2, 0.13 + m * 0.21 + q * 0.09, 0.25 + 0.25 * q)
			zr.flush()
		cam.fov = 30
		cam.position = Vector3(0, 1.75, 6.4)
		cam.look_at(Vector3(0, 0.95, -0.6))
		await shoot("zombies1")
		cam.fov = 17
		cam.position = Vector3(-1.3, 1.65, 4.6)
		cam.look_at(Vector3(-1.3, 1.35, 0))
		await shoot("zombies2")
		cam.position.x = 1.35
		cam.look_at(Vector3(1.35, 1.35, 0))
		await shoot("zombies3")
		get_tree().quit()
		return
	if Quality.arg("what") == "shop":
		for c in get_children():
			if c != cam:
				c.queue_free()
		var ws := Workshop.new()
		add_child(ws)
		var v := CarVisual.new()
		add_child(v)
		v.setup(Build.preset("BOX KART"), Brand.SPRAY[0], 1.0)
		ws.position.y = v.settle(Build.preset("BOX KART"))
		cam.fov = 38
		cam.position = Vector3(3.4, 1.7, 4.8)
		cam.look_at(Vector3(0, 0.3, -0.4))
		await shoot("shop1")
		cam.fov = 60
		cam.position = Vector3(5.0, 2.2, 5.5)
		cam.look_at(Vector3(-1.5, 0.9, -2))
		await shoot("shop2")
		get_tree().quit()
		return
	if Quality.arg("what") == "parts":
		var i := 0
		for id in ["hub", "driver", "arms", "head"] + Parts.ORDER:
			var v := CarVisual.new()
			v.mat = CarVisual.paint_material(Brand.SPRAY[i % 5])
			v.mat.set_shader_parameter("progress", 1.0 if i % 2 else 0.0)
			add_child(v)
			v.position = Vector3((i % 6 - 2.5) * 1.9, 0.45, (i / 6 - 1) * 2.0)
			if id in ["hub", "driver", "arms", "head"]:
				v._add(v, id, Vector3.ZERO)
			else:
				var n := v.part_node(id, Vector3i(4, 0, 4))
				v.add_child(n)
				n.position = Vector3.ZERO
			v.rotation.y = PI + 0.5
			i += 1
		cam.position = Vector3(0, 5.5, 13)
		cam.look_at(Vector3(0, 0.2, 0.3))
		await shoot("parts")
	elif Quality.arg("what") == "mods": # alla val, ett per bil
		for k in Parts.SLOTS:
			var row: Array[Node] = []
			for j in 5:
				var b := Build.preset("BOX KART")
				b.choose(k, Parts.SLOTS[k][j])
				var v := CarVisual.new()
				add_child(v)
				v.setup(b, Brand.SPRAY[j], 0.85)
				v.position = Vector3((j - 2) * 2.15, -v.settle(b), 0)
				v.rotation.y = {"rear": -0.55, "tire": 1.05 + PI * 0.5}.get(k, PI - 0.6)
				row.append(v)
			cam.fov = 30
			cam.position = Vector3(0, 3.2, 12.5)
			cam.look_at(Vector3(0, 0.45, 0))
			await shoot("val_" + k)
			for v in row:
				v.queue_free()
	elif Quality.arg("what") == "driver": # föraren nära, rattande, med bakljus och lågor
		var b := Build.preset("BOX KART")
		b.choose("rear", "rear_v8")
		var v := CarVisual.new()
		add_child(v)
		v.setup(b, Brand.SPRAY[0], 1.0)
		v.position.y = -v.settle(b)
		cam.fov = 30
		for q in [["fram", Vector3(-1.5, 1.35, -2.0), 0.7], ["sida", Vector3(2.3, 1.2, 0.1), 0.0], ["bak", Vector3(1.3, 1.5, 3.6), -0.7]]:
			for i in 60:
				v.drive(q[2], -q[2] * 0.6, 0.0, 0.05)
			v.lights(1.0, 0.8 if q[0] == "bak" else 0.0)
			cam.position = q[1]
			cam.look_at(Vector3(0, 0.85, 0.05) if q[0] != "bak" else Vector3(0, 0.6, 0.5))
			await shoot("forare_" + q[0])
	elif Quality.arg("what") == "props":
		var i := 0
		for id in Props.list():
			var n := Props.node(id, Vector3((i % 11 - 5) * 2.1, 0, (i / 11 - 1.5) * 2.7), 0.5, Color("ffc070"))
			var z := Props.size(id)
			var big := maxf(z.x, maxf(z.y, z.z))
			n.scale = Vector3.ONE * (1.7 / big)
			n.position.y = 1.7 if id in ["lamp_hang", "tube"] else (0.8 if z.y < 0.1 else 0.0)
			add_child(n)
			i += 1
		cam.position = Vector3(0, 10, 22)
		cam.look_at(Vector3(0, 0.4, -0.5))
		await shoot("props")
	else:
		var i := 0
		for k in Build.PRESETS:
			var v := CarVisual.new()
			add_child(v)
			v.setup(Build.preset(k), Brand.SPRAY[i % 5], 1.0)
			v.blood(0.75 if i == 3 else (0.35 if i == 1 else 0.0))
			v.position = Vector3(0, 0.12, 0)
			v.visible = false
			i += 1
		for j in Build.PRESETS.size():
			var v: Node3D = get_child(get_child_count() - Build.PRESETS.size() + j)
			v.visible = true
			cam.position = Vector3(-3.6, 1.9, -5.4)
			cam.look_at(Vector3(0, 0.45, 0))
			await shoot("kart%d_fram" % j)
			cam.position = Vector3(3.3, 2.2, 5.2)
			cam.look_at(Vector3(0, 0.45, 0))
			await shoot("kart%d_bak" % j)
			v.visible = false
	get_tree().quit()


func shoot(n: String) -> void:
	for i in (24 if Quality.p.mist else 12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % n)


## Tomma kvarteret från fasta platser, så att före och efter går att jämföra.
func _street() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	Quality.apply_viewport(get_viewport())
	var track := TrackPath.new()
	var w := BlockWorld.new()
	add_child(w)
	w.setup(track)
	var side := Roadside.new()
	add_child(side)
	side.setup(track, null)
	var cam := Camera3D.new()
	add_child(cam)
	for i in 30:
		await get_tree().process_frame
	# namn, [s, sida, höjd], [s, sida, höjd], bildvinkel
	for v in [["gata1", [30, 0, 2.6], [50, 0, 1.6], 70], ["gata2", [62, 3.5, 1.7], [71, 10.0, 3.6], 60], ["gata3", [90, -2, 0.9], [102, -5, 0.2], 60],
			["gata4", [140, -5, 2.4], [128, -9.8, 5.5], 70], ["gata5", [250, 2, 2.2], [232, -7, 3.6], 65], ["gata6", [168, 0, 3.0], [190, 3, 2.4], 75]]:
		if Quality.arg("only") != "" and not v[0] in Quality.arg("only").split(","):
			continue
		cam.fov = v[3]
		cam.position = track.point(v[1][0], v[1][1]) + Vector3.UP * v[1][2]
		cam.look_at(track.point(v[2][0], v[2][1]) + Vector3.UP * v[2][2])
		await shoot(v[0])
	w.storm.set_process(false)
	# närbilder i gatans eget ljus: bil, zombier och blixt
	var base := Transform3D(track.basis_at(78.0), track.point(78.0, -2.0))
	var car := CarVisual.new()
	add_child(car)
	car.setup(Build.preset("BOX KART"), Brand.SPRAY[0], 1.0)
	car.mat.set_shader_parameter("wet", 0.8)
	car.blood(0.3)
	car.global_transform = base
	car.position.y = car.settle(Build.preset("BOX KART"))
	var zr := ZombieRenderer.new()
	add_child(zr)
	var draw := func() -> void:
		zr.begin(PackedVector3Array([cam.global_position]))
		for m in 8:
			zr.add(m % 4, base * Transform3D(Basis(Vector3.UP, PI + (m - 3.5) * 0.25), Vector3((m - 3.5) * 0.85, 0, -7.0 - (m % 3))), m % 2, 0.13 * m, 0.13 + m * 0.11, 0.15 + 0.1 * m)
		zr.flush()
	for v in [["nara_bil", Vector3(-1.5, 1.15, 2.1), Vector3(0, 0.45, 0), 45], ["nara_fram", Vector3(1.5, 0.95, -2.1), Vector3(0, 0.5, 0), 45],
			["nara_zombie", Vector3(0.2, 1.5, -3.6), Vector3(0, 1.1, -8), 45], ["blixt", Vector3(0, 1.9, 4.6), Vector3(0, 1.9, -8), 75]]:
		if Quality.arg("only") != "" and not v[0] in Quality.arg("only").split(","):
			continue
		cam.fov = v[3]
		cam.position = base * v[1]
		cam.look_at(base * v[2])
		draw.call()
		if v[0] == "blixt":
			w.storm.strike(base * Vector3(-40, 0, -280), 1.0)
			w.storm.show_at(0.04)
		await shoot(v[0])
	get_tree().quit()
