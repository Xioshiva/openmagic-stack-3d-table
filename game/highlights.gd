class_name Highlights
extends RefCounted
## What stands out in a game, to tell at its end: who dealt the most damage, the biggest creature and the longest turn.

## What each seat dealt to other players, and the cards that did it: {all: 12, by: {name: [8, number of the card]}}
var dealt: Array[Dictionary] = []
## The biggest creature that was on the battlefield: {name, card, power, toughness, seat}, or nothing. `card` is its number.
var biggest := {}


func _init(players: int) -> void:
	for i in players:
		dealt.append({"all": 0, "by": {}})


## Before all events of a game are told once more.
func begin_anew() -> void:
	for one in dealt:
		one.merge({"all": 0, "by": {}}, true)


## Damage to a player. `source` is what Journal.who knows about the card that dealt it. Whoever hurts themselves did not
## deal anything to others.
func strike(source: Array, to: int, amount: int) -> void:
	if source.is_empty() or source[2] == to or source[2] < 0 or source[2] >= dealt.size():
		return
	var mine := dealt[source[2]]
	mine.all += amount
	if source[0]:
		mine.by.get_or_add(source[0], [0, source[1]])[0] += amount


## Looks at everything on the battlefield. The engine has no event for a creature that grows.
func look_at(battlefield: Array) -> void:
	for c: Dictionary in battlefield:
		if "creature" in c.now.types and c.now.get("power") != null and c.now.get("toughness") != null and is_bigger(c.now.power, c.now.toughness):
			biggest = {"name": c.now.name, "card": c.card, "power": int(c.now.power), "toughness": int(c.now.toughness), "seat": int(c.now.controller)}


## Power counts first.
func is_bigger(power: int, toughness: int) -> bool:
	return biggest.is_empty() or power > biggest.power or power == biggest.power and toughness > biggest.toughness


## The biggest creature from a saved game. Somebody may have written into the file.
func read(saved: Variant) -> void:
	if not saved is Dictionary or not saved.get("name") is String:
		return
	var one := {"name": saved.name}
	for key: String in ["card", "power", "toughness", "seat"]:
		if not (saved.get(key) is int or saved.get(key) is float):
			return
		one[key] = int(saved[key])
	if one.seat >= 0 and one.seat < dealt.size() and is_bigger(one.power, one.toughness):
		biggest = one


## Whoever dealt the most: {seat, amount, card: what did most of it, name, by_it}, or nothing.
func hardest_hitter() -> Dictionary:
	var all := dealt.map(func(one: Dictionary) -> int: return one.all)
	var seat := all.find(all.max())
	if all[seat] == 0:
		return {}
	var out := {"seat": seat, "amount": all[seat], "by_it": 0}
	var by: Dictionary = dealt[seat].by
	for name: String in by:
		if by[name][0] > out.by_it:
			out.merge({"name": name, "card": by[name][1], "by_it": by[name][0]}, true)
	return out


## The turn that took the longest, by the lines of a Journal: {seat, turn, seconds}, or nothing if nobody knows the times.
static func longest_turn(lines: Array[Dictionary]) -> Dictionary:
	var best := {}
	var now := {}
	var before := 0
	for line in lines:
		# While a game was saved, nobody thought about anything.
		if now and before and line.at and not line.has("resumes"):
			now.seconds += line.at - before
			if now.seconds > best.get("seconds", 0):
				best = now
		before = line.at
		if line.kind == "turn":
			now = {"seat": line.seats[0], "turn": line.turn, "seconds": 0}
	return best
