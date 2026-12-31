class_name FacadeLibrary
extends RefCounted
## Bestämmer hur varje hus ser ut: material, fönstertyp, lister och vad som sitter i varje ruta.
## Kopplar också foton till husfasader enbart via filnamn. Lägg t.ex. refs/syd_ute_03.jpg
## så byts just den platshållaren ut. Ingen kod behöver ändras.

enum {WINDOW, BOARDED, SHUTTER, SHOP, DOOR, BLANK} ## samma ordning som i facade.gdshader
const EXT: Array[String] = ["jpg", "jpeg", "png", "webp"]
## material, meter per upprepning, ton, färg på lister och omfattningar, hur mycket puts som släppt
const WALLS: Array = [
	["red_brick_03", 1.9, Color("e6d6ce"), Color("c9c0b2"), 0.0],
	["plastered_wall_05", 2.6, Color("e9dfc8"), Color("d8d2c4"), 1.0],
	["factory_brick", 1.7, Color("d8cbbb"), Color("8d8a85"), 0.0],
	["red_plaster_weathered", 2.8, Color("e0d0c2"), Color("cfc6b4"), 0.8],
	["plastered_wall_05", 2.6, Color("a9b3ae"), Color("c4c4bc"), 1.3],
	["concrete_wall_008", 3.0, Color("d6d7d6"), Color("a3a5a6"), 0.0],
	["red_brick_03", 1.9, Color("a59c9a"), Color("9a958c"), 0.0],
	["plastered_wall_05", 2.6, Color("d9b98a"), Color("d6ccb6"), 0.9],
]
## fönstrets ruta (andel av fönsteravståndet), spröjs, omfattning
const STYLES := {
	"sten": [Vector4(0.27, 0.27, 0.73, 0.83), Vector2(2, 2), "omf_sten"],
	"krona": [Vector4(0.3, 0.2, 0.7, 0.82), Vector2(2, 3), "omf_krona"],
	"tegel": [Vector4(0.22, 0.27, 0.78, 0.85), Vector2(5, 4), "omf_tegel"],
	"plat": [Vector4(0.15, 0.31, 0.85, 0.83), Vector2(3, 1), "omf_plat"],
}
const FITS := {"red_brick_03": ["sten", "krona"], "factory_brick": ["tegel"], "plastered_wall_05": ["krona", "sten"], "red_plaster_weathered": ["sten", "krona"], "concrete_wall_008": ["plat"]}
const FRAMES: Array = [Color("a39c8c"), Color("2f3a35"), Color("4a2f26"), Color("6f7470"), Color("23272b")]
static var used: Array[String] = []


## Allt om ett hus, så att väggens bild och de lösa delarna stämmer överens.
static func plan(seed_: int, size_m: Vector2) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var wall: Array = WALLS[rng.randi() % WALLS.size()]
	var fits: Array = FITS[wall[0]]
	var style: String = fits[rng.randi() % fits.size()]
	var cols := int(size_m.x / 3.2)
	var rows := int(size_m.y / 2.9)
	var img := Image.create(cols, rows, false, Image.FORMAT_RGBA8)
	var kinds: Array[PackedInt32Array] = []
	var door := rng.randi_range(1, cols - 2)
	for y in rows:
		var line := PackedInt32Array()
		for x in cols:
			var r := rng.randf()
			var kind := WINDOW
			if y == 0:
				kind = DOOR if x == door else (SHUTTER if r < 0.36 else (SHOP if r < 0.78 else (BOARDED if r < 0.9 else BLANK)))
			else:
				kind = BOARDED if r < 0.13 else (BLANK if r < 0.16 else WINDOW)
			line.append(kind)
			var light := 0.0
			var q := rng.randf()
			if kind in [WINDOW, SHOP, DOOR] and q < 0.17:
				light = 0.3 if q < 0.115 else (0.65 if q < 0.145 else 1.0)
			img.set_pixel(x, y, Color(kind / 8.0, rng.randf(), light, rng.randf()))
		kinds.append(line)
	return {"wall": wall, "style": STYLES[style], "name": style, "cols": cols, "rows": rows, "kinds": kinds, "cells": ImageTexture.create_from_image(img), "seed": seed_ % 97, "frame": FRAMES[rng.randi() % FRAMES.size()]}


static func material(slot: String, size_m: Vector2, p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/facade.gdshader")
	m.set_shader_parameter("size_m", size_m)
	m.set_shader_parameter("seed", float(p.seed))
	Mats.feed(m, "wall", p.wall[0])
	Mats.feed(m, "iron", "corrugated_iron_02")
	for k in ["col", "nor"]:
		m.set_shader_parameter("under_" + k, Mats.tex("red_brick_03", k))
	m.set_shader_parameter("wood_col", Mats.tex("plywood", "col"))
	m.set_shader_parameter("ground", Mats.GROUND)
	m.set_shader_parameter("tile_m", p.wall[1])
	m.set_shader_parameter("tint", p.wall[2])
	m.set_shader_parameter("peel", p.wall[4])
	m.set_shader_parameter("win", p.style[0])
	m.set_shader_parameter("panes", p.style[1])
	m.set_shader_parameter("frame_col", p.frame)
	m.set_shader_parameter("cells", p.cells)
	for e in EXT:
		var f := "res://refs/%s.%s" % [slot, e]
		if ResourceLoader.exists(f):
			m.set_shader_parameter("photo", load(f))
			m.set_shader_parameter("use_photo", true)
			used.append(slot)
			break
	return m
