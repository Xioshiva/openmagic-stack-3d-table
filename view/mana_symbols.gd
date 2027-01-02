class_name ManaSymbols
extends Scryfall
## Gets the official signs for mana and tapping from Scryfall, all at once, when the table runs for the first time. Nothing
## of them is stored in this project; like the card pictures they are kept in the player's own cache folder.
## This is a block of its own: without it, or without a connection, the table draws signs of its own, see Signs.

## All signs are here. Comes again after newer ones.
signal came

const LIST := "https://api.scryfall.com/symbology"
## The only place that signs are taken from.
const PLACE := "https://svgs.scryfall.io/"
## In the folder: which file has which sign. It comes last, so the others are there if it is.
const INDEX := "signs.json"
## How many come at the same time.
const AT_ONCE := 4

var _busy := false
signal _one_done


func _ready() -> void:
	if is_here():
		came.emit()
	want()


## Asks for them if they are not here, or if they have been here for long and may look different now.
func want() -> void:
	if not _busy and (not is_here() or _is_old(folder().path_join(INDEX))):
		_busy = true
		await _fetch()
		_busy = false


## Where they are kept, beside the card pictures.
static func folder() -> String:
	return Pictures.folder.path_join("signs")


## The drawing for each sign: {"R": path of an SVG file}, or {} while they are not all there.
static func files() -> Dictionary:
	var index := folder().path_join(INDEX)
	var known: Variant = JSON.parse_string(FileAccess.get_file_as_string(index)) if FileAccess.file_exists(index) else null
	var out := {}
	if known is Dictionary:
		for sign: String in known:
			out[sign] = folder().path_join(str(known[sign]))
			if not FileAccess.file_exists(out[sign]):
				return {}
	return out


static func is_here() -> bool:
	return not files().is_empty()


func _fetch() -> void:
	var answer := await _ask(LIST)
	# Those of the joke cards are not in the game.
	var wanted: Array = answer.get("data", []).filter(func(one: Dictionary) -> bool:
		return not one.get("funny", false) and str(one.get("svg_uri")).begins_with(PLACE))
	DirAccess.make_dir_recursive_absolute(folder())
	var got := {}
	var silent := [false]
	var loading := [0]
	for one: Dictionary in wanted:
		while loading[0] >= AT_ONCE:
			await _one_done
		if silent[0]:
			break
		loading[0] += 1
		_fetch_one(one, got, silent, loading)
	while loading[0]:
		await _one_done
	# Without a connection to the end, the next game tries again. A sign that Scryfall does not have stays our own.
	if silent[0] or not got:
		return
	var into := FileAccess.open(folder().path_join(INDEX), FileAccess.WRITE)
	if into:
		into.store_string(JSON.stringify(got))
		into.close()
		came.emit()


func _fetch_one(one: Dictionary, got: Dictionary, silent: Array, loading: Array) -> void:
	var file := str(one.svg_uri).get_file().get_slice("?", 0).validate_filename()
	var reply := await _request(one.svg_uri)
	if reply[0] == 0:
		silent[0] = true
	elif reply[0] == 200 and Image.new().load_svg_from_buffer(reply[1]) == OK:
		var into := FileAccess.open(folder().path_join(file), FileAccess.WRITE)
		if into:
			into.store_buffer(reply[1])
			into.close()
			got[str(one.symbol).trim_prefix("{").trim_suffix("}")] = file
	loading[0] -= 1
	_one_done.emit()
