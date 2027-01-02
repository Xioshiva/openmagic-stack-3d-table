class_name TableGame
extends RefCounted
## Runs one game through the engine's messages (docs/SESSION.md of the engine): bots, passing when there is
## nothing to do, and the log. Knows nothing about the screen, so another view can reuse it.

## Something visible happened. `events` are the engine's events since the last time.
signal changed(events: Array)
## Somebody shows a feeling, one of Emotes. Those of muted players do not come.
signal emoted(at: int, what: String)

const STEPS: Array[String] = [
	"untap", "upkeep", "draw", "precombat_main", "begin_combat", "declare_attackers", "declare_blockers",
	"first_strike_damage", "combat_damage", "end_combat", "postcombat_main", "end", "cleanup",
]

## For how long to go on without a picture, in milliseconds. The table is drawn anew after every step that shows something,
## so with more of them the picture would come late.
const LONGEST := 2
## How long the pauses are while many copies of one trigger resolve, compared with others.
const IN_A_ROW := 0.35

## The RulesEngine of the extension, with a game that was started.
var engine: RefCounted
var setup: Dictionary
## The seat we look from.
var seat := 0
## stops: "useful", "possible" or "always", see auto_choice.
## stop_at: steps where the player always wants to be asked, see Stops.
## end_turn: the player's own turn never ends before they say so.
## auto_pay: let the engine pay mana costs, unless it costs life.
## order_triggers: several triggers of the player go on the stack by themselves.
## delay: the pause after each visible event, in seconds. At 0 there is still one picture for each.
var settings := {"stops": "useful", "end_turn": true, "auto_pay": true, "order_triggers": true, "delay": 0.55}

var state := {}
var log: Array[String] = []
## The same and all the rest, with the time.
var journal: Journal
var problem := ""
## {turn, step}: where the player wants to go on to. Without `step`, to the next turn.
var skip := {}
## The copies of a trigger that resolve one after the other, by their numbers on the stack, see `resolve_all`.
var letting_go: Array = []
## Everything is asked, except how to pay mana. Off when a game begins.
var full_control := false
## To triggered abilities that ask again and again.
var answers := Answers.new()
## Whether the player tapped something for mana in this step, before there was anything to pay.
var _tapped := false
var running := false
var closed := false
## Why a bot that is a program of its own does not play any more, or nothing.
var bot_trouble := ""
## What the player plans while they have to say who attacks or blocks.
var fight: FightPlan:
	get:
		_fight.follow(state.decision if my_turn_to_choose() else null, state.get("revision", -1))
		return _fight
## In what order the player wants to put cards back, while they are asked for that.
var order: OrderPlan:
	get:
		_order.follow(state.decision if my_turn_to_choose() else null, state.get("view", {}), state.get("revision", -1))
		return _order
## What the player puts on the bottom of the library after a mulligan, while they are asked for that.
var mulligan: MulliganPlan:
	get:
		var cost := 0
		if state.decision != null and my_turn_to_choose():
			var taken: int = details_of(state.decision).get("taken", tally[whose()].mulligans)
			cost = MulliganPlan.cost_of(taken, setup.seats.size(), setup.get("format", ""))
			_mulligan.next_is_free = MulliganPlan.cost_of(taken + 1, setup.seats.size(), setup.get("format", "")) == 0
		_mulligan.follow(state.decision if my_turn_to_choose() else null, state.get("view", {}), state.get("revision", -1), cost)
		return _mulligan
## Whoever shows the game can ask for a longer pause after an event, so that there is time to
## read it. Counts in pauses of the usual length.
var hold := 0.0
## No pauses any more, for whoever does not want to watch the rest.
var rush := false
## What each seat did so far: {spells, damage: taken, mulligans, out: why it lost}.
var tally: Array[Dictionary] = []
## What stands out, for the end of the game.
var highlights: Highlights
## The turn of the whole table: it is over when everybody has had theirs. The engine counts the turn of each player.
var table_turn := 0

var _feelings := Emotes.new()
var _muted := {}  # seat: true
var _fight := FightPlan.new()
var _order := OrderPlan.new()
var _mulligan := MulliganPlan.new()
## Who began a turn since the whole table began one, in this order.
var _had_turn: Array[int] = []
## The same two of the games around this one, while a game within the game is played.
var _outside: Array[Array] = []
var _seen := 0
var _hurried := false


