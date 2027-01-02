extends SceneTree
## Plays whole games through TableGame, without a picture:
## godot --headless --path . --script res://test/play.gd

var _asked := 0
var _attacks := 0
var _blocks := 0
var _ended := 0
var _failed := false
var _errors := preload("res://test/script_errors.gd").watch()


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	if not ClassDB.class_exists("RulesEngine"):
		_check(false, "the rules engine is missing, build it first")
		return _end()
	var engine: RefCounted = ClassDB.instantiate("RulesEngine")
	for pack in CardPack3D.all():
		pack.load_into(engine)
		var ready := {}
		for format: Dictionary in engine.formats():
			var lists: Dictionary = pack.decks_for(format, engine)
			ready[format.id] = lists.values().map(func(list: String) -> Dictionary: return engine.parse_deck(list))
			_check(ready[format.id].size() >= 3, "%s: decks for %s" % [pack.name, format.name])
			for i in lists.size():
				_check(engine.check_deck(format.id, ready[format.id][i]).is_empty(), "%s: %s" % [pack.name, lists.keys()[i]])
		# Of the many decks of real cards, those of a smaller format are enough.
		var decks: Array = ready.get("pioneer", ready.sixty_card)
		var bots := func(count: int) -> Array:
			return range(count).map(func(n: int) -> Dictionary: return {"name": "Bot %d" % (n + 1), "deck": decks[(n + 1) % decks.size()], "bot": "rules"})
		for stops: String in ["useful", "always"]:
			for i in decks.size():
				var seats: Array = [{"name": "Ann", "deck": decks[i]}] + bots.call(1)
				await _play(engine, {"format": "sixty_card", "seed": 7 + i, "seats": seats}, {"stops": stops, "auto_pay": i % 2 == 0, "delay": 0.0})
		for others: int in [3, 5]:
			await _play(engine, {"format": "open", "seed": 3, "seats": [{"name": "Ann", "deck": decks[0]}] + bots.call(others)}, {"stops": "useful", "auto_pay": true, "delay": 0.0})
		await _test_stops(engine, {"format": "sixty_card", "seed": 5, "seats": [{"name": "Ann", "deck": decks[0]}] + bots.call(1)})
		for format: String in ["commander", "brawl", "oathbreaker"]:
			var led: Array = ready.get(format, [])
			if led:
				var lords := range(3).map(func(n: int) -> Dictionary: return {"name": "Bot %d" % (n + 1), "deck": led[(n + 1) % led.size()], "bot": "rules"})
				await _play(engine, {"format": format, "seed": 2, "seats": [{"name": "Ann", "deck": led[0]}] + lords}, {"stops": "useful", "auto_pay": true, "delay": 0.0})
		_test_together(engine, {"format": "open", "seed": 11, "seats": bots.call(4)})
		if pack.has_pictures:
			var decks_to_fight := ["24 Mountain\n26 Goblin Piker\n10 Shock", "44 Mountain\n16 Goblin Piker"].map(engine.parse_deck)
			await _test_fights(engine, [{"name": "Ann", "deck": decks_to_fight[0]}, {"name": "Bo", "deck": decks_to_fight[1], "bot": "rules"}])
			await _test_triggers(engine)
			await _test_shown_cards(engine)
			await _test_abilities(engine)
			await _test_instead(engine)
			await _test_order(engine)
			await _test_own_bots(engine)
	_check(_attacks > 5, "too few attacks")
	_check(_blocks > 5, "too few blocks: %d" % _blocks)
	_check(_ended > 3, "too few games were played to their end: %d" % _ended)
	_end()


