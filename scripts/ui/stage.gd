class_name Stage
extends Control
## Levande 3D-bakgrund: verkstaden med en bil i. Lobbyn och garaget delar den.

var sub: SubViewport
var cam: Camera3D
var rig: Node3D
var shop: Workshop
var tex: TextureRect
var car: CarVisual
var build: Build
var steer := 0.25 ## så mycket föraren rattar på skoj
var gaze := Vector3.ZERO ## något särskilt att titta på, i bilens rymd
var _t := randf() * 10.0


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	sub = SubViewport.new()
	sub.own_world_3d = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.msaa_3d = Viewport.MSAA_4X
	add_child(sub)
	shop = Workshop.new()
	sub.add_child(shop)
	rig = Node3D.new()
	rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sub.add_child(rig)
	car = CarVisual.new()
	rig.add_child(car)
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sub.add_child(cam)
	tex = TextureRect.new()
	tex.texture = sub.get_texture()
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	tex.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(tex)
	resized.connect(_fit)


func _fit() -> void:
	if is_inside_tree():
		var k := get_viewport().get_screen_transform().get_scale()
		sub.size = Vector2i((size * k).max(Vector2(64, 64)))


func _ready() -> void:
	_fit()


## Föraren provar ratten, ser sig om och glor på dig ibland.
func _process(dt: float) -> void:
	_t += dt
	if build == null or car.driver == null or car.nodes.is_empty():
		return
	var s := sin(_t * 0.9) * sin(_t * 0.37) * steer * 1.6
	if gaze != Vector3.ZERO:
		car.look = gaze
	elif fmod(_t, 9.0) > 5.2:
		car.look = car.global_transform.affine_inverse() * cam.global_position
	else:
		car.look = Vector3.ZERO
	car.drive(s, 0.0, 0.0, dt)
	car.lights(0.3, 0.0)
	var parts := build.all_parts()
	for i in car.wheel_nodes:
		if parts[i].at.z < 4:
			car.nodes[i].rotation.y = -s * 0.6


func show_car(build_: Build, color: Color, painted := 0.0, blood := 0.0) -> void:
	build = build_
	car.setup(build, color, painted)
	car.blood(blood)
	shop.position.y = car.settle(build)


## Kameran på en cirkel runt bilen. shift flyttar bilen i sidled i bilden.
func orbit(angle: float, r: float, h: float, look := Vector3(0, 0.2, 0), shift := 0.0) -> void:
	cam.position = Vector3(sin(angle) * r, h, cos(angle) * r)
	cam.look_at(look)
	cam.h_offset = shift