## How the fight ends as planned, or as it stands, if nobody does anything more: the engine's answer to "foresee_fight", see its
## docs/SESSION.md. Empty without a fight, for a plan that is not allowed, and if the engine does not know this yet.
var outcome := {}
## What `outcome` is about: the revision and the plan.
var _foreseen := []


## `old_times` and `old_seen` belong to a saved game, see Journal.times and Journal.seen.
func _init(with_engine: RefCounted, with_setup: Dictionary, old_times: Variant = null, old_seen: Variant = null) -> void:
	engine = with_engine
	setup = with_setup
	journal = Journal.new(engine, old_times, old_seen)
	highlights = Highlights.new(setup.seats.size())
	for i in setup.seats.size():
		tally.append({"spells": 0, "damage": 0, "mulligans": 0, "out": ""})
	ask({"type": "look"}, false)


## "priority" or {"pay_mana": {...}} both become [name, details]. The same goes for choices.
static func parts(value: Variant) -> Array:
	if value is Dictionary:
		var key: String = value.keys()[0]
		return [key, value[key]]
	return [value, {}]


static func kind_of(decision: Dictionary) -> String:
	return parts(decision.kind)[0]


static func details_of(decision: Dictionary) -> Dictionary:
	var details: Variant = parts(decision.kind)[1]
	return details if details is Dictionary else {}


static func choice_of(option: Dictionary) -> String:
	return parts(option.choice)[0]


## Id of the card that an option is about, or -1.
static func object_of(option: Dictionary) -> int:
	var choice := parts(option.choice)
	match choice[0]:
		"play_land", "cast", "object":
			return choice[1]
		"activate", "tap_for_mana", "help", "cast_as", "play_land_as", "special":
			return choice[1].object
		"attack":
			return choice[1].attacker
		"block":
			return choice[1].blocker
		"band":
			return choice[1].creature
		"target":
			return choice[1].get("object", -1)
	return -1


## Seat of the player that an option is about, or -1.
static func player_of(option: Dictionary) -> int:
	var choice := parts(option.choice)
	match choice[0]:
		"player":
			return choice[1]
		"target":
			return choice[1].get("player", -1)
	return -1


## Whom or what an option is aimed at: {"player": seat}, {"object": id} or nothing.
static func aim_of(option: Dictionary) -> Dictionary:
	var choice := parts(option.choice)
	match choice[0]:
		"attack":
			return choice[1].defender
		"block":
			return {"object": choice[1].attacker}
		"band":
			return {"object": choice[1].with}
		"target":
			return choice[1]
		"player":
			return {"player": choice[1]}
	return {}


## The attackers that fight as one group with this one, itself included, or nobody.
static func band_of(view: Dictionary, id: int) -> Array:
	for a: Dictionary in view.combat:
		if a.attacker == id and a.get("band") != null:
			return view.combat.filter(func(b: Dictionary) -> bool: return b.get("band") == a.band).map(func(b: Dictionary) -> int: return b.attacker)
	return []


## The two piles of cards of which one is chosen now, by their numbers, or nothing.
static func piles_of(decision: Dictionary) -> Array:
	return details_of(decision).get("piles", []) if kind_of(decision) == "choose_pile" else []


func is_bot(at: int) -> bool:
	return setup.seats[at].get("bot") != null


## The name of a player or a permanent, given as {"player": seat} or {"object": id}.
func name_of(target: Dictionary) -> String:
	if target.has("player"):
		return state.names[target.player]
	var card := permanent(target.get("object", -1))
	return card.now.name if card else ""


## What is known of this card as the commander of whoever decides, if it waits in their command zone: {casts, ...}. Or nothing.
func waiting_commander(id: int) -> Dictionary:
	var me: Dictionary = state.view.players[whose()]
	if me.command.any(func(c: Dictionary) -> bool: return c.id == id):
		for c: Dictionary in me.get("commanders", []):
			if c.get("object") == id:
				return c
	return {}


## A card on the battlefield, or nothing.
func permanent(id: int) -> Dictionary:
	for c: Dictionary in state.view.battlefield:
		if c.id == id:
			return c
	return {}


func is_over() -> bool:
	return state.view.result != null


## True when the player has to decide now.
func my_turn_to_choose() -> bool:
	return not running and not is_bot(seat) and state.decision != null