## Bots that go on by themselves play the same game as one by one, and nothing that can be seen is left out. Cards that stay
## as they are come as the same dictionaries again.
func _test_together(engine: RefCounted, setup: Dictionary) -> void:
	_check(engine.start(setup), engine.problem)
	var last: Dictionary = engine.handle(0, {"type": "look", "seen": 0})
	var passes := 0
	var kept := 0
	var changed := 0
	while engine.waiting_for() >= 0 and last.view.turn < 24 and not _failed:
		_check(engine.run_bots_on(300) > 0, engine.problem)
		var now: Dictionary = engine.handle(0, {"type": "look", "seen": last.seen})
		if engine.only_passed:
			passes += 1
			_check(now.events.all(func(e: Dictionary) -> bool: return not e.text), "says that bots only passed, but: %s" % [now.events])
			for what: String in ["battlefield", "stack", "players", "combat", "exile", "step", "turn"]:
				_check(now.view[what] == last.view[what], "bots only passed, but this is different: " + what)
		var before := {}
		for c: Dictionary in last.view.battlefield:
			before[c.id] = c
		for c: Dictionary in now.view.battlefield:
			if before.has(c.id):
				_check(is_same(c, before[c.id]) == (c == before[c.id]), "a card is the same dictionary exactly when it did not change: %s" % c.now.name)
				kept += int(is_same(c, before[c.id]))
				changed += int(not is_same(c, before[c.id]))
		last = now
	_check(kept > changed and changed > 20, "most cards stay as they are: %d, and %d do not" % [kept, changed])
	var together: String = engine.record()
	_check(engine.start(setup), engine.problem)
	while engine.record().length() < together.length() and engine.run_bots(1) > 0:
		pass
	_check(engine.record() == together, "bots play another game when they go on by themselves")


