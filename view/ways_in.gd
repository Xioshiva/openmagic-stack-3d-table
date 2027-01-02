class_name WaysIn
extends OnlinePart
## How to play with friends, on the start screen: host a game, or join a friend with an invitation.

var _host := Style.button("Host a game", _host_game, true)
var _more := Style.button("", func() -> void:
	start.wish.elsewhere = not start.wish.elsewhere
	_show_server())
var _server := LineEdit.new()
var _key := LineEdit.new()
var _pasted := LineEdit.new()
var _join := Style.button("Join", _join_friend)


func _init(for_start: StartScreen, with_client: OnlineClient) -> void:
	super(for_start, with_client)
	_head("Host a game", "Your computer runs the game for friends in your home network. You get an invitation to send them.")
	_host.custom_minimum_size.y = 46
	add_child(_host)
	_more.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_more.tooltip_text = "For a server that somebody runs for you, or a game over the internet"
	add_child(_more)
	_server.placeholder_text = "Address of the server"
	_server.text_changed.connect(func(text: String) -> void: start.wish.server = text)
	_key.placeholder_text = "Its key, if it needs one"
	_key.secret = true
	for field: LineEdit in [_server, _key]:
		field.text_submitted.connect(func(_text: String) -> void: _host_game())
		add_child(field)
	var line := HSeparator.new()
	line.add_theme_constant_override("separation", 26)
	line.modulate.a = 0.4
	add_child(line)
	_head("Join a friend", "Paste the invitation that your friend sent you.")
	var row := HBoxContainer.new()
	_pasted.placeholder_text = "Paste the invitation here"
	_pasted.size_flags_horizontal = SIZE_EXPAND_FILL
	_pasted.text_submitted.connect(func(_text: String) -> void: _join_friend())
	row.add_child(_pasted)
	row.add_child(_join)
	add_child(row)
	add_child(_problem)


func _head(title: String, words: String) -> void:
	var head := Label.new()
	head.text = title
	head.theme_type_variation = &"Heading"
	add_child(head)
	var more := Label.new()
	more.text = words
	more.theme_type_variation = &"Quiet"
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(more)


func _ready() -> void:
	client.ended.connect(func(_why: String, message: String) -> void: complain(message))
	_server.text = start.wish.server
	_show_server()
	Style.let_focus(self)


func _show_server() -> void:
	var open: bool = start.wish.elsewhere
	_more.text = "On this computer instead" if open else "On another server"
	Style.sign(_more, "less" if open else "more", 14)
	_server.visible = open
	_key.visible = open


func _show_busy() -> void:
	_host.disabled = _busy
	_join.disabled = _busy
	_host.text = "One moment…" if _busy else "Host a game"


func _host_game() -> void:
	var elsewhere: bool = start.wish.elsewhere
	var server: String = start.wish.server.strip_edges()
	if elsewhere and not server:
		complain("Write the address of the server first.")
		_server.grab_focus()
		return
	var options := {"format": start.wish.format, "seats": start.most_players()}
	_busy_with(func() -> Dictionary:
		var there := {"type": "done", "address": server} if elsewhere else await start.home.start()
		if there.type == "error":
			return there
		var answer := await _go_to(there.address, _key.text if elsewhere else "")
		return answer if answer.type == "error" else await client.create(start.player_name(), options, start.figure()))


func _join_friend() -> void:
	# Whoever presses this right after copying has it already.
	if not _pasted.text.strip_edges() and DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		var copied := Invitation.read(DisplayServer.clipboard_get())
		if copied.size() == 2:
			_pasted.text = Invitation.make(OnlineClient.address_of(copied.server), copied.room)
	var way := Invitation.read(_pasted.text)
	if way.size() < 2:
		complain("Paste the invitation first: one line that your friend copied with \"Copy the invitation\"." if not _pasted.text.strip_edges() else
			"This is only the code of a room. Ask your friend for the whole invitation, which also says where the room is." if way.has("room") else
			"This is not an invitation. It looks like http://192.168.1.20:7777/#room=KXP7QD.")
		_pasted.grab_focus()
		return
	_busy_with(func() -> Dictionary:
		var answer := await _go_to(way.server)
		if answer.type == "error":
			return answer
		answer = await client.join(way.room, start.player_name(), start.figure())
		if answer.get("code") == "no_room":
			return answer.merged({"message": "The room %s is not there any more. Ask your friend for a new invitation." % way.room}, true)
		return answer)


## Goes back to a seat from `OnlineSeat.kept`.
func come_back(kept: Dictionary) -> void:
	_busy_with(func() -> Dictionary:
		if kept.get("home"):
			# The server has to run again, and another one would not know the room.
			var there := await start.home.start(Invitation.port_of(kept.address), true)
			if there.type == "error":
				return there
			kept.address = there.address
		return in_words(await client.come_back(kept), kept.address))


func _go_to(server: String, key := "") -> Dictionary:
	return in_words(await client.open(server, key), server)


## Nobody was there. So nothing was lost, and the player needs to know what to look at.
static func in_words(answer: Dictionary, server: String) -> Dictionary:
	if answer.get("code") != "lost":
		return answer
	var where := OnlineClient.address_of(server)
	var why := "No game server is running there on this computer. Start it first, and then try again." if Invitation.is_here(where) else \
		"Nobody answers at %s. Is your friend's game still open? If this is an address of a home network, both of you have to be in it, and the firewall on your friend's computer has to let you in." % Invitation.plain(where)
	return answer.merged({"message": why}, true)
