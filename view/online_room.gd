class_name OnlineRoom
extends OnlinePart
## The room that the player sits in, on the start screen, until the game begins: who is there, with which decks, and one
## large button that says what comes next. This is its lower part. `top` and `table` go above and below the choice of the deck.

## The time limits that the host can choose from, in seconds: for each decision, and to spare for the whole game.
const CLOCKS := {
	"No time limit": {}, "Relaxed, 90 s + 5 min": {"free": 90.0, "reserve": 300.0},
	"Normal, 45 s + 2 min": {"free": 45.0, "reserve": 120.0}, "Quick, 20 s + 1 min": {"free": 20.0, "reserve": 60.0},
}
## A deck goes to the server when nothing was changed in it for so long, in seconds.
const SETTLED := 0.7
## For how long a button says that it worked, in seconds.
const THANKS := 6.0
const COPY := "Copy the invitation"

## Somebody came, left, or took another character.
signal people_changed

## The invitation, or who made the room and which rules they chose.
var top := VBoxContainer.new()
## Who is at the table.
var table := VBoxContainer.new()
## For the host: how long everybody may think.
var clock := OptionButton.new()

var _says := Label.new()
var _main := Style.button("", _go_on, true)
var _not_yet := Style.button("Not yet", func() -> void: _ask({"type": "ready", "ready": false}))
var _chat := Style.label("", 14)
var _discord: DiscordButton

var _intro := Label.new()
var _invite := VBoxContainer.new()
var _copy := Style.button(COPY, _copy_invitation)
var _where := OptionButton.new()
var _how := Label.new()
## Where the others can reach the server: [{address, name}], with addresses as in OnlineClient.
var _ways: Array[Dictionary] = []
## What was looked for the last time, so that it is done once for each room.
var _looked_for := ""
var _looking := false

var _table_head := Label.new()
var _add_bot := Style.button("Add a bot", _bring_bot)
var _rows := VBoxContainer.new()
## {what the seat is, in short: SeatRow}
var _row_of := {}
## Pictures of characters that are there twice, see Look.AGAIN.
var _faces := {}
## The name of the bot whose deck is being chosen, and the choice.
var _open_bot := ""
var _bot_line: HBoxContainer
## The deck that each bot got from here, by the bot's name.
var _bot_decks := {}

## The deck that the server has from us, and when the next one may go there.
var _sent := ""
var _settling := 0.0
## What the room was like before its last change, to say what that means for the player.
var _before := {}
var _sitting := []


func _init(for_start: StartScreen, with_client: OnlineClient) -> void:
	super(for_start, with_client)
	for name: String in CLOCKS:
		clock.add_item(name)
	clock.add_item("As it is")
	clock.size_flags_horizontal = SIZE_EXPAND_FILL
	clock.tooltip_text = "How long everybody may think about a decision, and the spare time for the whole game. When somebody takes too long, a fuse burns before them. At its end the game goes on without their answer"
	clock.item_selected.connect(_send_clock)
	_intro.theme_type_variation = &"Quiet"
	_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(_intro)
	top.add_child(_invite)
	var head := HBoxContainer.new()
	_invite.add_child(head)
	head.add_child(_heading("1  Invite friends"))
	_where.item_selected.connect(func(_i: int) -> void: _say_how())
	_where.tooltip_text = "This computer has more than one network. Choose the one that your friends are in"
	# The names of networks can be long.
	_where.fit_to_longest_item = false
	_where.clip_text = true
	_where.custom_minimum_size.x = 220
	head.add_child(_where)
	_copy.custom_minimum_size.y = 42
	Style.mark(_copy, Style.GOLD)
	_invite.add_child(_copy)
	_how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_invite.add_child(_how)

	head = HBoxContainer.new()
	table.add_child(head)
	_table_head = _heading("")
	head.add_child(_table_head)
	_add_bot.tooltip_text = "A bot takes a free seat. You can choose its deck afterwards"
	head.add_child(_add_bot)
	table.add_child(_rows)

	add_child(_problem)
	_says.theme_type_variation = &"Quiet"
	_says.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_says)
	var row := HBoxContainer.new()
	_main.custom_minimum_size.y = 50
	_main.size_flags_horizontal = SIZE_EXPAND_FILL
	_main.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_main)
	_not_yet.tooltip_text = "You are not ready after all"
	row.add_child(_not_yet)
	add_child(row)
	# What others write may be long, and must not push the button away.
	_chat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chat.max_lines_visible = 3
	_chat.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_chat)
	row = HBoxContainer.new()
	var write := ChatLine.new(client)
	write.placeholder_text = "Write to everybody"
	write.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(write)
	_discord = DiscordButton.new(client)
	row.add_child(_discord)
	add_child(row)


