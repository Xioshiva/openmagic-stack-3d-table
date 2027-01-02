class_name FightPlan
extends RefCounted
## Who attacks or blocks whom, for as long as the player makes up their mind. The engine takes one creature after
## the other and never gives one back, so it hears nothing of this before the player confirms it.
##
## A creature is picked first, and then whom it fights. Where there is only one to fight, picking is enough.

const KINDS := ["declare_attackers", "declare_blockers"]

## "declare_attackers", "declare_blockers", or "" while there is nothing to plan.
var kind := ""
## Creatures that were picked and wait for somebody to fight.
var picked: Array[int] = []
## Whether the player may leave it at what the engine knows already.
var may_end := false
## Why the fight did not begin as planned, or "".
var note := ""

var _whom := {}  # creature: whom it fights, as in TableGame.aim_of
var _can := {}  # creature: everything it can fight
var _revision := -1
## `_whom` as it was before each step. Picking a creature and then whom it fights is one step.
var _before: Array[Dictionary] = []


## Begins anew whenever the engine asks something else. `decision` is null while the player has nothing to decide.
func follow(decision: Variant, revision: int) -> void:
	var now: String = TableGame.kind_of(decision) if decision != null else ""
	now = now if now in KINDS else ""
	if now == kind and revision == _revision:
		return
	kind = now
	_revision = revision
	note = ""
	may_end = false
	picked.clear()
	_whom.clear()
	_can.clear()
	_before.clear()
	if not kind:
		return
	for o: Dictionary in decision.options:
		if TableGame.choice_of(o) == "done":
			may_end = true
		else:
			_can.get_or_add(TableGame.object_of(o), []).append(TableGame.aim_of(o))
	# Somebody else chose this attacker already, and only the player is left to choose.
	if not may_end and _can.size() == 1 and targets_of(_can.keys()[0]).size() > 1:
		picked.append(_can.keys()[0])


func is_on() -> bool:
	return not _can.is_empty()


func attacks() -> bool:
	return kind == "declare_attackers"


func can(id: int) -> bool:
	return _can.has(id)


func targets_of(id: int) -> Array:
	return _can.get(id, [])


## Everybody and everything that a creature which is picked can fight.
func targets() -> Array:
	return _together(picked)


## The same for all creatures.
func everybody() -> Array:
	return _together(_can.keys())


func _together(who: Array) -> Array:
	var out := []
	for id: int in who:
		for target: Dictionary in _can[id]:
			if target not in out:
				out.append(target)
	return out


## Whom this creature fights as planned, or nothing.
func whom(id: int) -> Dictionary:
	return _whom.get(id, {})


## How many creatures fight as planned.
func size() -> int:
	return _whom.size()


## The creatures that have nothing to do yet.
func rest() -> Array:
	return _can.keys().filter(func(id: int) -> bool: return not _whom.has(id) and id not in picked)


## A creature was clicked: it is picked, or put back. One that has somebody to fight can choose anew.
func pick(id: int) -> void:
	if can(id):
		_remember()
		_pick(id)


func _pick(id: int) -> void:
	note = ""
	var had := _whom.erase(id)
	if id in picked:
		picked.erase(id)
	elif targets_of(id).size() > 1:
		picked.append(id)
	elif not had:
		_whom[id] = targets_of(id)[0]


func pick_rest() -> void:
	_remember()
	rest().map(_pick)


## All that have nothing to do yet fight this one, if they can.
func send_rest(target: Dictionary) -> void:
	_remember()
	for id: int in rest():
		if target in targets_of(id):
			_whom[id] = target
	note = ""


func put_back() -> void:
	picked.clear()


func clear() -> void:
	_remember()
	picked.clear()
	_whom.clear()
	note = ""


func can_undo() -> bool:
	return not picked.is_empty() or _before.any(func(one: Dictionary) -> bool: return one != _whom)


## Takes the last step back, also if that was starting over.
func undo() -> void:
	note = ""
	while _before:
		var one: Dictionary = _before.pop_back()
		if picked or one != _whom:
			_whom = one
			break
	picked.clear()


func _remember() -> void:
	if picked.is_empty():
		_before.append(_whom.duplicate())


## Everybody who is picked fights this one, if they can. Returns whether somebody does. With `by`, it is only that
## creature, or all who are picked if it is one of them.
func aim(target: Dictionary, by := -1) -> bool:
	var who: Array = picked.duplicate() if by < 0 or by in picked else [by]
	var some := false
	_remember()
	for id: int in who:
		if target in targets_of(id):
			_whom[id] = target
			picked.erase(id)
			some = true
	if some:
		note = ""
	return some


## The plan as [creature, target], with all who fight the same one after each other: the engine wants to hear of
## everybody who blocks one attacker before it hears of another one.
func steps() -> Array:
	var out := []
	for target: Dictionary in everybody():
		for id: int in _whom:
			if _whom[id] == target:
				out.append([id, target])
	return out


## The fights that the engine knows, together with those that are planned.
func combat(known: Array) -> Array:
	if _whom.is_empty():
		return known
	var out := known.duplicate(true)
	for id: int in _whom:
		if attacks():
			out.append({"attacker": id, "defender": _whom[id], "blockers": []})
		else:
			for a: Dictionary in out:
				if {"object": a.attacker} == _whom[id]:
					a.blockers.append(id)
	return out
