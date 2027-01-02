extends SceneTree
## Plays over a server with the whole table, without a picture. Another player takes part from a program of their own:
## godot --headless --path . --script res://test/online.gd -- PATH_TO_THE_SERVER

## Cards whose triggers ask again and again.
const DECK := "24 Plains\n12 Soul's Attendant\n12 Mentor of the Meek\n12 Soul Warden"

var _checks := 0
var _failed := false
var _errors := preload("res://test/script_errors.gd").watch()
var _port: int
## Everything that the table writes goes here.
var _folder := "user://test-online"
var _server := 0
var _main: Node
var _other := OnlineClient.new()
var _others: OnlineGame


func _init() -> void:
	_run.call_deferred()


func _check(good: bool, what: String) -> bool:
	_checks += 1
	if not good:
		_failed = true
		printerr("FAILED: ", what)
	return good


func _until(what: Callable, name: String, seconds := 20.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while not what.call():
		if Time.get_ticks_msec() > end:
			return _check(false, "waited too long for: " + name)
		await process_frame
	return true


func _run() -> void:
	Pictures.allowed = false
	var args := OS.get_cmdline_user_args()
	# A port and a folder of its own, so that two of these can run at once.
	var free := TCPServer.new()
	free.listen(0, "127.0.0.1")
	_port = free.get_local_port()
	free.stop()
	_folder = "%s-%d" % [_folder, _port]
	_server = OS.create_process(args[0], ["--listen", "127.0.0.1:%d" % _port, "--no-data", "--requests", "5000"]) if args else -1
	if _check(_server > 0, "the path to the server is missing"):
		DirAccess.make_dir_recursive_absolute(_folder)
		OnlineSeat.file = _folder.path_join("seat.json")
		DiscordNote.file = _folder.path_join("for-the-bot").path_join("room.txt")
		HomeServer.folders = [args[0].get_base_dir()]
		HomeServer.rooms = _folder.path_join("rooms")
		Saves.folder = _folder.path_join("records")
		JournalPage.folder = _folder.path_join("journals")
		await _test()
		OS.kill(_server)
		_clean(_folder)
	_check(_errors.count() == 0, "%d errors in scripts, which are told above" % _errors.count())
	print("failed" if _failed else "ok: %d checks" % _checks)
	quit(1 if _failed else 0)


## Takes the folder away with everything in it.
static func _clean(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		_clean(folder.path_join(inner))
	DirAccess.remove_absolute(folder)


static func _files(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		out.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		out.append_array(_files(folder.path_join(inner)))
	return out


func _test() -> void:
	root.size = Vector2i(1600, 900)
	_main = load("res://main.tscn").instantiate()
	_main.remember = false
	_main.settings_file = _folder.path_join("settings.cfg")
	root.add_child(_main)
	root.add_child(_other)
	if not await _until(func() -> bool: return _main.start != null, "the start screen", 60):
		return
	_main._settings.delay = 0.0
	await _be_a_guest()
	if not await _sit_down() or not await _begin(5):
		return
	await _send_the_hand_back()
	await _play(func() -> bool: return _main.game.table_turn > 1)
	await _answer_triggers()
	await _speak()
	await _feel()
	_look_around()
	await _go_and_come_back()
	await _end()
	_check(not _main._settings.microphone, "a new player has the microphone off")
	_main._settings.microphone = true
	_main.openings = _main.ALWAYS
	if not await _begin(6):
		return
	_check(_main.game.number == 2, "another game in the same room")
	await _play(func() -> bool: return _main.game.table_turn > 1)
	_look_around()
	await _find_the_seat_taken_away()
	await _play_alone()
	await _host_at_home()


## Presses the first button with these words, of which there should be this many.
func _press(words: String, many := 1) -> void:
	var found := _main.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.begins_with(words) and b.is_visible_in_tree() and not b.is_queued_for_deletion())
	if _check(found.size() == many, "buttons that say %s: %d" % [words, found.size()]) and found:
		found[0].pressed.emit()


## Everything in here is on the screen.
func _check_places(what: Control) -> void:
	var screen := what.get_viewport_rect()
	for one: Control in [what] + what.find_children("*", "Control", true, false):
		if one.is_visible_in_tree():
			_check(screen.encloses(one.get_global_rect()), "%s is on the screen: %s of %s" % [one, one.get_global_rect(), screen])


## What the part of the start screen says that is about the server.
func _said() -> String:
	return _part()._problem.text


func _part() -> OnlinePart:
	return _main.start._room if _main.start._room.is_seated() else _main.start._ways


## Ann comes into a room of the other one: what the host and the player change there counts, and the player hears of it.
func _be_a_guest() -> void:
	var start: StartScreen = _main.start
	var address := "127.0.0.1:%d" % _port
	start.wish.merge({"name": "Ann", "who": 1, "format": "open", "pack": 0, "deck": StartScreen.OWN, "list": DECK, "elsewhere": true, "server": "127.0.0.1:1"}, true)
	start._fill()
	_check(start.sitting_now().size() == 2, "alone, a bot is there")
	_press("With friends")
	_check(start.sitting_now() == [1], "and nobody while Ann waits for friends")
	_press("Host a game")
	await _answered()
	_check("No game server is running there on this computer" in _said(), "nobody is at this address: " + _said())
	_check("Nobody answers at 192.168.1.20:7777." in WaysIn.in_words({"type": "error", "code": "lost"}, "192.168.1.20").message, "and another computer has another reason")
	await _other.open(address)
	await _other.create("Ben", {"format": "open"})
	await _until(func() -> bool: return not _other.room.is_empty(), "Ben's room")
	for wrong: Array in [["", "Paste the invitation first"], [_other.room.room, "only the code"], ["hello there, Ann", "not an invitation"], ["%s ZZZZZZ" % address, "The room ZZZZZZ is not there any more"]]:
		start._ways._pasted.text = wrong[0]
		_press("Join")
		await _answered()
		_check(wrong[1] in _said(), "'%s' leads nowhere: %s" % [wrong[0], _said()])
	start._ways._pasted.text = "Come and play! " + Invitation.make(OnlineClient.address_of(address), _other.room.room)
	_press("Join")
	if not await _until(func() -> bool: return not _main.online.room.is_empty(), "a seat in Ben's room"):
		return
	await _answered()
	_check(start.get_node("%Title").text == "Ben's table" and not start.get_node("%FormatRow").visible and not start.get_node("%Begin").visible, "the panel is about Ben's table")
	_check(start.sitting_now() == [1, 0] and start._room.names() == ["Ann", "Ben"], "both are at the table: %s" % [start.sitting_now()])
	var mine := func() -> Dictionary: return _other.room.seats[1]
	await _until(func() -> bool: return mine.call().deck != null and mine.call().deck.name == "My deck", "Ben sees which deck Ann has")
	_check(not mine.call().ready, "and that Ann is not ready")
	await _take_another_name(mine)
	_press("I am ready")
	await _until(func() -> bool: return mine.call().ready and mine.call().deck.cards == 60, "ready with 60 cards")
	await _answered()
	_press("Waiting for Ben")
	_press("Not yet")
	await _until(func() -> bool: return not mine.call().ready, "not ready after all")
	await _answered()
	_press("I am ready")
	await _until(func() -> bool: return mine.call().ready, "ready again")
	await _answered()
	var list: TextEdit = start.get_node("%OwnList")
	list.text = DECK + "\n1 Plains"
	list.text_changed.emit()
	await _until(func() -> bool: return not mine.call().ready, "with another deck, Ann is not ready any more")
	_check("Say again that you are ready" in _said(), "and is told: " + _said())
	await _until(func() -> bool: return mine.call().deck.cards == 61, "Ben sees the new deck by itself")
	_press("I am ready")
	await _until(func() -> bool: return mine.call().ready and mine.call().deck.cards == 61, "ready with the new deck")
	await _answered()
	_check(_said() == "", "nothing is left to say: " + _said())
	await _other.ask({"type": "options", "options": {"format": "commander"}})
	await _until(func() -> bool: return "Ben chose" in _said() and not mine.call().ready, "what the host changed")
	_check(not mine.call().ready and "Say again that you are ready" in _said() and start.wish.format == "commander", "and what it means: " + _said())
	await _other.ask({"type": "options", "options": {"clock": {"free_s": 20, "reserve_s": 60}}})
	await _until(func() -> bool: return _said() == "Ben changed the rules.", "a time limit")
	_check(start._room.rules_in_words() == "Commander, quick time limit", "the rules in words: " + start._room.rules_in_words())
	_press("Leave")
	await _until(func() -> bool: return not _main.online.is_open(), "Ann left")
	_check(start.mode_now() == StartScreen.Mode.FRIENDS and start.get_node("%YourName").is_visible_in_tree() and _said() == "", "and is where friends are found: " + _said())
	_other.leave()
	await _until(func() -> bool: return not _other.is_open(), "Ben left")


## In the player's own row, if the server understands that.
func _take_another_name(mine: Callable) -> void:
	if not _main.online.can("name"):
		print("this server knows no other names")
		return
	var field: LineEdit = _main.start._room._row_of["me"]._field
	for named: String in ["Ben", "Ann"]:
		field.grab_focus()
		field.text = named
		field.release_focus()
		await _until(func() -> bool: return mine.call().name.begins_with(named), "the name " + named)
		await _answered()
		_check(field.text == mine.call().name and (named == "Ann" or field.text != named), "nobody has the same one: " + field.text)


func _sit_down() -> bool:
	var start: StartScreen = _main.start
	var address := "ws://127.0.0.1:%d" % _port
	start.wish.merge({"name": "Ann [b]", "who": 1, "format": "open", "pack": 0, "deck": StartScreen.OWN, "list": DECK, "bot_decks": [], "server": address}, true)
	start._fill()
	_press("Host a game")
	if not await _until(func() -> bool: return not _main.online.room.is_empty(), "a room"):
		return false
	await _answered()
	_press("Waiting for friends")
	await _until(func() -> bool: return not start._room._looking, "the addresses of this computer")
	_check(start._room._ways.is_empty() and "Only this computer" in start._room._how.text, "the host hears that nobody else can come: " + start._room._how.text)
	_press("Copy a link for this computer")
	_check((await _other.open(address)).type == "welcome", "the other one is there")
	var answer: Dictionary = await _other.join(_main.online.room.room, "Player 1", _main.look.characters()[1].id)
	_check(answer.type != "error", "the other one sits down: %s" % answer)
	await _other.ask({"type": "deck", "list": DECK})
	for i in 4:
		await _other.ask({"type": "say", "text": ("%d [b] a long line " % i).repeat(16)})
	await _until(func() -> bool: return _main.start._tags.get_child_count() == 2, "a name over each head")
	_check(_main.start.sitting_now() == [1, 1 + Look.AGAIN], "one of two that are the same has other colours")
	_press("Waiting for Player 1")
	_check_places(_main.start.get_node("%RoomFoot"))
	for bots: int in [1, 2]:
		await _answered()
		_press("Add a bot")
		await _until(func() -> bool: return _free_seats() == 4 - bots, "a bot")
	await _answered()
	await _choose_a_deck_for(_main.online.room.seats[3].name)
	# The bots do not wait for anybody to read along.
	await _main.online.ask({"type": "options", "options": {"pace_ms": 0}})
	_check(_main.online.room.options.format == "open", "the other options stay")
	# The host changes the format, and the bots get decks for it.
	_press("Rules")
	var rules: OptionButton = _main.start.get_node("%Rules")
	for id: String in ["commander", "open"]:
		await _answered()
		var at: int = range(_main.start._formats.size()).filter(func(i: int) -> bool: return _main.start._formats[i].id == id)[0]
		rules.select(at)
		rules.item_selected.emit(at)
		await _until(func() -> bool: return _main.online.room.options.format == id, "the format " + id)
		if id == "commander":
			await _until(func() -> bool: return _main.online.room.seats.slice(2, 4).all(func(one: Dictionary) -> bool: return one.deck.cards == 100), "the bots have Commander decks")
		await _answered()
		_check(_main.start.wish.format == id and rules.is_visible_in_tree(), "the host's start screen shows the format " + id)
	await _choose_the_clock()
	_press("Rules")
	_check(not rules.is_visible_in_tree(), "the rules fold up again")
	# The news of the room may come a little after the answer.
	for id: String in ["commander", "open"]:
		await _main.online.ask({"type": "options", "options": {"format": id}})
		await _until(func() -> bool: return _main.start.wish.format == id, "the start screen follows the room to " + id)
		_check(_main.start.own_deck() == DECK, "and the deck stays")
	_check(not FileAccess.file_exists(OnlineSeat.file), "before a game, nothing is kept of the seat")
	return true


## The choice unfolds under the bot, and goes again with it.
func _choose_a_deck_for(bot: String) -> void:
	var room: OnlineRoom = _main.start._room
	var seat := room._seat_of(bot)
	room._open_bot_deck(bot)
	var plays: OptionButton = room._bot_line.get_child(0)
	plays.select(3)
	plays.item_selected.emit(3)
	var named: String = plays.get_item_metadata(3)
	await _answered()
	_check(_main.start.wish.bot_decks[seat - 1] == named and room._deck_in_words(_main.online.room.seats[seat], false) == named, "%s plays %s" % [bot, named])
	_press("Take it away")
	await _until(func() -> bool: return _main.online.room.seats[seat].kind == "free", "the bot goes")
	await _answered()
	_check(room._bot_line == null and not room._row_of.keys().any(func(key: String) -> bool: return bot in key), "and its row with it")
	_press("Add a bot")
	await _until(func() -> bool: return _main.online.room.seats[seat].kind == "bot", "another one")


## The host chooses how long everybody may think, and sees what another program chose.
func _choose_the_clock() -> void:
	var clock: OptionButton = _main.start._room.clock
	_check(clock.is_visible_in_tree() and clock.selected == 0, "there is no time limit at first")
	for which: int in [3, 0]:
		await _answered()
		clock.select(which)
		clock.item_selected.emit(which)
		await _until(func() -> bool: return OnlineGame.limit_of(_main.online.room) == OnlineRoom.CLOCKS.values()[which], "the time limit %d" % which)
		await _answered()
		_check(clock.selected == which, "the button shows the time limit %d" % which)
	await _main.online.ask({"type": "options", "options": {"clock": {"free_s": 600, "reserve_s": 77}}})
	await _until(func() -> bool: return clock.selected == 4, "a time limit of another program")
	_check(_main.start._room.rules_in_words().ends_with(", a time limit"), "which has no name: " + _main.start._room.rules_in_words())


func _free_seats() -> int:
	return _main.online.room.seats.filter(func(s: Dictionary) -> bool: return s.kind == "free").size()


## News can be here before the answer to what was pressed, and until then the buttons do nothing.
func _answered() -> void:
	await _until(func() -> bool: return not _part()._busy, "the answer")
	await process_frame


## One more bot, and then a game for so many.
func _begin(players: int) -> bool:
	await process_frame
	await _answered()
	_press("Add a bot")
	await _until(func() -> bool: return 6 - _free_seats() == players, "the last bot")
	_other.tell({"type": "ready", "ready": true})
	await _answered()
	if not await _until(func() -> bool: return _main.online.room.seats[1].ready, "the other one is ready"):
		return false
	_check(not _main.online.room.seats[0].ready, "whoever begins does not have to say that they are ready")
	var game: int = _main.online.room.game + 1
	await _answered()
	_press("Begin the game")
	if not await _until(func() -> bool: return _main.start == null and _main.game is OnlineGame and _other.update.get("game") == game, "the game"):
		return false
	_take_part()
	if _main.openings == _main.ALWAYS:
		# The game goes on meanwhile, and is shown afterwards.
		await create_timer(1.5).timeout
		_check(not _main.game._begun and not _main.hud.visible, "the opening comes first")
		_main.find_children("*", "Opening", true, false)[0].finish()
	_check(_main.view.people.size() == players and _main.hud._plates.size() == players, "%d sit at the table" % players)
	var sitting: Array = _main._played.sitting
	_check(sitting.slice(0, 2) == [1, 1 + Look.AGAIN] and range(players).all(func(i: int) -> bool: return sitting.find(sitting[i]) == i),
		"both have the character they chose, one in other colours: %s" % [sitting])
	var microphone: Microphone = _main._microphone
	if _main._settings.microphone:
		_check(microphone.is_on or microphone.problem != "", "the player wants the microphone in every game")
	else:
		_check(not microphone.is_on and microphone.problem == "", "nothing turns the microphone on by itself")
	return true


## The other one does something with every question.
func _take_part() -> void:
	await OnlineGame.prepare(_other)
	_others = OnlineGame.new(_other)
	_others.settings = {"stops": "useful", "stop_at": Stops.none(), "auto_pay": true, "delay": 0.0}
	var mine := _others
	mine.run()
	while not mine.closed and not mine.is_over():
		if mine.my_turn_to_choose():
			await _choose(mine)
		else:
			await process_frame


func _choose(game: TableGame) -> void:
	var options: Array = game.state.decision.options
	var good: Array = []
	for some: Array in [["play_land", "keep"], ["cast", "attack", "block", "auto_pay", "yes"], ["done", "pass"]]:
		if not good:
			good = options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) in some)
	await game.choose(good[0] if good else options[0])