## Bots that are programs of their own. Here they are scripts for a shell, and most of them leave each choice to a bot of the
## engine, which they may. So the game has to be the same as without them.
func _test_own_bots(engine: RefCounted) -> void:
	if OS.has_feature("windows"):
		print("no shell for the test of bots that are programs")
		return
	const ECHO := "while read -r line; do echo rules; done"
	const KEEP := "echo $$ > pid; while read -r line; do printf '%s\\n' \"$line\" >> seen; echo rules; done"
	var commit := FileAccess.get_file_as_string("res://engine/Cargo.toml").get_slice("rules-core", 1).get_slice("rev = \"", 1).get_slice("\"", 0)
	var folder := ProjectSettings.globalize_path("user://test-bots")
	OS.execute("rm", ["-rf", folder])
	for one: Array in [
		["echo", ECHO, {}],
		["keep", KEEP, {"guess": true, "engine": commit}],
		["slow", "echo $$ > pid; sleep 0.4; " + ECHO, {"most_players": 2}],
		["gone", "read -r line; echo rules", {}],
		["odd", "while read -r line; do echo hello; done", {}],
		["old", ECHO, {"guess": true, "engine": "0123456"}],
		["away", ECHO, {"program": "../echo/play.sh"}],
		["wrong", ECHO, {"colour": "green"}],
	]:
		var there := folder.path_join(one[0])
		DirAccess.make_dir_recursive_absolute(there)
		FileAccess.open(there.path_join("play.sh"), FileAccess.WRITE).store_string("#!/bin/sh\n%s\n" % one[1])
		FileAccess.set_unix_permissions(there.path_join("play.sh"), 0x1C0)
		FileAccess.open(there.path_join("bot.json"), FileAccess.WRITE).store_string(JSON.stringify({"name": "be " + one[0], "program": "play.sh"}.merged(one[2], true)))
	var found := {}
	for one: Dictionary in engine.own_bots(folder):
		found[one.id] = one
	_check(found.size() == 8 and found["bots/slow"].name == "be slow" and found["bots/slow"].most_players == 2, "bots of the player: %s" % [found])
	for id: String in found:
		_check((found[id].problem != "") == (id in ["bots/old", "bots/away", "bots/wrong"]), "%s can play: %s" % [id, found[id]])

	var deck: Dictionary = engine.parse_deck("24 Mountain\n26 Goblin Piker\n10 Shock")
	# What they chose, how long the longest wait was, and how often nothing was decided yet.
	var play := func(bot: String, chosen: String) -> Dictionary:
		engine.chosen_bot = chosen
		var seats: Array = [{"name": "Ann", "deck": deck, "bot": "rules"}, {"name": "Bo", "deck": deck, "bot": bot}]
		_check(engine.start({"format": "open", "seed": 9, "seats": seats}), "%s: %s" % [bot, engine.problem])
		var out := {"longest": 0, "waits": 0}
		var begun := Time.get_ticks_msec()
		while engine.waiting_for() >= 0 and not _failed:
			var before := Time.get_ticks_msec()
			_check(engine.run_bots_on(2000) > 0 or engine.thinking, "%s does nothing: %s" % [bot, engine.problem])
			out.longest = maxi(out.longest, Time.get_ticks_msec() - before)
			out.waits += int(engine.thinking)
			_check(not engine.thinking or engine.only_passed, "a bot that thinks shows nothing new")
			_check(Time.get_ticks_msec() - begun < 60000, "a game with %s takes too long" % bot)
		out.trouble = engine.bot_trouble()
		out.game = JSON.stringify(JSON.parse_string(engine.record()).actions)
		return out
	var usual: Dictionary = play.call("rules", "")
	_check(usual.trouble == "" and usual.waits == 0, "nobody waits for the engine's bots: %s" % [usual.trouble])
	for id: String in found:
		var with: Dictionary = play.call(id, id)
		_check(with.game == usual.game, "%s lets the engine's bot choose, but plays another game" % id)
		_check((with.trouble == "") == (id in ["bots/echo", "bots/keep", "bots/slow"]), "%s has a problem: %s" % [id, with.trouble])
		_check(with.longest < 200, "the table waits %d ms for %s" % [with.longest, id])
		if id == "bots/slow":
			_check(with.waits > 20, "nobody had to wait for the slow bot: %d" % with.waits)
	var lives := func(bot: String) -> bool:
		var number := FileAccess.get_file_as_string(folder.path_join(bot).path_join("pid")).strip_edges()
		_check(number.is_valid_int(), "no number of a program: " + number)
		return OS.execute("sh", ["-c", "kill -0 " + number]) == 0
	_check(not lives.call("keep") and not lives.call("slow"), "a program goes on after the game")
	# The table goes on drawing meanwhile, and still asks Ann in the end.
	engine.chosen_bot = "bots/slow"
	var setup := {"format": "open", "seed": 9, "first_player": 1, "seats": [{"name": "Ann", "deck": deck}, {"name": "Bo", "deck": deck, "bot": "bots/slow"}]}
	_check(engine.start(setup), engine.problem)
	var game := TableGame.new(engine, setup)
	game.settings = {"stops": "useful", "auto_pay": true, "delay": 0.0}
	await game.run()
	await game.choose(game.state.decision.options[0])
	var frames := [0]
	var count := func() -> void: frames[0] += 1
	process_frame.connect(count)
	while game.state.view.turn < 3 and not _failed:
		await game.choose(game.state.decision.options[0])
	process_frame.disconnect(count)
	_check(frames[0] > 20 and game.problem == "" and game.bot_trouble == "", "%d pictures while a bot thinks. %s" % [frames[0], game.problem])
	_check(lives.call("slow"), "the program ends before the game does")
	game.concede()
	_check(game.is_over() and not lives.call("slow"), "a program goes on after Ann gave up")
	_check(engine.start(setup), engine.problem)
	while not engine.thinking and not _failed:
		_check(engine.run_bots_on(2000) > 0 or engine.thinking, engine.problem)
	await create_timer(0.2).timeout
	_check(lives.call("slow"), "the program of the next game doesn't start")
	engine.end_programs()
	_check(not lives.call("slow") and engine.bot_trouble() == "", "a program goes on after Ann left the table")
	var stranger: Dictionary = play.call("bots/echo", "")
	_check("wasn't chosen" in stranger.trouble and stranger.game == usual.game, "a setup starts a program that nobody chose: %s" % stranger.trouble)
	# It hears everything that it may know, and the cards in its guess are not where they really are.
	var lines := FileAccess.get_file_as_string(folder.path_join("keep/seen")).strip_edges().split("\n")
	_check(lines.size() > 30, "the program got %d questions" % lines.size())
	for line in lines:
		var heard: Dictionary = JSON.parse_string(line)
		_check(heard.question and heard.options.size() == heard.view.decision.options.size() and heard.guess is Dictionary and heard.view.viewer == 1, "a question for a program: %s" % line.left(300))
	_check("\n".join(lines).contains("Player 1 draws"), "the program hears what happens")
	OS.execute("rm", ["-rf", folder])
	engine.own_bots(folder)
	engine.chosen_bot = ""


