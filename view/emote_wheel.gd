class_name EmoteWheel
extends Control
## All of Emotes as little faces in a circle around the mouse. One click shows one of them to everybody. Below it are the
## others at the table, to hear nothing more of somebody.

signal wanted(what: String)

## How wide the circle is, how far its faces are from the middle, and how large they are, in pixels.
const WIDE := 348.0
const OUT := 124.0
const FACE := 56
const EDGE := 12.0
const DARK := Color(Style.NIGHT, 0.88)

var game: TableGame

var _faces: Array[Button] = []
var _middle := Style.label("", 17, Style.GOLD, true)
var _others := GridContainer.new()
## What lies behind those, so that they can be read over the cards.
var _below := PanelContainer.new()
var _disc := Control.new()


## `at` is where the circle shall be, if there is room, and `colors` are those of the players.
func _init(for_game: TableGame, colors: Array[Color]) -> void:
	game = for_game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_disc.size = Vector2.ONE * WIDE
	_disc.draw.connect(_draw_disc)
	add_child(_disc)
	for what: String in Emotes.WORDS:
		_add_face(what)
	_middle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_middle.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_middle.grow_vertical = Control.GROW_DIRECTION_BOTH
	_middle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_disc.add_child(_middle)
	_others.columns = mini(colors.size() - 1, 2)
	_others.add_theme_constant_override("h_separation", 6)
	_others.add_theme_constant_override("v_separation", 6)
	_below.add_theme_stylebox_override("panel", _plate())
	_below.add_child(_others)
	add_child(_below)
	for seat in colors.size():
		if seat != game.seat:
			_add_other(seat, colors[seat])
	_process(0)


static func _plate() -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = DARK
	plate.border_color = Style.COPPER
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(12)
	plate.set_content_margin_all(8)
	return plate


func _add_face(what: String) -> void:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = Emotes.WORDS[what]
	b.icon = Style.drawing("emote_" + what, {}, FACE)
	b.add_theme_constant_override("icon_max_width", FACE)
	b.size = Vector2.ONE * (FACE + 12)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# The first one is at the top.
	b.position = _disc.size / 2 + Vector2.UP.rotated(TAU * _faces.size() / Emotes.WORDS.size()) * OUT - b.size / 2
	b.pressed.connect(wanted.emit.bind(what))
	b.set_meta("words", Emotes.WORDS[what])
	_disc.add_child(b)
	_faces.append(b)


func _add_other(seat: int, color: Color) -> void:
	var b := Style.button("", func() -> void: game.mute(seat, not game.is_muted(seat)))
	b.theme_type_variation = &"StepButton"
	b.add_theme_font_size_override("font_size", 15)
	b.custom_minimum_size.x = WIDE / 2 - 11
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_color_override("font_color", color.lightened(0.45))
	var write := func() -> void:
		var muted := game.is_muted(seat)
		b.text = ("Hear %s again" if muted else "Mute %s") % game.state.names[seat]
		b.tooltip_text = "" if muted else "You see nothing more of what they feel or write. They do not hear of it."
	write.call()
	b.pressed.connect(write)
	_others.add_child(b)


## Opens around this point, or as near as there is room.
func open(at: Vector2) -> void:
	var below := _below.get_combined_minimum_size()
	var all := Vector2(WIDE, WIDE + 10 + below.y)
	var room := get_parent_area_size() - all - Vector2(EDGE, EDGE)
	_disc.position = (at - _disc.size / 2).clamp(Vector2(EDGE, EDGE), room.max(Vector2(EDGE, EDGE)))
	_below.position = _disc.position + Vector2((WIDE - below.x) / 2, WIDE + 10)
	_disc.pivot_offset = _disc.size / 2
	_disc.scale = Vector2.ONE * 0.6
	modulate.a = 0
	var move := create_tween().set_parallel()
	move.tween_property(_disc, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move.tween_property(self, "modulate:a", 1.0, 0.1)


## The middle says what the face under the mouse means, or why there is none to choose.
func _process(_delta: float) -> void:
	var ready := game.can_emote()
	_middle.text = "What do\nyou feel?" if ready else "In a\nmoment"
	for b in _faces:
		b.disabled = not ready
		if ready and (b.is_hovered() or b.has_focus()):
			_middle.text = b.get_meta("words")


func _draw_disc() -> void:
	var middle := _disc.size / 2
	_disc.draw_circle(middle + Vector2(0, 5), WIDE / 2, Color(Style.NIGHT, 0.35), true, -1, true)
	_disc.draw_circle(middle, WIDE / 2 - 2, DARK, true, -1, true)
	_disc.draw_arc(middle, WIDE / 2 - 3, 0, TAU, 96, Style.COPPER, 3, true)
	_disc.draw_arc(middle, WIDE / 2 - 8, 0, TAU, 96, Color(Style.GOLD, 0.35), 1, true)
	_disc.draw_arc(middle, 62, 0, TAU, 64, Color(Style.GOLD, 0.35), 1, true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		queue_free()


func _shortcut_input(event: InputEvent) -> void:
	if event.is_action_pressed("table_back") or event.is_action_pressed("emotes"):
		queue_free()
		get_viewport().set_input_as_handled()
