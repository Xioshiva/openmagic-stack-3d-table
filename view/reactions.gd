class_name Reactions
extends RefCounted
## What the events of the game mean to everybody at the table: who is proud, who starts back, who strikes the table. This only
## reads the engine's messages. TableStory passes it on to the characters, see TableCharacter.react.

## Of two things that happen soon after each other, only one that matters clearly more ends what somebody does because of the
## first one: by so much, within so many seconds.
const MORE := 0.15
const LASTS := 2.2
## Below this, something happens to somebody every turn, and nobody moves.
const LEAST := 0.3

## Who had what on the stack: {item: seat}.
var _whose := {}
## Who reacted when and how strongly: {seat: [until when in milliseconds, how strongly]}.
var _last := {}


## What everybody does because of these events, as `judge` says it. `now` is in milliseconds.
func to(events: Array, view: Dictionary, card_of: Callable, now: int) -> Dictionary:
	for e: Dictionary in events:
		if e.event.type in ["spell_cast", "ability_activated", "ability_triggered", "stack_copied"]:
			_whose[e.event.get("spell", e.event.get("item"))] = e.event.player
	var out := calmly(judge(events, view, card_of, _whose), now)
	if view.stack.is_empty():
		_whose.clear()
	return out


## What these events mean: {seat: {"what": one of TableCharacter.REACTIONS, "power": from 0 to 1, "wait": seconds}}. `card_of`
## gives a card by its number as it is now or was when it was last seen, or null. `whose` says who had what on the stack.
static func judge(events: Array, view: Dictionary, card_of: Callable, whose := {}) -> Dictionary:
	var out := {}
	var seats := range(view.players.size()).filter(func(seat: int) -> bool: return not view.players[seat].lost)
	var mean := func(seat: int, what: String, power: float, wait := 0.0) -> void:
		if seat in seats and power >= LEAST and power > out.get(seat, {"power": 0.0}).power:
			out[seat] = {"what": what, "power": minf(power, 1.0), "wait": wait}
	var others := func(but: int, what: String, power: float, wait := 0.0) -> void:
		for seat: int in seats:
			if seat != but:
				mean.call(seat, what, power, wait)
	var before := _lives_before(events, view)
	var doer := -1  # whose spell or ability it was
	var hurt := {}  # {seat: {by whom: how much}}
	var fell := {}  # {seat: how much its creatures were worth that are gone}
	var gone := 0
	var drew := {}
	var made := {}
	for e: Dictionary in events:
		if e.event.type == "resolved":
			doer = whose.get(e.event.item, -1)
	for e: Dictionary in events:
		var about: Dictionary = e.event
		match about.type:
			"countered":
				var caster: int = whose.get(about.item, -1)
				mean.call(caster, "foiled", 0.75)
				if doer != caster:
					mean.call(doer, "gleeful", 0.65, 0.2)
			"did_not_resolve":
				mean.call(whose.get(about.item, -1), "puzzled", 0.5)
			"damage":
				if about.to.has("player"):
					var by: Variant = card_of.call(about.source)
					var who := _controller(by) if by != null else -1
					var all: Dictionary = hurt.get_or_add(about.to.player, {})
					all[who] = all.get(who, 0) + about.amount
			"moved":
				var card: Variant = card_of.call(about.new if about.to == "battlefield" else about.old)
				if card == null or "creature" not in card.now.types:
					continue
				if about.to == "battlefield":
					mean.call(_controller(card), "proud", _worth(card), 0.9)
					others.call(_controller(card), "curious" if card.get("commander", false) else "amazed", _worth(card) - 0.1, 0.9)
				elif about.from == "battlefield":
					gone += 1
					fell[_controller(card)] = fell.get(_controller(card), 0.0) + 0.12 + 0.75 * maxf(_worth(card), 0.05 * _power(card))
			"token_created":
				made[about.controller] = made.get(about.controller, 0) + 1
			"drew":
				drew[about.player] = drew.get(about.player, 0) + 1
			"life_gained":
				if about.amount >= 4:
					mean.call(about.player, "relieved", 0.25 + 0.04 * about.amount)
			"player_lost":
				others.call(about.player, "amazed", 0.7, 0.4)
			"attackers_declared":
				var comes := {}
				for attack: Dictionary in view.get("combat", []):
					var who: Variant = card_of.call(attack.attacker)
					var seat: int = attack.defender.get("player", -1)
					comes[seat] = comes.get(seat, 0) + (_power(who) if who != null else 0)
				for seat: int in comes:
					if seat in seats:
						# A fright is for what could end the game, or nearly.
						mean.call(seat, "hurt", 0.9 * comes[seat] / maxf(before[seat], 1), 0.35)
	for seat: int in hurt:
		var all := 0
		for by: int in hurt[seat]:
			all += hurt[seat][by]
			if by != seat:
				mean.call(by, "cheers", 0.1 + 0.035 * hurt[seat][by] + 0.9 * hurt[seat][by] / maxf(before[seat], 1), 0.3)
		mean.call(seat, "hurt", 0.1 + 0.03 * all + 1.1 * all / maxf(before[seat], 1), 0.25)
		others.call(seat, "amazed", 0.03 * all + 0.7 * all / maxf(before[seat], 1), 0.35)
	for seat: int in fell:
		# Who did that to themselves wanted it.
		if seat != doer:
			mean.call(seat, "cross", fell[seat], 0.3)
	if gone >= 4:
		mean.call(doer, "gleeful", 0.5 + 0.06 * gone, 0.5)
		others.call(doer, "amazed", 0.5 + 0.06 * gone, 0.3)
	for seat: int in made:
		if made[seat] >= 3:
			mean.call(seat, "proud", 0.3 + 0.07 * made[seat], 0.3)
			others.call(seat, "amazed", 0.15 + 0.06 * made[seat], 0.4)
	for seat: int in drew:
		if drew[seat] >= 3:
			mean.call(seat, "gleeful", 0.25 + 0.1 * drew[seat], 0.5)
	return out


## How much life everybody had before these events.
static func _lives_before(events: Array, view: Dictionary) -> Array:
	var out: Array = view.players.map(func(p: Dictionary) -> int: return p.life)
	for e: Dictionary in events:
		if e.event.type in ["life_lost", "life_gained"]:
			out[e.event.player] += e.event.amount if e.event.type == "life_lost" else -e.event.amount
	return out


static func _controller(card: Dictionary) -> int:
	return card.now.get("controller", card.owner)


static func _power(card: Dictionary) -> int:
	return maxi(card.now.power, 0) if card.now.get("power") != null else 0


## How much it means that this creature is there, from 0 to 1.
static func _worth(card: Dictionary) -> float:
	var large := clampf(0.35 + 0.1 * (_power(card) - 5), 0.0, 0.95) if _power(card) >= 5 else 0.0
	return maxf(large, 0.72 if card.get("commander", false) else 0.0)


## Leaves out whoever is still busy with something that mattered as much. `now` is in milliseconds.
func calmly(all: Dictionary, now: int) -> Dictionary:
	var out := {}
	for seat: int in all:
		var last: Array = _last.get(seat, [0, 0.0])
		if now >= last[0] or all[seat].power > last[1] + MORE:
			_last[seat] = [now + roundi((all[seat].wait + LASTS) * 1000), all[seat].power]
			out[seat] = all[seat]
	return out