func _play(until_when: Callable) -> void:
	var game: TableGame = _main.game
	var end := Time.get_ticks_msec() + 40000
	while not until_when.call() and not game.is_over() and not game.closed:
		if not _check(Time.get_ticks_msec() < end and game.problem == "", "the game goes on: " + game.problem):
			return
		if game.my_turn_to_choose():
			await _choose(game)
		else:
			await process_frame


## No event names these cards, so what the journal saw is kept, and `_go_and_come_back` compares it.
func _send_the_hand_back() -> void:
	var game: TableGame = _main.game
	await _until(func() -> bool: return game.my_turn_to_choose(), "the first question")
	var back: Array = game.state.decision.options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) == "mulligan")
	if _check(back.size() == 1, "the hand can be sent back"):
		await game.choose(back[0])
		_check(game.journal.seen.size() >= 7, "the journal saw the hand: %d" % game.journal.seen.size())
		# The journal counts the players, and Ann is the first.
		var draws := game.journal.lines.map(func(line: Dictionary) -> String: return line.text).filter(func(text: String) -> bool: return text.begins_with("Player 1 draws "))
		_check(draws.size() == 2 and not "Player 1 draws 7 cards" in draws, "and names it: %s" % [draws])


## The button that gives an answer for the rest of the game.
func _answer_triggers() -> void:
	var game: TableGame = _main.game
	await _play(func() -> bool: return not game.asks_again().is_empty())
	var again := game.asks_again()
	if not _check(not again.is_empty(), "a trigger asks"):
		return
	_check("may " in again.text.to_lower() or again.ways == ["pass"], "and it is known what it does: %s" % again)
	await process_frame
	_press(Answers.WORDS[again.ways[0]])
	_check(game.answers.of(again.key) == again.ways[0], "it has its answer")
	await _until(func() -> bool: return game.my_turn_to_choose() or game.is_over(), "the next question")
	await _play(func() -> bool:
		_check(game.answers.of(game.asks_again().get("key", "")) == "", "it asks no more")
		return game.table_turn > 2)