## The seat that the decision belongs to: ours, or that of a player whose turn we have.
func whose() -> int:
	var decision: Variant = state.decision
	var other: Variant = decision.get("acts_for") if decision != null else null
	return seat if other == null else other


## The cards in the hand of a player who is controlled by whoever looks.
static func hand_of(view: Dictionary, at: int) -> Array:
	if view.players[at].get("controlled_by") != view.viewer:
		return []
	return view.looking_at.filter(func(c: Dictionary) -> bool: return c.get("zone") == "hand" and c.owner == at)


## Everyone's names instead of "Player 1", and no numbers behind cards.
func with_names(text: String) -> String:
	var names: Array = state.names
	for i in range(names.size(), 0, -1):
		text = text.replace("Player %d" % i, names[i - 1])
	var number := RegEx.create_from_string(" #\\d+")
	return number.sub(text, "", true)


## Sends a request. Returns whether something worth showing happened.
func ask(request: Dictionary, tell := true) -> bool:
	request.seen = _seen
	var answer: Dictionary = engine.handle(seat, request)
	if answer.get("type") != "update":
		problem = answer.get("message", engine.problem)
		return false
	problem = ""
	var before: Dictionary = state.get("view", {})
	state = answer
	if before.get("turn") != state.view.get("turn") or before.get("step") != state.view.get("step"):
		_tapped = false
	answers.follow(before.get("stack", []), state.view.stack)
	journal.read(answer.events, _seen, answer.view, _follow)
	highlights.look_at(answer.view.get("battlefield", []))
	_seen = answer.seen
	if tell:
		changed.emit(answer.events)
	return answer.events.any(func(e: Dictionary) -> bool: return e.text != null and e.text != "")


## Counts and logs an event. Returns the turn of the table.
func _follow(e: Dictionary) -> int:
	_count(e.event)
	if e.text:
		log.append(_told(e))
	return table_turn


## An event in words, for the log.
func _told(e: Dictionary) -> String:
	match e.event.type:
		"player_lost":
			return "%s is out: %s" % [state.names[e.event.player], Wording.WHY_OUT.get(e.event.reason, "")]
		"turn_began":
			return "--- Turn %d: %s ---" % [table_turn, state.names[e.event.player]]
	return with_names(e.text)


## The mana of whoever decides that will be gone when this step ends, in the order W U B R G C, or nothing.
func fleeting_mana() -> Array:
	for p: Dictionary in state.view.get("players", []):
		if p.id == whose():
			var out: Array = p.get("mana_leaves", [])
			return out if out.any(func(n: int) -> bool: return n > 0) else []
	return []


## Whether this gives mana for nothing but a tap, which can be taken back.
static func only_taps(option: Dictionary) -> bool:
	# The engine's words begin with "Use" if there is something else to pay.
	return choice_of(option) == "tap_for_mana" and option.text.begins_with("Tap ") and not " lose " in option.text


## Whether this option can cost mana.
static func may_cost(option: Dictionary) -> bool:
	return choice_of(option) in ["cast", "cast_as", "activate", "special"]


## What the engine would use to pay for the option with this number, or with -1 for what is being cast: {objects, cost, life},
## with the numbers of everything that is tapped, or nothing. It changes nothing. Wait for the answer.
func payment(option: int) -> Dictionary:
	var answer: Dictionary = engine.handle(seat, _payment_request(option))
	return _payment_in(answer)


func _payment_request(option: int) -> Dictionary:
	var out := {"type": "payment", "revision": state.revision}
	if option >= 0:
		out.option = option
	return out


## Older engines and servers do not know this question.
static func _payment_in(answer: Dictionary) -> Dictionary:
	var out: Variant = answer.get("payment")
	return out if out is Dictionary and out.get("objects") is Array else {}


## The permanents that give mana for nothing but being tapped: {id: options}, with more than one option if the player can
## choose what mana. Without creatures, which may have to fight.
func free_mana() -> Dictionary:
	var out := {}
	if not my_turn_to_choose() or kind_of(state.decision) != "priority":
		return out
	for o: Dictionary in state.decision.options:
		if only_taps(o):
			var card := permanent(object_of(o))
			if card and "creature" not in card.now.types:
				out.get_or_add(card.id, []).append(o)
	return out


