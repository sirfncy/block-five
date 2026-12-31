class_name Mats
extends RefCounted
## Skannade material (Poly Haven, CC0). Tre bilder per material i assets/materials:
## _col = färg, _nor = normalkarta, _arm = skuggning/råhet/metall.

const DIR := "res://assets/materials/%s_%s.jpg"
const GROUND := preload("res://assets/street/ground.png") ## sprickor, skarvar, vatten och fläckar
static var _cache := {}


static func tex(name_: String, kind: String) -> Texture2D:
	return load(DIR % [name_, kind])


## Sätter <prefix>_col, _nor och _arm i en shader.
static func feed(m: ShaderMaterial, prefix: String, name_: String) -> void:
	for k in ["col", "nor", "arm"]:
		m.set_shader_parameter("%s_%s" % [prefix, k], tex(name_, k))


## Sten och plåt på husen. base = färg, eller per del ur MultiMesh om per_item.
static func trim(name_: String, base := Color.WHITE, tile_m := 1.6, per_item := false, joint := 0.0) -> ShaderMaterial:
	var key := str(["trim", name_, base, tile_m, per_item, joint])
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/trim.gdshader")
		feed(m, "surf", name_)
		m.set_shader_parameter("ground", GROUND)
		m.set_shader_parameter("base", base)
		m.set_shader_parameter("tile_m", tile_m)
		m.set_shader_parameter("per_item", per_item)
		m.set_shader_parameter("joint", joint)
		_cache[key] = m
	return _cache[key]


## Färdigt material som läggs på vilken form som helst utan UV-arbete.
static func solid(name_: String, tint := Color.WHITE, tile_m := 1.0, metal := 0.0, rough := 1.0) -> StandardMaterial3D:
	var key := str([name_, tint, tile_m, metal, rough])
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = tex(name_, "col")
	m.normal_enabled = true
	m.normal_texture = tex(name_, "nor")
	m.roughness_texture = tex(name_, "arm")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = rough
	m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / tile_m
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m
