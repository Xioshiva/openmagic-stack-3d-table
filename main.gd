extends Node3D
## Puts the parts together: the room, the start screen, and a game with its view.

## What players call this game. `config/name` in project.godot is an older name, because the folder with the saved games is
## called after it.
const NAME := "Tapped Out Isle"

## The screens. Give others here to change how the game looks, without a change to this script.
@export var hud_scene: PackedScene = preload("res://view/hud.tscn")
@export var start_scene: PackedScene = preload("res://view/start_screen.tscn")

## Where settings are kept. Tests change it.
var settings_file := "user://settings.cfg"
## Off for tests, which must not touch the player's settings.
var remember := true
## A file that is there while the program runs. If it is there at the start, the last run did not end by itself.
var running_file := "user://running"
var _was_cut_off := false
var _marked := false
## Whether games begin with an Opening. Tests, which do not `remember`, have no time for it.
enum {NEVER, USUALLY, ALWAYS}
var openings := USUALLY
var looks: Array[Look] = []
var look: Look
var engine: RefCounted
var game: TableGame
var view: TableView
var hud: Hud
var start: StartScreen
## The seat in a room on a server, if there is one.
var online := OnlineClient.new()
## The server for the games that the player hosts. It does not run before that.
var home := HomeServer.new()
var _question: Question
var _microphone := Microphone.new()
## A game on the server begins as soon as its cards are known.
var _joining := false

var _settings := {"stops": "useful", "stop_at": Stops.none(), "end_turn": true, "explain": true, "auto_pay": true, "order_triggers": true, "phases": true, "delay": 0.55, "master": 1.0, "sound": 0.7, "room": 0.5, "music": 0.4, "background": true, "effects": true, "reactions": true, "large_spells": true, "entrances": true, "lands_grow": true, "quality": "low", "graphics": {}, "toward_me": true, "begins_with": CameraRig.ESSENTIAL, "hand": 1.0, "calm": true, "full": false, "microphone": false}
var _wish := {}
var _world: Node3D
var _cast := {}  # position in look.characters(): TableCharacter
## Round pictures of them, in the same order.
var _portraits: Array[Texture2D] = []
var _table: Node3D
var _board: Board  # the same, or null if the look has a table of its own kind
## The view that the scenery is there for, or HOME for all views that are not from above.
var _scenery := CameraRig.HOME
var _shape: TableShape
var _curtain := Curtain.new()
var _dice: Dice
var _shortcuts: Shortcuts
## What the characters look at while no game runs.
var _idle: Attention
## The faces of all cards of `_pack`.
var _faces: CardFaces
var _pack: CardPack3D
var _book: CardBook
var _symbols: ManaSymbols
## What StartScreen said when this game began.
var _played := {}
var _saved_turn := -1
var _time := 0.0
var _chosen: Array[int] = []

@onready var rig: CameraRig = $CameraRig
@onready var _light: WorldEnvironment = $Light
@onready var _sounds: Sounds = $Sounds


func _ready() -> void:
	get_window().title = NAME
	Style.theme()  # with the signs for mana
	rig.view_changed.connect(func(_view: String) -> void: _show_scenery())
	rig.not_turned.connect(func() -> void: hud.say("This view does not turn. Key %s goes to your seat, and there it does." % OptionList.name_of("view_home")))
	add_child(Polish.new())
	add_child(_curtain)
	_curtain.close("Setting the table…")
	if "--check" in OS.get_cmdline_user_args():
		remember = false
		Pictures.allowed = false
	if Pictures.allowed:
		_symbols = ManaSymbols.new()
		_symbols.came.connect(_use_symbols)
		add_child(_symbols)
	_read_settings()
	_mark_running()
	_sounds.set_volumes(_settings)
	_use_screen()
	get_window().size_changed.connect(_fit_words)
	_fit_words()
	looks = FolderLook.find_all()
	looks.append(Look.new())
	if not ClassDB.class_exists("RulesEngine"):
		_curtain.visible = false
		_notice("The rules engine is missing. Build it with\ncargo build --release --manifest-path engine/Cargo.toml\nand start again. See README.md.")
		if "--check" in OS.get_cmdline_user_args():
			print("check: failed. The rules engine is missing.")
			get_tree().quit(1)
		return
	engine = ClassDB.instantiate("RulesEngine")
	Keywords.learn(engine)
	online.program = "3D table"
	online.updated.connect(_on_online_update)
	OnlineSeat.follow(online)
	DiscordNote.follow(online)
	if remember:
		DiscordNote.tidy()
	home.follow(online)
	add_child(home)
	add_child(online)
	_microphone.client = online
	add_child(_microphone)
	var wanted := looks.map(func(l: Look) -> String: return l.name).find(_wish.get("look", ""))
	await build_room(looks[maxi(wanted, 0)])
	show_start()
	if _was_cut_off:
		start.show_problem("The table did not close properly the last time. In case your graphics card had too much to do, graphics are now on Low. You can change that in the options.")
	_curtain.open()
	if "--check" in OS.get_cmdline_user_args():
		_check_itself()