func _look_around() -> void:
	var game: TableGame = _main.game
	for c: Dictionary in game.state.view.battlefield + game.state.view.hand:
		_check(c.now.name == "" or _main._faces.definition.call(c.card).name != "", "the table knows the card %s" % c.now.name)
	_main.hud.open_journal()
	var page: JournalPage = _main.hud._menu
	var words := page._text.get_parsed_text()
	_check("Ann [b]" in words and not "a face-down card" in words, "the journal knows the cards, and a name is only a name")
	_check(game.journal.lines.any(func(line: Dictionary) -> bool: return line.at > 0), "and the time")
	page.save()
	_main.hud.close_menu()
	# The server saves the game.
	_main.remember = true
	_main._save_by_itself(true)
	_main.save_record()
	_main._write_settings()
	_main.remember = false
	_check(not DirAccess.dir_exists_absolute(Saves.folder), "the table saves nothing")
	var token: String = OnlineSeat.kept().get("token", "")
	_check(token != "" and OnlineSeat.kept().get("answers") == game.answers.all, "only the way back: %s" % [OnlineSeat.kept().keys()])
	for file in _files("user://"):
		_check(file == OnlineSeat.file or not token.to_utf8_buffer().hex_encode() in FileAccess.get_file_as_bytes(file).hex_encode(), "%s does not hold the token" % file)
	_check(_main.find_children("*", "OnlineBar", true, false).size() == 1, "there is a line to write")