## In whole games where Ann does nothing, so that all questions come from her settings.
func _test_stops(engine: RefCounted, setup: Dictionary) -> void:
	var all := {"mine": ["upkeep", "end_combat", "end"], "theirs": ["upkeep", "begin_combat", "end"]}
	for skipping: bool in [false, true]:
		var turns := await _watch(engine, setup, all, false, skipping)
		_check(turns.size() > 3, "too few turns with stops: %d" % turns.size())
		for turn: Dictionary in turns:
			for step: String in all[turn.whose]:
				_check(turn.steps.has(step), "no question at the stop %s, %s" % [step, turn])
	# Ann's own turns end when she says so, or by themselves if she wants that. Without lands she can do nothing in them.
	var idle := setup.duplicate(true)
	idle.format = "open"
	idle.seats[0].deck.main = [[setup.seats[0].deck.main[-1][0], 60]]
	for waits: bool in [true, false]:
		var own := (await _watch(engine, idle, Stops.none(), false, false, waits)).filter(func(turn: Dictionary) -> bool: return turn.whose == "mine")
		_check(own.size() > 1, "too few turns of her own: %d" % own.size())
		_check(own.all(func(turn: Dictionary) -> bool: return turn.steps.has("postcombat_main") == waits), "her turns end by themselves, or never do: %s" % [own])
	for turn: Dictionary in await _watch(engine, setup, Stops.none(), false, true):
		# Her own turns are passed from the main phase on.
		_check(not turn.steps.has("upkeep") and not (turn.whose == "mine" and turn.steps.has("begin_combat")), "a question where no stop is: %s" % turn)
	for turn: Dictionary in await _watch(engine, setup, Stops.none(), true, true):
		for step: String in ["upkeep", "precombat_main", "begin_combat", "end_combat", "postcombat_main", "end"]:
			_check(turn.steps.has(step), "full control does not ask at %s, %s" % [step, turn])


## Ann attacks whenever she can and keeps a spell that she could cast. So every chance to act in a fight is hers, whoever
## attacks, and she has to hear where the fight is.
func _test_fights(engine: RefCounted, seats: Array, number := 9) -> void:
	if not engine.start({"format": "open", "seed": number, "seats": seats}):
		return _check(false, engine.problem)
	var game := TableGame.new(engine, {"format": "open", "seed": number, "seats": seats})
	game.settings = {"stops": "useful", "end_turn": true, "auto_pay": true, "delay": 0.0}
	await game.run()
	var fights := {"mine": 0, "theirs": 0}
	var asked := {}
	while not game.is_over() and game.my_turn_to_choose() and not _failed:
		var view: Dictionary = game.state.view
		var options: Array = game.state.decision.options
		var kind := TableGame.kind_of(game.state.decision)
		_asked += 1
		if kind == "priority" and not view.stack:
			if view.step in ["precombat_main", "begin_combat"]:
				asked = {}
			asked[view.step] = true
			var can := options.any(func(o: Dictionary) -> bool: return TableGame.choice_of(o) == "cast")
			_check(can or view.step in ["precombat_main", "postcombat_main"], "a question without anything to do: %s" % view.step)
			if Wording.IN_COMBAT.has(view.step):
				_check(Wording.IN_COMBAT[view.step][0] in Wording.question(game), "does not say where the fight is: " + Wording.question(game))
				_check(Wording.button(game, options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) == "pass")[0]) == Wording.IN_COMBAT[view.step][1], "the button does not say what comes next")
			if view.step == "end_combat":
				for step: String in ["begin_combat", "declare_attackers", "declare_blockers", "combat_damage"]:
					_check(asked.has(step), "no chance to act in the step %s of turn %d, only in %s" % [step, view.turn, asked.keys()])
				fights["mine" if view.active == 0 else "theirs"] += 1
		var lands := options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) == "play_land")
		# One creature a turn, and the mana for a spell stays.
		var free: int = view.battlefield.filter(func(c: Dictionary) -> bool: return c.now.controller == 0 and "land" in c.now.types and not c.tapped).size()
		var creatures := options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) == "cast" and view.step == "precombat_main" and free > 2 \
			and view.hand.any(func(c: Dictionary) -> bool: return c.id == TableGame.object_of(o) and "creature" in c.now.types))
		if lands:
			await game.choose(lands[0])
		elif creatures:
			await _cast(game, creatures[0])
		elif kind == "declare_attackers" and game.fight.is_on():
			game.fight.pick_rest()
			while game.fight.picked:
				game.fight.aim(game.fight.targets_of(game.fight.picked[0])[0], game.fight.picked[0])
			await game.confirm_fight()
		else:
			await _pass(game)
		_check(game.problem == "", game.problem)
	_check(fights.mine > 1 and fights.theirs > 1, "too few fights: %s" % fights)


