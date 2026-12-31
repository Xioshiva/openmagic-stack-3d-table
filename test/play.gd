extends SceneTree
## Plays whole games through TableGame, without a picture:
## godot --headless --path table3d --script res://test/play.gd

var _asked := 0
var _attacks := 0
var _failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	if not ClassDB.class_exists("RulesEngine"):
		_check(false, "the rules engine is missing, build it first")
		return _end()
	var engine: RefCounted = ClassDB.instantiate("RulesEngine")
	for pack in CardPack3D.all():
		pack.load_into(engine)
		var decks: Array = pack.decks.values().map(func(list: String) -> Dictionary: return engine.parse_deck(list))
		for i in decks.size():
			_check(engine.check_deck("sixty_card", decks[i]).is_empty(), "%s: %s" % [pack.name, pack.decks.keys()[i]])
		var bots := func(count: int) -> Array:
			return range(count).map(func(n: int) -> Dictionary: return {"name": "Bot %d" % (n + 1), "deck": decks[(n + 1) % decks.size()], "bot": "rules"})
		for stops: String in ["useful", "always"]:
			for i in decks.size():
				var seats: Array = [{"name": "Ann", "deck": decks[i]}] + bots.call(1)
				await _play(engine, {"format": "sixty_card", "seed": 7 + i, "seats": seats}, {"stops": stops, "auto_pay": i % 2 == 0, "delay": 0.0})
		await _play(engine, {"format": "open", "seed": 3, "seats": [{"name": "Ann", "deck": decks[0]}] + bots.call(3)}, {"stops": "useful", "auto_pay": true, "delay": 0.0})
	_check(_attacks > 5, "too few attacks")
	_end()


func _play(engine: RefCounted, setup: Dictionary, settings: Dictionary) -> void:
	if not engine.start(setup):
		return _check(false, engine.problem)
	var game := TableGame.new(engine, setup)
	game.settings = settings
	await game.run()
	var step := 0
	while not game.is_over() and not game.state.view.players[0].lost and not _failed:
		_check(step < 20000, "the game does not end")
		_check(game.my_turn_to_choose(), "nobody has to choose")
		if _failed:
			break
		var options: Array = game.state.decision.options
		for o: Dictionary in options:
			_check(Wording.button(game, o) != "", "an option without words")
		_check(Wording.question(game) != "", "a decision without a question")
		if game.state.can_take_back and step % 5 == 0:
			await game.take_back()
		elif game.attacks() and step % 3:
			_attacks += 1
			await game.attack_with_all()
		elif step % 97 == 96:
			await game.skip_to("" if step % 2 else TableGame.STEPS[step % TableGame.STEPS.size()])
		else:
			var lands := options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) == "play_land")
			await game.choose(lands[0] if lands else options[(step * 7) % options.size()])
		_check(game.problem == "", game.problem)
		step += 1
		_asked += 1
	var log := "\n".join(PackedStringArray(game.log))
	_check("Ann" in log and "Player 1" not in log, "names are missing in the log")


func _check(good: bool, what: String) -> void:
	if not good:
		_failed = true
		printerr("FAILED: ", what)


func _end() -> void:
	print("failed" if _failed else "ok: %d choices" % _asked)
	quit(1 if _failed else 0)
