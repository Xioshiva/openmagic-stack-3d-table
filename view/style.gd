class_name Style
extends RefCounted
## Helps with the flat parts of the screen. Their colours and shapes are in theme.tres; the ones here are for
## what is made while the program runs.

const NIGHT := Color("0c1026")
const COPPER := Color("d4875a")
const GOLD := Color("f2c879")
const CREAM := Color("f6ecdc")
const MINT := Color("8fd0bd")


static var _drawings := {}


## The theme of all screens: colours, fonts and buttons. The project uses it by itself; this adds what
## a file cannot hold, the signs for mana.
static func theme() -> Theme:
	var out: Theme = load("res://view/theme.tres")
	if out.default_font.fallbacks.is_empty():
		out.default_font.fallbacks = [Signs.font()]
	return out


## One of the drawings in view/ui. They stay sharp in every size. `colors` says what to replace in it, such as
## {"#e8b765": Color.RED}, and `size` makes it as high and wide as that.
static func drawing(name: String, colors := {}, size := 0) -> DPITexture:
	var key := [name, colors, size]
	if not _drawings.has(key):
		var source := (load("res://view/ui/%s.svg" % name) as DPITexture).get_source()
		for old: String in colors:
			source = source.replace(old, "#" + (colors[old] as Color).to_html(false))
		var out := DPITexture.create_from_string(source)
		if size:
			out.set_size_override(Vector2i(size, size))
		_drawings[key] = out
	return _drawings[key]


## A frame from a drawing. `edge` is how much of its sides keeps its shape, `inside` how far away the content
## is, and `out` how far the drawing reaches over the edge, for its shadow.
static func frame(picture: Texture2D, edge: Vector2, inside: Vector2, out: float) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = picture
	box.set_expand_margin_all(out)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		var across := side in [SIDE_LEFT, SIDE_RIGHT]
		box.set_texture_margin(side, edge.x if across else edge.y)
		box.set_content_margin(side, inside.x if across else inside.y)
	return box


## Puts a sign before the words of a button: the name of a drawing without "icon_".
static func sign(b: Button, name: String, size := 18) -> void:
	b.icon = drawing("icon_" + name, {}, size)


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


## A few words on a dark ground, to write over a picture.
static func plate(words: String, high: int) -> PanelContainer:
	var out := PanelContainer.new()
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var back := StyleBoxFlat.new()
	back.bg_color = Color(NIGHT, 0.9)
	back.set_corner_radius_all(6)
	back.content_margin_left = 8
	back.content_margin_right = 8
	back.content_margin_top = 1
	back.content_margin_bottom = 1
	out.add_theme_stylebox_override("panel", back)
	var text := label(words, high)
	text.add_theme_font_override("font", numbers())
	out.add_child(text)
	return out


## Shows this card in `face`, also when its picture arrives later.
static func follow(face: TextureRect, card: Dictionary, faces: CardFaces) -> void:
	face.texture = faces.picture(card)
	var key := CardFaces.key_of(card)
	var update := func(changed: String) -> void:
		if changed == key and is_instance_valid(face):
			face.texture = faces.picture(card)
	faces.changed.connect(update)
	# Other cards bring other faces, and the old ones may be gone before this is.
	var from: WeakRef = weakref(faces)
	face.tree_exiting.connect(func() -> void:
		var still: CardFaces = from.get_ref()
		if still:
			still.changed.disconnect(update))


## Shows whether this button is the one that was chosen.
static func mark(b: Button, color: Color, chosen := true) -> void:
	const STATES := ["normal", "hover", "pressed", "hover_pressed"]
	for state: String in STATES:
		b.remove_theme_stylebox_override(state)
	if chosen:
		# Bright enough to stand out, and dark enough for white words.
		var top := Color.from_hsv(color.h, clampf(color.s, 0.55, 0.75), 0.62)
		var lit := frame(drawing("button_on", {"#5a66c8": top, "#2a3070": top.darkened(0.55)}), Vector2(20, 18), Vector2(14, 9), 5)
		for state: String in STATES:
			b.add_theme_stylebox_override(state, lit)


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