## Taps all of these for which there is nothing to choose, at once.
func float_all() -> void:
	var events := []
	while true:
		var single: Array = free_mana().values().filter(func(ways: Array) -> bool: return ways.size() == 1)
		if single.is_empty():
			break
		skip = {}
		ask({"type": "choose", "revision": state.revision, "option": single[0][0].index}, false)
		if problem:
			break
		_tapped = true
		events.append_array(state.events)
	if events or problem:
		changed.emit(events)
		await run()


func _count(event: Dictionary) -> void:
	match event.type:
		"subgame_began":
			_outside.append([table_turn, _had_turn])
			_begin_turns()
		"subgame_ended" when _outside:
			var before: Array = _outside.pop_back()
			table_turn = before[0]
			_had_turn = before[1]
		"game_restarted":
			_begin_turns()
		"turn_began":
			# One more turn right after one's own belongs to the same turn of the table.
			if _had_turn.is_empty() or event.player in _had_turn and event.player != _had_turn[-1]:
				table_turn += 1
				_had_turn.clear()
			if event.player not in _had_turn:
				_had_turn.append(event.player)
		"spell_cast":
			tally[event.player].spells += 1
		"damage":
			if event.to.has("player"):
				tally[event.to.player].damage += event.amount
				highlights.strike(journal.who(event.source), event.to.player, event.amount)
		"mulligan":
			tally[event.player].mulligans += 1
		"player_lost":
			tally[event.player].out = event.reason


func _begin_turns() -> void:
	table_turn = 0
	_had_turn = []
	for one in tally:
		one.mulligans = 0


func choose(option: Dictionary) -> void:
	if not my_turn_to_choose():
		return
	var acts := kind_of(state.decision) == "priority" and choice_of(option) != "pass"
	# Whoever fights on the way to somewhere else may want to use something after it.
	if acts or choice_of(option) in ["attack", "block"] or _way_to_skip() == "there":
		skip = {}
	if acts:
		letting_go = []
	var taps := acts and choice_of(option) == "tap_for_mana"
	ask({"type": "choose", "revision": state.revision, "option": option.index})
	_tapped = _tapped or taps
	await run()


## Tells the engine who fights whom as planned, and that this is all. If the rules want something else, the player
## goes on with what is left.
func confirm_fight() -> void:
	var plan := fight
	if not plan.is_on():
		return
	var hard_to_block := _blocked_by_too_few()
	if hard_to_block:
		# The engine would ask for another one, but not take the first one back.
		plan.note = Wording.needs_more(self, hard_to_block)
		changed.emit([])
		return
	var kind := plan.kind
	var me := whose()
	var steps := plan.steps()
	# Whoever comes from a way to a later step may want to use something after a fight.
	if steps or _way_to_skip() == "there":
		skip = {}
	var left_out: Array[int] = []
	var used: Array[int] = []
	for step: Array in steps:
		var ways: Array = state.decision.options.filter(func(o: Dictionary) -> bool: return object_of(o) == step[0] and aim_of(o) == step[1]) \
			if _still_asks(kind, me) else []
		if ways.is_empty():
			left_out.append(step[0])
			continue
		ask({"type": "choose", "revision": state.revision, "option": ways[0].index})
		if problem:
			break
		used.append(step[0])
	if not problem and _still_asks(kind, me):
		var done: Variant = _find(state.decision.options, "done")
		# Few creatures can block twice. The player hears of it once.
		var again: Array = used.filter(func(id: int) -> bool: return state.decision.options.any(func(o: Dictionary) -> bool: return object_of(o) == id))
		if done != null and left_out.is_empty() and again.is_empty():
			ask({"type": "choose", "revision": state.revision, "option": done.index})
		else:
			fight.note = Wording.unfinished(self, left_out, again)
	await run()


## Asks how the fight would end, if that is not known yet.
func foresee() -> void:
	var wanted := _what_to_foresee()
	if wanted == _foreseen:
		return
	_foreseen = wanted
	outcome = {}
	if wanted:
		var request := {"type": "foresee_fight", "revision": wanted[0]}
		if wanted[1] != null:
			request.plan = wanted[1]
		_ask_outcome(request)


func _ask_outcome(request: Dictionary) -> void:
	var answer: Dictionary = engine.handle(seat, request)
	if answer.get("type") == "fight_foreseen":
		outcome = answer


