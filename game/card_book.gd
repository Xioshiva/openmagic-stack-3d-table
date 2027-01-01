class_name CardBook
extends RefCounted
## The engine's definitions of the cards, by the numbers that its messages use.

var _engine: RefCounted
var _names: PackedStringArray
var _known := {}


func _init(engine: RefCounted) -> void:
	_engine = engine
	_names = engine.card_names()


## The highest bits say which face is up: 0 is the card itself, 1 the first of its `faces`.
func definition(number: int) -> Dictionary:
	var at := number & 0xfffffff
	# The last sixteen numbers stand for face-down cards.
	if at >= 0xffffff0 or at >= _names.size():
		return {"name": "", "types": ["creature"], "power": 2, "toughness": 2, "text": "Face down."}
	if not _known.has(at):
		_known[at] = _engine.card(_names[at])
	var card: Dictionary = _known[at]
	var faces: Variant = card.get("faces")
	var side := number >> 28
	return faces[side - 1] if side > 0 and faces and side <= faces.size() else card


## The number of the card with this name, or -1.
func find(name: String) -> int:
	return _names.find(name)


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


## How much mana "{2}{G}{G}" is.
static func worth(cost: Variant) -> int:
	var out := 0
	if cost is String:
		for one: String in cost.trim_prefix("{").trim_suffix("}").split("}{", false):
			out += int(one) if one.is_valid_int() else 0 if one == "X" else 1
	return out
