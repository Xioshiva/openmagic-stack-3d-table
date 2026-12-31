class_name Style
extends RefCounted
## Helps with the flat parts of the screen. Their colours and shapes are in theme.tres; the ones here are for
## what is made while the program runs.

const NIGHT := Color("14222b")
const PANEL := Color("14222bdd")
const COPPER := Color("d4875a")
const GOLD := Color("f2c879")
const CREAM := Color("f6ecdc")
const MINT := Color("8fd0bd")


## The theme of all screens: colours, fonts and buttons. The project uses it by itself; this adds what
## a file cannot hold, the signs for mana.
static func theme() -> Theme:
	var out: Theme = load("res://view/theme.tres")
	if out.default_font.fallbacks.is_empty():
		out.default_font.fallbacks = [Signs.font()]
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


static func serif() -> Font:
	var font: Font = load("res://view/serif.tres")
	if font.fallbacks.is_empty():
		font.fallbacks = [Signs.font()]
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


static func card_picture(size: Vector2) -> TextureRect:
	var out := TextureRect.new()
	out.custom_minimum_size = size
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	out.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


## Shows this card in `face`, also when its picture arrives later.
static func follow(face: TextureRect, card: Dictionary, faces: CardFaces) -> void:
	face.texture = faces.picture(card)
	var key := CardFaces.key_of(card)
	var update := func(changed: String) -> void:
		if changed == key and is_instance_valid(face):
			face.texture = faces.picture(card)
	faces.changed.connect(update)
	face.tree_exiting.connect(func() -> void: faces.changed.disconnect(update))


## Shows whether this button is the one that was chosen.
static func mark(b: Button, color: Color, chosen := true) -> void:
	for state: String in ["normal", "hover"]:
		b.remove_theme_stylebox_override(state)
	if chosen:
		b.add_theme_stylebox_override("normal", box(color.darkened(0.45), 8, color.lightened(0.2), 10))
		b.add_theme_stylebox_override("hover", box(color.darkened(0.35), 8, color.lightened(0.3), 10))


static func button(text: String, pressed: Callable, main := false) -> Button:
	var out := Button.new()
	out.text = text
	out.focus_mode = Control.FOCUS_NONE
	out.pressed.connect(pressed)
	if main:
		out.theme_type_variation = &"MainButton"
	return out


## Lets the keyboard and a gamepad go through everything in here. Returns where they start.
static func let_focus(panel: Control) -> Control:
	var first := panel
	for one: Control in panel.find_children("*", "Control", true, false):
		if one is BaseButton or one is Slider or one is LineEdit:
			one.focus_mode = Control.FOCUS_ALL
			first = one if first == panel else first
	return first


## For what cannot be undone: the button asks once more.
static func ask_again(b: Button, sure: String, pressed: Callable) -> void:
	var text := b.text
	b.pressed.connect(func() -> void:
		if b.text == sure:
			pressed.call()
		else:
			b.text = sure)
	b.mouse_exited.connect(func() -> void: b.text = text)
	b.focus_exited.connect(func() -> void: b.text = text)
