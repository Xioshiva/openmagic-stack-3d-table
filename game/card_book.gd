class_name CardBook
extends RefCounted
## The engine's definitions of the cards, by the numbers that its messages use.

const BUILT_IN := 0xfffffff - 63

var _engine: RefCounted
var _names: PackedStringArray
var _known := {}


func _init(engine: RefCounted) -> void:
	_engine = engine
	_names = engine.card_names()


## The highest bits say which face is up: 0 is the card itself, 1 the first of its `faces`.
func definition(number: int) -> Dictionary:
	var at := number & 0xfffffff
	if at >= _names.size():
		# The last 64 numbers come from the rules: first three for face-down cards, then emblems, the monarch and the like.
		# The view has their names and texts.
		return {"name": "", "types": ["creature"], "power": 2, "toughness": 2, "text": "Face down."} if at < BUILT_IN + 3 else {"name": "", "types": [], "text": ""}
	if not _known.has(at):
		_known[at] = _engine.card(_names[at])
	var card: Dictionary = _known[at]
	var faces: Variant = card.get("faces")
	var side := number >> 28
	return faces[side - 1] if side > 0 and faces and side <= faces.size() else card


## The number of the card with this name, or -1.
func find(name: String) -> int:
	return _names.find(name)


## What the card with this name is now, if it was `before` with an engine that may have had other cards.
func number_now(name: String, before: int) -> int:
	var at := before if definition(before).get("name") == name else find(name)
	return at if at >= 0 else before


## The definition of the card with this name, or {}.
func called(name: String) -> Dictionary:
	var at := find(name)
	return definition(at) if at >= 0 else {}


## Every card that can be seen of these decks: [[its definition, whether it is a token]], with both sides of each card and
## the tokens that they can make. `decks` are in the shape of the engine.
func all_in(decks: Array) -> Array:
	var names := {}
	for deck: Dictionary in decks:
		for part: String in ["main", "sideboard", "attractions", "commanders"]:
			for line: Variant in deck.get(part, []):
				# An Attraction can say which of its numbers are lit up: "Name (2, 6)".
				names[String(line[0] if line is Array else line).get_slice(" (", 0) if part == "attractions" else line[0] if line is Array else line] = false
	for token: String in _engine.tokens_of(PackedStringArray(names.keys())):
		# Two cards that meld become a real card.
		names[token] = definition(find(token)).get("layout") != "melded"
	var out := []
	for name: String in names:
		var number := find(name)
		if number >= 0:
			var card := definition(number)
			for side: Dictionary in [card] + (card.faces if card.get("faces") else []):
				out.append([side, names[name]])
	return out


## A definition in the shape of a card on the table, for everything that draws cards.
## `item` can be something on the stack, whose own words and name come first.
static func as_card(printed: Dictionary, number: int, item := {}) -> Dictionary:
	var cost: Variant = printed.get("cost")
	var colors: Array = printed.get("colors", []) if printed.get("colors") else []
	if colors.is_empty() and cost is String:
		for c: String in ["W", "U", "B", "R", "G"]:
			if c in cost:
				colors.append(c)
	return {
		"id": item.get("id", -1), "card": number, "owner": item.get("controller", 0), "mana_cost": cost, "text": item.get("text", printed.get("text", "")), "token": false,
		"counters": {}, "damage": 0, "sick": false, "tapped": false,
		"now": {
			"name": printed.get("name", item.get("name", "")), "controller": item.get("controller", 0), "colors": colors, "types": printed.get("types", []),
			"supertypes": printed.get("supertypes", []), "subtypes": printed.get("subtypes", []), "power": printed.get("power"), "toughness": printed.get("toughness"),
			"keywords": printed.keywords if printed.get("keywords") and item.is_empty() else [],
		},
	}


## An ability as a card of its own. It looks like the card that it comes from, and says nothing but what this ability
## does: `says`. `card` is from `as_card`, `source` is the card as it is now, or null if it is gone, `played` is on the
## stack or being announced.
static func as_ability(card: Dictionary, source: Variant, played: Dictionary, says: String) -> Dictionary:
	if played.get("name"):
		card.now.name = played.name
	if source != null:
		# A copy has the name and the colours of another card.
		card.now.merge({"colors": source.now.colors, "types": source.now.types, "supertypes": source.now.supertypes, "subtypes": source.now.subtypes}, true)
		card.token = source.get("token", false)
	card.says = says
	card.text = says
	card.kind = "Triggered ability" if played.get("triggered", played.get("kind") == "triggered") else "Activated ability"
	return card


## How much mana "{2}{G}{G}" is.
static func worth(cost: Variant) -> int:
	var out := 0
	if cost is String:
		for one: String in cost.trim_prefix("{").trim_suffix("}").split("}{", false):
			out += int(one) if one.is_valid_int() else 0 if one == "X" else 1
	return out
