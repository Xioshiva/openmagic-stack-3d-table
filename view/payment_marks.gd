class_name PaymentMarks
extends Node
## Marks what will be tapped before anything is paid: for the spell that the player holds, for the way to cast something
## under the mouse in a menu, and for what is being cast while it still asks for targets and the like. The engine says what
## that is, see TableGame.payment. Nobody is told anything while the player pays for everything by hand.

## For how many seconds marks stay after the player let go of a spell. By then the game has gone on, also on a server.
const STAYS := 0.35

var view: TableView
## The numbers of the cards that are marked: {id: true}
var ids := {}
## What the marks are about: [revision, number of the option, or -1 for what is being cast], or nothing.
var _about := []
var _stays := 0.0


func _init(for_view: TableView) -> void:
	view = for_view


func _process(delta: float) -> void:
	follow(delta)


## Looks what the player holds now, and marks what that would use.
func follow(delta := 0.0) -> void:
	var game := view.game
	var now := _wanted()
	if now == _about:
		_stays = STAYS
		return
	if now.is_empty():
		_stays -= delta
		if _stays > 0 and _about[0] == game.state.revision:
			return
		_about = []
		_mark({})
		return
	_about = now
	_stays = STAYS
	var paid := await game.payment(now[1])
	# The player went on to something else while a server thought about it.
	if now == _about and is_instance_valid(view):
		_mark(paid.get("objects", []).reduce(func(out: Dictionary, id: Variant) -> Dictionary: return out.merged({id: true}), {}))


func _wanted() -> Array:
	var game := view.game
	if not game.settings.get("auto_pay", true) or not game.my_turn_to_choose():
		return []
	var option := view.option_in_hand()
	if option.is_empty():
		option = view.hud.option_pointed_at()
	if option and TableGame.may_cost(option):
		return [game.state.revision, option.index]
	var cast: Variant = game.state.view.get("announcing")
	if cast != null and not cast.get("triggered", false) and TableGame.kind_of(game.state.decision) != "priority":
		return [game.state.revision, -1]
	return []


func _mark(now: Dictionary) -> void:
	var before := ids
	ids = now
	for id: int in before.merged(now):
		view.glow_again(id)