static func _heading(text: String) -> Label:
	var out := Label.new()
	out.text = text
	out.theme_type_variation = &"Heading"
	out.size_flags_horizontal = SIZE_EXPAND_FILL
	return out


func _ready() -> void:
	client.room_changed.connect(_take_room)
	client.status_changed.connect(func(_now: OnlineClient.Status) -> void: show_room())
	client.said.connect(func(_seat: int, _who: String, _text: String) -> void: _show_chat())
	start.changed.connect(_send_figure)
	start.changed.connect(_send_format)
	start.deck_changed.connect(_check_deck)
	_before = client.room
	if _am_ready():
		# The start screen was made anew meanwhile, with the same choices.
		_sent = start.own_deck()
	Style.let_focus(self)
	show_room()


## Whether the player sits in a room, also while the connection is being mended.
func is_seated() -> bool:
	return client.status in [OnlineClient.Status.SEATED, OnlineClient.Status.RETURNING] and not client.room.is_empty()


func is_host() -> bool:
	return is_seated() and client.room.host == client.seat


func host_name() -> String:
	return client.room.seats[client.room.host].name


## The format and the time limit in a few words.
func rules_in_words() -> String:
	var format: String = start.format_called(format(), {"name": format().left(40)}).name
	var limit := OnlineGame.limit_of(client.room)
	var named: Variant = CLOCKS.find_key(limit)
	return "%s, %s" % [format, "no time limit" if limit.is_empty() else "%s time limit" % String(named).get_slice(",", 0).to_lower() if named else "a time limit"]


func format() -> String:
	return client.room.get("options", {}).get("format", "")


## Brings everything up to date.
func show_room() -> void:
	start.show_mode()
	if not is_seated():
		_sent = ""
		_looked_for = ""
		_sitting = []
		_close_bot_deck()
		people_changed.emit()
		return
	var host := is_host()
	_invite.visible = host
	_intro.visible = not host
	var rules := start.format_called(format())
	var asks := StartScreen.in_words(rules) if rules else ""
	_intro.text = "You are at the table, %s. %s chose %s%s. When everybody is ready, %s begins the game." % [
		client.room.seats[client.seat].name, host_name(), rules_in_words(), ": " + asks.left(1).to_lower() + asks.substr(1) if asks else "", host_name()]
	_table_head.text = "%d  At the table" % (3 if host else 2)
	_add_bot.visible = host and OnlineMessage.list(client.welcome, "bots") != []
	_add_bot.disabled = _free_seat() < 0 or _busy
	_show_clock()
	_show_seats()
	_show_chat()
	_show_next()
	_look_for_ways()
	var now := [sitting(), names()]
	if now != _sitting:
		_sitting = now
		people_changed.emit()


func _show_busy() -> void:
	if is_seated():
		_add_bot.disabled = _free_seat() < 0 or _busy
		_show_next()


# ---- The invitation ----