## The mouth of a character moves, and their name is there.
func _speak() -> void:
	var person: TableCharacter = _main.view.people[1]
	# From above nobody can be seen.
	_main.rig.go_home(true)
	for i in 6:
		_other.tell({"type": "voice", "level": 0.9})
		await create_timer(0.1).timeout
	_check(person.spoken.length() > 0.2 and _main.hud._plates[1].speaking, "the other one speaks: %s" % person.spoken)
	_check(_main.view.people[0].spoken == Vector3.ZERO, "and nobody else")
	_other.tell({"type": "voice", "level": 0})
	await create_timer(0.8).timeout
	_check(person.spoken.length() < 0.05 and not _main.hud._plates[1].speaking, "and is silent: %s" % person.spoken)
	await _hear_from_a_bot(person)
	_other.tell({"type": "say", "text": "Hello [i]"})
	await create_timer(0.8).timeout
	_check_places(_main.hud.get_node("Root/Corner"))
	var bar: OnlineBar = _main.find_children("*", "OnlineBar", true, false)[0]
	_check(bar._chat.visible and bar._chat.text.ends_with("Player 1: Hello [i]"), "what was written: " + bar._chat.text)
	_check(bar._note.is_visible_in_tree() and bar._note.get_global_rect().encloses(bar._chat.get_global_rect()), "and that there is a dark box behind it")


