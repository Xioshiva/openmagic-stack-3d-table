class_name StopMarks
extends Node
## Two marks beside every step in the bar of the turn, where the game waits for the player: one for their own
## turns and one for those of others. Below the steps is the switch for full control. All of it works while others
## play, and changes nothing about the question that is on the table.

## A stop was set or taken away.
signal changed

const WIDE := 20.0
## From the button of the step to its first mark.
const GAP := 3.0


## A round lamp that is on or off.
class Mark extends Button:
	func _init(words: String) -> void:
		toggle_mode = true
		flat = true
		focus_mode = Control.FOCUS_NONE
		action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		tooltip_text = words
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		toggled.connect(func(_on: bool) -> void: queue_redraw())

	func _draw() -> void:
		var middle := size / 2
		draw_circle(middle, 7.0, Color(Style.NIGHT, 0.85), true, -1, true)
		if button_pressed:
			draw_circle(middle, 9.0, Color(Style.COPPER, 0.35), true, -1, true)
			draw_circle(middle, 5.0, Style.GOLD.lightened(0.25) if is_hovered() else Style.GOLD, true, -1, true)
		draw_circle(middle, 6.0, Style.GOLD if button_pressed or is_hovered() else Color(Style.CREAM, 0.45), false, 1.5, true)


var game: TableGame
var steps: Control
## [step, its button] for every row of the bar.
var rows: Array = []
var full_control: Button

## The step that full control ends with, as [turn, step], or nothing if it stays.
var _until := []
## Control went down, and no other key since.
var _only_control := false

var _marks: Array[Mark] = []


## `bar` holds a button for every step in `names`, a list of what is on it and the step.
func _init(with_game: TableGame, bar: Control, names: Array) -> void:
	game = with_game
	steps = bar
	for i in names.size():
		rows.append([names[i][1], bar.get_child(i)])


func _ready() -> void:
	for row: Array in rows:
		var button: Button = row[1]
		for whose: String in ["mine", "theirs"]:
			var at: Control
			if Stops.NAMES.has(row[0]):
				at = _mark(whose, row[0])
			else:
				at = Style.label("You" if whose == "mine" else "Opp", 11)
				at.add_theme_stylebox_override("normal", _plate(whose == "mine"))
				(at as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				(at as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				(at as Label).tooltip_text = "Stops: click beside a step, and the game always waits for you there"
				at.mouse_filter = Control.MOUSE_FILTER_PASS
			at.anchor_left = 1
			at.anchor_right = 1
			at.anchor_bottom = 1
			at.offset_left = GAP + (0.0 if whose == "mine" else WIDE + 2)
			at.offset_right = at.offset_left + WIDE
			button.add_child(at)
	full_control = Button.new()
	full_control.text = "Full control"
	full_control.toggle_mode = true
	full_control.focus_mode = Control.FOCUS_NONE
	full_control.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	full_control.add_theme_font_size_override("font_size", 14)
	full_control.tooltip_text = "While this is on, the game asks you at every chance to act and passes nothing for you.\nF or Shift + Ctrl: until you switch it off. Ctrl: for this step."
	full_control.toggled.connect(func(on: bool) -> void:
		_until = []
		if on != game.full_control:
			game.set_full_control(on)
		_show_control())
	steps.add_sibling(full_control)
	game.changed.connect(_end_with_step)
	_show_control()


## Dark behind the words, because a character may sit there. The two plates make one.
static func _plate(left: bool) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = Color(Style.NIGHT, 0.88)
	for corner: Corner in ([CORNER_TOP_LEFT, CORNER_BOTTOM_LEFT] if left else [CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT]):
		out.set_corner_radius(corner, 6)
	out.expand_margin_left = 2 if left else 1
	out.expand_margin_right = 1 if left else 2
	out.expand_margin_top = -3
	out.expand_margin_bottom = -3
	return out


func _mark(whose: String, step: String) -> Mark:
	var out := Mark.new("Always stop in %s turns: %s" % ["your" if whose == "mine" else "opponents'", Stops.NAMES[step]])
	out.button_pressed = Stops.has(game.stops(), whose, step)
	out.toggled.connect(func(on: bool) -> void:
		Stops.mark(game.stops(), whose, step, on)
		changed.emit())
	_marks.append(out)
	return out


## It has to be seen that this is on, because the game asks much more then.
func _show_control() -> void:
	full_control.set_pressed_no_signal(game.full_control)
	full_control.text = "Control: this step" if _until else "Full control"
	Style.mark(full_control, Style.MINT if _until else Style.GOLD, game.full_control)


## Full control for this step only, or no more of it.
func control_step() -> void:
	full_control.button_pressed = not full_control.button_pressed
	if full_control.button_pressed:
		_until = [game.state.view.turn, game.state.view.step]
		_show_control()


## Full control until it is switched off. Also makes one that is only for this step stay.
func keep_control() -> void:
	if _until:
		_until = []
		_show_control()
	else:
		full_control.button_pressed = not full_control.button_pressed


func _end_with_step(_events: Array) -> void:
	if _until and _until != [game.state.view.turn, game.state.view.step]:
		full_control.button_pressed = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("full_control"):
		keep_control()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and not event.echo:
		_hear_control(event)
	elif event is InputEventMouseButton:
		_only_control = false


## Control is also a part of other keys, so on its own it counts when it is let go.
func _hear_control(event: InputEventKey) -> void:
	if event.pressed and (event.keycode == KEY_CTRL and event.shift_pressed or event.keycode == KEY_SHIFT and event.ctrl_pressed):
		_only_control = false
		keep_control()
	elif event.keycode == KEY_CTRL and not event.pressed:
		if _only_control:
			control_step()
		_only_control = false
	else:
		_only_control = event.pressed and event.keycode == KEY_CTRL