## The server of the host is mostly on their own computer. Then the others need its address in the network, and it has to
## listen there.
func _look_for_ways() -> void:
	var address: String = client.seat_to_keep().get("address", "")
	if not is_host() or _looking or _looked_for == address + client.room.room:
		return
	_looked_for = address + client.room.room
	_ways.clear()
	if Invitation.is_here(address):
		_looking = true
		_say_how()
		var port := Invitation.port_of(address)
		for one in Invitation.addresses():
			if await Invitation.answers(one.address, port):
				_ways.append({"address": "ws://%s:%d/play" % [one.address, port], "name": one.name})
		_looking = false
		if not is_seated():
			return
	else:
		_ways.append({"address": address, "name": ""})
	_where.clear()
	for one in _ways:
		_where.add_item("%s (%s)" % [Invitation.plain(one.address).get_slice(":", 0), one.name])
	_say_how()
	# Meanwhile this may have become another room.
	_look_for_ways()


func _say_how() -> void:
	if not is_host():
		return
	_where.visible = _ways.size() > 1
	_copy.text = COPY
	_copy.disabled = _looking
	_how.theme_type_variation = &"Quiet"
	if _looking:
		_how.text = "Looking how your friends can reach this computer…"
	elif _ways.is_empty():
		_how.theme_type_variation = &"Warning"
		_how.text = "This computer is in no network, so your friends cannot reach the game." if start.home.has(client) else \
			"Only this computer can reach the server that runs here. Leave the room, close that server, and host again."
		_copy.text = "Copy a link for this computer"
	else:
		var near := Invitation.is_here(client.seat_to_keep().address)
		_how.text = "Your friends paste it at \"Join a friend\", or open it in a browser." + (" They have to be in your home network." if near else "") + \
			(" If Windows asks, let the game server into private networks." if near and OS.get_name() == "Windows" and start.home.has(client) else "")
		_copy.tooltip_text = "On the phone, say: %s, room %s" % [Invitation.plain(_way()), client.room.room]


func _way() -> String:
	return _ways[maxi(_where.selected, 0)].address if _ways else client.seat_to_keep().address


func _copy_invitation() -> void:
	DisplayServer.clipboard_set(Invitation.make(_way(), client.room.room))
	_copy.text = "Copied. Send it to your friends"
	create_tween().tween_callback(_say_how).set_delay(THANKS)


# ---- Who is at the table ----

## The seats that are taken: the player's own first, and then the others the way turns go.
func _places() -> Array:
	var count: int = client.room.seats.size()
	return range(count).map(func(i: int) -> int: return (client.seat + i) % count).filter(func(at: int) -> bool: return client.room.seats[at].kind != "free")


## The characters of everybody in the room as positions in the look, the player first.
func sitting() -> Array[int]:
	var known := start.look.characters().map(func(one: Dictionary) -> String: return one.id)
	var out: Array[int] = []
	out.assign(_places().map(func(at: int) -> int: return known.find(client.room.seats[at].get("figure", ""))))
	for i in out.size():
		if out[i] < 0:
			# Another program, or a look that is not here.
			var others := range(known.size()).filter(func(who: int) -> bool: return who not in out)
			out[i] = others[0] if others else i % known.size()
	for i in out.size():
		while out.find(out[i]) < i:
			out[i] += Look.AGAIN
	return out


## The names that go with `sitting`.
func names() -> Array[String]:
	var out: Array[String] = []
	out.assign(_places().map(func(at: int) -> String: return client.room.seats[at].name))
	return out


func _free_seat() -> int:
	return client.room.seats.find_custom(func(one: Dictionary) -> bool: return one.kind == "free")


