class_name SeatRow
extends PanelContainer
## Who sits in one seat of a room: the character, the name, the deck, and whether they are ready.

const FACE := 40
const LETTERS := 17
## The widest name that leaves room for everything else in the row.
const WIDEST := 150.0

var _face := Style.card_picture(Vector2(FACE, FACE))
var _name := Style.label("", LETTERS)
var _tag := Style.label("", 13, Style.MINT)
var _deck := Style.label("", 13, Color(Style.CREAM, 0.65))
var _state := Style.label("", 15)
var _line := HBoxContainer.new()
var _box := StyleBoxFlat.new()
## The name as a field, for the player who may still change it.
var _field: LineEdit


func _init(buttons: Array = []) -> void:
	_box.bg_color = Color(0.09, 0.1, 0.24, 0.75)
	_box.set_corner_radius_all(8)
	_box.set_border_width_all(1)
	_box.set_content_margin_all(5)
	_box.content_margin_left = 8
	_box.content_margin_right = 8
	add_theme_stylebox_override("panel", _box)
	_line.add_theme_constant_override("separation", 10)
	add_child(_line)
	_line.add_child(_face)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -3)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	_line.add_child(words)
	var first := HBoxContainer.new()
	words.add_child(first)
	words.add_child(_deck)
	first.add_theme_constant_override("separation", 8)
	first.add_child(_name)
	first.add_child(_tag)
	# Others call themselves and their decks what they like, which must not make the panel wider.
	for one: Label in [_name, _deck]:
		one.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		one.clip_text = true
	_line.add_child(_state)
	for one: Control in buttons:
		one.size_flags_vertical = SIZE_SHRINK_CENTER
		_line.add_child(one)


## The player takes another name here. `renamed` gets what they typed, once they are done with it.
func let_rename(renamed: Callable) -> void:
	_field = LineEdit.new()
	_field.max_length = 24
	_field.add_theme_constant_override("minimum_character_width", 0)
	_field.add_theme_font_size_override("font_size", LETTERS)
	# A line under it says that one can write there.
	for state: String in ["normal", "focus"]:
		var line := StyleBoxFlat.new()
		line.bg_color = Color.TRANSPARENT
		line.border_width_bottom = 1
		line.border_color = Color(Style.CREAM, 0.3) if state == "normal" else Style.GOLD
		_field.add_theme_stylebox_override(state, line)
	_field.tooltip_text = "Your name. Click it to take another one"
	_field.text_changed.connect(func(text: String) -> void: _fit(_field, text))
	_field.text_submitted.connect(func(_text: String) -> void: _field.release_focus())
	_field.focus_exited.connect(func() -> void: renamed.call(_field.text))
	_name.add_sibling(_field)
	_name.hide()


## `state` is a word, and `good` says whether nobody has to wait for them.
func show_seat(face: Texture2D, called: String, tag: String, deck: String, state: String, good: bool) -> void:
	_face.texture = face
	_name.text = called
	_fit(_name, called)
	if _field and not _field.has_focus():
		_field.text = called
		_fit(_field, called)
	_tag.text = tag
	_tag.visible = tag != ""
	_deck.text = deck
	_state.text = state
	_state.visible = state != ""
	_state.add_theme_color_override("font_color", Color("8fe08a") if good else Style.GOLD)
	_box.border_color = Color(Style.GOLD, 0.55 if good else 0.18)


## Makes it as wide as this name, so that what is beside it stays there.
func _fit(what: Control, text: String) -> void:
	what.custom_minimum_size.x = minf(_name.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x + 6, WIDEST)
