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
const SPRAY_NAMES: Array[String] = ["SIGNALORANGE", "SYRAGUL", "KOBOLT", "MINT", "MAGENTA"]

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
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = CONCRETE
		sb.set_content_margin_all(10)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.border_color = Color("454a52")
		sb.set_border_width_all(2)
		sb.skew = Vector2(SLANT, 0)
		match state:
			"hover": sb.bg_color = Color("3a3e45")
			"pressed": sb.bg_color = SPRAY[0]
			"focus":
				sb.draw_center = false
				sb.border_color = SPRAY[0]
				sb.set_border_width_all(3)
		t.set_stylebox(state, "Button", sb)
	t.set_color("font_color", "Button", CHALK)
	return t


static func label(text: String, size := 20, color := CHALK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