## What the other one feels is there to be seen, unless they are muted.
func _feel() -> void:
	var game: OnlineGame = _main.game
	var bubbles: Dictionary = _main.hud._bubbles
	_check(game.has_emotes() and _others.has_emotes(), "the server knows emotes")
	_others.emote("wow")
	await _until(func() -> bool: return bubbles.has(1), "the other one's surprise")
	_check(_main.view.people[1].feeling == "surprised", "and the character shows it: " + _main.view.people[1].feeling)
	_main.hud.emote_wanted.emit("thanks")
	await _until(func() -> bool: return bubbles.has(0), "one's own thanks")
	game.mute(1, true)
	bubbles.erase(1)
	_others.emote("hello")
	_other.tell({"type": "say", "text": "Do you hear me?"})
	await create_timer(0.5).timeout
	_check(not bubbles.has(1) and not _main.online.chat[-1].text == "Do you hear me?", "nothing comes of somebody who is muted")
	game.mute(1, false)
	_check(game.time_limit() == {"free": 600.0, "reserve": 77.0} and absf(game.clock().reserve[0] - 77) < 0.1, "the time limit of the room: %s" % [game.clock()])


## The host's bot in a voice chat says who speaks. It comes in with the key that the table leaves for it.
func _hear_from_a_bot(person: TableCharacter) -> void:
	_check(not FileAccess.file_exists(DiscordNote.file), "nobody is shown the room before the host wants it")
	_press("Show who talks on Discord")
	await _until(func() -> bool: return DiscordNote.key_for(_main.online) != "", "the key for the bot")
	var key := DiscordNote.key_for(_main.online)
	_check(FileAccess.get_file_as_string(DiscordNote.file) == "Server: ws://127.0.0.1:%d/play\nRoom: %s\nKey: %s\n" % [_port, _main.online.room.room, key], "the bot can read which room it is")
	if OS.get_name() != "Windows":
		_check(FileAccess.get_unix_permissions(DiscordNote.file) == FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER, "and nobody else")
	await process_frame
	_press("Type /listen in Discord")
	_check(_main.find_children("*", "DiscordButton", true, false)[0].text.begins_with("Copied") and DiscordNote.key_for(_main.online) == key, "a bot elsewhere gets the same key")
	var bot := OnlineClient.new()
	root.add_child(bot)
	await bot.open("ws://127.0.0.1:%d" % _port)
	_check((await bot.ask({"type": "attach", "room": _main.online.room.room, "key": key})).type == "done", "a bot can listen")
	for i in 6:
		bot.tell({"type": "voice", "seat": 1, "level": 0.9})
		await create_timer(0.1).timeout
	_check(person.spoken.length() > 0.2 and _main.hud._plates[1].speaking, "the bot says who speaks: %s" % person.spoken)
	# Characters with bones have another mouth.
	if person._mouth:
		_check(person._mouth.scale.y > 0.2, "a mouth opens: %s" % person._mouth.scale)
	bot.close()
	bot.queue_free()
	_check(await _other.voice_key() == "", "only the host gets a key")
	await create_timer(1.5).timeout
	_check(person.spoken.length() < 0.05 and (not person._mouth or person._mouth.scale.y < 0.2), "and is silent: %s" % person.spoken)


