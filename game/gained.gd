class_name Gained
extends RefCounted
## What a card has at the moment beyond what is printed on it: abilities that something gives it for a while, and its own that
## only count under a condition. The engine says what a card has now, and its definition what is printed on it. All that is
## told here is the difference.

const COLORS := {"W": "white", "U": "blue", "B": "black", "R": "red", "G": "green"}
## What the engine calls rules for a permanent. Others are told with the engine's own word.
const RULES := {
	"cant_attack": "Can't attack", "cant_block": "Can't block", "cant_be_blocked": "Can't be blocked", "must_attack": "Must attack",
	"must_block": "Must block", "doesnt_untap": "Doesn't untap", "cant_activate": "Can't use abilities",
	"cant_activate_but_mana": "Only mana abilities", "cant_be_regenerated": "Can't regenerate", "cant_be_sacrificed": "Can't be sacrificed",
	"ignores_defender": "Attacks as if it had no defender", "attacks_with_haste": "Can attack at once", "abilities_with_haste": "Can tap at once",
	"no_combat_damage": "Deals no combat damage", "damage_by_toughness": "Deals damage by toughness",
	"as_though_unblocked": "Hits as if unblocked", "exiled_instead_of_dying": "Exiled if it dies", "always_regenerates": "Regenerates",
}
## So many stand in lists, on a card on the table, and on that card under the mouse. More would cover it.
const MOST := 3
const AT_REST := 2
const POINTED := 6
## These come first where there is no room for all: nobody sees them otherwise. For most others there is a sign, see
## KeywordSigns.
const FIRST: Array[String] = ["Can't", "Must", "Doesn't", "Only", "Protection", "Indestructible", "Hexproof"]


## "Indestructible", "Protection from red", "Can't be blocked": all of it in words. `printed` is the definition of the card, and
## without one nothing is known to be gained.
static func words(card: Dictionary, printed: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if not printed.get("types"):
		return out
	# A Siege is one by its type.
	for one: Variant in _beyond(_list(card.now, "keywords"), _list(printed, "keywords") + ["siege"]):
		if _told(one) not in out:
			out.append(_told(one))
	for rule: Variant in _beyond(_list(card.now, "restrictions"), _always(printed)):
		if rule is String:
			out.append(RULES.get(rule, Wording.title(rule).replace("Cant ", "Can't ")))
	var more := _list(card.now, "given").size()
	if more:
		out.append("1 more ability" if more == 1 else "%d more abilities" % more)
	return out


## The printed keywords that it does not have now.
static func lost(card: Dictionary, printed: Dictionary) -> PackedStringArray:
	return PackedStringArray(_beyond(_list(printed, "keywords"), _list(card.now, "keywords")).map(_told))


## The same with what matters most in front.
static func sorted(all: PackedStringArray) -> PackedStringArray:
	var first := Array(all).filter(func(one: String) -> bool: return FIRST.any(one.begins_with))
	return PackedStringArray(first + Array(all).filter(func(one: String) -> bool: return one not in first))


## The same for writing it on a card: the first of these words, and how many more there are.
static func few(all: PackedStringArray, most := MOST) -> PackedStringArray:
	var out := all if all.size() <= most else all.slice(0, most - 1) + PackedStringArray(["+%d more" % (all.size() - most + 1)])
	# There are no signs for mana in large letters.
	return PackedStringArray(Array(out).map(func(one: String) -> String: return one.replace("{", "").replace("}", "")))


static func _list(from: Dictionary, field: String) -> Array:
	return from[field] if from.get(field) is Array else []


## What is in `now` more often than in `before`.
static func _beyond(now: Array, before: Array) -> Array:
	var left := before.duplicate()
	var out := []
	for one: Variant in now:
		var at := left.find(one)
		if at < 0:
			out.append(one)
		else:
			left.remove_at(at)
	return out


## The rules that the card always has for itself, by what is printed on it.
static func _always(printed: Dictionary) -> Array:
	var out := []
	for ability: Variant in _list(printed, "abilities"):
		var about: Variant = ability.get("static") if ability is Dictionary else null
		if about is Dictionary and about.get("affects") is String and about.affects == "this" and about.get("if") == null:
			for gives: Variant in _list(about, "gives"):
				if gives is Dictionary and gives.has("rule"):
					out.append(gives.rule)
	return out


static func _name(keyword: Variant) -> String:
	return keyword if keyword is String else keyword.keys()[0]


## "Ward {2}", "Protection from red", "Forestwalk".
static func _told(keyword: Variant) -> String:
	var name := _name(keyword)
	if keyword is String:
		return Wording.title(name)
	var more: Variant = keyword[name]
	if name in ["protection", "hexproof_from"]:
		var from := _which(more)
		return "%s from %s" % [name.get_slice("_", 0).capitalize(), from if from else "some things"]
	if name == "landwalk" and more is Dictionary and more.get("subtype") is String:
		return "%swalk" % more.subtype
	var parts: Array = [more.get("number"), more.get("cost")] if more is Dictionary else [more]
	# A number, mana or both. Other costs and numbers that are still to be counted stand in the text of the card.
	var short := parts.filter(func(part: Variant) -> bool: return part is int or part is String and part.begins_with("{"))
	return Wording.title(" ".join(PackedStringArray([name] + short.map(str))))


## What something is protected from: "red", "artifacts", "white and black". Empty if this is too long to tell.
static func _which(what: Variant) -> String:
	if what is String:
		return {"any": "everything", "colorless": "colorless"}.get(what, "")
	if not what is Dictionary or what.size() != 1:
		return ""
	var kind: String = what.keys()[0]
	var which: Variant = what[kind]
	if which is String:
		match kind:
			"color":
				return COLORS.get(which, "")
			"type", "subtype":
				return which.trim_suffix("y") + "ies" if which.ends_with("y") else which + "s"
			"controller":
				return "opponents" if which == "opponent" else ""
			"not":
				return "colors" if which == "colorless" else ""
	elif which is Array and kind in ["any_of", "all"]:
		# What stays attached to it is an exception for all of them.
		var told: Array = which.filter(func(part: Variant) -> bool: return not (part is Dictionary and part.has("keeps"))).map(_which)
		# Of several that have to be true together, the words would say too much.
		return "" if "" in told or kind == "all" and told.size() > 1 else " and ".join(PackedStringArray(told))
	return ""