## Lets bots play one quick game and ends the program: `TappedOutIsle -- --check`. A finished build
## has no other way to show that everything is in it.
func _check_itself() -> void:
	_settings.delay = 0.0
	start.wish.merge({"watch": true, "opponents": 1, "format": "sixty_card", "bot_decks": [], "deck": "", "bot": ""}, true)
	start._fill()
	start._begin()
	while game and not game.is_over() and not game.problem:
		await get_tree().process_frame
	var heard := Sounds.files().size()
	var fine := game != null and game.is_over() and heard > 0
	var server := await _check_server() if fine and HomeServer.program() else ""
	fine = fine and server in ["", "it works"]
	print("check: ", "ok, %d turns, %d sounds%s" % [game.state.view.turn, heard, ", and a server that starts, makes a room and ends" if server else ""] if fine else
		"failed. " + (server if server else game.problem if game else start._problem.text))
	get_tree().quit(0 if fine else 1)


## Hosts a room that nobody else can reach, and leaves it again. Returns "it works", or why it does not.
func _check_server() -> String:
	var free := TCPServer.new()
	free.listen(0, "127.0.0.1")
	HomeServer.ports = [free.get_local_port()]
	free.stop()
	HomeServer.rooms = "user://rooms-of-the-check"
	home.listens = "127.0.0.1"
	var answer := await home.start()
	if answer.type != "error":
		answer = await online.open(answer.address)
	if answer.type != "error":
		answer = await online.create("Check", {"format": "sixty_card", "seats": 2})
	if answer.type == "error":
		return answer.message
	# Nobody else is there, so the server ends, too.
	await online.leave()
	if home.is_running() or not await home.ended():
		return "The server does not end."
	# It leaves only empty folders.
	for inner in DirAccess.get_directories_at(HomeServer.rooms):
		DirAccess.remove_absolute(HomeServer.rooms.path_join(inner))
	DirAccess.remove_absolute(HomeServer.rooms)
	return "it works"


# ---- The room ----

func build_room(with_look: Look) -> void:
	if not _curtain.visible:
		_curtain.close("Setting the table…")
	await get_tree().process_frame
	await get_tree().process_frame
	if _world:
		_world.queue_free()
	_table = null
	_shape = null
	_cast.clear()
	_portraits.clear()
	_chosen = []
	if _faces and look != with_look:
		_faces.queue_free()
		_faces = null
	look = with_look
	_wish.look = look.name
	_set_quality()
	_sounds.use(look.sounds())
	_sounds.burn(look.fires())
	_world = Node3D.new()
	add_child(_world)
	_world.add_child(look.room())
	_curtain.show_done(0.25)
	await get_tree().process_frame
	set_table(_wish.get("opponents", 1) + 1)
	var many := mini(4, look.characters().size())
	for i in many:
		_curtain.show_done(lerpf(0.4, 1.0, float(i) / many))
		await get_tree().process_frame
		var one := person(i)
		one.global_transform = TableShape.of(4).chair(i)
		_portraits.append(look.portrait(i))
	_curtain.show_done(1)
	_dice = Dice.new()
	_dice.camera = rig.camera
	_dice.knocked.connect(func(at: Vector3, how: float) -> void: _sounds.play("dice", at, linear_to_db(how)))
	_dice.knocked.connect(func(at: Vector3, how: float) -> void:
		if how > 0.4: _all_look(at, 0.8))
	_world.add_child(_dice)