func _go_and_come_back() -> void:
	var log: Array[String] = _main.game.log.duplicate()
	var answers: Dictionary = _main.game.answers.all.duplicate(true)
	var seen: Dictionary = _main.game.journal.seen.duplicate(true)
	var lines: Array = _main.game.journal.lines.map(func(line: Dictionary) -> String: return line.text)
	var borders: Array = _main.game.journal.times.duplicate(true)
	_main.leave()
	_check(_main.start != null and not _main.online.is_open(), "back at the start")
	_check(OnlineSeat.kept().get("with") == ["Player 1"], "who was there: %s" % [OnlineSeat.kept().get("with")])
	_press("Alone, with bots")
	DiscordNote.tidy()
	_check(FileAccess.file_exists(DiscordNote.file), "the bot still sees the room, as the seat is kept")
	_press("Back to your game with Player 1")
	if await _until(func() -> bool: return _main.game is OnlineGame and not _main.game.closed and _main.start == null, "the way back"):
		_check(_main.game.log.slice(0, log.size()) == log, "the log is there again")
		_check(answers and _main.game.answers.all == answers, "and the answers to triggers")
		_check(_main.game.journal.lines[0].at > 0, "and the journal knows when that was")
		_check(seen and _main.game.journal.seen == seen, "and which cards it saw")
		var now: Array = _main.game.journal.lines.slice(0, lines.size()).map(func(line: Dictionary) -> String: return line.text)
		var other := range(mini(lines.size(), now.size())).filter(func(i: int) -> bool: return lines[i] != now[i])
		var kept: Array = _main.game.journal.times.slice(0, borders.size())
		_check(kept == borders, "it has the times again: %s and %s" % [borders, kept])
		_check(now == lines, "so it says the same: %d and %d lines, %s" % [lines.size(), now.size(), other.slice(0, 3).map(func(i: int) -> String: return "%d: '%s', now '%s'" % [i, lines[i], now[i]])])


