class_name Mirror
extends Node
## Fotograferar de åtta husfasaderna rakt framifrån, en gång per lopp, till bilden som den våta gatan speglar.
## Går i bakgrunden under nedräkningen: åtta rutor per bildruta i åtta bildrutor.

const W := 190.0
const H := 19.3
const COLS := 8
const CELL := Vector2i(256, 208)
const OUT := 3.1 ## kamerans avstånd från väggen: bakom kantstenen, så att inga bilar kommer med

static var _mats: Array[ShaderMaterial] = []
static var _tex: ImageTexture
var _env: Environment
var _run := 0


## Nytt lopp: glöm den gamla gatan.
static func clear() -> void:
	_mats = []
	_tex = null


## Material som ligger på vägen och ska spegla husen. Går att lägga till när som helst.
static func feed(m: ShaderMaterial) -> ShaderMaterial:
	_mats.append(m)
	m.set_shader_parameter("mirror_taps", taps())
	if _tex:
		m.set_shader_parameter("mirror_tex", _tex)
		m.set_shader_parameter("mirror_on", 1.0)
	return m


static func taps() -> int:
	return 6 if Quality.p.ssr else 3


func setup(world: BlockWorld) -> void:
	_env = world.env.duplicate()
	_env.background_mode = Environment.BG_CLEAR_COLOR # genomskinligt där himlen syns
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.tonemap_exposure = 1.0
	for k in ["fog", "volumetric_fog", "glow", "ssr", "ssao", "ssil", "adjustment"]:
		_env.set(k + "_enabled", false)
	for l in world.find_children("*", "Light3D", true, false):
		l.layers |= 2
	Quality.changed.connect(bake)
	bake()


func bake() -> void:
	if DisplayServer.get_name() == "headless" or Street.off("mirror"):
		return
	for m in _mats:
		m.set_shader_parameter("mirror_taps", taps())
	_run += 1
	var me := _run
	for i in 4: # låt husen och lamporna komma på plats först
		await get_tree().process_frame
	if me != _run:
		return
	var ix := TrackPath.HALF_X - TrackPath.WALL
	var iz := TrackPath.HALF_Z - TrackPath.WALL
	var ox := TrackPath.HALF_X + TrackPath.WALL
	var oz := TrackPath.HALF_Z + TrackPath.WALL
	# [blickriktning, väggens avstånd från mitten], samma ordning som i mirror.gdshaderinc
	var rows := [[Vector3.FORWARD, iz], [Vector3.BACK, iz], [Vector3.LEFT, ix], [Vector3.RIGHT, ix],
		[Vector3.BACK, oz], [Vector3.FORWARD, oz], [Vector3.RIGHT, ox], [Vector3.LEFT, ox]]
	var rigs: Array[SubViewport] = []
	for r in rows:
		var vp := SubViewport.new()
		vp.size = CELL
		vp.transparent_bg = true
		vp.use_hdr_2d = true
		vp.positional_shadow_atlas_size = 0
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.world_3d = (get_parent() as Node3D).get_world_3d()
		var c := Camera3D.new()
		c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		c.projection = Camera3D.PROJECTION_ORTHOGONAL
		c.size = H
		c.near = 0.02
		c.far = 16.0
		c.cull_mask = 2
		c.environment = _env
		vp.add_child(c)
		add_child(vp)
		c.current = true
		rigs.append(vp)
	var all := Image.create_empty(CELL.x * COLS, CELL.y * 8, false, Image.FORMAT_RGBAH)
	for i in COLS:
		for j in 8:
			var dir: Vector3 = rows[j][0]
			var right := dir.cross(Vector3.UP)
			var plane: float = rows[j][1] * (-1.0 if j < 4 else 1.0) # inre väggar ses utifrån, yttre inifrån
			var p := dir * (plane - OUT) + Vector3.UP * H * 0.5
			p += right.abs() * ((i + 0.5) / COLS - 0.5) * W
			rigs[j].get_child(0).transform = Transform3D(Basis.looking_at(dir), p)
			rigs[j].render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if me != _run or not is_inside_tree():
			break
		for j in 8:
			var img := rigs[j].get_texture().get_image()
			img.convert(Image.FORMAT_RGBAH)
			var right: Vector3 = (rows[j][0] as Vector3).cross(Vector3.UP)
			if right.x + right.z < 0.0:
				img.flip_x()
			all.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, j * CELL.y))
	for v in rigs:
		v.queue_free()
	if me != _run or not is_inside_tree():
		return
	all.generate_mipmaps()
	if Quality.arg("mirror-dump"):
		all.save_exr(Quality.arg("mirror-dump"))
	_tex = ImageTexture.create_from_image(all)
	for m in _mats:
		m.set_shader_parameter("mirror_tex", _tex)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		for m in _mats:
			m.set_shader_parameter("mirror_on", k), 0.0, 1.0, 0.5)
