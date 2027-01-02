class_name ViewMenu
extends VBoxContainer
## Where to look at the table from: a small button that folds open to a list and shut again, in the corner of the screen.
## It stays open while the mouse is on it, so that one click after the other changes the view. Then it folds by itself,
## because there are cards and life totals below it.

signal wanted(view: String)

## How long it takes to fold, in seconds.
const FOLDS := 0.16
## How long the mouse must be somewhere else until it folds, in seconds, and how far away that is, in pixels.
const WAITS := 1.0
const BESIDE := 12.0
## What stands on the button while the player has moved the camera by hand.
const OWN := "View"

var is_open := false

var _head := Button.new()
## Cuts off what does not show yet.
var _fold := Control.new()
var _panel := PanelContainer.new()
var _list := VBoxContainer.new()
var _rows := {}  # view: Button
var _words := {}  # view: what stands on the button above the list
var _folding: Tween
## How long the mouse has been somewhere else.
var _left := 0.0


func _init() -> void:
	_head.focus_mode = Control.FOCUS_NONE
	_head.clip_text = true
	_head.text = OWN
	_head.tooltip_text = "Where you look at the table from"
	_head.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_head.pressed.connect(func() -> void: unfold(not is_open))
	add_child(_head)
	_fold.clip_contents = true
	_fold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fold.hide()
	add_child(_fold)
	_panel.theme_type_variation = &"NotePanel"
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_fold.add_child(_panel)
	_list.add_theme_constant_override("separation", 3)
	_panel.add_child(_list)


func _ready() -> void:
	Style.sign(_head, "more", 15)
	_add(CameraRig.ESSENTIAL, "Essential", "view_essential")
	_add(CameraRig.ABOVE, "From above", "view_above")
	_add(CameraRig.HOME, "From my seat", "view_home")
	set_process(is_open)


func _process(delta: float) -> void:
	_left = 0.0 if get_global_rect().grow(BESIDE).has_point(get_global_mouse_position()) else _left + delta
	if _left > WAITS:
		unfold(false)


func _add(view: String, words: String, action: String) -> void:
	var row := Style.button(words, wanted.emit.bind(view))
	row.theme_type_variation = &"StepButton"
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.clip_text = true
	row.custom_minimum_size.y = 28
	row.add_theme_font_size_override("font_size", 15)
	var key := OptionList.name_of(action) if InputMap.has_action(action) else ""
	row.tooltip_text = "%s (key %s)" % [words, key] if key else words
	_list.add_child(row)
	_rows[view] = row
	_words[view] = words


## Marks the view that the table is seen from now, or none.
func mark(view: String) -> void:
	_head.text = _words.get(view, OWN)
	for one: String in _rows:
		(_rows[one] as Button).theme_type_variation = &"StepNow" if one == view else &"StepButton"


func unfold(on: bool) -> void:
	is_open = on
	_left = 0.0
	set_process(on)
	if _folding:
		_folding.kill()
	_fold.show()
	_head.icon = Style.drawing("icon_less" if on else "icon_more", {}, 15)
	_folding = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_folding.tween_property(_fold, "custom_minimum_size:y", _panel.get_combined_minimum_size().y if on else 0.0, FOLDS)
	if not on:
		_folding.tween_callback(_fold.hide)
