class_name TableGame
extends RefCounted
## Runs one game through the engine's messages (docs/SESSION.md): bots, passing when there is
## nothing to do, and the log. Knows nothing about the screen, so another view can reuse it.

## Something visible happened. `events` are the engine's events since the last time.
signal changed(events: Array)

const STEPS: Array[String] = [
	"untap", "upkeep", "draw", "precombat_main", "begin_combat", "declare_attackers", "declare_blockers",
	"first_strike_damage", "combat_damage", "end_combat", "postcombat_main", "end", "cleanup",
]

## The RulesEngine of the extension, with a game that was started.
var engine: RefCounted
var setup: Dictionary
## The seat we look from.
var seat := 0
## stops: "useful", "possible" or "always", see auto_choice.
## auto_pay: let the engine pay mana costs, unless it costs life.
## delay: the pause after each visible event, in seconds.
var settings := {"stops": "useful", "auto_pay": true, "delay": 0.55}

var state := {}
var log: Array[String] = []
var problem := ""
## {turn, step}: where the player wants to go on to. Without `step`, to the next turn.
var skip := {}
var running := false
var closed := false

var _seen := 0


func _init(with_engine: RefCounted, with_setup: Dictionary) -> void:
	engine = with_engine
	setup = with_setup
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


func is_bot(at: int) -> bool:
	return setup.seats[at].get("bot") != null


func is_over() -> bool:
	return state.view.result != null


## True when the player has to decide now.
func my_turn_to_choose() -> bool:
	return not running and not is_bot(seat) and state.decision != null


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
	state = answer
	_seen = answer.seen
	var visible := false
	for e: Dictionary in answer.events:
		if e.text:
			visible = true
			log.append(with_names(e.text))
	if tell:
		changed.emit(answer.events)
	return visible


func choose(option: Dictionary) -> void:
	if not my_turn_to_choose():
		return
	var acts := kind_of(state.decision) == "priority" and choice_of(option) != "pass"
	if acts or _way_to_skip() == "there":
		skip = {}
	ask({"type": "choose", "revision": state.revision, "option": option.index})
	await run()


## The attacks that are left to declare. Empty when the player has to say what to attack.
func attacks() -> Array:
	if not my_turn_to_choose():
		return []
	var all: Array = state.decision.options.filter(func(o: Dictionary) -> bool: return choice_of(o) == "attack")
	for o: Dictionary in all:
		if o.choice.attack.defender != all[0].choice.attack.defender:
			return []
	return all


## The engine ends the declaration when no attacker is left to add.
func attack_with_all() -> void:
	var left := attacks()
	while not left.is_empty():
		ask({"type": "choose", "revision": state.revision, "option": left[0].index})
		if problem:
			break
		left = attacks()
	await run()


func take_back() -> void:
	if my_turn_to_choose():
		ask({"type": "take_back", "revision": state.revision})
		await run()


## Passes until this step, or until the next turn. Stops for anything the player can answer.
func skip_to(step := "") -> void:
	if my_turn_to_choose():
		skip = {"turn": state.view.turn, "step": step}
		await run()


func concede() -> void:
	ask({"type": "concede"})
	await run()


func close() -> void:
	closed = true


## Goes on until the player has to decide or the game is over.
func run() -> void:
	if running:
		return
	running = true
	while not closed:
		var next: int = engine.waiting_for()
		if next < 0:
			break
		var visible := false
		if is_bot(next):
			if engine.run_bots(1) == 0:
				problem = engine.problem
				break
			visible = ask({"type": "look"})
		else:
			var option: Variant = auto_choice()
			if option == null:
				break
			visible = ask({"type": "choose", "revision": state.revision, "option": option.index})
			if problem:
				break
		if visible and settings.delay > 0:
			await Engine.get_main_loop().create_timer(settings.delay).timeout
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


## The option to take without asking the player, or null to ask.
## The rules offer a decision at every step; most of them are not interesting.
func auto_choice() -> Variant:
	var decision: Dictionary = state.decision
	var view: Dictionary = state.view
	var options: Array = decision.options
	var kind := kind_of(decision)
	var way := _way_to_skip()
	var skipping := way == "before"

	if kind == "pay_mana":
		var costs_life: bool = details_of(decision).get("life", 0) > 0
		return _find(options, "auto_pay") if settings.auto_pay and not costs_life else null
	if kind == "declare_attackers" and skipping:
		return _find(options, "done")
	if kind != "priority":
		return options[0] if options.size() == 1 and choice_of(options[0]) == "done" else null

	var pass_on: Variant = _find(options, "pass")
	var can_act := options.any(func(o: Dictionary) -> bool: return choice_of(o) not in ["pass", "tap_for_mana"])
	var top: Variant = view.stack[-1] if view.stack else null
	var theirs: bool = top != null and top.controller != seat
	if skipping:
		return null if theirs and can_act else pass_on
	if settings.stops == "always" or way == "there":
		return null
	if not can_act:
		return pass_on
	if settings.stops == "possible":
		return null
	if top != null:
		return null if theirs else pass_on
	var useful := ["precombat_main", "declare_blockers", "postcombat_main"] if view.active == seat \
		else ["declare_attackers", "declare_blockers", "end"]
	return null if view.step in useful else pass_on


func _find(options: Array, choice: String) -> Variant:
	for o: Dictionary in options:
		if choice_of(o) == choice:
			return o
	return null