## Both give up, and the bots play to the end.
func _end() -> void:
	await _main.game.concede()
	_check(_main.game.state.view.players[0].lost, "Ann gave up")
	await _others.concede()
	await _until(func() -> bool: return _main.game.is_over() and _main.online.room.phase == "over", "the end", 60)
	await _show_the_last_cards()
	_check(not FileAccess.file_exists(OnlineSeat.file), "the seat is not kept any longer than the game")
	_check(not _main.online.seat_to_keep().is_empty(), "but the client still knows it")
	_others.close()
	_main.play_again()
	await create_timer(0.3).timeout
	_check(_main.start != null and not _main._microphone.is_on, "back in the room")
	_check(_main.start.mode_now() == StartScreen.Mode.ROOM and not _main.start.get_node("%Begin").visible, "where no game alone begins")
	_check_places(_main.start.get_node("%RoomFoot"))


## After the game everybody can turn up their next cards and show their hand, and the bots show theirs when asked.
func _show_the_last_cards() -> void:
	var game: OnlineGame = _main.game
	var after := func(seat: int) -> Dictionary: return game.unplayed()[seat] if game.unplayed() else {}
	await _until(func() -> bool: return not game.unplayed().is_empty(), "the cards that were never played")
	var left: int = after.call(0).left
	for i in 2:
		_main.hud.last_cards_wanted.emit("next_card", 0)
		await _until(func() -> bool: return after.call(0).get("next", []).size() == i + 1, "the next card")
	_check(after.call(0).left == left - 2 and not after.call(0).shown, "two cards were turned up: %s" % [after.call(0)])
	_check(not _others.unplayed()[0].has("next") or _others.unplayed()[0].next.is_empty(), "nobody else sees them before they are shown")
	_check(not after.call(1).has("hand"), "the other one has not shown a hand")
	_main.hud.last_cards_wanted.emit("show_hand", 0)
	await _until(func() -> bool: return _others.unplayed()[0].get("next", []).size() == 2, "the others see what is shown")
	_main.hud.last_cards_wanted.emit("show_hand", 2)
	await _until(func() -> bool: return after.call(2).shown, "a bot shows its hand")
	_others.show_hand()
	await _until(func() -> bool: return after.call(1).shown, "the other one shows a hand")


## The server does not know this token.
func _find_the_seat_taken_away() -> void:
	_main.openings = _main.NEVER
	_main.leave()
	_others.close()
	_check(not _main._microphone.is_on, "without a game the microphone is off")
	var kept := OnlineSeat.kept()
	_check(not kept.is_empty(), "the game goes on, and the seat is kept")
	FileAccess.open(OnlineSeat.file, FileAccess.WRITE).store_string(JSON.stringify(kept.merged({"token": "nonsense"}, true)))
	_press("Back to your game")
	await _until(func() -> bool: return not FileAccess.file_exists(OnlineSeat.file), "a token that fits nothing is thrown away")
	await _answered()
	_check(_said() != "" and not "nonsense" in _said(), "the player is told: " + _said())
	_check(not FileAccess.file_exists(DiscordNote.file), "the bot sees the room no longer than that")
	_press("Back to your game", 0)


