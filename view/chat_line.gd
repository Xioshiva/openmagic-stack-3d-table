class_name ChatLine
extends LineEdit
## A line to write to everybody in the room.

var _client: OnlineClient


func _init(client: OnlineClient) -> void:
	_client = client
	placeholder_text = "Say something"
	max_length = 300
	focus_mode = Control.FOCUS_CLICK
	text_submitted.connect(_say)


func _say(words: String) -> void:
	release_focus()
	if not words.strip_edges():
		return
	clear()
	var answer := await _client.ask({"type": "say", "text": words})
	if answer.type == "error" and not text:
		# Such as after too many lines in a row.
		text = words
		placeholder_text = answer.message
		tooltip_text = answer.message


## A click elsewhere means that the keys are for the table again.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and has_focus() and not get_global_rect().has_point(event.position):
		release_focus()
