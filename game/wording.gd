class_name Wording
extends RefCounted
## Short words for the buttons, where the view knows more than the engine's own text.


static func title(text: String) -> String:
	text = text.replace("_", " ")
	return text.left(1).to_upper() + text.substr(1)


## What stands on the button for an option, with signs for mana.
static func button(game: TableGame, option: Dictionary) -> String:
	return Signs.text(_button(game, option))


static func _button(game: TableGame, option: Dictionary) -> String:
	var choice := TableGame.parts(option.choice)
	var view: Dictionary = game.state.view
	var kind := TableGame.kind_of(game.state.decision)
	var details := TableGame.details_of(game.state.decision)
	match choice[0]:
		"cast", "cast_as":
			var id: int = choice[1] if choice[0] == "cast" else choice[1].object
			var way: int = 0 if choice[0] == "cast" else choice[1].way
			for c: Dictionary in view.casting:
				if c.object == id and c.way == way:
					var by: String = " with %s" % c.by if c.by else ""
					return "%s%s: %s" % [game.with_names(option.text), by if by not in option.text else "", c.price]
		"pass":
			if view.stack:
				return "Let %s resolve" % view.stack[-1].name
			if view.active != view.viewer:
				return "Continue"
			return {"precombat_main": "Go to combat", "postcombat_main": "End turn"}.get(view.step, "Continue")
		"done":
			var fighting := fighters(view)
			match kind:
				"declare_attackers":
					return "Attack with %d" % fighting if fighting else "No attack"
				"declare_blockers":
					return "Confirm blocks" if fighting else "No blocks"
				"choose_copy":
					return "Copy nothing"
				"search":
					return "Take nothing"
		"keep":
			return "Keep this hand"
		"mulligan":
			return "Take a mulligan"
		"yes":
			if details.get("cost") is String:
				return "Pay %s" % details.cost
	return title(game.with_names(option.text))


const WHY_OUT := {
	"life": "no life left", "empty_library": "no cards left to draw", "poison": "poison", "commander_damage": "commander damage",
	"conceded": "gave up", "effect": "a card said so",
}


## "You win!", for the end of the game.
static func result(game: TableGame) -> String:
	var result: Variant = game.state.view.result
	if not result is Dictionary:
		return "The game is a draw."
	return "You win!" if result.won == game.seat and not game.is_bot(game.seat) else "%s wins." % game.state.names[result.won]


## Whether this ends a fight without having taken part in it. That should not happen by accident.
static func gives_up(game: TableGame, option: Dictionary) -> bool:
	return TableGame.choice_of(option) == "done" and TableGame.kind_of(game.state.decision) in ["declare_attackers", "declare_blockers"] \
		and fighters(game.state.view) == 0


static func question(game: TableGame) -> String:
	var view: Dictionary = game.state.view
	var decision: Dictionary = game.state.decision
	match TableGame.kind_of(decision):
		"priority":
			if view.stack and view.stack[-1].controller != view.viewer:
				return "%s is using %s. Respond?" % [game.state.names[view.stack[-1].controller], view.stack[-1].name]
			var whose: String = "Your move." if view.active == view.viewer else "%s's turn." % game.state.names[view.active]
			return whose + " Click or drag a glowing card to use it."
		"declare_attackers":
			if game.defenders().size() > 1:
				return "Click your creatures to attack %s, or drag them onto somebody." % game.name_of(game.defender())
			return "Click your creatures to attack."
		"declare_blockers":
			return "Click your creatures to block, or drag them onto an attacker."
		"mulligan":
			return "Keep this hand?"
	return Signs.text(game.with_names(decision.question))


## How many creatures of the viewer attack or block.
static func fighters(view: Dictionary) -> int:
	var count := 0
	for c: Dictionary in view.battlefield:
		if c.now.controller != view.viewer:
			continue
		for a: Dictionary in view.combat:
			if a.attacker == c.id or c.id in a.blockers:
				count += 1
				break
	return count


static func type_line(now: Dictionary, token := false) -> String:
	var left: Array = (now.get("supertypes", []) + now.get("types", [])).map(title)
	var line := ("Token " if token else "") + " ".join(PackedStringArray(left))
	var right: Array = now.get("subtypes", [])
	return line + (" – " + " ".join(PackedStringArray(right)) if right else "")


static func strength(card: Dictionary) -> String:
	var now: Dictionary = card.now
	if "creature" in now.types:
		return "%s/%s" % [now.power, now.toughness]
	if "planeswalker" in now.types and card.counters.has("loyalty"):
		return "♦%s" % card.counters.loyalty
	return ""
