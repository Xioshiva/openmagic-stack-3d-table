class_name Stops
extends RefCounted
## Steps of a turn where the game always waits for the player, kept in the settings as
## {"mine": [steps], "theirs": [steps]}: for the player's own turns and for those of others.

## Every step where somebody gets to act, with what to call it. Nobody does in the untap step.
const NAMES := {
	"upkeep": "Upkeep step", "draw": "Draw step", "precombat_main": "First main phase", "begin_combat": "Beginning of combat",
	"declare_attackers": "Attackers", "declare_blockers": "Blockers", "combat_damage": "Combat damage", "end_combat": "End of combat",
	"postcombat_main": "Second main phase", "end": "End step",
}
## Steps that share the mark of another one.
const SHARES := {"first_strike_damage": "combat_damage", "cleanup": "end"}


static func none() -> Dictionary:
	return {"mine": [], "theirs": []}


## What of `saved` can be used, whatever it is.
static func known(saved: Variant) -> Dictionary:
	var out := none()
	for whose: String in out:
		var steps: Variant = saved.get(whose) if saved is Dictionary else null
		out[whose] = NAMES.keys().filter(func(step: String) -> bool: return steps is Array and step in steps)
	return out


static func has(stops: Dictionary, whose: String, step: String) -> bool:
	return SHARES.get(step, step) in stops.get(whose, [])


static func mark(stops: Dictionary, whose: String, step: String, on: bool) -> void:
	var steps: Array = stops.get_or_add(whose, [])
	steps.erase(step)
	if on:
		steps.append(step)


## The same with every step by its own name, for the engine.
static func in_full(stops: Dictionary) -> Dictionary:
	var out := {}
	for whose: String in none():
		out[whose] = (NAMES.keys() + SHARES.keys()).filter(func(step: String) -> bool: return has(stops, whose, step))
	return out
