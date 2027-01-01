class_name Pictures
extends Node
## Finds card pictures on Scryfall while playing. Nothing is stored in this project; pictures are
## kept in the player's own cache folder for a week, so that nobody asks for them twice.
## Their rules: show whole cards, with artist and copyright line. https://scryfall.com/docs/api
## This is a block of its own: without it, the table draws text cards.

signal found(key: String, picture: Texture2D)

const API := "https://api.scryfall.com/cards"
const HEADERS: PackedStringArray = ["User-Agent: card-table/1.0", "Accept: application/json", "Content-Type: application/json"]
## Tests change it.
static var folder := "user://pictures"
const WEEK := 7 * 24 * 60 * 60
## How many pictures come at the same time.
const AT_ONCE := 4
## How long to wait before asking again after nothing came, in seconds. Then it stays with text cards.
const PAUSES := [5.0, 20.0, 60.0]

var printings := {}

var _wanted: Array[Dictionary] = []
var _asked := {}
var _busy := false
var _loading := 0
var _tasks: Array[int] = []
signal _one_done


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	# What nobody looked at for a week goes away.
	for file in DirAccess.get_files_at(folder):
		if _is_old(folder.path_join(file)):
			DirAccess.remove_absolute(folder.path_join(file))


func _exit_tree() -> void:
	for task in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()


static func _is_old(file: String) -> bool:
	return Time.get_unix_time_from_system() - FileAccess.get_modified_time(file) > WEEK


## Looks for a picture. `card` is the engine's definition, `key` comes back with the picture.
func want(key: String, card: Dictionary, token: bool) -> void:
	if _asked.has(key):
		return
	_asked[key] = true
	# Only a real card has no colours of its own. Then the token is a copy of it, and has its picture.
	_wanted.append({"key": key, "card": card, "token": token and card.get("colors") != null})
	if not _busy:
		_work.call_deferred()


func _work() -> void:
	if _busy:
		return
	_busy = true
	while _wanted and is_inside_tree():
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
	var answer := await _ask(API + "/collection", JSON.stringify({"identifiers": names}))
	for w: Dictionary in cards:
		for c: Dictionary in answer.get("data", []):
			var address := _address(c, w.card.name)
			if address:
				await _fetch_soon(w.key, address)
				break


## Tokens share names, so this searches by size and colours.
func _find_token(w: Dictionary) -> void:
	var colors := "".join(PackedStringArray(w.card.colors))
	var query := "include:extras layout:token !\"%s\" c=%s" % [w.card.name, colors if colors else "c"]
	if w.card.get("power") != null:
		query += " pow=%s tou=%s" % [w.card.power, w.card.toughness]
	var answer := await _ask(API + "/search?q=" + query.uri_encode())
	if answer.get("data"):
		var address := _address(answer.data[0], w.card.name)
		if address:
			await _fetch_soon(w.key, address)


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


## Begins to load a picture, once fewer than AT_ONCE are on their way.
func _fetch_soon(key: String, address: String) -> void:
	while _loading >= AT_ONCE:
		await _one_done
	_loading += 1
	_fetch(key, address)


func _fetch(key: String, address: String) -> void:
	var reply := await _request(address)
	if reply[0] == 200:
		# As it came: packing a picture again makes it worse.
		var file := FileAccess.open(_file(key), FileAccess.WRITE)
		if file:
			file.store_buffer(reply[1])
			file.close()
		_unpack(key, reply[1])
	_loading -= 1
	_one_done.emit()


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
		if reply[0] == HTTPRequest.RESULT_SUCCESS and not busy:
			return [reply[1], reply[3]]
		if tried < PAUSES.size():
			await get_tree().create_timer(PAUSES[tried]).timeout
	return [0, PackedByteArray()]


func _file(key: String) -> String:
	return folder.path_join(key.md5_text() + ".jpg")


func _from_cache(key: String) -> bool:
	var file := _file(key)
	if not FileAccess.file_exists(file) or _is_old(file):
		return false
	_unpack(key, FileAccess.get_file_as_bytes(file))
	return true


## Turns the file into a picture on another thread, so that the table does not stop for it.
func _unpack(key: String, bytes: PackedByteArray) -> void:
	_tasks = _tasks.filter(func(task: int) -> bool:
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			return false
		return true)
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		var image := Image.new()
		if image.load_jpg_from_buffer(bytes) == OK:
			CardFaces.round_corners(image)
			image.generate_mipmaps()
			_show.call_deferred(key, image)))


func _show(key: String, image: Image) -> void:
	found.emit(key, ImageTexture.create_from_image(image))