## What the table marks while a spell is held is what the engine then taps for it.
func _cast(game: TableGame, spell: Dictionary) -> void:
	var tapped := func() -> Array:
		return game.state.view.battlefield.filter(func(c: Dictionary) -> bool: return c.now.controller == 0 and c.tapped).map(func(c: Dictionary) -> int: return c.id)
	var before: Array = tapped.call()
	var said: Array = (await game.payment(spell.index)).get("objects", [])
	await game.choose(spell)
	var now: Array = tapped.call().filter(func(id: int) -> bool: return id not in before)
	now.sort()
	said.sort()
	_check(said and now == said, "%s taps %s and not %s, as was said" % [spell.text, now, said])


## Which steps Ann was asked in, for each turn that was over before the game was: [{whose, steps}].
func _watch(engine: RefCounted, setup: Dictionary, stop_at: Dictionary, full: bool, skipping: bool, waits := true) -> Array:
	var out := []
	if not engine.start(setup):
		_check(false, engine.problem)
		return out
	var game := TableGame.new(engine, setup)
	game.settings = {"stops": "useful", "stop_at": stop_at.duplicate(true), "end_turn": waits, "auto_pay": true, "delay": 0.0}
	game.full_control = full
	await game.run()
	var turn := 0
	var step := 0
	while not game.is_over() and game.my_turn_to_choose() and step < 3000 and not _failed:
		var view: Dictionary = game.state.view
		if view.turn > turn:
			# Also those in which she was not asked. The two take turns.
			for i in range(view.turn - turn - 1, -1, -1):
				out.append({"whose": "mine" if (view.active == 0) == (i % 2 == 0) else "theirs", "steps": {}})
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


## Cards whose triggers ask again and again. Ann casts all she can, and says once what she always wants.
func _test_triggers(engine: RefCounted) -> void:
	var deck: Dictionary = engine.parse_deck("24 Plains\n12 Soul's Attendant\n12 Mentor of the Meek\n12 Soul Warden")
	var setup := {"format": "open", "seed": 4, "seats": [{"name": "Ann", "deck": deck}, {"name": "Bo", "deck": deck, "bot": "rules"}]}
	var counts := {}
	for way: String in ["asks", "remembers"]:
		if not engine.start(setup):
			return _check(false, engine.problem)
		var game := TableGame.new(engine, setup)
		game.settings = {"stops": "useful", "auto_pay": true, "order_triggers": way == "remembers", "delay": 0.0}
		var asked := {}
		await game.run()
		while not game.is_over() and game.my_turn_to_choose() and game.state.view.turn < 16 and not _failed:
			var kind := TableGame.kind_of(game.state.decision)
			asked[kind] = asked.get(kind, 0) + 1
			_asked += 1
			var ways: Array = game.asks_again().get("ways", [])
			if ways:
				_check(game.asks_again().text != "", "does not know what a trigger does: %s" % game.state.decision.question)
				asked.again = asked.get("again", 0) + 1
				_check(way == "asks" or game.answers.of(game.asks_again().key) == "", "asks about a trigger that has its answer")
			if ways and way == "remembers":
				await game.always(ways[0])
				_check(game.problem == "", game.problem)
				continue
			# One land stays for triggers that want mana.
			var lands: int = game.state.view.battlefield.filter(func(c: Dictionary) -> bool: return c.now.controller == 0 and "land" in c.now.types and not c.tapped).size()
			var good: Array = game.state.decision.options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) in ["play_land", "auto_pay", "yes"] + (["cast"] if lands > 1 else []))
			if good:
				await game.choose(good[0])
			else:
				await _pass(game)
			_check(game.problem == "", game.problem)
		counts[way] = asked
		if way == "remembers":
			_check(game.state.view.players[0].life > 25, "nobody gained life: %d" % game.state.view.players[0].life)
	_check(counts.asks.get("order_triggers", 0) > 3 and not counts.remembers.has("order_triggers"), "who orders the triggers: %s" % counts)
	_check(counts.asks.get("again", 0) > 15 and counts.remembers.get("again", 0) in range(2, 6) and counts.asks.has("may_pay"), "how often triggers ask: %s" % counts)