func _show_seats() -> void:
	var host := is_host()
	var used := {}
	var places := _places()
	var people := sitting()
	for at: int in client.room.seats.size():
		var one: Dictionary = client.room.seats[at]
		if one.kind == "free":
			continue
		var bot: bool = one.kind == "bot"
		var mine := at == client.seat
		var leads: bool = at == client.room.host
		# A row stays as long as the same one sits there, so that nothing goes away that is being used.
		var key := "me" if mine else "%s %s %s" % [one.kind, one.name, host]
		if not _row_of.has(key):
			_row_of[key] = _row_for(one, mine, host)
			_rows.add_child(_row_of[key])
			Style.let_focus(_row_of[key])
		used[key] = true
		var row: SeatRow = _row_of[key]
		_rows.move_child(row, -1)
		var here: bool = one.get("connected", true)
		var ready: bool = bot or leads or one.get("ready", false)
		var state := "not connected" if not here else "" if bot or leads else "ready" if ready else "not ready yet"
		row.show_seat(_face_of(people[places.find(at)]), one.name, "bot" if bot else "you" if mine else "host" if leads else "", _deck_in_words(one, mine), state, ready and here)
		if _bot_line and one.name == _open_bot:
			_rows.move_child(_bot_line, -1)
	for key: String in _row_of.keys():
		if not used.has(key):
			_row_of[key].queue_free()
			_row_of.erase(key)
			if key == "bot %s %s" % [_open_bot, true]:
				_close_bot_deck()


func _face_of(who: int) -> Texture2D:
	if who < start.portraits.size():
		return start.portraits[who]
	if not _faces.has(who):
		_faces[who] = start.look.portrait(who)
	return _faces[who]


func _deck_in_words(one: Dictionary, mine: bool) -> String:
	if mine:
		return start.deck_name()
	var deck: Variant = one.get("deck")
	if not deck is Dictionary:
		return "no deck yet"
	if deck.get("name"):
		return deck.name
	return _bot_decks.get(one.name, "%d cards" % deck.get("cards", 0))


func _row_for(one: Dictionary, mine: bool, host: bool) -> SeatRow:
	if mine:
		var other := Style.button("Change", _next_character)
		other.tooltip_text = "Another character"
		var out := SeatRow.new([other])
		if client.can("name"):
			out.let_rename(_take_name)
		return out
	if not host:
		return SeatRow.new()
	if one.kind == "bot":
		var change := Style.button("Change", _open_bot_deck.bind(one.name))
		change.tooltip_text = "Another deck, or take this bot away"
		return SeatRow.new([change])
	var free := Button.new()
	Style.sign(free, "close", 14)
	free.tooltip_text = "Take %s out of the room" % one.name
	Style.ask_again(free, "Sure?", func() -> void: _ask({"type": "free", "seat": _seat_of(one.name)}))
	return SeatRow.new([free])


## No two in a room have the same name, but seats can move up.
func _seat_of(named: String) -> int:
	return client.room.seats.find_custom(func(one: Dictionary) -> bool: return one.get("name") == named)


func _next_character() -> void:
	start.choose_character((start.wish.who + 1) % start.look.characters().size())


## The server may put a number behind it, if somebody else here has the same name.
func _take_name(named: String) -> void:
	start.wish.name = named
	if start.player_name() != client.room.seats[client.seat].name:
		await _ask({"type": "name", "name": start.player_name()})
	_show_seats()


# ---- Bots ----

## A character that nobody has yet, if there is one.
func _bring_bot() -> void:
	var seats: Array = client.room.seats
	var taken := func(field: String, what: String) -> bool: return seats.any(func(one: Dictionary) -> bool: return one.get(field) == what)
	var free := start.look.characters().filter(func(one: Dictionary) -> bool: return not taken.call("figure", one.id) and not taken.call("name", one.name))
	var who: Dictionary = free[0] if free else {"name": "Bot", "id": ""}
	var at := _free_seat()
	if at >= 0:
		_seat_bot(at, who.name, who.id)


## Puts a bot into this seat, or gives the one that is there another deck.
func _seat_bot(at: int, named: String, figure: String) -> void:
	var deck := start.named_deck_of(_opponent(at))
	var request := {"type": "bot", "seat": at, "bot": OnlineMessage.list(client.welcome, "bots")[0], "list": deck.list, "name": named}
	if figure:
		request.figure = figure
	if client.can("bot_deck"):
		request.deck = deck.name
	if await _ask(request):
		_bot_decks[named] = deck.name
		_show_seats()


