class_name OrderPlan
extends RefCounted
## In what order the player puts cards back: for scry, surveil and everything else that goes into a library in any order.
## The engine takes one card after the other and never gives one back, so it hears nothing of this before the player
## confirms it, see TableGame.confirm_order.

const KINDS := ["to_bottom", "to_graveyard", "order_top"]

## One of KINDS, or "" while there is nothing to put into order.
var kind := ""
## The cards that go back, the highest first.
var top: Array[int] = []
## Those for the bottom of the library or for the graveyard, in the order in which they go there.
var away: Array[int] = []
## Whether `top` surely ends up on top. With other effects the engine does not tell, and it may be the bottom.
var surely_on_top := true

var _revision := -1
## What the player confirmed last. Something may come between the two questions of one scry.
var _wish: Array[int] = []


## Begins anew whenever the engine asks something else. `decision` is null while the player has nothing to decide.
func follow(decision: Variant, view: Dictionary, revision: int) -> void:
	var now: String = TableGame.kind_of(decision) if decision != null else ""
	if revision == _revision and now == kind:
		return
	_revision = revision
	kind = ""
	top = []
	away = []
	if now not in KINDS:
		return
	var cards := cards_in(decision)
	if now != "order_top":
		# Cards from a hand go to the bottom as well, after a mulligan. Those are clicked there.
		var seen: Array = view.get("looking_at", []).filter(func(c: Dictionary) -> bool: return c.id in cards and c.get("zone") == "library")
		if seen.size() < cards.size():
			return
	if cards.is_empty():
		return
	kind = now
	top = _wish.duplicate() if now == "order_top" and same(cards, _wish) else cards
	surely_on_top = now != "order_top" or decision.options.all(func(o: Dictionary) -> bool: return TableGame.choice_of(o) != "done")


func is_on() -> bool:
	return kind != ""


## Whether some of the cards can go somewhere else.
func has_two_sides() -> bool:
	return kind in ["to_bottom", "to_graveyard"]


func size() -> int:
	return top.size() + away.size()


## Puts a card at this place, among those that go away or among those that stay.
func put(id: int, goes_away: bool, at: int) -> void:
	if id not in top and id not in away or goes_away and not has_two_sides():
		return
	top.erase(id)
	away.erase(id)
	var side := away if goes_away else top
	side.insert(clampi(at, 0, side.size()), id)


## What a click does: the card changes sides, or becomes the first one if there is only one side.
func turn(id: int) -> void:
	if not has_two_sides():
		put(id, false, 0)
	elif id in top:
		put(id, true, away.size())
	else:
		put(id, false, top.size())


func remember() -> void:
	_wish = top.duplicate()


static func cards_in(decision: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for o: Dictionary in decision.options:
		if TableGame.object_of(o) >= 0:
			out.append(TableGame.object_of(o))
	return out


## Whether these are the same cards, in any order.
static func same(some: Array[int], others: Array[int]) -> bool:
	return some.size() == others.size() and some.all(func(id: int) -> bool: return id in others)
