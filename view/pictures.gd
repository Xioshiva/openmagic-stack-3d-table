class_name Pictures
extends Node
## Finds card pictures on Scryfall while playing. Nothing is stored in this project; pictures are
## kept in the player's own cache folder for a week, so that nobody asks for them twice.
## Their rules: show whole cards, with artist and copyright line. https://scryfall.com/docs/api
## This is a block of its own: without it, the table draws text cards.

signal found(key: String, picture: Texture2D)

const API := "https://api.scryfall.com/cards"
const HEADERS: PackedStringArray = ["User-Agent: card-table/1.0", "Accept: application/json", "Content-Type: application/json"]
const FOLDER := "user://pictures"
const WEEK := 7 * 24 * 60 * 60

var printings := {}
var failed := false

var _wanted: Array[Dictionary] = []
var _asked := {}
var _busy := false


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)


## Looks for a picture. `card` is the engine's definition, `key` comes back with the picture.
func want(key: String, card: Dictionary, token: bool) -> void:
	if failed or _asked.has(key):
		return
	_asked[key] = true
	_wanted.append({"key": key, "card": card, "token": token})
	if not _busy:
		_work.call_deferred()


func _work() -> void:
	if _busy:
		return
	_busy = true
	while _wanted and not failed and is_inside_tree():
		var part := _wanted.slice(0, 75)
		_wanted = _wanted.slice(75)
		part = part.filter(func(w: Dictionary) -> bool: return not _from_cache(w.key))
		var tokens := part.filter(func(w: Dictionary) -> bool: return w.token)
		var cards := part.filter(func(w: Dictionary) -> bool: return not w.token)
		if cards:
			await _find_cards(cards)
		for t: Dictionary in tokens:
			await _find_token(t)
	_busy = false


func _find_cards(cards: Array) -> void:
	var names := cards.map(func(w: Dictionary) -> Dictionary:
		var first: String = w.card.name.get_slice(" // ", 0)
		return {"name": first, "set": printings[first]} if printings.has(first) else {"name": first})
	var answer: Variant = await _ask(API + "/collection", JSON.stringify({"identifiers": names}))
	if not answer is Dictionary:
		failed = true
		return
	for w: Dictionary in cards:
		for c: Dictionary in answer.get("data", []):
			var address := _address(c, w.card.name)
			if address:
				await _fetch(w.key, address)
				break


## Tokens share names, so this searches by size and colours.
func _find_token(w: Dictionary) -> void:
	var colors := "".join(PackedStringArray(w.card.get("colors", [])))
	var query := "include:extras layout:token !\"%s\" c=%s" % [w.card.name, colors if colors else "c"]
	if w.card.get("power") != null:
		query += " pow=%s tou=%s" % [w.card.power, w.card.toughness]
	var answer: Variant = await _ask(API + "/search?q=" + query.uri_encode())
	if answer is Dictionary and answer.get("data"):
		var address := _address(answer.data[0], w.card.name)
		if address:
			await _fetch(w.key, address)


## The address of the picture, if this is the card or one of its sides.
func _address(card: Dictionary, wanted: String) -> String:
	for face: Dictionary in card.get("card_faces", []):
		if face.get("name") == wanted and face.has("image_uris"):
			return face.image_uris.normal
	var names: Array = [card.name] + card.get("card_faces", []).map(func(f: Dictionary) -> String: return f.name)
	if wanted not in names:
		return ""
	if card.has("image_uris"):
		return card.image_uris.normal
	return card.card_faces[0].get("image_uris", {}).get("normal", "")


func _fetch(key: String, address: String) -> void:
	var request := HTTPRequest.new()
	add_child(request)
	if request.request(address, HEADERS) == OK:
		var reply: Array = await request.request_completed
		if reply[0] == HTTPRequest.RESULT_SUCCESS and reply[1] == 200:
			var image := Image.new()
			if image.load_jpg_from_buffer(reply[3]) == OK:
				image.save_jpg(_file(key), 0.92)
				_show(key, image)
	request.queue_free()


func _ask(address: String, body := "") -> Variant:
	var request := HTTPRequest.new()
	request.timeout = 20
	add_child(request)
	var out: Variant = null
	if request.request(address, HEADERS, HTTPClient.METHOD_POST if body else HTTPClient.METHOD_GET, body) == OK:
		var reply: Array = await request.request_completed
		if reply[1] == 200:
			out = JSON.parse_string((reply[3] as PackedByteArray).get_string_from_utf8())
	request.queue_free()
	# They ask for a pause between questions.
	await get_tree().create_timer(0.5).timeout
	return out


func _file(key: String) -> String:
	return FOLDER.path_join(key.md5_text() + ".jpg")


func _from_cache(key: String) -> bool:
	var file := _file(key)
	if not FileAccess.file_exists(file) or Time.get_unix_time_from_system() - FileAccess.get_modified_time(file) > WEEK:
		return false
	var image := Image.load_from_file(ProjectSettings.globalize_path(file))
	if not image:
		return false
	_show(key, image)
	return true


func _show(key: String, image: Image) -> void:
	image.generate_mipmaps()
	found.emit(key, ImageTexture.create_from_image(image))