## Everybody but the player is an opponent, and keeps their number here.
func _opponent(at: int) -> int:
	return at - int(at > client.seat)


func _open_bot_deck(named: String) -> void:
	var again := _open_bot == named
	_close_bot_deck()
	if again:
		return
	_open_bot = named
	_bot_line = HBoxContainer.new()
	var plays := start.deck_choice(_opponent(_seat_of(named)))
	plays.item_selected.connect(func(_i: int) -> void:
		var at := _seat_of(named)
		_seat_bot(at, named, client.room.seats[at].get("figure", "")))
	_bot_line.add_child(plays)
	_bot_line.add_child(Style.button("Take it away", func() -> void: _ask({"type": "free", "seat": _seat_of(named)})))
	_rows.add_child(_bot_line)
	Style.let_focus(_bot_line)
	_show_seats()


func _close_bot_deck() -> void:
	_open_bot = ""
	if _bot_line:
		_bot_line.queue_free()
		_bot_line = null


## With another format, the bots need decks that fit it.
func _fit_bots() -> void:
	for at: int in client.room.seats.size():
		var one: Dictionary = client.room.seats[at]
		if one.kind == "bot":
			await _seat_bot(at, one.name, one.get("figure", ""))


# ---- What comes next ----

func _show_chat() -> void:
	_chat.text = "\n".join(PackedStringArray(client.chat.slice(-2).map(func(line: Dictionary) -> String: return "%s: %s" % [line.who, line.text])))
	_chat.visible = _chat.text != ""


## The names of those who still have something to do.
func _waits_for() -> Array[String]:
	var out: Array[String] = []
	for at: int in client.room.seats.size():
		var one: Dictionary = client.room.seats[at]
		if one.kind not in ["free", "bot"] and at not in [client.seat, client.room.host] and not (one.get("ready", false) and one.get("connected", true)):
			out.append(one.name)
	return out


func _am_ready() -> bool:
	return is_seated() and client.room.seats[client.seat].get("ready", false)


func _show_next() -> void:
	var others := _waits_for()
	var who := StartScreen.and_names(others) if others.size() <= 2 else "%d players" % others.size()
	_not_yet.visible = not is_host() and _am_ready()
	_main.disabled = true
	if client.status == OnlineClient.Status.RETURNING:
		_main.text = "Connecting…"
		_says.text = "The connection was lost. Trying to get it back."
	elif client.room.phase == "playing":
		_main.text = "The game begins…"
		_says.text = ""
	elif is_host() and _places().size() < 2:
		_main.text = "Waiting for friends"
		_says.text = "Send the invitation, or add a bot."
	elif is_host():
		_main.text = "Waiting for %s" % who if others else "Begin the game"
		_main.disabled = not others.is_empty() or _busy
		_says.text = _why_wait(others) if others else "Everybody is ready."
	elif _am_ready():
		_main.text = "Waiting for %s" % (who if others else host_name())
		_says.text = "You are ready. %s" % (_why_wait(others) if others else "%s begins the game." % host_name())
	else:
		_main.text = "I am ready"
		_main.disabled = _busy
		_says.text = "You can take another deck until the game begins."


func _why_wait(others: Array[String]) -> String:
	if others.size() > 1:
		return "They still have to say that they are ready."
	if client.room.seats[_seat_of(others[0])].get("connected", true):
		return "%s still has to say that they are ready." % others[0]
	return "%s lost the connection.%s" % [others[0], " The seat stays theirs until you free it." if is_host() else ""]


func _go_on() -> void:
	_busy_with(func() -> Dictionary:
		var answer := await _bring_deck()
		if answer.type != "error" and not _am_ready():
			answer = await client.ask({"type": "ready", "ready": true})
		return await client.ask({"type": "start"}) if answer.type != "error" and is_host() else answer)


# ---- What the player changes ----