func _play_alone() -> void:
	_main.start.wish.merge({"opponents": 1, "pack": 1, "deck": "", "format": "sixty_card"}, true)
	_main.start._fill()
	_press("Alone, with bots")
	_press(StartScreen.PLAY)
	_check(not _main.online.is_open(), "whoever plays alone is at no server")
	_check(_main.game != null and _main.game is not OnlineGame, "a game on this computer: " + (_main.start._problem.text if _main.start else ""))
	_check(_main._faces.definition == _main._book.definition, "with the cards of the engine here")
	await _play(func() -> bool: return _main.game.table_turn > 3)
	_check(_main.game.table_turn > 3 or _main.game.is_over(), "it goes on")


## The table starts a server by itself, and a game there goes on after the table was closed.
func _host_at_home() -> void:
	var home: HomeServer = _main.home
	# Something else has the first port.
	var other := TCPServer.new()
	other.listen(0)
	var free := TCPServer.new()
	free.listen(0)
	HomeServer.ports = [other.get_local_port(), free.get_local_port()]
	free.stop()
	_main.leave()
	_main.start.wish.merge({"pack": 0, "deck": StartScreen.OWN, "list": DECK, "format": "open"}, true)
	_main.start._fill()
	_press("With friends")
	_press("On this computer instead")
	_check(not home.is_running(), "no server runs before the player hosts a game")
	_press("Host a game")
	if not await _until(func() -> bool: return _main.start.mode_now() == StartScreen.Mode.ROOM, "a room at home: " + _said(), 40):
		return
	other.stop()
	var at := "ws://127.0.0.1:%d/play" % HomeServer.ports[1]
	_check(home.is_running() and home.has(_main.online) and _main.online.seat_to_keep().address == at, "it took the free port")
	await _until(func() -> bool: return not _main.start._room._looking, "the addresses of this computer")
	_check(_main.start._room._ways.size() == Invitation.addresses().size(), "others can reach it: " + _main.start._room._how.text)
	_check(auto_accept_quit, "the window closes while nobody else is there")
	await _other.open(at)
	await _other.join(_main.online.room.room, "Ben", "")
	await _until(func() -> bool: return home.guests == ["Ben"], "a guest")
	_check(not auto_accept_quit, "and not without a question when somebody is")
	_main._quit()
	await process_frame
	_check(_main._question.find_children("*", "Label", true, false)[1].text.begins_with("Ben is in your room."), "the host is asked")
	_press("Stay")
	await process_frame
	_check(not is_instance_valid(_main._question), "and stays")
	await _other.ask({"type": "deck", "list": DECK})
	await _other.ask({"type": "ready", "ready": true})
	await _until(func() -> bool: return _main.online.room.seats[1].ready, "Ben is ready")
	await _answered()
	_press("Begin the game")
	if not await _until(func() -> bool: return _main.game is OnlineGame and _main.start == null, "the game at home"):
		return
	_check(OnlineSeat.kept().get("home") == true, "the way back says where the server is")
	await process_frame
	_press("Show who talks on Discord")
	await _until(func() -> bool: return DiscordNote.key_for(_main.online) != "", "the key for the bot")
	_main._quit()
	await process_frame
	_check("It is kept" in _main._question.find_children("*", "Label", true, false)[1].text, "the host is asked again")
	_main._question._answer(false)
	# What happens when the table closes, or crashes.
	_main.leave()
	home.stop()
	_check(await home.ended(), "the server ends with the table")
	_check(not FileAccess.file_exists(DiscordNote.file), "and its key for the bot fits nothing any more")
	_check(auto_accept_quit and home.guests.is_empty(), "nobody plays here any more")
	_press("Back to your game with Ben")
	if not await _until(func() -> bool: return _main.game is OnlineGame and _main.start == null, "the game from the disk", 40):
		return
	_check(home.is_running() and home.has(_main.online), "the server runs again")
	await _until(func() -> bool: return _other.status == OnlineClient.Status.SEATED and home.guests == ["Ben"], "Ben comes back alone", 40)
	await _main.game.concede()
	await _until(func() -> bool: return _main.online.room.phase == "over", "the end of the game at home")
	await _other.leave()
	await _until(func() -> bool: return home.guests.is_empty(), "Ben has left")
	_main.leave()
	_press("Leave")
	await _until(func() -> bool: return not home.is_running(), "the server is told to end")
	_check(await home.ended(), "without anybody in the room, no server runs")
