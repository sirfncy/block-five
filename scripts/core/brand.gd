class_name Brand
extends RefCounted
## Varumärket BLOCK FIVE: färger, typsnitt och texter på ett ställe.

const ASPHALT := Color("141618")
const CONCRETE := Color("2b2e33")
const CHALK := Color("e6e8eb")
const DIM := Color("7c828a")
const DANGER := Color("ff2218")

const SPRAY: Array[Color] = [
	Color("ff5a1f"), Color("e8ff1f"), Color("2f5cff"), Color("3dffb0"), Color("ff2bd1"),
]
const SPRAY_NAMES: Array[String] = ["SIGNAL ORANGE", "ACID YELLOW", "COBALT", "MINT", "MAGENTA"]

const TITLE := "BLOCK FIVE"
const SUBTITLE := "ZOMBIE RUN"
const TAGLINE := "5 LAPS. UNTESTED RIGS. NOTHING SURVIVES."
## Ett race är ALLTID exakt fem varv. Ändra inte.
const LAPS := 5

## Fet kursiv rubrikstil. Barlow Condensed Black Italic (SIL OFL) följer med spelet,
## så att Mac, PC och mobil ser likadana ut.
const FONT: FontFile = preload("res://assets/fonts/BarlowCondensed-BlackItalic.ttf")
## Samma lutning på knappar, paneler och logga som i bokstäverna.
const SLANT := 0.2


static func font() -> Font:
	return FONT


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 20
	t.set_color("font_color", "Label", CHALK)
	for q in [["normal", 1, Color("26282c")], ["hover", 1, Color("7a1216")], ["disabled", 1, Color(0.1, 0.1, 0.11, 0.7)]]:
		t.set_stylebox(q[0], "Button", Gore.box(q[1], q[2]))
	t.set_stylebox("focus", "Button", Gore.box(0, Color.WHITE, false))
	t.set_stylebox("pressed", "Button", Gore.box(2, Color(1.4, 1.2, 1.2), false))
	t.set_color("font_disabled_color", "Button", DIM)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_outline_color", "Button", Color(0.03, 0, 0, 0.8))
	t.set_constant("outline_size", "Button", 5)
	var field := Gore.panel(DANGER)
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", field)
	t.set_color("font_color", "Button", CHALK)
	return t


static func label(text: String, size := 20, color := CHALK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 4)
	return l


static var _ink := {}
## Sliten tryckfärg. Läggs på all text av main.gd så att det vita aldrig blir skarpt.
## Liten text får mindre slitage, annars går den inte att läsa.
static func ink(amount := 0.8) -> ShaderMaterial:
	if not _ink.has(amount):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/ui_ink.gdshader")
		m.set_shader_parameter("grunge", preload("res://assets/blood/grunge.png"))
		m.set_shader_parameter("amount", amount)
		_ink[amount] = m
	return _ink[amount]


static func ink_node(n: Node) -> void:
	if (n is Label or n is Button or n is LineEdit) and n.material == null:
		var px: int = n.get_theme_font_size("font_size")
		n.material = ink(0.9 if px >= 44 else (0.6 if px >= 28 else 0.3))
