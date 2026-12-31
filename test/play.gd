extends SceneTree
## Plays whole games through TableGame, without a picture:
## godot --headless --path . --script res://test/play.gd

var _asked := 0
var _attacks := 0
var _fights := 0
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
		await _test_stops(engine, {"format": "sixty_card", "seed": 5, "seats": [{"name": "Ann", "deck": decks[0]}] + bots.call(1)})
	_check(_attacks > 5, "too few attacks")
	_check(_fights > 5, "too few chosen creatures: %d" % _fights)
	_end()


## In whole games where Ann does nothing, so that all questions come from her settings.
func _test_stops(engine: RefCounted, setup: Dictionary) -> void:
	var all := {"mine": ["upkeep", "end_combat", "end"], "theirs": ["upkeep", "begin_combat", "end"]}
	for skipping: bool in [false, true]:
		var turns := await _watch(engine, setup, all, false, skipping)
		_check(turns.size() > 3, "too few turns with stops: %d" % turns.size())
		for turn: Dictionary in turns:
			for step: String in all[turn.whose]:
				_check(turn.steps.has(step), "no question at the stop %s, %s" % [step, turn])
	for turn: Dictionary in await _watch(engine, setup, Stops.none(), false, true):
		_check(not turn.steps.has("upkeep") and not turn.steps.has("begin_combat"), "a question where no stop is: %s" % turn)
	for turn: Dictionary in await _watch(engine, setup, Stops.none(), true, true):
		for step: String in ["upkeep", "precombat_main", "begin_combat", "end_combat", "postcombat_main", "end"]:
			_check(turn.steps.has(step), "full control does not ask at %s, %s" % [step, turn])


## Which steps Ann was asked in, for each turn that was over before the game was: [{whose, steps}].
func _watch(engine: RefCounted, setup: Dictionary, stop_at: Dictionary, full: bool, skipping: bool) -> Array:
	var out := []
	if not engine.start(setup):
		_check(false, engine.problem)
		return out
	var game := TableGame.new(engine, setup)
	game.settings = {"stops": "useful", "stop_at": stop_at.duplicate(true), "auto_pay": true, "delay": 0.0}
	game.full_control = full
	await game.run()
	var turn := 0
	var step := 0
	while not game.is_over() and game.my_turn_to_choose() and step < 3000 and not _failed:
		var view: Dictionary = game.state.view
		if view.turn > turn:
			for i in view.turn - turn:
				out.append({"whose": "mine" if view.active == 0 else "theirs", "steps": {}})
			turn = view.turn
		if turn > 0:
			out[-1].steps[view.step] = true
		if skipping and TableGame.kind_of(game.state.decision) == "priority":
			await game.skip_to()
			if full:
				await _pass(game)
		else:
			await _pass(game)
		_check(game.problem == "", game.problem)
		step += 1
		_asked += 1
	out.pop_back()
	return out


func _pass(game: TableGame) -> void:
	var options: Array = game.state.decision.options
	for name: String in ["pass", "done", "keep"]:
		for o: Dictionary in options:
			if TableGame.choice_of(o) == name:
				await game.choose(o)
				return
	await game.choose(options[0])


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
		var fighters := Wording.fighters(game.state.view, 0)
		if fighters and TableGame.kind_of(game.state.decision) in ["declare_attackers", "declare_blockers"]:
			_fights += 1
			var revision: int = game.state.revision
			await game.skip_to()
			_check(game.state.revision == revision and Wording.fighters(game.state.view, 0) == fighters, "going on forgets who fights")
		if game.state.can_take_back and step % 5 == 0:
			await game.take_back()
		elif TableGame.kind_of(game.state.decision) in ["declare_attackers", "declare_blockers"] and step % 2:
			# One creature after the other
			await game.choose(options.filter(func(o: Dictionary) -> bool: return options.size() == 1 or TableGame.choice_of(o) != "done")[0])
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