## [the revision, the plan or null without one], or nothing if there is no fight whose damage is still to come.
func _what_to_foresee() -> Array:
	if fight.is_on():
		var plan := fight.steps().map(func(step: Array) -> Dictionary: return {"creature": step[0], "against": step[1]})
		return [state.revision, plan] if plan or state.view.combat else []
	return [state.revision, null] if state.view.combat and state.view.step in ["declare_attackers", "declare_blockers", "first_strike_damage"] and not is_over() else []


## An attacker that the plan blocks with fewer creatures than it takes, or 0.
func _blocked_by_too_few() -> int:
	if fight.attacks():
		return 0
	for a: Dictionary in fight.combat(state.view.combat):
		# Older servers leave out how many it takes.
		var least: int = a.get("min_blockers", 2 if "menace" in permanent(a.attacker).get("now", {}).get("keywords", []) else 1)
		if a.blockers and a.blockers.size() < least:
			return a.attacker
	return 0


## Whether this player still has to say who attacks or blocks.
func _still_asks(kind: String, me: int) -> bool:
	return state.decision != null and kind_of(state.decision) == kind and whose() == me


## Tells the engine where the cards go and in what order, as planned. It asks for one after the other: first for those
## that do not stay on top, and then for the rest, from the lowest to the highest. If it asks something else in between,
## the player goes on from there.
func confirm_order() -> void:
	var plan := order
	if not plan.is_on():
		return
	var kind := plan.kind
	var me := whose()
	var top := plan.top.duplicate()
	var away := plan.away.duplicate()
	plan.remember()
	var well := true
	if plan.has_two_sides():
		for id: int in away:
			well = well and await _put_next(id, kind, me)
		# After the last card there is nothing to end.
		well = well and (top.is_empty() or await _put_next(-1, kind, me))
	if well and top.size() > 1 and _still_asks("order_top", me) and OrderPlan.same(OrderPlan.cards_in(state.decision), top):
		# The last one that is left goes by itself.
		for i in range(top.size() - 1, 0, -1):
			if not await _put_next(top[i], "order_top", me):
				break
	await run()


## Tells the engine that the hand is kept, and which cards go to the bottom for it. If it asks for more than that, the
## player goes on from there.
func end_mulligan() -> void:
	var plan := mulligan
	if not plan.is_done():
		return
	var me := whose()
	var away := plan.chosen.duplicate()
	var well := true
	if plan.can_go_back:
		var keep: Variant = _find(state.decision.options, "keep")
		well = keep != null and await _take(keep)
	for id: int in away:
		well = well and await _put_next(id, "to_bottom", me)
	await run()


## Chooses this card, or with -1 to be done. Returns whether that went well.
func _put_next(id: int, kind: String, me: int) -> bool:
	var ways: Array = state.decision.options.filter(func(o: Dictionary) -> bool: return object_of(o) == id) if _still_asks(kind, me) else []
	return not ways.is_empty() and await _take(ways[0])


## Chooses this and shows what comes of it, but does not go on from there. Returns whether that went well.
func _take(option: Dictionary) -> bool:
	running = true
	ask({"type": "choose", "revision": state.revision, "option": option.index})
	running = false
	return not problem


func take_back() -> void:
	if my_turn_to_choose():
		ask({"type": "take_back", "revision": state.revision})
		await run()


## Whether the player can go on to a later step now. Not with full control, and not between the first creature that
## they chose to fight and the end of that choice, because the whole fight would be passed.
func can_skip() -> bool:
	return my_turn_to_choose() and not full_control \
		and (kind_of(state.decision) not in FightPlan.KINDS or Wording.fighters(state.view, whose()) + fight.size() + fight.picked.size() == 0)


## Passes until this step, or until the next turn, starting with the question on the table. Stops for anything
## the player can answer, and where they marked a stop, unless `whatever_happens`. Blocks are always asked for.
func skip_to(step := "", whatever_happens := false) -> void:
	if not can_skip():
		return
	skip = {"turn": state.view.turn, "step": step, "whatever_happens": whatever_happens}
	if _way_to_skip() == "before":
		var on: Variant = _find(state.decision.options, {"priority": "pass", "declare_attackers": "done", "look": "done"}.get(kind_of(state.decision), ""))
		if on != null:
			ask({"type": "choose", "revision": state.revision, "option": on.index})
	await run()


