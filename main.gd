extends Node3D
## Puts the parts together: the room, the start screen, and a game with its view.

const SETTINGS := "user://settings.cfg"
const RECORDS := "user://records"

## Off for tests, which must not touch the player's settings.
var remember := true
var looks: Array[Look] = []
var look: Look
var engine: RefCounted
var rig := CameraRig.new()
var game: TableGame
var view: TableView
var hud: Hud
var start: StartScreen

var _settings := {"stops": "useful", "auto_pay": true, "delay": 0.55, "sound": 0.7, "room": 0.5, "effects": true, "fine": true, "facing": true, "calm": true, "full": false}
var _wish := {}
var _light := WorldEnvironment.new()
var _world: Node3D
var _cast := {}  # position in look.characters(): TableCharacter
var _dice: Dice
var _sounds := Sounds.new()
var _faces: CardFaces
var _book: CardBook
var _pictures: Pictures
var _time := 0.0


func _ready() -> void:
	add_child(_light)
	add_child(rig)
	add_child(_sounds)
	_read_settings()
	_sounds.set_volumes(_settings)
	_use_screen()
	get_window().size_changed.connect(_fit_words)
	_fit_words()
	looks = FolderLook.find_all()
	looks.append(Look.new())
	if not ClassDB.class_exists("RulesEngine"):
		_notice("The rules engine is missing. Build it with\ncargo build --release --manifest-path table3d/engine/Cargo.toml\nand start again. See table3d/README.md.")
		return
	engine = ClassDB.instantiate("RulesEngine")
	var wanted := looks.map(func(l: Look) -> String: return l.name).find(_wish.get("look", ""))
	await build_room(looks[maxi(wanted, 0)])
	show_start()


# ---- The room ----

func build_room(with_look: Look) -> void:
	var words := _notice("Setting the table…")
	await get_tree().process_frame
	await get_tree().process_frame
	if _world:
		_world.queue_free()
	_cast.clear()
	look = with_look
	_wish.look = look.name
	_set_quality()
	_sounds.use(look.sounds())
	_sounds.burn(look.fires())
	_world = Node3D.new()
	add_child(_world)
	_world.add_child(look.room())
	_world.add_child(look.table())
	for i in mini(4, look.characters().size()):
		person(i)
		await get_tree().process_frame
	_dice = Dice.new()
	_dice.camera = rig.camera
	_dice.knocked.connect(func(at: Vector3, how: float) -> void: _sounds.play("dice", at, linear_to_db(how)))
	_world.add_child(_dice)
	words.queue_free()


## One of the look's characters. Models are big, so each is loaded once.
func person(at: int) -> TableCharacter:
	if not _cast.has(at):
		var one := look.character(at)
		one.set_meta("who", at)
		_cast[at] = one
		_world.add_child(one)
	return _cast[at]


## Puts these characters on the chairs and the rest beside the table, as far as there is room.
func seat_people(sitting: Array[int]) -> void:
	var layout := TableLayout.new(sitting.size(), 0)
	var free_sides: Array[float] = []
	for turn: float in TableLayout.TURNS[4]:
		if not range(sitting.size()).any(func(s: int) -> bool: return is_equal_approx(layout.turn_of(s), turn)):
			free_sides.append(turn)
	for at: int in _cast:
		var one: TableCharacter = _cast[at]
		one.visible = true
		if at in sitting:
			one.global_transform = layout.chair(sitting.find(at))
		elif free_sides:
			one.global_transform = TableLayout.side(free_sides.pop_front())
		else:
			one.visible = false


# ---- Start screen ----

func show_start() -> void:
	seat_people([0] as Array[int])
	rig.active = false
	start = StartScreen.new()
	start.engine = engine
	start.looks = looks
	start.look = look
	start.wish.merge(_wish, true)
	start.begun.connect(begin)
	start.look_chosen.connect(func(i: int) -> void:
		_wish.merge(start.wish, true)
		start.queue_free()
		start = null
		await build_room(looks[i])
		show_start())
	add_child(start)


func begin(wish: Dictionary) -> void:
	if not engine.start(wish.setup):
		start.show_problem(engine.problem)
		return
	_wish.merge(start.wish, true)
	_wish.look = look.name
	_write_settings()
	start.queue_free()
	start = null
	play(wish)


# ---- A game ----

