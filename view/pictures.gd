class_name Pictures
extends Node
## Finds card pictures on Scryfall, for a whole deck before the game or for a card when it is first seen. Nothing is stored
## in this project; pictures are kept in the player's own cache folder, so that nobody asks for them twice.
## Their rules: show whole cards, with artist and copyright line. https://scryfall.com/docs/api
## This is a block of its own: without it, the table draws text cards.

signal found(key: String, picture: Texture2D)
## The file for this key cannot be read.
signal broken(key: String)

const API := "https://api.scryfall.com/cards"
const HEADERS: PackedStringArray = ["User-Agent: card-table/1.0", "Accept: application/json", "Content-Type: application/json"]
## Whether the table looks for pictures at all. Tests do not ask anybody.
static var allowed := true
## Tests change it.
static var folder := "user://pictures"
## How long a picture is kept, in seconds.
const KEPT := 90 * 24 * 60 * 60
## How many pictures come at the same time.
const AT_ONCE := 4
## How long to wait before asking again after nothing came, in seconds. Then it stays with text cards.
const PAUSES := [5.0, 20.0, 60.0]

var printings := {}
## Whether the last question had no answer, because there is no connection or the service is busy.
var troubled := false

## What to ask for next: {file, card, token}
var _wanted: Array[Dictionary] = []
## The files that are on their way: {file: [the keys that wait for it]}
var _coming := {}
## Those that did not come.
var _given_up := {}
var _busy := false
var _loading := 0
var _tasks: Array[int] = []
## Pictures that are ready to be shown: [key, image].
var _unpacked: Array[Array] = []
signal _one_done


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	# Old ones go away.
	for file in DirAccess.get_files_at(folder):
		if _is_old(folder.path_join(file)):
			DirAccess.remove_absolute(folder.path_join(file))


func _exit_tree() -> void:
	for task in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()


static func _is_old(file: String) -> bool:
	return Time.get_unix_time_from_system() - FileAccess.get_modified_time(file) > KEPT


## Looks for a picture. `card` is the engine's definition, `key` comes back with the picture. Returns whether it is in the
## cache, so that it will be there in a moment.
func want(key: String, card: Dictionary, token: bool) -> bool:
	var file := file_of(card, token)
	if _is_here(file):
		_unpack(key, file)
		return true
	_ask_for(file, card, token, true)
	if _coming.has(file):
		_coming[file].append(key)
	return false


## Gets the pictures of these cards into the cache: [[the engine's definition, whether it is a token]], see CardBook.all_in.
func expect(cards: Array) -> void:
	# Perhaps there is a connection now.
	if troubled:
		troubled = false
		_given_up.clear()
	for one: Array in cards:
		var file := file_of(one[0], one[1])
		if one[0].get("name") and not _is_here(file):
			_ask_for(file, one[0], one[1], false)


## How many pictures are still on their way.
func left() -> int:
	return _coming.size()


## Where the picture of a card is kept. Tokens share names, so their size and colours count as well. What a token is called
## in the engine does not: that changes from one version to the next.
static func file_of(card: Dictionary, token: bool) -> String:
	var key := CardFaces.key_of(CardBook.as_card(card, 0))
	if token and _is_plain_token(card):
		key = "token %s%s/%s" % [key, card.get("power"), card.get("toughness")]
	return folder.path_join(key.md5_text() + ".jpg")


## Only a real card has no colours of its own. Then the token is a copy of it, and has its picture.
static func _is_plain_token(card: Dictionary) -> bool:
	return card.get("colors") != null


static func _is_here(file: String) -> bool:
	return FileAccess.file_exists(file) and not _is_old(file)


## What is seen now comes before what may be seen later.
func _ask_for(file: String, card: Dictionary, token: bool, now: bool) -> void:
	if _given_up.has(file):
		return
	var wish := {"file": file, "card": card, "token": token and _is_plain_token(card)}
	if not _coming.has(file):
		_coming[file] = []
		_wanted.append(wish)
	if now:
		var at := _wanted.find_custom(func(w: Dictionary) -> bool: return w.file == file)
		if at >= 0 and not _wanted[at].get("now"):
			_wanted.remove_at(at)
			wish.now = true
			var later := _wanted.find_custom(func(w: Dictionary) -> bool: return not w.get("now"))
			_wanted.insert(later if later >= 0 else _wanted.size(), wish)
	if not _busy:
		_work.call_deferred()