## The copies of one trigger or spell that the player could let resolve all at once now. Nothing, if it is only one.
func in_a_row() -> Array:
	if not my_turn_to_choose() or kind_of(state.decision) != "priority" or _find(state.decision.options, "pass") == null:
		return []
	var out := Answers.alike(state.view.stack)
	return out if out.size() > 1 else []


## Lets all of them resolve, until something else happens that can be answered.
func resolve_all() -> void:
	var all := in_a_row()
	if all:
		letting_go = all.map(func(item: Dictionary) -> int: return item.id)
		await choose(_find(state.decision.options, "pass"))


## Whether the next one of them may resolve now as well. Triggers that come of it go along if they have no target. Anything
## else ends it, and so does the last one.
func _lets_go() -> bool:
	if not letting_go:
		return false
	var stack: Array = state.view.stack
	var left := stack.filter(func(item: Dictionary) -> bool: return item.id in letting_go)
	if left.is_empty() or stack.slice(stack.find(left[-1]) + 1).any(func(item: Dictionary) -> bool: return not Answers.is_plain(item)):
		letting_go = []
	return not letting_go.is_empty()


## How long pauses are now.
func _pace() -> float:
	return settings.delay * (1 + hold) * (IN_A_ROW if _lets_go() else 1.0)


## Counts from the next question on: switching it off does not answer the one on the table.
func set_full_control(on: bool) -> void:
	full_control = on
	if on:
		skip = {}
	changed.emit([])


## The steps where the player always wants to be asked, to read and to change.
func stops() -> Dictionary:
	return settings.get_or_add("stop_at", Stops.none())


## The triggered ability that asks now and can be answered for good, see Answers.about.
func asks_again() -> Dictionary:
	return answers.about(state.decision, state.view, whose()) if my_turn_to_choose() else {}


## Gives this answer now, and whenever the same ability asks again. With "" it asks from now on.
func always(answer: String) -> void:
	var one := asks_again()
	if one.is_empty():
		return
	answers.give(one, answer)
	var option: Variant = _find(state.decision.options, answer)
	if option != null:
		await choose(option)
	else:
		changed.emit([])


func concede() -> void:
	ask({"type": "concede"})
	await run()


## What everybody may know about the cards that were never played, once the game is over: {hand, next, left, shown} by seat,
## see "After the game" in the engine's docs/SESSION.md. Empty before, and on a server that does not tell it.
func unplayed() -> Array:
	return state.get("after", [])


## Turns up the next card that this player would have drawn. Each player does so alone. A bot does it for whoever asks.
func turn_up(at := seat) -> void:
	await _after("next_card", at)


## Lets everybody see the hand of this player, and the cards that they turn up.
func show_hand(at := seat) -> void:
	await _after("show_hand", at)


func _after(what: String, at: int) -> void:
	if at != seat:
		engine.handle(at, {"type": what})
	ask({"type": what if at == seat else "look"})


## How much time there is to think: {seat: whose time runs, or -1, free: seconds for this decision, reserve: seconds for the
## whole game by seat}. Nothing without a time limit, as in every game at one computer.
func clock() -> Dictionary:
	return {}


## The time that everybody has at first, in seconds: {free, reserve}, or nothing.
func time_limit() -> Dictionary:
	return {}


## Whether players can show each other feelings here at all.
func has_emotes() -> bool:
	return true


## Whether this player can show one now: there are only a few at once, so that nobody gets tired of them.
func can_emote() -> bool:
	return has_emotes() and _feelings.is_ready()


## Shows one of Emotes to everybody at the table. One of the bots may answer.
func emote(what: String) -> void:
	if not Emotes.WORDS.has(what) or not _feelings.take():
		return
	emoted.emit(seat, what)
	var bots := range(setup.seats.size()).filter(func(at: int) -> bool: return at != seat and is_bot(at))
	var answer := Emotes.answer_to(what)
	if bots and answer:
		await (Engine.get_main_loop() as SceneTree).create_timer(randf_range(0.9, 1.8)).timeout
		_hear(bots.pick_random(), answer)


## Somebody else shows a feeling.
func _hear(at: int, what: String) -> void:
	if not closed and Emotes.WORDS.has(what) and not is_muted(at):
		emoted.emit(at, what)