## The views from above have tables of their own, without the room and without anybody around them, see WideTable. What is not to be seen does not move then, and the mouse does not find it.
func _show_scenery() -> void:
	var now := rig.view if CameraRig.looks_down(rig.view) else CameraRig.HOME
	if _scenery == now or not _world:
		return
	_scenery = now
	LastPicture.fade(get_viewport(), self)
	var from_above := now != CameraRig.HOME
	_world.visible = not from_above
	_world.process_mode = Node.PROCESS_MODE_DISABLED if from_above else Node.PROCESS_MODE_INHERIT
	# These do not hide with the room that they belong to.
	for layer: CanvasLayer in _world.find_children("*", "CanvasLayer", true, false):
		layer.visible = not from_above
	_set_quality()


## Every number of players has a table of its own.
func set_table(players: int) -> void:
	rig.shape = TableShape.of(players)
	if _table and _shape == rig.shape:
		return
	_shape = rig.shape
	if _table:
		_table.queue_free()
	_table = look.table(players)
	_table.sounded.connect(_sounds.play)
	_table.poked.connect(_all_look.bind(1.3))
	_world.add_child(_table)
	# After the room, and before everything else. Whoever comes last hears of the mouse first.
	_world.move_child(_table, 1)
	_board = _table as Board


## One of the look's characters, see Look.about. Models are big, so each is loaded once.
func person(at: int) -> TableCharacter:
	if not _cast.has(at):
		var one := look.character(at)
		one.set_meta("who", at)
		# Until `seat_people` gives them a chair, they would stand in the middle of the table.
		one.visible = false
		_cast[at] = one
		_world.add_child(one)
	return _cast[at]


## Puts these characters on these chairs. Nobody else is there.
func seat_people(sitting: Array[int], chairs: Array[Transform3D]) -> void:
	for at in sitting:
		person(at).global_transform = chairs[sitting.find(at)]
	for at: int in _cast:
		_cast[at].visible = at in sitting


## Something happens at this point.
func _all_look(at: Vector3, seconds: float) -> void:
	var eyes := view.attention if view else _idle
	if is_instance_valid(eyes):
		eyes.notice(Attention.point(at), 0.05, seconds, [], 0.85)


# ---- Start screen ----

func show_start() -> void:
	rig.active = false
	start = start_scene.instantiate()
	start.engine = engine
	start.online = online
	start.home = home
	start.looks = looks
	start.look = look
	start.portraits = _portraits
	start.faces_of = faces_of
	start.options = _settings
	start.wish.merge(_wish, true)
	start.begun.connect(begin)
	start.resumed.connect(resume)
	start.options_changed.connect(_use_settings)
	start.quit_wanted.connect(_quit)
	start.changed.connect(_show_choice)
	start.people_changed.connect(_show_choice)
	start.look_chosen.connect(func(i: int) -> void:
		_wish.merge(start.wish, true)
		start.queue_free()
		start = null
		await build_room(looks[i])
		show_start()
		_curtain.open())
	add_child(start)
	_show_choice()
	_join_game()


## The table for so many players, and everybody at it. The chair at the camera stays empty, as it would hide the table.
## So whoever the player is sits beside the one across from it.
func _show_choice() -> void:
	var sitting := start.sitting_now()
	# Somebody who waits for friends is at a table for two.
	var shape := TableShape.of(maxi(sitting.size(), 2))
	if shape != _shape and not _curtain.visible:
		_curtain.hold()
		_curtain.open(0.8)
	set_table(shape.players)
	_dice.put_away(shape)
	if _board:
		_board.around.show_cards(true)
	var chairs: Array[Transform3D] = []
	var across := 1
	for place in shape.players:
		chairs.append(shape.chair(place))
		if cos(shape.turns[place]) < cos(shape.turns[across]) + 0.001:
			across = place
	chairs[0] = chairs[across].translated_local(Vector3(shape.beside_you, 0, 0))
	chairs[across] = chairs[across].translated_local(Vector3(-shape.beside_you, 0, 0))
	seat_people(sitting, chairs)
	for at in sitting:
		# In the beginning, only the player's own character greets.
		if at not in _chosen and (_chosen or at == sitting[0]):
			person(at).feel("happy", 1.4)
	_chosen = sitting
	if is_instance_valid(_idle):
		_idle.queue_free()
	var everybody: Array[TableCharacter] = []
	everybody.assign(sitting.map(person))
	start.name_people(everybody)
	_idle = Attention.new(everybody, rig)
	_idle.moving = [_dice.held_at]
	start.add_child(_idle)


