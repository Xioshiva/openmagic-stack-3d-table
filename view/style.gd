class_name Style
extends RefCounted
## Colours and shapes of the flat parts of the screen.

const NIGHT := Color("14222b")
const PANEL := Color("14222bdd")
const COPPER := Color("d4875a")
const GOLD := Color("f2c879")
const CREAM := Color("f6ecdc")
const MINT := Color("8fd0bd")

static var _corners: ShaderMaterial


static func theme() -> Theme:
	var out := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Noto Sans", "DejaVu Sans", "sans-serif"])
	font.fallbacks = [Signs.font()]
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


## For numbers: every digit as high as the others. It comes with Godot, so it is the same everywhere.
static func numbers() -> FontVariation:
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.7
	return font


static func label(text: String, font_size := 16, color := CREAM, bold := false) -> Label:
	var out := Label.new()
	out.text = text
	out.add_theme_font_size_override("font_size", font_size)
	out.add_theme_color_override("font_color", color)
	if bold:
		out.add_theme_font_override("font", serif())
	return out


## Shows a card's picture without the white corners outside of its round ones.
static func card_picture(size: Vector2) -> TextureRect:
	if not _corners:
		_corners = ShaderMaterial.new()
		_corners.shader = Shader.new()
		_corners.shader.code = "
			shader_type canvas_item;
			void fragment() {
				vec2 to_edge = (0.5 - abs(UV - 0.5)) * vec2(5.0, 7.0);
				float outside = length(max(vec2(0.24) - to_edge, 0.0)) - 0.24;
				COLOR.a *= 1.0 - smoothstep(-fwidth(outside), 0.0, outside);
			}"
	var out := TextureRect.new()
	out.custom_minimum_size = size
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	out.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.material = _corners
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


## A button for what cannot be undone: it asks once more.
static func careful_button(text: String, sure: String, pressed: Callable) -> Button:
	var out := button(text, func() -> void: pass)
	out.pressed.connect(func() -> void:
		if out.text == sure:
			pressed.call()
		else:
			out.text = sure)
	out.mouse_exited.connect(func() -> void: out.text = text)
	return out
