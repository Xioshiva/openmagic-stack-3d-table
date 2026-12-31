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
					var words := game.with_names(option.text)
					# The side that is cast, which is not always the one that lies there.
					if c.get("name") and c.get("face_down") == null and c.name not in words:
						words = "Cast %s" % c.name
					var by: String = " with %s" % c.by if c.by else ""
					return "%s%s: %s" % [words, by if by not in option.text else "", c.price]
		"pass":
			if view.stack:
				return "Let %s resolve" % view.stack[-1].name
			if view.active != game.whose():
				return "Continue"
			return {"precombat_main": "Go to combat", "postcombat_main": "End turn"}.get(view.step, "Continue")
		"done":
			var fighting := fighters(view, game.whose())
			match kind:
				"declare_attackers":
					return "Attack with %d" % fighting if fighting else "No attack"
				"declare_blockers":
					return "Confirm blocks" if fighting else "No blocks"
				"form_bands":
					return "No more bands" if view.combat.any(func(a: Dictionary) -> bool: return a.get("band") != null) else "No band"
				"choose_copy":
					return "Copy nothing"
				"search":
					return "Take nothing"
				"companion":
					return "No companion"
				"assist":
					return "Pay alone"
		"band":
			var with := TableGame.band_of(view, choice[1].with)
			return "%s with %s" % [_name(game, choice[1].creature), " and ".join((with if with else [choice[1].with]).map(func(id: int) -> String: return _name(game, id)))]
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


## Said when a turn begins that we play, or that is ours. Otherwise nothing.
static func new_turn(game: TableGame, player: int) -> String:
	var by: Variant = game.state.view.players[player].get("controlled_by")
	if player == game.seat:
		return "Your turn" if by == null else "%s plays your turn" % game.state.names[by]
	return "You play %s's turn" % game.state.names[player] if by == game.seat else ""


## Whether this ends a fight without having taken part in it, or leaves the companion at home. That should
## not happen by accident.
static func gives_up(game: TableGame, option: Dictionary) -> bool:
	if TableGame.kind_of(game.state.decision) == "companion":
		return TableGame.choice_of(option) == "done"
	return TableGame.choice_of(option) == "done" and TableGame.kind_of(game.state.decision) in ["declare_attackers", "declare_blockers"] \
		and fighters(game.state.view, game.whose()) == 0


static func question(game: TableGame) -> String:
	var whose := game.whose()
	return _question(game, whose) if whose == game.seat else "You decide for %s. %s" % [game.state.names[whose], _question(game, whose)]


static func _question(game: TableGame, me: int) -> String:
	var view: Dictionary = game.state.view
	var decision: Dictionary = game.state.decision
	var your := "your" if me == game.seat else "their"
	match TableGame.kind_of(decision):
		"priority":
			if view.stack and view.stack[-1].controller != me:
				return "%s is using %s. Respond?" % [game.state.names[view.stack[-1].controller], view.stack[-1].name]
			var turn: String = "%s's turn. " % game.state.names[view.active] if view.active != me else "Your move. " if me == game.seat else ""
			# At a stop, or with full control.
			if decision.options.all(func(o: Dictionary) -> bool: return TableGame.choice_of(o) == "pass"):
				var step: String = Stops.NAMES.get(Stops.SHARES.get(view.step, view.step), view.step).to_lower()
				return "%s turn, %s. You can use nothing now." % ["Your" if view.active == me and me == game.seat else "%s's" % game.state.names[view.active], step]
			return turn + "Click or drag a glowing card to use it."
		"declare_attackers":
			if game.defenders().size() > 1:
				return "Click %s creatures to attack %s. Click another player to attack them instead, or drag a creature there." % [your, game.name_of(game.defender())]
			return "Click %s creatures to attack." % your
		"declare_blockers":
			return "Click %s creatures to block, or drag them onto an attacker." % your
		"form_bands":
			return "Do some attack as a band? Whoever blocks one of them blocks them all. Click a creature, or drag it onto another one."
		"mulligan":
			return "Keep this hand?"
		"choose":
			var card := game.permanent(TableGame.details_of(decision).get("source", -1))
			if card and "battle" in card.now.types and card.get("protector") == null:
				return "Who protects %s? Everyone else can attack it." % card.now.name
	return Signs.text(game.with_names(decision.question).trim_prefix("For %s: " % game.state.names[me]))


## What stands on the button for somebody or something to attack.
static func target(game: TableGame, target: Dictionary) -> String:
	var card := game.permanent(target.get("object", -1))
	if not card:
		return game.name_of(target)
	var words := "%s %s" % [card.now.name, strength(card)]
	return words if game.state.names.size() == 2 else "%s (%s)" % [words, game.state.names[TableLayout.side_of(card)]]


static func _name(game: TableGame, id: int) -> String:
	return game.permanent(id).get("now", {}).get("name", "?")


## The names of the others in its band.
static func mates(game: TableGame, id: int) -> Array:
	return TableGame.band_of(game.state.view, id).filter(func(other: int) -> bool: return other != id).map(func(other: int) -> String: return _name(game, other))


## What is special about a permanent now, beyond its own words. `me` is the seat that reads it, and `band`
## holds the names of those it attacks with.
static func about(card: Dictionary, names: Array, me: int, band := []) -> PackedStringArray:
	var out := PackedStringArray()
	if band:
		out.append("In a band with %s: whoever blocks one of them blocks them all." % " and ".join(band))
	if card.has("phased_out"):
		out.append("Phased out: for now it is as if it were not there.")
	var protector: Variant = card.get("protector")
	if protector != null:
		out.append("You protect it. The others can attack it." if protector == me else "%s protects it. You can attack it." % names[protector])
		if "Siege" in card.now.get("subtypes", []):
			var whose: int = card.now.controller
			out.append("Once its defense is gone, %s may cast its other side." % ("you" if whose == me else names[whose]))
	return out


## How many creatures of this seat attack or block.
static func fighters(view: Dictionary, seat: int) -> int:
	var count := 0
	for c: Dictionary in view.battlefield:
		if c.now.controller != seat:
			continue
		for a: Dictionary in view.combat:
			if a.attacker == c.id or c.id in a.blockers:
				count += 1
				break
	return count


## The two sides or halves of a card have lines of their own.
static func rules(text: String) -> String:
	return text.replace(" // ", "\n")


static func type_line(now: Dictionary, token := false) -> String:
	var left: Array = (now.get("supertypes", []) + now.get("types", [])).map(title)
	var line := ("Token " if token else "") + " ".join(PackedStringArray(left))
	var right: Array = now.get("subtypes", [])
	return line + (" – " + " ".join(PackedStringArray(right)) if right else "")


static func has_summoning_sickness(card: Dictionary) -> bool:
	return card.sick and "creature" in card.now.types and "haste" not in card.now.keywords


static func strength(card: Dictionary) -> String:
	var now: Dictionary = card.now
	var out := PackedStringArray()
	if "creature" in now.types:
		out.append("%s/%s" % [now.power, now.toughness])
	if "planeswalker" in now.types and card.counters.has("loyalty"):
		out.append("♦%s" % card.counters.loyalty)
	if "battle" in now.types and card.counters.has("defense"):
		out.append("▼%s" % card.counters.defense)
	return " ".join(out)


## The same for a card that is not in play, from the engine's definition of it.
static func printed_strength(printed: Dictionary) -> String:
	if printed.get("power") != null:
		return "%s/%s" % [printed.power, printed.toughness]
	if printed.get("loyalty") != null:
		return "♦%s" % printed.loyalty
	return "▼%s" % printed.defense if printed.get("defense") != null else ""