## The faces for the cards of this pack, which the engine now uses.
func faces_of(pack: CardPack3D) -> CardFaces:
	if _pack != null and _pack.name == pack.name and _faces:
		_faces.definition = _book.definition
		return _faces
	if _faces:
		_faces.queue_free()
	_pack = pack
	pack.load_into(engine)
	# A Callable does not keep its object alive.
	_book = CardBook.new(engine)
	_faces = CardFaces.new()
	_faces.definition = _book.definition
	_faces.called = _book.called
	_faces.back = look.card_back()
	if pack.has_pictures and Pictures.allowed:
		_faces.pictures = Pictures.new()
		_faces.pictures.printings = pack.printings
		_faces.add_child(_faces.pictures)
	add_child(_faces)
	_use_symbols()
	return _faces


## Real cards have the official signs for mana, as soon as they are here. The made-up ones have our own.
func _use_symbols() -> void:
	Signs.use(ManaSymbols.files() if _pack and _pack.has_pictures and Pictures.allowed else {})


func _has_opening() -> bool:
	return _board != null and (openings == ALWAYS or openings == USUALLY and remember)


func begin(wish: Dictionary) -> void:
	_keep_picture()
	engine.chosen_bot = start.wish.bot
	if not engine.start(wish.setup):
		_curtain.visible = false
		start.show_problem(engine.problem)
		return
	# Whoever plays alone waits for no answer of a server any more.
	online.close()
	_close_start()
	play(wish)


## Goes on with a game from the disk.
func resume(saved: Dictionary) -> void:
	var packs := CardPack3D.all().filter(func(p: CardPack3D) -> bool: return p.name == saved.pack)
	if packs.is_empty():
		start.show_problem("The cards of this game are not here any more.")
		return
	_keep_picture()
	faces_of(packs[0])
	engine.chosen_bot = start.wish.bot
	if not engine.start_from_record(saved.record):
		_curtain.visible = false
		start.show_problem(Saves.why_not(engine.problem))
		return
	Saves.count_anew(saved, CardBook.new(engine))
	saved.pack = packs[0]
	online.close()
	_close_start()
	play(saved, true)


# ---- A game on a server ----

func _on_online_update(update: Dictionary) -> void:
	_join_game()
	if hud and game is OnlineGame and update.went_back:
		hud.say("The server stopped and lost the last moments. The game goes on from before them.")


## Shows the game in the room, when it begins or when the player comes back to it.
func _join_game() -> void:
	if not start or _joining or online.status != OnlineClient.Status.SEATED or online.room.get("phase") != "playing" or not online.update:
		return
	if online.update.names.size() > TableShape.MOST:
		start.show_problem("This table has room for %d, but %d play in this room." % [TableShape.MOST, online.update.names.size()])
		online.close()
		return
	_joining = true
	await OnlineGame.prepare(online)
	_joining = false
	if not start or online.status != OnlineClient.Status.SEATED:
		return
	var packs := CardPack3D.all()
	_keep_picture()
	_close_start()
	play({"online": true, "pack": packs[CardPack3D.of_server(online.welcome)], "sitting": _sitting_online()},
		online.update.view.turn > 0)


## Which character sits where, the same at everybody's table: the one that each player chose, if this look has it, and
## whoever is free for the others. `play` gives those who are there twice other colours.
func _sitting_online() -> Array[int]:
	var known := look.characters().map(func(one: Dictionary) -> String: return one.id)
	var out: Array[int] = []
	for seat: int in online.update.names.size():
		out.append(known.find(online.room.seats[seat].get("figure", "")) if seat < online.room.seats.size() else -1)
	for seat in out.size():
		if out[seat] < 0:
			var others := range(known.size()).filter(func(i: int) -> bool: return i not in out)
			out[seat] = others[0] if others else seat % known.size()
	return out


## What else a game with other people has: voices that move mouths, and a line to write to each other.
func _add_others(people: Array[TableCharacter]) -> void:
	var shared := game as OnlineGame
	var voices := Voices.new()
	voices.people = people
	voices.follow(online, _microphone)
	voices.speaking_changed.connect(hud.show_speaking)
	view.add_child(voices)
	hud.note_about = shared.note_about
	hud.get_node("Root/Corner").add_child(OnlineBar.new(shared, _microphone))
	if _settings.microphone:
		_microphone.turn_on()


