class_name Style
extends RefCounted
## Colours and shapes of the flat parts of the screen.

const NIGHT := Color("14222b")
const PANEL := Color("14222bdd")
const COPPER := Color("d4875a")
const GOLD := Color("f2c879")
const CREAM := Color("f6ecdc")
const MINT := Color("8fd0bd")


static func theme() -> Theme:
	var out := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Noto Sans", "DejaVu Sans", "sans-serif"])
	font.allow_system_fallback = true
	out.default_font = font
	out.default_font_size = 16
	for type: String in ["Label", "Button", "OptionButton", "CheckBox", "LineEdit", "TextEdit", "SpinBox"]:
		out.set_color("font_color", type, CREAM)
	for type: String in ["Button", "OptionButton"]:
		out.set_stylebox("normal", type, box(Color("24404a"), 8, COPPER.darkened(0.45), 10))
		out.set_stylebox("hover", type, box(Color("2f5660"), 8, COPPER, 10))
		out.set_stylebox("pressed", type, box(Color("1b3038"), 8, GOLD, 10))
		out.set_stylebox("disabled", type, box(Color("1a2a31"), 8, Color("2a3d45"), 10))
		out.set_stylebox("focus", type, box(Color.TRANSPARENT, 8, GOLD, 10))
		out.set_color("font_hover_color", type, Color.WHITE)
		out.set_color("font_pressed_color", type, GOLD)
	out.set_stylebox("panel", "PanelContainer", box(PANEL, 12, COPPER.darkened(0.3), 14))
	for type: String in ["LineEdit", "TextEdit"]:
		out.set_stylebox("normal", type, box(Color("0e181e"), 6, Color("2f4a54"), 8))
		out.set_stylebox("focus", type, box(Color.TRANSPARENT, 6, GOLD, 8))
	out.set_stylebox("panel", "PopupMenu", box(NIGHT, 8, COPPER.darkened(0.3), 8))
	return out


static func box(color: Color, radius: int, border := Color.TRANSPARENT, margin := 0) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = color
	out.set_corner_radius_all(radius)
	out.set_content_margin_all(margin)
	if border.a > 0:
		out.border_color = border
		out.set_border_width_all(1)
	return out


static func serif(weight := 700) -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Noto Serif", "DejaVu Serif", "serif"])
	font.font_weight = weight
	return font


static func label(text: String, font_size := 16, color := CREAM, bold := false) -> Label:
	var out := Label.new()
	out.text = text
	out.add_theme_font_size_override("font_size", font_size)
	out.add_theme_color_override("font_color", color)
	if bold:
		out.add_theme_font_override("font", serif())
	return out


## Shows that this button is the one that was chosen.
static func mark(b: Button, color: Color) -> void:
	b.add_theme_stylebox_override("normal", box(color.darkened(0.45), 8, color.lightened(0.2), 10))
	b.add_theme_stylebox_override("hover", box(color.darkened(0.35), 8, color.lightened(0.3), 10))


static func button(text: String, pressed: Callable, main := false) -> Button:
	var out := Button.new()
	out.text = text
	out.focus_mode = Control.FOCUS_NONE
	out.pressed.connect(pressed)
	if main:
		out.add_theme_stylebox_override("normal", box(Color("b9683c"), 8, GOLD, 12))
		out.add_theme_stylebox_override("hover", box(Color("d17c4a"), 8, GOLD, 12))
		out.add_theme_font_size_override("font_size", 18)
	return out
