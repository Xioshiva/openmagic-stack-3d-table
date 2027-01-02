class_name Guide
extends RefCounted
## Hints for somebody's first game: what one can do now and why, the first times that it comes up. It only reads the
## game, and what it says is shown above the question.

## In how many turns the same hint is given.
const OFTEN := 2
const HINTS := {
	"mulligan": "You win by bringing the other player from 20 life to 0. These are your first seven cards. Lands pay for all the others, so keep a hand with two to five of them. Otherwise take a new hand, which costs you one card.",
	"land": "Once in each of your turns you can play a land. Click one that glows in your hand, or drag it onto the table. With more lands you can pay for larger things.",
	"cast": "You can pay for the cards that glow, by tapping your lands. The table does that for you. Click a card, or drag it onto the table. Creatures stay there and fight for you. Most other spells do what they say and are gone.",
	"rest": "A creature that has just come can't attack before your next turn, but it can block. Go on with the button when you have done all you want.",
	"fight": "Go on to combat with the button when you have done all you want here. After the fight you can cast more.",
	"attack": "Click the creatures that should attack, and then the button. The two numbers on a creature are the damage it deals and the damage that kills it. Attackers are tapped, so they can't block in the next turn of the other player.",
	"block": "You are attacked. Click one of your creatures and then an attacker, and the two fight each other. What nobody blocks costs you life. You don't have to block.",
	"target": "This needs a target. Click one of the cards or players that light up.",
	"answer": "What the other player does waits in the middle, so that you can answer with an instant first. If you don't want to, let it happen.",
	"theirs": "It is the turn of the other player, but instants can be cast at any time. %s goes on until something happens.",
	"end": "After the fight you can still play a land and cast cards. Then end your turn with the button. At its end you may keep seven cards.",
	"look": "Point at a card to read it. Click the name or the life of a player, or press %s, to see all their cards up close. At the top right you choose from where you look. The options list all keys.",
}
## The keys in them.
const KEYS := {"theirs": "pass_on", "look": "cards_large"}

## In which turns each hint was given: {hint: {turn: true}}
var _given := {}


## What to say at this question, or "".
func hint(game: TableGame) -> String:
	if not game.my_turn_to_choose() or game.is_bot(game.seat):
		return ""
	var turn: int = game.state.view.turn
	for name: String in _fitting(game):
		var turns: Dictionary = _given.get_or_add(name, {})
		if turns.size() < OFTEN or turns.has(turn):
			turns[turn] = true
			return HINTS[name] % OptionList.name_of(KEYS[name]) if KEYS.has(name) else HINTS[name]
	return ""


## The hints that fit to this question, the most important one first.
static func _fitting(game: TableGame) -> Array:
	var view: Dictionary = game.state.view
	var decision: Dictionary = game.state.decision
	match TableGame.kind_of(decision):
		"mulligan":
			return ["mulligan"]
		"declare_attackers":
			return ["attack"]
		"declare_blockers":
			return ["block"]
		"choose_target":
			return ["target"]
		"priority":
			if view.stack:
				return ["answer"] if view.stack[-1].controller != game.seat else []
			if view.active != game.seat:
				return ["theirs"]
			var ways: Array = decision.options.map(TableGame.choice_of)
			var out := []
			if ways.any(func(way: String) -> bool: return way.begins_with("play_land")):
				out.append("land")
			if ways.any(func(way: String) -> bool: return way.begins_with("cast")):
				out.append("cast")
			if view.step == "precombat_main":
				var mine: Array = view.battlefield.filter(func(c: Dictionary) -> bool: return c.now.controller == game.seat and "creature" in c.now.types)
				if mine.any(func(c: Dictionary) -> bool: return not c.tapped and not Wording.has_summoning_sickness(c)):
					out.append("fight")
				elif mine:
					out.append("rest")
			elif view.step == "postcombat_main":
				out.append("end")
			return out + ["look"]
	return []
