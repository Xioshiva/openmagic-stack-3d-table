class_name DeckImport
extends VBoxContainer
## Goes with a field for a list of one's own: gets a deck by its link, and says what the table read.

## A browser would say more about the player. The sites only need to know what kind of program asks.
const HEADERS: PackedStringArray = ["User-Agent: card-table/1.0"]
## Far more than any deck.
const LARGEST := 5_000_000

var engine: RefCounted
var _list: TextEdit
var _link := LineEdit.new()
var _load: Button
var _told := Style.label("", 14)


func _init(for_list: TextEdit, with: RefCounted) -> void:
	_list = for_list
	engine = with
	_link.placeholder_text = "Link to a deck, such as archidekt.com/…"
	_link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_link.text_submitted.connect(func(_text: String) -> void: read_link())
	_load = Style.button("Load", read_link)
	var row := HBoxContainer.new()
	row.add_child(_link)
	row.add_child(_load)
	add_child(row)
	_told.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_told.hide()
	add_child(_told)
	_list.text_changed.connect(look)


func say(text: String) -> void:
	_told.text = text
	_told.visible = text != ""


## Says what is in the list now. The engine has to know the cards already.
func look() -> void:
	visible = _list.visible
	if not visible:
		return
	# A link that was pasted into the field for the list belongs into the other one.
	var text := _list.text.strip_edges()
	if not DeckSites.of(text).get("name", ""):
		say(words_for(engine.import_deck(text)) if text else "")
		return
	_link.text = text
	_list.text = ""
	_list.text_changed.emit()
	read_link()


func read_link() -> void:
	var site := DeckSites.of(_link.text)
	if site.is_empty():
		say("This is not a link. Lists of cards go into the field below.")
		return
	if not site.file:
		say("The table can't read decks from %s. %s" % [site.name if site.name else "this site", site.copy])
		return
	_load.disabled = true
	say("Asking %s …" % site.name)
	var answer := await _get_file(site.file)
	_load.disabled = false
	var found: Dictionary = engine.import_deck(DeckSites.list_from(answer, site.name)) if answer else {}
	if not found.get("list"):
		say("%s did not give this deck. %s" % [site.name, site.copy])
		return
	_list.text = ("About\nName %s\n\n" % found.name if found.get("name") else "") + found.list
	_list.text_changed.emit()
	say("%s\nFrom %s." % [words_for(found), site.name])


## What the address holds, or nothing.
func _get_file(address: String) -> PackedByteArray:
	var request := HTTPRequest.new()
	request.timeout = 20
	request.body_size_limit = LARGEST
	add_child(request)
	var reply: Array = [HTTPRequest.RESULT_CANT_CONNECT, 0, [], PackedByteArray()]
	if request.request(address, HEADERS) == OK:
		reply = await request.request_completed
	request.queue_free()
	return reply[3] if reply[0] == HTTPRequest.RESULT_SUCCESS and reply[1] == 200 else PackedByteArray()


## What was read, in a few lines.
static func words_for(found: Dictionary) -> String:
	var deck: Dictionary = found.deck
	var count := func(part: String) -> int:
		return deck.get(part, []).reduce(func(sum: int, line: Array) -> int: return sum + int(line[1]), 0)
	var leaders: Array = deck.get("commanders", [])
	var lines := PackedStringArray()
	var cards: int = count.call("main") + leaders.size()
	lines.append("%d %s%s%s." % [cards, "card" if cards == 1 else "cards",
		" and %d in the sideboard" % count.call("sideboard") if deck.get("sideboard") else "",
		", led by %s" % " and ".join(PackedStringArray(leaders)) if leaders else ""])
	var unknown: Array = found.unknown
	if unknown:
		lines.append("Not known here: %s%s." % [", ".join(PackedStringArray(unknown.slice(0, 5))),
			" and %d more" % (unknown.size() - 5) if unknown.size() > 5 else ""])
	for note: String in found.notes.slice(0, 3):
		lines.append(note.left(1).to_upper() + note.substr(1) + ".")
	return "\n".join(lines)
