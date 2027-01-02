class_name Question
extends CanvasLayer
## One question over everything else, with two answers. The Escape key is the first of them, after which nothing changes.

signal answered(yes: bool)


func _init(title: String, words: String, no: String, yes: String) -> void:
	# Under the curtain.
	layer = 80
	process_mode = PROCESS_MODE_ALWAYS
	var night := ColorRect.new()
	night.color = Color(0.01, 0.01, 0.03, 0.72)
	night.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(night)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	night.add_child(middle)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"SolidPanel"
	middle.add_child(panel)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 14)
	panel.add_child(lines)
	var head := Label.new()
	head.theme_type_variation = &"Title"
	head.add_theme_font_size_override("font_size", 32)
	head.text = title
	lines.add_child(head)
	var more := Label.new()
	more.text = words
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	more.custom_minimum_size.x = 440
	lines.add_child(more)
	var row := HBoxContainer.new()
	lines.add_child(row)
	for answer: Button in [Style.button(no, _answer.bind(false), true), Style.button(yes, _answer.bind(true))]:
		answer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		answer.custom_minimum_size.y = 46
		row.add_child(answer)


func _ready() -> void:
	Style.let_focus(get_child(0)).grab_focus(true)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_answer(false)


func _answer(yes: bool) -> void:
	answered.emit(yes)
	queue_free()
