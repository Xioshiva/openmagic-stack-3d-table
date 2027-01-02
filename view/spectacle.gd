class_name Spectacle
extends Node
## What is worth more than a moment: large spells, which run over the whole cloth, see Surge, and commanders, who have an
## entrance, see Entrance. This decides what is large, from the engine's events alone, and how long everything waits for it.

## From this mana value on a spell is large before anybody knows what it does.
const LARGE := 6
## And this much has to happen at once for any other spell, see `impact`.
const MUCH := 0.45
## How many pauses of the usual length such a spell waits at least, see TableGame.hold.
const WAITS := 1.0
## How long a commander hangs over the table before it drops, in seconds.
const DROPS := 0.95

var view: TableView
var entrance := Entrance.new()
## Whether the player wants to see large spells and entrances, see Options.
var large_spells := true
var entrances := true
## What the wave of these events takes with it, and when it gets there: {id: seconds from now}.
var swept := {}

## Every spell on the stack: {id: {"colors", "power": 0 if it is not large, "commander", "at"}}.
var _spells := {}
## The one that the circle belongs to, or -1.
var _circle := -1


func _init(for_view: TableView) -> void:
	view = for_view
	add_child(entrance)


## How large a spell is, from 0 to 1, by its mana value and what it says about its strength. 0 is a spell like any other.
static func size_of(card: Dictionary, x := 0) -> float:
	var worth := CardBook.worth(card.get("mana_cost")) + x
	if worth < LARGE:
		return 0.0
	return clampf(0.3 + (worth - LARGE) * 0.2, 0.0, 1.0)


## How much happened at once, from 0 to 1: what left the battlefield, what was hurt without a fight, what was made and drawn.
static func impact(events: Array) -> float:
	var gone := 0
	var hurt := 0
	var made := 0
	var drawn := 0
	for e: Dictionary in events:
		var about: Dictionary = e.event
		match about.type:
			"moved":
				gone += int(about.from == "battlefield" and about.to != "battlefield" and not about.get("part", false))
			"damage":
				hurt += 0 if about.combat else int(about.amount)
			"token_created":
				made += 1
			"drew":
				drawn += 1
	return clampf(maxf(maxf((gone - 1) / 4.0, hurt / 13.0), maxf((made - 1) / 8.0, (drawn - 1) / 11.0)), 0.0, 1.0)


## Before anything else of these events is told: what comes of large spells.
func tell(events: Array) -> void:
	swept.clear()
	var called := {}
	for e: Dictionary in events:
		var about: Dictionary = e.event
		match about.type:
			"moved":
				if about.from == "command" and about.to == "stack" and about.new != null:
					called[about.new] = about.owner
				elif about.to == "battlefield" and about.new != null:
					_enter(about.new)
			"spell_cast":
				_cast(about, called)
			"resolved":
				if _spells.has(about.item):
					_happen(about.item, events)
			"countered", "did_not_resolve":
				if _spells.erase(about.item) and _circle == about.item:
					_circle = -1
					_boards(func(board: Board) -> void: board.surge.scatter())
	# It can also leave in other ways, such as back to a hand.
	if view.game.state.view.stack.is_empty():
		_spells.clear()
		if _circle >= 0:
			_circle = -1
			_boards(func(board: Board) -> void: board.surge.leave())


## Somebody casts something. Below what is large, and below every commander, a circle opens.
func _cast(about: Dictionary, called: Dictionary) -> void:
	var items: Array = view.game.state.view.stack.filter(func(i: Dictionary) -> bool: return i.id == about.spell)
	if items.is_empty():
		return
	var card := view.as_card(items[0])
	var commander: bool = called.has(about.spell)
	var power := size_of(card, items[0].x)
	_spells[about.spell] = {"colors": card.now.colors, "power": power, "commander": commander}
	if commander and entrances and view.effects.strong:
		entrance.call_up(view.pile_place(about.player, "command"), view.color_of(about.player), view.plain)
		view.sounds.play("rise", view.pile_place(about.player, "command").origin, -2.0)
	if (power > 0 and large_spells or commander and entrances) and view.effects.strong:
		_circle = about.spell
		# Time to see it coming, also if nobody has anything to answer.
		view.game.hold = maxf(view.game.hold, WAITS)
		_boards(func(board: Board) -> void: board.surge.gather(board.to_local(view.stack_point()), card.now.colors, maxf(power, 0.35), view.plain))


## It resolves: a large spell runs over the cloth, and so does one that did a lot.
func _happen(item: int, events: Array) -> void:
	var spell: Dictionary = _spells[item]
	_spells.erase(item)
	if _circle == item:
		_circle = -1
		_boards(func(board: Board) -> void: board.surge.leave())
	var did := impact(events)
	# A commander has an entrance of its own.
	if did < MUCH and (not spell.power or spell.commander) or not large_spells or not view.effects.strong:
		return
	var power := maxf(spell.power, did)
	var from := view.stack_point()
	_boards(func(board: Board) -> void:
		board.surge.burst(board.to_local(from), spell.colors, power, view.plain)
		board.stir(spell.colors, 1.0))
	view.sounds.play("big_hit", from, lerpf(-5.0, 0.0, power), 0.62)
	if not view.plain:
		view.rig.shake(0.2 + 0.3 * power)
	view.game.hold = maxf(view.game.hold, 1.0 + power)
	for e: Dictionary in events:
		var about: Dictionary = e.event
		if about.type == "moved" and about.from == "battlefield" and about.old != null:
			var card := view.card_of(about.old)
			if card:
				var at := card.global_position
				swept[about.old] = Surge.arrives(Vector2(at.x - from.x, at.z - from.z).length()) + 0.08
				card.hold(swept[about.old] + 0.1)


## A commander comes to the battlefield.
func _enter(id: int) -> void:
	var card := view.card_of(id)
	if not card or not card.data.get("commander", false) or card.data.has("face_down") or not entrances or not view.effects.strong:
		return
	var seat: int = card.data.now.controller
	card.enter(DROPS)
	entrance.arrive(card.goal, view.color_of(seat), DROPS * Card3D.HANGS, view.plain)
	get_tree().create_timer(DROPS, false).timeout.connect(func() -> void:
		if is_inside_tree() and is_instance_valid(card):
			view.effects.glory(card.goal.origin, card.goal.basis.x.length() * 0.1, Color("ffd27a")))
	view.sounds.play("arrive", card.goal.origin)
	view.hud.herald(card.data.now.name, whose(view.game, card.data), view.color_of(seat), view.rig.camera.unproject_position(card.goal.origin), view.keeps_all())
	view.game.hold = maxf(view.game.hold, 1.6)


## Who leads what with it, and for how many times it has come, such as "Ann's commander, for the 2nd time".
static func whose(game: TableGame, card: Dictionary) -> String:
	const TIMES := ["", "", "2nd", "3rd"]
	var casts := 0
	for c: Dictionary in game.state.view.players[card.owner].get("commanders", []):
		if c.get("object") == card.id:
			casts = c.casts
	var out := "Your commander" if card.owner == game.seat else "%s's commander" % game.state.names[card.owner]
	return out + (", for the %s time" % (TIMES[casts] if casts < TIMES.size() else "%dth" % casts) if casts > 1 else "")


## What can be seen of the boards now: one of them.
func _boards(what: Callable) -> void:
	for board: Board in get_tree().get_nodes_in_group("board"):
		if board.is_visible_in_tree():
			what.call(board)


## Another view: nothing of what went on in the old one stays.
func stop() -> void:
	entrance.stop()
	for board: Board in get_tree().get_nodes_in_group("board"):
		board.surge.stop()