## The server has the game. Here is only the way back to it, and what the server does not know.
func _keep_seat(now: bool) -> void:
	if game.is_over():
		OnlineSeat.forget(online)
	elif online.room.get("phase") == "playing" and (now or game.state.view.turn != _saved_turn):
		_saved_turn = game.state.view.turn
		OnlineSeat.keep(online, (game as OnlineGame).to_keep())


func _close_start() -> void:
	_wish.merge(start.wish, true)
	_wish.look = look.name
	_write_settings()
	start.queue_free()
	start = null


## The next picture comes out from under this one.
func _keep_picture() -> void:
	if _has_opening():
		_curtain.hold()


# ---- A game ----

## Starts what the engine has ready. `short` leaves out of the opening who the players are.
func play(wish: Dictionary, short := false) -> void:
	var sitting: Array[int] = wish.sitting
	var people: Array[TableCharacter] = []
	for i in sitting.size():
		# A saved game may come from a look with more characters.
		sitting[i] -= sitting[i] % Look.AGAIN - sitting[i] % Look.AGAIN % look.characters().size()
		while sitting.find(sitting[i]) < i:
			sitting[i] += Look.AGAIN
		people.append(person(sitting[i]))
		people[i].feel("", 0)
	var shape := TableShape.of(people.size())
	set_table(people.size())
	var chairs: Array[Transform3D] = []
	chairs.assign(range(people.size()).map(shape.chair))
	seat_people(sitting, chairs)

	faces_of(wish.pack)
	if _symbols and _pack.has_pictures:
		_symbols.want()
	if _faces.pictures and wish.has("setup"):
		_faces.pictures.expect(_book.all_in(wish.setup.seats.map(func(one: Dictionary) -> Dictionary: return one.deck)))
	_played = wish
	_saved_turn = -1
	if wish.has("online"):
		# The server may count its cards in another way than the engine here.
		_faces.definition = online.cards.definition
		# With what the server does not know, if we come back to this game.
		game = OnlineGame.new(online, OnlineSeat.kept())
	else:
		game = TableGame.new(engine, wish.setup, wish.get("times"), wish.get("seen"))
	game.settings = _settings
	game.answers.read(wish.get("answers"))
	game.highlights.read(wish.get("biggest"))
	game.changed.connect(func(_events: Array) -> void: _save_by_itself())
	hud = hud_scene.instantiate()
	hud.faces = _faces
	hud.game_settings = _settings
	if wish.get("guide"):
		hud.guide = Guide.new()
	for at in sitting:
		hud.colors.append(look.about(at).color)
		hud.portraits.append(_portraits[at] if at < _portraits.size() else look.portrait(at))
	add_child(hud)
	hud.offer_stops(game)
	rig.usual = _settings.begins_with
	view = TableView.new(game, look, rig, hud, _faces, _sounds, people)
	hud.player_picked.connect(view.pick_player)
	hud.target_picked.connect(view.fight_against)
	hud.rest_picked.connect(func() -> void: view.plan_anew(game.fight.pick_rest))
	hud.picked_put_back.connect(func() -> void: view.plan_anew(game.fight.put_back))
	hud.plan_cleared.connect(func() -> void: view.plan_anew(game.fight.clear))
	hud.plan_undone.connect(func() -> void: view.plan_anew(game.fight.undo))
	hud.all_sent.connect(func(target: Dictionary) -> void: view.plan_anew(game.fight.send_rest.bind(target)))
	hud.fight_confirmed.connect(game.confirm_fight)
	hud.order_confirmed.connect(game.confirm_order)
	hud.keep_wanted.connect(func() -> void: view.plan_anew(game.mulligan.keep))
	hud.mulligan_wanted_again.connect(func() -> void: view.plan_anew(game.mulligan.go_back))
	hud.mulligan_ended.connect(game.end_mulligan)
	hud.take_back.connect(game.take_back)
	hud.always.connect(game.always)
	hud.all_resolve.connect(game.resolve_all)
	hud.skip_to.connect(game.skip_to)
	hud.settings_changed.connect(_use_settings)
	hud.save_wanted.connect(save_record)
	hud.leave_wanted.connect(leave)
	hud.concede_wanted.connect(game.concede)
	hud.again_wanted.connect(play_again)
	add_child(view)
	_shortcuts = Shortcuts.new(view)
	_shortcuts.changed.connect(_use_settings)
	view.add_child(_shortcuts)
	view.add_child(FloatingMana.new(view))
	if game is OnlineGame:
		_add_others(people)
	if _board:
		_board.around.show_cards(false)
	view.attention.moving = [_dice.held_at]
	_dice.put_away(shape)
	# Whoever comes last hears of the mouse first, and dice lie on top.
	_world.move_child(_dice, -1)
	move_child(_world, -1)
	if _has_opening():
		# It shows the island, also if the last game ended with the view from above.
		rig.view = ""
		var opening := Opening.new(view, rig, _board, _light.environment, _sounds, short)
		opening.deep = look.deep()
		opening.done.connect(_run)
		add_child(opening)
		_curtain.open()
		_dice.visible = false
		return
	rig.active = true
	rig.go_usual()
	_sounds.play("shuffle", view.pile_place(game.seat, "library").origin)
	game.run()