## The server gets the deck that the player sees, if it has another one.
func _bring_deck() -> Dictionary:
	var list := start.own_deck()
	_settling = 0
	if list == _sent:
		return {"type": "done"}
	var answer := await client.ask({"type": "deck", "list": list, "name": start.deck_name()})
	if answer.type != "error":
		_sent = list
		# The others' decks are not known before they play them.
		start.expect_own_deck()
	return answer


## Nobody begins with cards that they did not want any more: with another deck, the player is not ready.
func _check_deck() -> void:
	if not is_seated() or client.room.phase == "playing" or start.own_deck() == _sent:
		return
	_settling = SETTLED
	if _row_of.has("me"):
		_show_seats()
	if _am_ready():
		client.tell({"type": "ready", "ready": false})
		if not is_host():
			complain("You chose another deck. Say again that you are ready.")


func _process(delta: float) -> void:
	if _settling <= 0 or _busy:
		return
	_settling -= delta
	if _settling <= 0 and client.status == OnlineClient.Status.SEATED and client.room.phase != "playing":
		# The others see it then. What is wrong with an unfinished list is said when the player is ready.
		_bring_deck()


func _send_figure() -> void:
	if client.status == OnlineClient.Status.SEATED and client.room and client.room.seats[client.seat].get("figure") != start.figure():
		client.tell({"type": "figure", "figure": start.figure()})


## The host chose another format.
func _send_format() -> void:
	if client.status != OnlineClient.Status.SEATED or not is_host() or start.wish.format == format():
		return
	if _busy:
		# The server is still answering something else, so the format stays.
		start.show_mode.call_deferred()
		return
	if await _ask({"type": "options", "options": {"format": start.wish.format, "seats": start.most_players()}}):
		_fit_bots()
	else:
		start.show_mode()


## The choice can hold what another program of the host has set.
func _show_clock() -> void:
	var which := CLOCKS.values().find(OnlineGame.limit_of(client.room))
	clock.select(which if which >= 0 else CLOCKS.size())
	clock.set_item_disabled(CLOCKS.size(), which >= 0)


func _send_clock(at: int) -> void:
	if at == CLOCKS.size():
		return
	var limit: Dictionary = CLOCKS.values()[at]
	if not await _ask({"type": "options", "options": {"clock": {"free_s": int(limit.free), "reserve_s": int(limit.reserve)} if limit else null}}) and is_seated():
		_show_clock()


func _take_room(room: Dictionary) -> void:
	if _before.get("room") == room.room and _before.phase == room.phase and room.phase != "playing":
		_tell_rules(room)
		_greet(room)
	var new: bool = _before.get("room") != room.room or _before.phase != room.phase
	_before = room
	if new:
		# The table there may be another one, and after a game decks can be changed again.
		_sent = ""
		complain("")
	show_room()
	if new:
		_check_deck()


## With other rules, the server takes back that everybody was ready, and says nothing about it.
func _tell_rules(room: Dictionary) -> void:
	var other := ["format", "clock", "best_of"].filter(func(one: String) -> bool: return _before.options.get(one) != room.options.get(one))
	if not other:
		return
	if room.host == client.seat:
		if range(_before.seats.size()).any(func(i: int) -> bool: return i != room.host and _before.seats[i].get("ready", false)):
			complain("The rules changed, so the others have to say again that they are ready.")
		return
	var who: String = room.seats[room.host].name
	var news := "%s chose %s. Look at your deck." % [who, start.format_called(room.options.format, {"name": "another format"}).name] if "format" in other else "%s changed the rules." % who
	complain(news + (" Say again that you are ready." if _before.seats[_before.you].get("ready", false) else ""))


## Whoever waits may look at something else meanwhile.
func _greet(room: Dictionary) -> void:
	var people := func(of: Dictionary) -> int: return of.seats.filter(func(one: Dictionary) -> bool: return one.kind not in ["free", "bot"]).size()
	if people.call(room) > people.call(_before):
		get_window().request_attention()
