class_name OnlinePanel
extends VBoxContainer
## Playing with others, beside the start screen: the way into a room on a server, and who is in it until the game begins.
## What the player chose at the left counts here as well: their name, their character and their deck.

## The time limits that the host can choose from, in seconds: for each decision, and to spare for the whole game.
const CLOCKS := {
	"No time limit": {}, "Relaxed, 90 s + 5 min": {"free": 90.0, "reserve": 300.0},
	"Normal, 45 s + 2 min": {"free": 45.0, "reserve": 120.0}, "Quick, 20 s + 1 min": {"free": 20.0, "reserve": 60.0},
}

var client: OnlineClient
var start: StartScreen

var _shows := VBoxContainer.new()
var _write: ChatLine
var _problem := Label.new()
var _busy := false
## What was typed, for as long as the start screen is there.
var _key := ""
var _code := ""
## The address and the key of the server that the client reached last.
var _reached := []
## The deck that the player was ready with, as the server got it.
var _ready_with := ""
## What the room was like before its last change, to say what that means for the player.
var _before := {}


func _init(for_start: StartScreen, with_client: OnlineClient) -> void:
	start = for_start
	client = with_client
	custom_minimum_size.x = 440
	add_child(_shows)
	_write = ChatLine.new(client)
	add_child(_write)
	_problem.theme_type_variation = &"Warning"
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_problem.hide()
	add_child(_problem)


func _ready() -> void:
	client.room_changed.connect(_take_room)
	client.status_changed.connect(func(_now: OnlineClient.Status) -> void: _fill())
	client.said.connect(func(_seat: int, _who: String, _text: String) -> void: _fill())
	client.ended.connect(func(_why: String, message: String) -> void: _complain(message))
	start.changed.connect(_send_figure)
	start.changed.connect(_send_format)
	start.deck_changed.connect(_check_deck)
	if _am_ready():
		# The start screen was made anew meanwhile, with the same choices.
		_ready_with = start.own_deck()
	_before = client.room
	_fill()


func _complain(text: String) -> void:
	# Servers begin with a small letter.
	_problem.text = text.left(1).to_upper() + text.substr(1)
	_problem.visible = text != ""


func _fill() -> void:
	for old in _shows.get_children():
		old.queue_free()
	var seated := client.status == OnlineClient.Status.SEATED and not client.room.is_empty()
	start.play_in(_format_of_room() if seated else "", not seated or client.room.host == client.seat, CardPack3D.of_server(client.welcome) if seated else -1)
	start.name_room(client.room.room if seated else "", client.room.seats[client.seat].name if seated else "")
	_write.visible = client.status == OnlineClient.Status.SEATED
	match client.status:
		OnlineClient.Status.SEATED:
			if client.room:
				_show_room()
		OnlineClient.Status.RETURNING:
			_add_line([Style.label("The connection was lost. Trying to get it back…")])
		OnlineClient.Status.CONNECTING:
			_add_line([Style.label("Connecting…")])
		_:
			_show_ways_in()
	Style.let_focus(_shows)