## Peek shows a hand and asks nothing. It has to stay there until the player has seen it.
func _test_shown_cards(engine: RefCounted) -> void:
	var deck: Dictionary = engine.parse_deck("24 Island\n36 Peek")
	var setup := {"format": "open", "seed": 2, "seats": [{"name": "Ann", "deck": deck}, {"name": "Bo", "deck": deck, "bot": "rules"}]}
	if not engine.start(setup):
		return _check(false, engine.problem)
	var game := TableGame.new(engine, setup)
	game.settings = {"stops": "useful", "auto_pay": true, "delay": 0.0}
	await game.run()
	var cast := 0
	var seen := 0
	while not game.is_over() and game.my_turn_to_choose() and game.state.view.turn < 12 and not _failed:
		_asked += 1
		if TableGame.kind_of(game.state.decision) == "look":
			seen += 1
			var shown: Array = game.state.view.looking_at
			_check(shown.size() == game.state.view.players[1].hand_size and shown.all(func(c: Dictionary) -> bool: return c.owner == 1 and c.now.name in ["Island", "Peek"]),
				"is not shown the whole hand: %s" % [shown])
			_check("Peek" in Wording.question(game), "does not say who shows the cards: " + Wording.question(game))
		var bo: Array = game.state.decision.options.filter(func(o: Dictionary) -> bool: return TableGame.player_of(o) == 1)
		var good: Array = game.state.decision.options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) in ["play_land", "cast"])
		if bo or good:
			cast += int(not bo and TableGame.choice_of(good[0]) == "cast")
			await game.choose((bo if bo else good)[0])
		else:
			await _pass(game)
		_check(game.problem == "", game.problem)
	_check(cast > 3 and seen == cast, "%d spells show a hand, and the player sees it %d times" % [cast, seen])


## Two effects put a card somewhere other than its graveyard. The player says which one does, and the buttons are short.
func _test_instead(engine: RefCounted) -> void:
	var mine: Dictionary = engine.parse_deck("24 Plains\n10 Forest\n8 Rest in Peace\n8 Wheel of Sun and Moon\n10 Savannah Lions")
	var said := {}
	for seed in range(1, 9):
		var setup := {"format": "open", "seed": seed, "seats": [{"name": "Ann", "deck": mine}, {"name": "Bo", "deck": engine.parse_deck("30 Forest\n30 Grizzly Bears"), "bot": "rules"}]}
		if not engine.start(setup):
			return _check(false, engine.problem)
		var game := TableGame.new(engine, setup)
		game.settings = {"stops": "useful", "auto_pay": true, "delay": 0.0}
		await game.run()
		for step in 300:
			if said or game.is_over() or not game.my_turn_to_choose() or _failed:
				break
			_asked += 1
			var options: Array = game.state.decision.options
			if TableGame.kind_of(game.state.decision) == "instead_of_graveyard":
				for option: Dictionary in options:
					said[Wording.button(game, option)] = Wording.question(game)
			# She casts all she can, and otherwise a bit of everything happens, so that her creatures die too.
			var next: Dictionary = options[step % options.size()]
			for wanted: String in ["play_land", "cast", "pass", "keep"]:
				var those := options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) == wanted)
				if those:
					next = those[0]
					break
			await game.choose(next)
			_check(game.problem == "", game.problem)
	var words := said.keys()
	words.sort()
	_check(words == ["Rest in Peace: exile it", "Wheel of Sun and Moon: put it on the bottom of its owner's library"], "the buttons say %s" % [said])


