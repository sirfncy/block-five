class_name Gore
extends RefCounted
## Blodet i gränssnittet. Bilderna i assets/blood görs av tools/make_blood.py.

const SPLATS: Texture2D = preload("res://assets/blood/ui_splats.png")
const HAND: Texture2D = preload("res://assets/blood/ui_hand.png")
const DRIPS: Texture2D = preload("res://assets/blood/ui_drips.png")
const BRUSH: Texture2D = preload("res://assets/blood/ui_brush.png")
const PAINT: Texture2D = preload("res://assets/blood/ui_paint.png") ## vit, färgas med modulate
const TITLE: Texture2D = preload("res://assets/blood/ui_title.png")


## Penseldrag. fill < 1 klipper det från höger (används som mätare).
static func stroke(ci: CanvasItem, r: Rect2, variant := 0, color := Color.WHITE, paint := false, fill := 1.0) -> void:
	fill = clampf(fill, 0.0, 1.0)
	if fill <= 0.0:
		return
	var src := Rect2(0, (variant % 4) * 256, 1024 * fill, 256)
	ci.draw_texture_rect_region(PAINT if paint else BRUSH, Rect2(r.position, Vector2(r.size.x * fill, r.size.y)), src, color)


static func splat(ci: CanvasItem, at: Vector2, size: float, variant := 0, rot := 0.0, alpha := 1.0) -> void:
	ci.draw_set_transform(at, rot)
	ci.draw_texture_rect_region(SPLATS, Rect2(-Vector2.ONE * size * 0.5, Vector2.ONE * size), Rect2((variant % 2) * 1024, (variant / 2 % 2) * 1024, 1024, 1024), Color(1, 1, 1, alpha))
	ci.draw_set_transform(Vector2.ZERO)


## Knapparnas penseldrag som StyleBox.
static func box(variant: int, color: Color, paint := true) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = PAINT if paint else BRUSH
	sb.region_rect = Rect2(0, (variant % 4) * 256, 1024, 256)
	sb.modulate_color = color
	sb.content_margin_left = 24
	sb.content_margin_right = 34
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	sb.expand_margin_left = 6
	sb.expand_margin_right = 14
	sb.expand_margin_top = 5
	sb.expand_margin_bottom = 5
	return sb


static func panel(accent := Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.028, 0.03, 0.8)
	sb.set_content_margin_all(16)
	sb.border_width_bottom = 4
	sb.border_color = accent
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 14
	return sb


## Blod som rinner ner från överkanten och stannar.
static func drips(parent: Control, height := 0.42, delay := 0.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = DRIPS
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.anchor_right = 1.0
	t.anchor_bottom = height
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ui_drips.gdshader")
	m.set_shader_parameter("delay", delay)
	t.material = m
	parent.add_child(t)
	t.set_meta("t0", Time.get_ticks_msec())
	var tw := t.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("run", v), 0.0, 1.0, 3.2).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return t


## Smutsig betongvägg med lampsken, vinjett och korn. Bakgrund där inget 3D syns.
static func wall(parent: Control, dark := 1.0) -> ColorRect:
	var c := ColorRect.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ui_wall.gdshader")
	m.set_shader_parameter("wall", Mats.tex("concrete_wall_008", "col"))
	m.set_shader_parameter("wall_nor", Mats.tex("concrete_wall_008", "nor"))
	m.set_shader_parameter("blood_tile", preload("res://assets/blood/blood_tile.png"))
	m.set_shader_parameter("dark", dark)
	c.material = m
	parent.add_child(c)
	return c


## Mörkar kanterna ovanpå en 3D-bild så att texten går att läsa. Mest till vänster och nertill.
static func shade(parent: Control, left := 0.85, bottom := 0.8) -> ColorRect:
	var c := ColorRect.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ui_shade.gdshader")
	m.set_shader_parameter("left", left)
	m.set_shader_parameter("bottom", bottom)
	c.material = m
	parent.add_child(c)
	return c