func play(wish: Dictionary) -> void:
	var sitting: Array[int] = wish.sitting
	var people: Array[TableCharacter] = []
	for at in sitting:
		people.append(person(at))
	seat_people(sitting)
	var watchers: Array[TableCharacter] = []
	for one: TableCharacter in _cast.values():
		one.feel("", 0)
		if one.visible and one not in people:
			watchers.append(one)

	# A Callable does not keep its object alive.
	_book = CardBook.new(engine)
	_faces = CardFaces.new()
	_faces.definition = _book.definition
	_faces.back = look.card_back()
	if wish.pack.has_pictures:
		_pictures = Pictures.new()
		_pictures.printings = wish.pack.printings
		_faces.pictures = _pictures
		add_child(_pictures)
	add_child(_faces)

	game = TableGame.new(engine, wish.setup)
	game.settings = _settings
	hud = Hud.new()
	hud.faces = _faces
	hud.game_settings = _settings
	for at in sitting:
		hud.colors.append(look.characters()[at].color)
	add_child(hud)
	view = TableView.new(game, look, rig, hud, _faces, _sounds, people)
	view.watchers = watchers
	hud.player_picked.connect(view.pick_player)
	hud.attack_all.connect(game.attack_with_all)
	hud.take_back.connect(game.take_back)
	hud.skip_to.connect(game.skip_to)
	hud.settings_changed.connect(_use_settings)
	hud.save_wanted.connect(save_record)
	hud.leave_wanted.connect(leave)
	hud.concede_wanted.connect(game.concede)
	add_child(view)
	# Whoever comes last hears of the mouse first, and dice lie on top.
	_world.move_child(_dice, -1)
	move_child(_world, -1)
	rig.active = true
	rig.go_home()
	game.run()


func save_record() -> void:
	DirAccess.make_dir_recursive_absolute(RECORDS)
	var path := RECORDS.path_join("game-%d.json" % game.setup.seed)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(engine.record())
		hud.say("Saved as " + ProjectSettings.globalize_path(path))
	else:
		hud.say("Could not save the record.")


func leave() -> void:
	game.close()
	for old: Node in [view, hud, _faces, _pictures]:
		if old:
			old.queue_free()
	view = null
	hud = null
	_faces = null
	_pictures = null
	for one: TableCharacter in _cast.values():
		one.feel("", 0)
	show_start()


func _process(delta: float) -> void:
	_time += delta
	if start:
		# A slow look around while choosing. The panel covers the left side.
		var turn := sin(_time * 0.12) * 0.3
		rig.go(Vector3(-0.55, 0.72, 0).rotated(Vector3.UP, turn), turn, 0.33, 3.3)
		for at: int in _cast:
			var one: TableCharacter = _cast[at]
			if fmod(_time + at * 1.7, 5.0) < delta:
				one.looking_at = rig.camera.global_position if randf() < 0.5 else (_cast.values().pick_random() as TableCharacter).top() - Vector3(0, 0.35, 0)


# ---- Settings ----

func _read_settings() -> void:
	var file := ConfigFile.new()
	if not remember or file.load(SETTINGS) != OK:
		return
	for key: String in _settings:
		_settings[key] = file.get_value("play", key, _settings[key])
	_settings.delay = maxf(_settings.delay, 0.05)
	if file.has_section("start"):
		for key in file.get_section_keys("start"):
			_wish[key] = file.get_value("start", key)


func _set_quality() -> void:
	_light.environment = look.environment(_settings.fine)
	get_viewport().msaa_3d = Viewport.MSAA_4X if _settings.fine else Viewport.MSAA_DISABLED


## After the player changed something in the options.
func _use_settings() -> void:
	_sounds.set_volumes(_settings)
	if _light.environment.ssil_enabled != _settings.fine:
		_set_quality()
	_use_screen()
	if view:
		view.use_settings()
	_write_settings()


## A card game needs no more than 60 pictures a second, and the graphics card stays cool.
func _use_screen() -> void:
	Engine.max_fps = 60 if _settings.calm else 0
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
	file.save(SETTINGS)


func _notice(text: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	var words := Style.label(text, 22, Style.GOLD, true)
	words.theme = Style.theme()
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	words.grow_horizontal = Control.GROW_DIRECTION_BOTH
	words.grow_vertical = Control.GROW_DIRECTION_BOTH
	layer.add_child(words)
	add_child(layer)
	return layer