func _add_line(parts: Array) -> void:
	var row := HBoxContainer.new()
	for one: Control in parts:
		row.add_child(one)
	(parts[0] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if parts[0] is Label:
		# Others write as much as they like.
		(parts[0] as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shows.add_child(row)


# ---- The way in ----

func _show_ways_in() -> void:
	var server := _field("Address of the server", start.wish.get("server", ""), func(text: String) -> void: start.wish.server = text)
	_add_line([server])
	var key := _field("Key of the server, if it needs one", _key, func(text: String) -> void: _key = text)
	key.secret = true
	_add_line([key])
	var code := _field("Code of the room", _code, func(text: String) -> void: _code = text)
	code.max_length = 12
	_add_line([code, Style.button("Sit down there", func() -> void:
		_go(func() -> Dictionary: return await client.join(_code, start.player_name(), start.figure())))])
	_add_line([Style.button("Make a new room", func() -> void:
		_go(func() -> Dictionary: return await client.create(start.player_name(), {"format": start.wish.format, "seats": TableShape.MOST}, start.figure())))])
	var kept := OnlineSeat.kept()
	if kept:
		_add_line([Style.button("Back to room %s" % kept.room.left(12), func() -> void:
			_busy_with(func() -> Dictionary: return _in_words(await client.come_back(kept), kept.address)))])


func _field(what: String, text: String, changed: Callable) -> LineEdit:
	var out := LineEdit.new()
	out.placeholder_text = what
	out.text = text
	out.text_changed.connect(changed)
	return out


## Connects, and then goes this way into a room.
func _go(way: Callable) -> void:
	_busy_with(func() -> Dictionary:
		var server := [start.wish.get("server", ""), _key]
		if client.status != OnlineClient.Status.READY or _reached != server:
			var answer := await client.open(server[0], server[1])
			if answer.type == "error":
				return _in_words(answer, server[0])
			_reached = server
		return await way.call())


## Nobody was there. So nothing was lost, and the player needs to know what to look at.
static func _in_words(answer: Dictionary, address: String) -> Dictionary:
	if answer.get("code") != "lost":
		return answer
	var where := OnlineClient.address_of(address).get_slice("://", 1).trim_suffix("/play")
	var why := "No server is running on this computer. Open \"Start server\" first." if where.get_slice(":", 0) in ["localhost", "127.0.0.1"] else \
		"Nobody answers at %s. Is the address right, and is the server running? \"Start server\" only lets in the computer that it runs on. For others, the host opens \"Start server for my home network\"." % where
	return answer.merged({"message": why}, true)


## One thing after the other, and every error in words.
func _busy_with(what: Callable) -> void:
	if _busy:
		return
	_busy = true
	_complain("")
	var answer: Dictionary = await what.call()
	_busy = false
	if answer.get("type") == "error":
		_complain(answer.message)
		_fill()


func _ask(request: Dictionary) -> void:
	_busy_with(func() -> Dictionary: return await client.ask(request))


# ---- In a room ----

func _show_room() -> void:
	var room := client.room
	var host: bool = room.host == client.seat
	var bots := OnlineMessage.list(client.welcome, "bots")
	var me: Dictionary = room.seats[client.seat]
	_add_line([Style.label("Room %s" % room.room, 24, Style.GOLD, true), Style.button("Copy the code", func() -> void: DisplayServer.clipboard_set(room.room))])
	var format := start.format_called(_format_of_room())
	_add_line([Style.label("Format: %s" % format.get("name", _format_of_room().left(40)))] + ([_clock_choice()] if host else []))
	var limit := OnlineGame.limit_of(room)
	if limit and not host:
		_add_line([Style.label(Fuse.words(limit), 14)])
	for i: int in room.seats.size():
		var one: Dictionary = room.seats[i]
		var parts: Array = [Style.label(_words_for(one, i), 17, Style.CREAM if one.get("connected", true) else Color(Style.CREAM, 0.5))]
		if host and i != client.seat:
			if one.kind == "free" and bots:
				# Everybody but the player is an opponent, and keeps their number here.
				var opponent := i - int(i > client.seat)
				parts.append(start.deck_choice(opponent))
				parts.append(Style.button("Add a bot", func() -> void:
					_ask({"type": "bot", "seat": i, "bot": bots[0], "list": start.deck_of(opponent), "name": "Bot"})))
			elif one.kind != "free":
				parts.append(Style.button("Free the seat", func() -> void: _ask({"type": "free", "seat": i})))
		_add_line(parts)
	var is_ready: bool = me.get("ready", false)
	var ready := Style.button("Not ready after all" if is_ready else "I am ready", func() -> void: _be_ready(not is_ready), not host and not is_ready)
	_add_line([ready] + ([Style.button("Begin", _begin, true)] if host else []))
	if host:
		_add_line([VoiceKeyButton.new(client)])
	_add_line([Style.button("Leave the room", func() -> void:
		_complain("")
		client.leave())])
	for line in client.chat.slice(-3):
		_add_line([Style.label("%s: %s" % [line.who, line.text], 14)])


## The host chooses how long everybody may think.
func _clock_choice() -> OptionButton:
	var out := OptionButton.new()
	out.tooltip_text = "How long everybody may think about a decision, and the spare time for the whole game. When somebody takes too long, a fuse burns before them. At its end the game goes on without their answer"
	for name: String in CLOCKS:
		out.add_item(name)
	var now := OnlineGame.limit_of(client.room)
	# A host with another program may have set something else.
	var which := CLOCKS.values().find(now)
	if which < 0:
		which = CLOCKS.size()
		out.add_item("As it is")
	out.select(which)
	out.item_selected.connect(func(at: int) -> void:
		var limit: Dictionary = (CLOCKS.values() + [now])[at]
		_ask({"type": "options", "options": {"clock": {"free_s": int(limit.free), "reserve_s": int(limit.reserve)} if limit else null}}))
	return out


func _words_for(one: Dictionary, at: int) -> String:
	if one.kind == "free":
		return "Free"
	var words: String = one.name + (" (host)" if at == client.room.host else "")
	if one.kind == "bot":
		return words + ", a bot"
	return words + (", ready" if one.ready else "") + ("" if one.connected else ", not connected")


func _am_ready() -> bool:
	return client.status == OnlineClient.Status.SEATED and not client.room.is_empty() and client.room.seats[client.seat].get("ready", false)


func _be_ready(now: bool) -> void:
	_busy_with(func() -> Dictionary: return await _say_ready() if now else await client.ask({"type": "ready", "ready": false}))


func _say_ready() -> Dictionary:
	var list := start.own_deck()
	var answer := await client.ask({"type": "deck", "list": list, "name": start.deck_name()})
	if answer.type == "error":
		return answer
	_ready_with = list
	# The others' decks are not known before they play them.
	start.expect_own_deck()
	return await client.ask({"type": "ready", "ready": true})


## Whoever begins is ready, with the deck that they see at the left.
func _begin() -> void:
	_busy_with(func() -> Dictionary:
		var answer := {"type": "done"} if _am_ready() else await _say_ready()
		return answer if answer.type == "error" else await client.ask({"type": "start"}))


## The game has the deck that the player was ready with. With another one they are not ready, so that nobody begins with
## cards that they did not want any more.
func _check_deck() -> void:
	if not _am_ready() or _ready_with == start.own_deck() or client.room.phase == "playing":
		return
	client.tell({"type": "ready", "ready": false})
	if client.room.host != client.seat:
		_complain("You chose another deck. Say again that you are ready.")


func _take_room(room: Dictionary) -> void:
	if _before.get("room") == room.room and _before.phase == room.phase and room.phase != "playing":
		_tell_rules(room)
	_before = room
	_fill()
	_check_deck()


## With other rules, the server takes back that everybody was ready, and says nothing about it.
func _tell_rules(room: Dictionary) -> void:
	var other := ["format", "clock", "best_of"].filter(func(one: String) -> bool: return _before.options.get(one) != room.options.get(one))
	if not other:
		return
	if room.host == client.seat:
		if range(_before.seats.size()).any(func(i: int) -> bool: return i != room.host and _before.seats[i].get("ready", false)):
			_complain("The rules changed, so the others have to say again that they are ready.")
		return
	var who: String = room.seats[room.host].name
	var news := "%s chose %s. Look at your deck." % [who, start.format_called(room.options.format, {"name": "another format"}).name] if "format" in other else "%s changed the rules." % who
	_complain(news + (" Say again that you are ready." if _before.seats[_before.you].get("ready", false) else ""))


## The player chose another character at the left.
func _send_figure() -> void:
	if client.status == OnlineClient.Status.SEATED and client.room and client.room.seats[client.seat].figure != start.figure():
		client.tell({"type": "figure", "figure": start.figure()})


func _format_of_room() -> String:
	return client.room.get("options", {}).get("format", "")


## The host chose another format at the left.
func _send_format() -> void:
	if client.status == OnlineClient.Status.SEATED and client.room and client.room.host == client.seat and start.wish.format != _format_of_room():
		if _busy:
			# The server is still answering something else, so the format stays.
			_fill.call_deferred()
			return
		_ask({"type": "options", "options": {"format": start.wish.format}})