## While the player chooses for an ability and while it is on the stack, its words are known, with the chosen mode only.
func _test_abilities(engine: RefCounted) -> void:
	var mine: Dictionary = engine.parse_deck("22 Plains\n14 Charming Prince\n12 Mother of Runes\n12 Banisher Priest")
	var setup := {"format": "open", "seed": 4, "seats": [{"name": "Ann", "deck": mine}, {"name": "Bo", "deck": engine.parse_deck("30 Plains\n30 Savannah Lions"), "bot": "rules"}]}
	if not engine.start(setup):
		return _check(false, engine.problem)
	var game := TableGame.new(engine, setup)
	game.settings = {"stops": "useful", "auto_pay": true, "delay": 0.0}
	game.full_control = true
	await game.run()
	var heard := {}
	var mode := 0
	while not game.is_over() and game.my_turn_to_choose() and game.state.view.turn < 24 and not _failed:
		_asked += 1
		var view: Dictionary = game.state.view
		var kind := TableGame.kind_of(game.state.decision)
		var options: Array = game.state.decision.options
		var item: Variant = view.get("announcing")
		if item == null or item.card != null:
			item = view.stack[-1] if view.stack and view.stack[-1].get("card") == null else null
		if item != null:
			var words := Wording.ability(item, engine.card(item.name), kind == "choose_mode")
			heard.get_or_add(item.name, {})["%s: %s" % [kind, words]] = true
		var good: Array = options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) in ["play_land", "cast"] or TableGame.choice_of(o) == "activate" and view.turn % 3 == 0)
		if kind == "choose_mode":
			mode += 1
			await game.choose(options[mode % options.size()])
		elif good:
			await game.choose(good[0])
		else:
			await _pass(game)
		_check(game.problem == "", game.problem)
	const PRINCE := "When this enters: "
	const MODES: Array[String] = ["scry 2.", "gain 3 life.", "exile target other creature you own, then at the next end, put it onto the battlefield under your control."]
	var prince: Array = ["choose_mode: %schoose 1:\n1. %s\n2. %s\n3. %s" % [PRINCE, MODES[0], MODES[1], MODES[2]], "choose_target: " + PRINCE + MODES[2]]
	prince.append_array(MODES.map(func(words: String) -> String: return "priority: " + PRINCE + words))
	var got: Array = heard.get("Charming Prince", {}).keys()
	_check(prince.all(func(one: String) -> bool: return one in got), "the words of Charming Prince: %s" % [got])
	_check("choose_target: When this enters: exile target creature opponents control until this leaves the battlefield." in heard.get("Banisher Priest", {}), "the words of Banisher Priest: %s" % [heard.get("Banisher Priest")])
	_check(heard.get("Mother of Runes", {}).keys().any(func(one: String) -> bool: return one.begins_with("choose_target: Tap: choose a color, then target creature you control")), "the words of Mother of Runes: %s" % [heard.get("Mother of Runes")])


## Scry, surveil and cards that go back in any order: what the player puts first is drawn first.
func _test_order(engine: RefCounted) -> void:
	var deck: Dictionary = engine.parse_deck("20 Island\n8 Preordain\n6 Ponder\n8 Curate\n6 Mystic Speculation\n4 Opt\n4 Consider\n4 Index")
	var setup := {"format": "open", "seed": 6, "seats": [{"name": "Ann", "deck": deck}, {"name": "Bo", "deck": deck, "bot": "rules"}]}
	if not engine.start(setup):
		return _check(false, engine.problem)
	var game := TableGame.new(engine, setup)
	game.settings = {"stops": "useful", "auto_pay": true, "delay": 0.0}
	# What lies on top of the library, as far as the player knows it.
	var known: Array[String] = []
	var drawn := [0]
	game.changed.connect(func(events: Array) -> void:
		for e: Dictionary in events:
			var about: Dictionary = e.event
			if about.type == "moved" and about.from == "library" and about.to == "hand" and about.owner == 0 and known:
				var now: Array = game.state.view.hand.filter(func(c: Dictionary) -> bool: return c.id == about.new)
				if now:
					_check(now[0].now.name == known[0], "draws %s, but %s was put on top" % [now[0].now.name, known[0]])
					drawn[0] += 1
				known.pop_front())
	await game.run()
	var asked := {}
	while not game.is_over() and game.my_turn_to_choose() and game.state.view.turn < 24 and not _failed:
		_asked += 1
		var plan := game.order
		if plan.is_on():
			var names := {}
			for c: Dictionary in game.state.view.looking_at:
				names[c.id] = c.now.name
			_check(plan.top.all(func(id: int) -> bool: return names.has(id)), "cards that nobody sees are put into order")
			asked[plan.kind] = asked.get(plan.kind, 0) + 1
			for i in plan.size():
				plan.put(plan.top[(i * 7 + _asked) % plan.top.size()], false, 0)
			if plan.has_two_sides() and _asked % 3:
				plan.turn(plan.top[-1])
			_check(Wording.question(game) != "" and Wording.order_sides(plan, "").size() == 1 + int(plan.has_two_sides()), "no words for putting cards into order")
			var before: int = game.state.revision
			var gone := plan.away.map(func(id: int) -> String: return names[id])
			var surveils := plan.kind == "to_graveyard"
			known.assign(plan.top.map(func(id: int) -> String: return names[id]))
			await game.confirm_order()
			_check(game.state.revision > before and game.problem == "", "putting cards into order does not work: " + game.problem)
			_check(not game.order.is_on(), "asks for the order again: %s" % game.state.decision)
			var yard: Array = game.state.view.players[0].graveyard.map(func(c: Dictionary) -> String: return c.now.name)
			_check(not surveils or gone.all(func(name: String) -> bool: return name in yard), "what went away is not in the graveyard")
			continue
		var good: Array = game.state.decision.options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) in ["play_land", "cast", "no"])
		if good:
			await game.choose(good[0])
		else:
			await _pass(game)
		_check(game.problem == "", game.problem)
	_check(asked.size() == 3 and drawn[0] > 10, "puts too few cards into order: %s, and draws %d of them" % [asked, drawn[0]])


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
		if game.state.can_take_back and step % 5 == 0:
			await game.take_back()
		elif TableGame.kind_of(game.state.decision) in FightPlan.KINDS and step % 5:
			await _fight(game, step)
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
	if game.is_over():
		_look_back(game)
	else:
		_check(game.unplayed().is_empty(), "cards that were not played are told before the end")


