class_name Scryfall
extends Node
## Asks Scryfall, where the pictures of cards and the signs for mana come from, and keeps to its rules: it says who asks,
## waits between questions, and gives a busy service some time. https://scryfall.com/docs/api

const HEADERS: PackedStringArray = ["User-Agent: card-table/1.0", "Accept: application/json", "Content-Type: application/json"]
## How long something from there is kept, in seconds.
const KEPT := 90 * 24 * 60 * 60
## How long to wait before asking again after nothing came, in seconds. Then it stays with what is drawn here.
const PAUSES := [5.0, 20.0, 60.0]
## Whether the table asks at all. Tests do not ask anybody.
static var allowed := true

## Whether the last question had no answer, because there is no connection or the service is busy.
var troubled := false


static func _is_old(file: String) -> bool:
	return Time.get_unix_time_from_system() - FileAccess.get_modified_time(file) > KEPT


## What the service answers, or nothing. It says 404 when it does not know a card.
func _ask(address: String, body := "") -> Dictionary:
	var reply := await _request(address, body)
	# They ask for a pause between questions.
	await get_tree().create_timer(0.5).timeout
	var out: Variant = JSON.parse_string((reply[1] as PackedByteArray).get_string_from_utf8()) if reply[0] == 200 else null
	return out if out is Dictionary else {}


## [status, body]. Tries again for a while when there is no connection or the service is busy.
func _request(address: String, body := "") -> Array:
	for tried in PAUSES.size() + 1:
		var request := HTTPRequest.new()
		request.timeout = 20
		add_child(request)
		var reply: Array = [HTTPRequest.RESULT_CANT_CONNECT, 0, [], PackedByteArray()]
		if request.request(address, HEADERS, HTTPClient.METHOD_POST if body else HTTPClient.METHOD_GET, body) == OK:
			reply = await request.request_completed
		request.queue_free()
		var busy: bool = reply[1] == 0 or reply[1] == 429 or reply[1] >= 500
		troubled = reply[0] != HTTPRequest.RESULT_SUCCESS or busy
		if not troubled:
			return [reply[1], reply[3]]
		if tried < PAUSES.size():
			await get_tree().create_timer(PAUSES[tried]).timeout
	return [0, PackedByteArray()]