func _work() -> void:
	if _busy:
		return
	_busy = true
	while _wanted and is_inside_tree():
		var part := _wanted.slice(0, 75)
		_wanted = _wanted.slice(75)
		var tokens := part.filter(func(w: Dictionary) -> bool: return w.token)
		var cards := part.filter(func(w: Dictionary) -> bool: return not w.token)
		if cards:
			await _find_cards(cards)
		for t: Dictionary in tokens:
			await _find_token(t)
	_busy = false


## Nothing more will come for this file.
func _give_up(file: String) -> void:
	_coming.erase(file)
	_given_up[file] = true


func _find_cards(cards: Array) -> void:
	var names := cards.map(func(w: Dictionary) -> Dictionary:
		var first: String = w.card.name.get_slice(" // ", 0)
		return {"name": first, "set": printings[first]} if printings.has(first) else {"name": first})
	var answer := await _ask(API + "/collection", JSON.stringify({"identifiers": names}))
	for w: Dictionary in cards:
		var address := ""
		for c: Dictionary in answer.get("data", []):
			address = _address(c, w.card.name)
			if address:
				break
		await _fetch_soon(w.file, address)


## Tokens share names, so this searches by size and colours.
func _find_token(w: Dictionary) -> void:
	var colors := "".join(PackedStringArray(w.card.colors))
	var query := "include:extras layout:token !\"%s\" c=%s" % [w.card.name, colors if colors else "c"]
	if w.card.get("power") != null:
		query += " pow=%s tou=%s" % [w.card.power, w.card.toughness]
	var answer := await _ask(API + "/search?q=" + query.uri_encode())
	await _fetch_soon(w.file, _address(answer.data[0], w.card.name) if answer.get("data") else "")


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
func _fetch_soon(file: String, address: String) -> void:
	if not address:
		_give_up(file)
		return
	while _loading >= AT_ONCE:
		await _one_done
	_loading += 1
	_fetch(file, address)


func _fetch(file: String, address: String) -> void:
	var reply := await _request(address)
	_loading -= 1
	# As it came: packing a picture again makes it worse.
	var into := FileAccess.open(file, FileAccess.WRITE) if reply[0] == 200 else null
	if into:
		into.store_buffer(reply[1])
		into.close()
		for key: String in _coming[file]:
			_unpack(key, file)
		_coming.erase(file)
	else:
		_give_up(file)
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
		troubled = reply[0] != HTTPRequest.RESULT_SUCCESS or busy
		if not troubled:
			return [reply[1], reply[3]]
		if tried < PAUSES.size():
			await get_tree().create_timer(PAUSES[tried]).timeout
	return [0, PackedByteArray()]


## Turns the file into a picture on another thread, so that the table does not stop for it.
func _unpack(key: String, file: String) -> void:
	_tasks = _tasks.filter(func(task: int) -> bool:
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			return false
		return true)
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		var image := Image.new()
		if image.load_jpg_from_buffer(FileAccess.get_file_as_bytes(file)) == OK:
			CardFaces.round_corners(image)
			image.generate_mipmaps()
			_show.call_deferred(key, image)
		else:
			DirAccess.remove_absolute(file)
			_report.call_deferred(key)))


func _show(key: String, image: Image) -> void:
	_unpacked.append([key, image])
	set_process(true)


## Shows only one of them in each picture of the table, because every one has to go to the graphics card.
func _process(_delta: float) -> void:
	if _unpacked:
		var next: Array = _unpacked.pop_front()
		found.emit(next[0], ImageTexture.create_from_image(next[1]))
	else:
		set_process(false)


func _report(key: String) -> void:
	broken.emit(key)