func _run() -> void:
	_dice.visible = true
	game.run()


## "Turn 7 against Otter and Fox", for the list of saved games.
func _about_game() -> String:
	var names: Array = game.state.names.duplicate()
	names.remove_at(game.seat)
	return "Turn %d against %s" % [game.table_turn, " and ".join(PackedStringArray(names))]


func save_record() -> void:
	if game is OnlineGame:
		hud.say("The server keeps this game. You can leave and come back to it.")
		return
	var name := Time.get_datetime_string_from_system().replace(":", "-")
	hud.say("Saved. The start screen opens it again." if Saves.write(name, _played, engine.record(), _about_game(), game.journal.times, game.answers.all, game.journal.seen, game.highlights.biggest) else "The game could not be saved.")


## Keeps the last game on the disk, once a turn, for when the program or the computer stops.
func _save_by_itself(now := false) -> void:
	if game is OnlineGame:
		_keep_seat(now)
		return
	if not remember or not game or game.state.view.turn == 0:
		return
	if game.is_over():
		if _saved_turn != 0:
			Saves.remove(Saves.LAST)
		_saved_turn = 0
	elif now or game.state.view.turn != _saved_turn:
		_saved_turn = game.state.view.turn
		var save := Saves.write if now else Saves.write_aside
		save.call(Saves.LAST, _played, engine.record(), _about_game(), game.journal.times, game.answers.all, game.journal.seen, game.highlights.biggest)


func _notification(what: int) -> void:
	if remember and what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		Quality.be_away(what == NOTIFICATION_APPLICATION_FOCUS_OUT)
		_sounds.set_volumes(_settings, what == NOTIFICATION_APPLICATION_FOCUS_OUT)
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if game and not game.closed:
			_save_by_itself(true)
		_quit()


## Others may play on this computer. Whoever closes the window once more while the question is there means it.
func _quit() -> void:
	if not home.guests or is_instance_valid(_question):
		get_tree().quit()
		return
	var who := StartScreen.and_names(home.guests)
	var one := home.guests.size() == 1
	_question = Question.new("Close the table?", "%s %s on your computer. When you close the table, the game stops for everybody. It is kept: open the table again, and click \"Back to your game\"." % [who, "plays" if one else "play"] if online.room.get("phase") == "playing" else
		"%s %s in your room. When you close the table, the room is gone, and your friends need a new invitation." % [who, "is" if one else "are"], "Stay", "Close the table")
	_question.answered.connect(func(yes: bool) -> void:
		if yes: get_tree().quit())
	add_child(_question)


## The same players and decks, with other luck.
func play_again() -> void:
	if game is OnlineGame:
		# In the same room, once everybody is ready again.
		leave()
		return
	_keep_picture()
	# Not again for whoever wanted no more hints.
	_played.guide = hud.guide != null
	_put_away()
	_played.setup.seed = randi()
	_played.erase("times")
	# Answers to triggers are for one game. A game from the disk brought its own.
	_played.erase("answers")
	_played.erase("seen")
	_played.erase("biggest")
	if engine.start(_played.setup):
		play(_played, true)
	else:
		show_start()
		_curtain.open()


