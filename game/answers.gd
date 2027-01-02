class_name Answers
extends RefCounted
## What the player always answers when the same triggered ability asks again, until the game is over. An ability is known
## by what the engine says about it: the name in its question and what would happen. So all copies of a card share one answer.

const WORDS := {"yes": "Always yes", "no": "Always no", "pass": "Always pass"}

## {key: {answer, ways, name, text}}, where `ways` are the answers that this ability can have.
var all := {}

## How often each trigger was on the stack: {key: times}, and the last item that was counted.
var _met := {}
var _last := -1
## What left the stack last. An ability is gone from there when it asks something.
var _gone := {}


## Looks at every new state of the stack.
func follow(before: Array, now: Array) -> void:
	if before and not now.any(func(i: Dictionary) -> bool: return i.get("id", -1) == before[-1].get("id", -1)):
		_gone = before[-1]
	for item: Dictionary in now:
		if item.get("id", -1) > _last:
			_last = item.id
			if is_plain(item):
				_met[_key(item)] = _met.get(_key(item), 0) + 1


## A trigger without targets. Those with targets can do something else every time.
static func is_plain(item: Dictionary) -> bool:
	return item.get("kind") == "triggered" and item.targets.is_empty()


## How many of these on top of the stack are copies of the same trigger, or of the same spell: same effects, same player.
static func alike(stack: Array) -> Array:
	var out := []
	for i in range(stack.size() - 1, -1, -1):
		if stack[i].controller != stack[-1].controller or _key(stack[i]) != _key(stack[-1]):
			break
		out.append(stack[i])
	return out


static func _key(item: Dictionary) -> String:
	return "pass %s %s" % [item.name, JSON.stringify(item.parts.map(func(part: Dictionary) -> Array: return part.effects))]


## The triggered ability that wants an answer of this seat now and can be answered for good: {key, ways, name, text}, or
## nothing. Somebody else's is only offered once it came back.
func about(decision: Dictionary, view: Dictionary, whose: int) -> Dictionary:
	match TableGame.kind_of(decision):
		"may", "may_pay":
			var what := TableGame.details_of(decision)
			if not what.get("triggered", false):
				return {}
			var known: bool = _gone.get("source", -1) == what.source
			return {
				"key": "%d %s %s" % [whose, _asked_by(decision), JSON.stringify([what.get("effects"), what.get("then"), what.get("otherwise"), what.get("cost")])], "ways": ["yes", "no"],
				"name": _gone.name if known else decision.question, "text": _words(_gone) if known else "",
			}
		"priority":
			var top: Dictionary = view.stack[-1] if view.stack else {}
			if top and is_plain(top) and (_met.get(_key(top), 0) > 1 or all.has(_key(top))):
				return {"key": _key(top), "ways": ["pass"], "name": top.name, "text": _words(top)}
	return {}


## The question without what it says after the name of the card, which can be about another card every time: "Healer: destroy
## Goblin?" It begins with "For Player 2: " when we decide for somebody else.
static func _asked_by(decision: Dictionary) -> String:
	return decision.question.get_slice(": ", 0 if decision.get("acts_for") == null else 1)


static func _words(item: Dictionary) -> String:
	return item.get("own_text", item.get("text", ""))


## "yes", "no", "pass", or "" to ask.
func of(key: String) -> String:
	return all[key].answer if all.has(key) else ""


## `one` is what `about` says. With "" the ability asks again.
func give(one: Dictionary, answer: String) -> void:
	if answer == "":
		all.erase(one.key)
	else:
		all[one.key] = {"answer": answer, "ways": one.ways, "name": one.name, "text": one.text}


## What of `saved` can be used, whatever it is.
func read(saved: Variant) -> void:
	for key: Variant in saved if saved is Dictionary else {}:
		var one: Variant = saved[key]
		if key is String and one is Dictionary and one.has_all(["answer", "ways", "name", "text"]) and WORDS.has(one.answer):
			all[key] = one