## After the game: the next cards and the hands, and what stood out.
func _look_back(game: TableGame) -> void:
	_ended += 1
	var record: String = game.engine.record()
	var all := game.unplayed()
	_check(all.size() == game.tally.size() and all[0].next.is_empty() and not all[0].shown and not all[1].has("hand"), "hands are shown that nobody asked for: %s" % [all])
	if all[0].left:
		game.turn_up()
		_check(game.unplayed()[0].next.size() == 1 and game.unplayed()[0].left == all[0].left - 1, "no card comes from the library")
	game.show_hand(1)
	_check(game.unplayed()[1].shown and game.unplayed()[1].has("hand") and not game.unplayed()[0].shown, "a bot does not show its hand")
	_check(game.engine.record() == record and game.problem == "", "looking back changes the game. " + game.problem)
	var lost: int = game.state.view.players.filter(func(p: Dictionary) -> bool: return p.lost and game.tally[p.id].out == "life").size()
	_check(lost == 0 or game.highlights.hardest_hitter().get("amount", 0) > 0, "nobody dealt damage, but somebody has no life left")


## Plans a fight as a player does, each creature against somebody else, and begins it.
func _fight(game: TableGame, step: int) -> void:
	var plan := game.fight
	if step % 3:
		plan.pick_rest()
	else:
		plan.pick(plan.rest()[0] if plan.rest() else -1)
	var turn := step
	while plan.picked:
		var whom := plan.targets_of(plan.picked[0])
		turn += 1
		plan.aim(whom[turn % whom.size()], plan.picked[0])
	_attacks += int(plan.attacks() and plan.size() > 0)
	_blocks += int(not plan.attacks() and plan.size() > 0)
	var planned := plan.steps()
	var before: int = game.state.revision
	if planned:
		await game.skip_to()
		_check(game.state.revision == before and game.fight.steps() == planned, "going on forgets who fights")
	_check(Wording.question(game) != "" and (planned.is_empty() or str(planned.size() + Wording.fighters(game.state.view, game.whose())) in Wording.fight_button(game)), "the plan has no words")
	await game.confirm_fight()
	if game.my_turn_to_choose() and game.fight.note:
		# What the rules do not allow together is left out, with a reason, and what is left can be chosen.
		_check(Wording.question(game) == game.fight.note, "the reason is not shown")
		var ends: Array = game.state.decision.options.filter(func(o: Dictionary) -> bool: return TableGame.choice_of(o) == "done")
		await game.choose(ends[0] if ends else game.state.decision.options[0])
	_check(planned.is_empty() and not plan.may_end or game.state.revision != before or game.problem != "", "a fight that was planned does not begin")


func _check(good: bool, what: String) -> void:
	if not good:
		_failed = true
		printerr("FAILED: ", what)


func _end() -> void:
	_check(_errors.count() == 0, "%d errors in scripts, which are told above" % _errors.count())
	print("failed" if _failed else "ok: %d choices" % _asked)
	quit(1 if _failed else 0)
