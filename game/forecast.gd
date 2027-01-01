class_name Forecast
extends RefCounted
## What becomes of everything on the stack if nobody adds to it. Only countering is followed, because that is what makes
## a stack hard to read. Whatever depends on more than that is left open instead of guessed.

enum {OPEN, RESOLVES, COUNTERED, NO_TARGET}


## {id: one of the above}
static func of(view: Dictionary) -> Dictionary:
	var stack: Array = view.stack
	var fate := {}
	var there := {}  # what can still be aimed at
	for c: Dictionary in view.battlefield + view.get("exile", []) + stack:
		there[c.id] = true
	for p: Dictionary in view.get("players", []):
		for c: Dictionary in p.get("graveyard", []):
			there[c.id] = true
	var safe: bool = view.battlefield.any(_forbids)
	for i in range(stack.size() - 1, -1, -1):
		var item: Dictionary = stack[i]
		if fate.get(item.id) == COUNTERED:
			continue
		var at: Array = item.targets
		if fate.get(item.id) != OPEN:
			if at and at.all(func(t: Dictionary) -> bool: return t.has("object") and not there.has(t.object)):
				fate[item.id] = NO_TARGET
				there.erase(item.id)
				continue
			fate[item.id] = OPEN if at.any(func(t: Dictionary) -> bool: return fate.get(t.get("object")) == OPEN) else RESOLVES
		there.erase(item.id)
		var sure := _countered_by(item) if fate[item.id] == RESOLVES else []
		for other: Dictionary in stack.slice(0, i):
			if fate.get(other.id) == COUNTERED:
				continue
			if other.id in sure and not safe and not _forbids(other):
				fate[other.id] = COUNTERED
				there.erase(other.id)
			elif other.id in sure or {"object": other.id} in at or _reaches_all(item):
				fate[other.id] = OPEN
	return fate


## Whether something will not resolve, or perhaps not.
static func matters(view: Dictionary) -> bool:
	return of(view).values().any(func(fate: int) -> bool: return fate != RESOLVES)


## Whether countering is forbidden by this, for itself or for others.
static func _forbids(card: Dictionary) -> bool:
	return "be countered" in card.get("text", "")


## What this counters for sure: no payment, choice or condition comes before it.
static func _countered_by(item: Dictionary) -> Array:
	var out := []
	for part: Dictionary in item.get("parts", []):
		for effect: Variant in part.effects:
			if not effect is Dictionary:
				continue
			var what: Variant = effect.get("counter", effect.get("counter_into", {}).get("what"))
			if what is Dictionary and what.has("target") and int(what.target) < part.targets.size():
				for t: Dictionary in part.targets[what.target]:
					out.append(t.get("object"))
	return out


## Whether this may counter things that it does not aim at.
static func _reaches_all(item: Dictionary) -> bool:
	for part: Dictionary in item.get("parts", []):
		for effect: Variant in part.effects:
			if effect is Dictionary:
				var what: Variant = effect.get("counter", effect.get("counter_into", {}).get("what"))
				if what != null and not (what is Dictionary and what.has("target")):
					return true
	return false