## Whether nothing is shown of what this player feels, and writes to all. They do not hear of it.
func is_muted(at: int) -> bool:
	return _muted.has(at)


func mute(at: int, on: bool) -> void:
	if on:
		_muted[at] = true
	else:
		_muted.erase(at)


func close() -> void:
	closed = true


## Ends the pause after the last event.
func hurry() -> void:
	_hurried = true


func _pause(seconds: float) -> void:
	var tree: SceneTree = Engine.get_main_loop()
	var until := Time.get_ticks_msec() + (0 if rush else int(seconds * 1000))
	_hurried = false
	await tree.process_frame
	while Time.get_ticks_msec() < until and not _hurried and not closed:
		await tree.process_frame


## Goes on until the player has to decide or the game is over.
func run() -> void:
	if running:
		return
	running = true
	var since := Time.get_ticks_msec()
	while not closed:
		var next: int = engine.waiting_for()
		if next < 0:
			break
		var visible := false
		if is_bot(next):
			if engine.run_bots_on(LONGEST * 1000) == 0 and not engine.thinking:
				problem = engine.problem
				break
			bot_trouble = engine.bot_trouble()
			if engine.only_passed or Time.get_ticks_msec() - since >= LONGEST:
				# Showing what happened takes as long again, so that is for the next picture.
				await _pause(0.0)
				since = Time.get_ticks_msec()
				if engine.only_passed or closed:
					continue
			visible = ask({"type": "look"})
		else:
			var option: Variant = auto_choice()
			if option == null:
				break
			visible = ask({"type": "choose", "revision": state.revision, "option": option.index})
			if problem:
				break
		# Never a whole game between two pictures: everything it shows would start at once.
		if visible or Time.get_ticks_msec() - since > LONGEST:
			await _pause(_pace() if visible else 0.0)
			hold = 0
			since = Time.get_ticks_msec()
	running = false
	if not closed:
		changed.emit([])


## Where the game is on the way to `skip`: "before", "there", or "past" it.
func _way_to_skip() -> String:
	var view: Dictionary = state.view
	if skip.get("turn") != view.turn:
		return "past"
	if skip.step == "":
		return "before"
	var left := STEPS.find(skip.step) - STEPS.find(view.step)
	return "before" if left > 0 else "past" if left < 0 else "there"


## The same with the last main phase of the player's own turn, from where it would end by itself if nothing can be used.
## Whoever goes on to a later step or to the next turn has said so already.
func stops_now() -> Dictionary:
	var out := stops().duplicate(true)
	if settings.get("end_turn", true) and (skip.is_empty() or _way_to_skip() == "past") and not Stops.has(out, "mine", "postcombat_main"):
		Stops.mark(out, "mine", "postcombat_main", true)
	return out


## What the engine may answer for the player: "Answers without asking" in its docs/SESSION.md.
func prefs() -> Dictionary:
	var way: Variant = null
	if skip:
		way = {"turn": skip.turn, "step": skip.step if skip.step else null, "whatever_happens": skip.get("whatever_happens", false)}
	return {"stops": settings.stops, "stop_at": Stops.in_full(stops_now()), "full_control": full_control, "auto_pay": settings.auto_pay, "skip": way}


## The option to take without asking the player, or null to ask.
## The rules offer a decision at every step; most of them are not interesting, and the engine knows which. Only what the
## table does in another way is here: the order of triggers, and `answers`, which can also let a trigger pass.
func auto_choice() -> Variant:
	var decision: Dictionary = state.decision
	var options: Array = decision.options
	if kind_of(decision) == "priority" and _lets_go():
		return _find(options, "pass")
	if not full_control:
		if kind_of(decision) == "order_triggers" and whose() == seat and settings.get("order_triggers", true):
			# The last one on the stack resolves first. So what triggered first also happens first.
			return options[-1]
		var always := answers.of(answers.about(decision, state.view, whose()).get("key", ""))
		if always and not (always == "pass" and _tapped and fleeting_mana()):
			return _find(options, always)
	var option: Variant = engine.handle(seat, {"type": "automatic", "prefs": prefs()}).get("option")
	return options[option] if option != null else null


func _find(options: Array, choice: String) -> Variant:
	for o: Dictionary in options:
		if choice_of(o) == choice:
			return o
	return null