func leave() -> void:
	_save_by_itself(true)
	if game is OnlineGame and not game.is_over():
		# The seat stays ours, and the start screen has the way back.
		online.close()
	_keep_picture()
	_put_away()
	show_start()
	_curtain.open()


func _put_away() -> void:
	game.close()
	engine.end_programs()
	# Whoever wants it in the next game says so there.
	_microphone.turn_off()
	for old: Node in [view, hud]:
		old.queue_free()
	view = null
	hud = null
	for one: TableCharacter in _cast.values():
		one.go_free()


func _process(delta: float) -> void:
	_time += delta
	if start:
		# A slow look around while choosing. The panel covers the left side. A window that is not very wide shows less
		# at the sides, so the camera sees a wider angle and turns less, and nobody at the table is cut off.
		var narrow := 1 - smoothstep(CameraRig.WIDE, 2.3, get_viewport().get_visible_rect().size.aspect())
		var wide := rig.shape.distance - TableShape.of(2).distance
		var turn := sin(_time * 0.12) * lerpf(0.3, 0.15, narrow)
		rig.go(Vector3(-0.55, 0.72, 0).rotated(Vector3.UP, turn), turn, 0.33, 3.3, false, CameraRig.FOV + 5.5 * narrow + 7 * wide)


# ---- Settings ----

func _read_settings() -> void:
	var file := ConfigFile.new()
	if not remember or file.load(settings_file) != OK:
		return
	for key: String in _settings:
		_settings[key] = file.get_value("play", key, _settings[key])
	_settings.delay = maxf(_settings.delay, 0.05)
	_settings.stop_at = Stops.known(_settings.stop_at)
	# What it was called before there were three levels.
	if not file.get_value("play", "fine", true) and not file.has_section_key("play", "quality"):
		_settings.quality = "low"
	if file.has_section("start"):
		for key in file.get_section_keys("start"):
			_wish[key] = file.get_value("start", key)


## After a crash of the program or the computer, the game begins with the lightest graphics.
func _mark_running() -> void:
	if not remember:
		return
	_was_cut_off = FileAccess.file_exists(running_file)
	if _was_cut_off:
		_settings.quality = Quality.LEVELS[0]
		_write_settings()
	var file := FileAccess.open(running_file, FileAccess.WRITE)
	if file:
		file.store_string("The table is running, or it did not close properly.")
		_marked = true


func _exit_tree() -> void:
	Saves.finish()
	if remember:
		DiscordNote.tidy()
	if _marked:
		DirAccess.remove_absolute(running_file)


func _set_quality() -> void:
	Quality.readable = _scenery != CameraRig.HOME
	var air := WideTable.light(look) if Quality.readable else look.environment()
	Quality.use(_steps(), air, _light, get_viewport())


func _steps() -> Dictionary:
	return Quality.steps(_settings.quality, _settings.graphics)


## After the player changed something in the options.
func _use_settings() -> void:
	_sounds.set_volumes(_settings)
	if Quality.now != _steps():
		_set_quality()
	_use_screen()
	if view:
		view.use_settings()
		_shortcuts.use_settings()
	_write_settings()


func _use_screen() -> void:
	if remember and _is_full() != _settings.full:
		get_window().mode = Window.MODE_FULLSCREEN if _settings.full else Window.MODE_MAXIMIZED


func _is_full() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]


## Words and buttons shrink with the window, but not until nobody can read them.
func _fit_words() -> void:
	const SMALLEST := 0.8
	var window := get_window()
	var shrunk := minf(window.size.x / 1600.0, window.size.y / 900.0)
	var factor := maxf(1.0, SMALLEST / maxf(shrunk, 0.1))
	if not is_equal_approx(window.content_scale_factor, factor):
		window.content_scale_factor = factor


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("full_screen"):
		_settings.full = not _is_full()
		_use_settings()
		get_viewport().set_input_as_handled()


func _write_settings() -> void:
	if not remember:
		return
	var file := ConfigFile.new()
	for key: String in _settings:
		file.set_value("play", key, _settings[key])
	for key: String in _wish:
		file.set_value("start", key, _wish[key])
	file.save(settings_file)


func _notice(text: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	var words := Style.label(text, 22, Style.GOLD, true)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	words.grow_horizontal = Control.GROW_DIRECTION_BOTH
	words.grow_vertical = Control.GROW_DIRECTION_BOTH
	layer.add_child(words)
	add_child(layer)
	return layer
