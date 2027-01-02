class_name MulliganPlan
extends RefCounted
## Which cards of the hand go to the bottom of the library after a mulligan, for as long as the player makes up their mind.
## The engine takes one card after the other and never gives one back, so it hears nothing of this, not even that the hand
## is kept, before the player ends the mulligan: see TableGame.end_mulligan.

## In these formats, the first mulligan costs no card with two players either.
const FREE_FIRST := ["brawl", "standard_brawl"]

## How many cards have to go.
var need := 0
## Those that the player has chosen so far. The last one ends up lowest.
var chosen: Array[int] = []
## Whether the engine has not heard yet that the hand is kept, so that the player can still take another mulligan.
var can_go_back := false
## Whether one more mulligan costs nothing.
var next_is_free := false

var _hand: Array[int] = []
var _picks := false
var _kind := ""
var _revision := -1


## Begins anew whenever the engine asks something else. `decision` is null while the player has nothing to decide. `cost` is
## how many cards this player has to put away for the mulligans they took.
func follow(decision: Variant, view: Dictionary, revision: int, cost: int) -> void:
	var now: String = TableGame.kind_of(decision) if decision != null else ""
	if now == _kind and revision == _revision:
		return
	_kind = now
	_revision = revision
	need = 0
	chosen = []
	can_go_back = false
	_picks = false
	_hand = []
	if now not in ["mulligan", "to_bottom"]:
		return
	_hand.assign(view.get("hand", []).map(func(c: Dictionary) -> int: return c.id))
	if now == "mulligan":
		can_go_back = true
		need = mini(cost, _hand.size())
		return
	# A scry asks the same about cards of the library. And some of the cards may be chosen already, in a game from the disk.
	var left := OrderPlan.cards_in(decision)
	if left.is_empty() or not left.all(func(id: int) -> bool: return id in _hand):
		_hand = []
		return
	need = clampi(cost - (_hand.size() - left.size()), 1, left.size())
	_hand = left
	_picks = true


## Whether the player chooses cards now.
func is_on() -> bool:
	return _picks


func is_done() -> bool:
	return _picks and chosen.size() == need


## Whether this card can be chosen or taken back.
func can(id: int) -> bool:
	return _picks and id in _hand


## The player wants to keep this hand, and now chooses what it costs.
func keep() -> void:
	_picks = need > 0


## Back to the question whether to keep the hand.
func go_back() -> void:
	if can_go_back:
		_picks = false
		chosen.clear()


## Takes back the last card that was chosen, or else that the hand is kept.
func undo() -> void:
	if chosen:
		chosen.pop_back()
	else:
		go_back()


## A card was clicked: it goes to the bottom, or stays after all. If only one has to go, another one takes its place.
## Otherwise one has to come back before.
func click(id: int) -> void:
	if not can(id):
		return
	if id in chosen:
		chosen.erase(id)
		return
	if need == 1:
		chosen.clear()
	if chosen.size() < need:
		chosen.append(id)


## How many cards so many mulligans cost.
static func cost_of(taken: int, players: int, format: String) -> int:
	return maxi(0, taken - int(players > 2 or format in FREE_FIRST))
