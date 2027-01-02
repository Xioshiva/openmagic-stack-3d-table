class_name OnlinePart
extends VBoxContainer
## A part of the start screen that asks a game server: one thing after the other, and every error in words.

var client: OnlineClient
var start: StartScreen

var _problem := Label.new()
var _busy := false


func _init(for_start: StartScreen, with_client: OnlineClient) -> void:
	start = for_start
	client = with_client
	_problem.theme_type_variation = &"Warning"
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_problem.hide()


func complain(text: String) -> void:
	# Servers begin with a small letter.
	_problem.text = text.left(1).to_upper() + text.substr(1)
	_problem.visible = text != ""


## `what` returns the answer of the server. Returns whether that was no error.
func _busy_with(what: Callable) -> bool:
	if _busy:
		return false
	_busy = true
	complain("")
	_show_busy()
	var answer: Dictionary = await what.call()
	_busy = false
	if answer.get("type") == "error":
		complain(answer.message)
	_show_busy()
	return answer.get("type") != "error"


func _ask(request: Dictionary) -> bool:
	return await _busy_with(func() -> Dictionary: return await client.ask(request))


## For those who show that something goes on.
func _show_busy() -> void:
	pass
