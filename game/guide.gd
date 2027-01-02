class_name Guide
extends RefCounted
## Hints for somebody's first game: what one can do now and why, the first times that it comes up. It only reads the
## game, and what it says is shown above the question. The game in the browser gives the same advice.

## In how many turns the same hint is given.
const OFTEN := 2
## These are given whenever they fit, because without them one wastes cards.
const ALWAYS := ["later", "trick"]
const HINTS := {
	"good_hand": "You win by bringing the other player from 20 life to 0. These are your first cards. Lands pay for all the others. You have {lands}, which is a good start, so keep this hand.",
	"bad_hand": "You win by bringing the other player from 20 life to 0. These are your first cards. Lands pay for all the others. You have {lands}, and two to four would be better, so you may take a new hand. That costs you one card.",
	"land": "Click {cards} in your hand, or drag it onto the table. You may play one land in each of your turns. It stays there and pays for your cards, once in every turn.",
	"creature": "You can pay for the cards that glow. Click a creature, or drag it onto the table, and your lands pay for it. The two numbers on it are the damage that it deals and the damage that destroys it.",
	"cast": "You can also pay for {cards}. Point at it to read what it does. If that helps you now, click it or drag it onto the table.",
	"later": "You could pay for {cards}, but it is an instant: you can use it at any time, also in the middle of a fight or in somebody else's turn. It is worth more there, so go on without it.",
	"trick": "Now it is clear who fights whom, and no damage has been dealt yet. That is the best moment for {cards}: click it, and then one of your creatures that fight.",
	"rest": "A creature that has just come can't attack before your next turn, but it can block from now on. Go on with the button when you have done all you want.",
	"fight": "Go on to combat with the button when you have done all you want here. After the fight you can cast more.",
	"attack": "Click every creature that should attack, and then the button. Each attacker that nobody blocks takes as much life as the first of its two numbers says. Attackers are tapped, so they can't block until your next turn.",
	"block": "You are attacked. Click one of your creatures and then an attacker, and the two fight each other. What nobody blocks costs you life. You don't have to block.",
	"target": "This needs a target. Click one of the cards or players that light up.",
	"answer": "What the other player does waits in the middle, and has not happened yet. First you may answer with {cards}, which then happens before it. Or you let it happen.",
	"coming": "What the other player does waits in the middle, and has not happened yet. You have nothing to answer it with now, so read what it does and go on.",
	"theirs": "It is the turn of the other player, but instants can be used at any time. {key} goes on until something happens.",
	"end": "When there is nothing more that you want to do, end your turn with the button. The other player then does the same as you: a land, creatures, an attack. In your next turn you draw a card and can use your lands again.",
	"look": "Point at a card to read it. Click the name or the life of a player, or press {key}, to see all their cards up close. At the top right you choose from where you look. The options list all keys.",
}
## From the second turn on, where there is more to say or less.
const AGAIN := {
	"land": "Play your land for this turn first.",
	"creature": "You have the mana for another creature.",
	"later": "Keep {cards} for a fight, and go on.",
	"trick": "You can use {cards} before the damage is dealt, or go on without it.",
	"attack": "Attack with creatures that are stronger than those on the other side, or that nobody there can block.",
	"block": "Block if your creature wins or survives the fight. What nobody blocks costs you life.",
}
## The keys in them.
const KEYS := {"theirs": "pass_on", "look": "cards_large"}
const NUMBERS := ["none", "one", "two", "three", "four", "five", "six", "seven"]

## In which turns each hint was given: {hint: {turn: true}}
var _given := {}


## What to say at this question, or "".
func hint(game: TableGame) -> String:
	if not game.my_turn_to_choose() or game.is_bot(game.seat):
		return ""
	var turn: int = game.state.view.turn
	for one: Array in _fitting(game):
		var name: String = one[0]
		var turns: Dictionary = _given.get_or_add(name, {})
		if turns.size() < OFTEN or turns.has(turn) or name in ALWAYS:
			turns[turn] = true
			var words: String = HINTS[name] if turns.keys()[0] == turn else AGAIN.get(name, HINTS[name])
			return words.format({"cards": listed(one[1]), "lands": NUMBERS[mini(one[1].size(), 7)], "key": OptionList.name_of(KEYS[name]) if KEYS.has(name) else ""})
	return ""


## The names of these cards, each of them once.
static func listed(cards: Array) -> String:
	var names: Array[String] = []
	for c: Dictionary in cards:
		if c.now.name not in names:
			names.append(c.now.name)
	return names[0] if names.size() == 1 else " or ".join([", ".join(names.slice(0, -1)), names[-1]]) if names else ""


## The hints that fit to this question, the most important one first, each with the cards that it is about.
static func _fitting(game: TableGame) -> Array:
	var view: Dictionary = game.state.view
	var decision: Dictionary = game.state.decision
	match TableGame.kind_of(decision):
		"mulligan":
			var lands: Array = view.hand.filter(func(c: Dictionary) -> bool: return "land" in c.now.types)
			return [["good_hand" if lands.size() in [2, 3, 4] else "bad_hand", lands]]
		"declare_attackers":
			return [["attack", []]]
		"declare_blockers":
			return [["block", []]]
		"choose_target":
			return [["target", []]]
		"priority":
			var playable := _in_hand(game, "play_land")
			var usable := _in_hand(game, "cast")
			if view.stack:
				return [] if view.stack[-1].controller == game.seat else [["answer", usable] if usable else ["coming", []]]
			if view.step == "declare_blockers" and usable:
				return [["trick", usable]]
			if view.active != game.seat:
				return [["theirs", []]]
			var out := []
			if playable:
				out.append(["land", playable])
			if usable.any(func(c: Dictionary) -> bool: return "creature" in c.now.types):
				out.append(["creature", []])
			# An instant on an empty table is mostly wasted.
			var slow := usable.filter(func(c: Dictionary) -> bool: return "instant" not in c.now.types and "creature" not in c.now.types)
			if slow:
				out.append(["cast", slow])
			elif usable and not out:
				out.append(["later", usable])
			if view.step == "precombat_main":
				var mine: Array = view.battlefield.filter(func(c: Dictionary) -> bool: return c.now.controller == game.seat and "creature" in c.now.types)
				if mine.any(func(c: Dictionary) -> bool: return not c.tapped and not Wording.has_summoning_sickness(c)):
					out.append(["fight", []])
				elif mine:
					out.append(["rest", []])
			elif view.step == "postcombat_main":
				out.append(["end", []])
			return out + [["look", []]]
	return []


## The cards in the own hand with which the player can do this now.
static func _in_hand(game: TableGame, what: String) -> Array:
	var can := {}
	for o: Dictionary in game.state.decision.options:
		if TableGame.choice_of(o).begins_with(what):
			can[TableGame.object_of(o)] = true
	return game.state.view.hand.filter(func(c: Dictionary) -> bool: return can.has(c.id))
