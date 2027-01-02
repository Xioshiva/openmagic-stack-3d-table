extends SceneTree
## Plays through the real table and takes pictures of it:
## godot --path . --script res://test/watch.gd -- FOLDER [opponents] [pack] [choices]
## Runs in a window, because pictures need a graphics card. Stops after a minute.

var _main: Node
var _folder := ""
var _count := 0


func _init() -> void:
	create_timer(60).timeout.connect(func() -> void:
		printerr("FAILED: this takes too long")
		quit(1))
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0] if args else "user://"
	var opponents := int(args[1]) if args.size() > 1 else 1
	var pack := int(args[2]) if args.size() > 2 else 1
	var choices := int(args[3]) if args.size() > 3 else 60
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	seed(5)
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	_main.remember = false
	root.add_child(_main)
	while not _main.start:
		await process_frame
	_main._settings.delay = 0.05
	await _wait(2.5)
	await _picture("start")
	var start: StartScreen = _main.start
	start.wish.merge({"who": 0, "opponents": opponents, "pack": pack, "deck": "", "format": "sixty_card"}, true)
	start._fill()
	start._begin()
	while start._waits:
		await process_frame
	if not _main.game:
		printerr("FAILED: ", start._problem.text)
		return quit(1)
	await _wait(3)
	await _picture("first-hand")
	var game: TableGame = _main.game
	if not await _try_the_mouse(game):
		return quit(1)
	var pictures := 0
	for step in choices:
		while game.running:
			await process_frame
		if game.is_over() or not game.my_turn_to_choose():
			break
		var options: Array = game.state.decision.options
		var good := options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) in ["play_land", "keep"])
		if not good:
			good = options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) in ["cast", "attack", "block", "auto_pay"])
		if not good:
			good = options
		game.choose(good[0] if TableGame.choice_of(good[0]) != "mulligan" else good[-1])
		if game.problem:
			printerr("FAILED: ", game.problem)
			return quit(1)
		if step % 12 == 11 and pictures < 8:
			await _wait(0.9)
			await _picture("choice-%d" % (step + 1))
			pictures += 1
	await _wait(1.5)
	await _picture("last")
	_main.rig.go_above()
	await _wait(1.5)
	await _picture("above")
	# Closer to whoever sits across from us
	var chair := TableShape.of(opponents + 1).chair((opponents + 1) / 2)
	_main.rig.go(chair.origin + chair.basis.z * 0.525 + Vector3(0, 0.78, 0), chair.basis.get_euler().y, 0.24, 1.75)
	await _wait(1.5)
	await _picture("opponent")
	print("turn %d, %d pictures, %d frames per second" % [game.state.view.turn, _count, Engine.get_frames_per_second()])
	_main.leave()
	await _wait(0.5)
	print("ok")
	quit()


## Keeps the hand with a click on the button, plays a land with a click and another by dragging.
func _try_the_mouse(game: TableGame) -> bool:
	while game.running:
		await process_frame
	await _click(_main.hud._main.get_global_rect().get_center())
	for way: String in ["click", "drag"]:
		var turn: int = game.state.view.turn
		while true:
			while game.running:
				await process_frame
			if game.is_over():
				printerr("FAILED: no land to play")
				return false
			var lands: Array = game.state.decision.options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) == "play_land")
			if lands and game.state.view.turn != turn or lands and way == "click":
				var id := TableGame.object_of(lands[0])
				await _wait(1.2)
				var before: int = game.state.view.battlefield.size()
				var at: Vector2 = _main.view.hand.point_of(_main.view.cards[id])
				if way == "click":
					await _click(at)
				else:
					await _drag(at, Vector2(root.size) * Vector2(0.45, 0.55))
				if game.state.view.battlefield.size() <= before:
					printerr("FAILED: the %s did not play a land" % way)
					return false
				break
			var pass_on: Array = game.state.decision.options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) in ["pass", "done", "keep"])
			game.choose(pass_on[0] if pass_on else game.state.decision.options[0])
	return true


func _click(at: Vector2) -> void:
	await _mouse(at, "move")
	await _mouse(at, "press")
	await _mouse(at, "release")


func _drag(from: Vector2, to: Vector2) -> void:
	await _mouse(from, "move")
	await _mouse(from, "press")
	for i in 8:
		await _mouse(from.lerp(to, (i + 1) / 8.0), "drag")
	await _wait(0.4)
	await _picture("dragging")
	await _mouse(to, "release")


func _mouse(at: Vector2, what: String) -> void:
	var event: InputEventMouse
	if what in ["move", "drag"]:
		event = InputEventMouseMotion.new()
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = what == "press"
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if what in ["press", "drag"] else 0
	event.position = at
	event.global_position = at
	root.push_input(event)
	await process_frame
	await physics_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _picture(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join("%02d-%s.png" % [_count, name]))
	_count += 1
