class_name FacadeLibrary
extends RefCounted
## Kopplar foton till husfasader enbart via filnamn. Lägg t.ex. refs/syd_ute_03.jpg
## så byts just den platshållaren ut. Ingen kod behöver ändras.

const EXT: Array[String] = ["jpg", "jpeg", "png", "webp"]
## material, meter per upprepning, ton
const WALLS: Array = [
	["red_brick_03", 1.9, Color("b8aaa4")], ["factory_brick", 1.7, Color("9d958c")], ["plastered_wall_05", 2.6, Color("e6e2da")],
	["concrete_wall_008", 3.0, Color("b9bcc0")], ["red_plaster_weathered", 2.8, Color("a89c94")], ["red_brick_03", 1.9, Color("7d7f86")],
]
static var used: Array[String] = []


static func material(slot: String, size_m: Vector2, seed_: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/facade.gdshader")
	m.set_shader_parameter("size_m", size_m)
	m.set_shader_parameter("seed", float(seed_ % 97))
	var w: Array = WALLS[seed_ % WALLS.size()]
	Mats.feed(m, "wall", w[0])
	Mats.feed(m, "iron", "corrugated_iron_02")
	m.set_shader_parameter("tile_m", w[1])
	m.set_shader_parameter("tint", w[2])
	for e in EXT:
		var p := "res://refs/%s.%s" % [slot, e]
		if ResourceLoader.exists(p):
			m.set_shader_parameter("photo", load(p))
			m.set_shader_parameter("use_photo", true)
			used.append(slot)
			break
	return m
