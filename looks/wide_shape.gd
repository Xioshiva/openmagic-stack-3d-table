class_name WideShape
extends TableShape
## The table of the essential view: as wide as the screen, with a cloth that has four straight sides. Everybody has a part of
## it, see Quarters, and the runes and the stones around it know where those parts are. Its origin is the middle of the
## cloth.

## How far the cloth goes beyond what belongs to the players, in metres, and how round its corners are.
const BEYOND := 0.05
const ROUND := 0.12

## Where its middle is in the essential view.
var origin: Vector2


func _init(board: Quarters) -> void:
	super(0)
	players = board.players
	name = "Wide"
	var all := Rect2(board.at(board.all().position), board.all().size * board.dot).grow(BEYOND)
	origin = all.get_center()
	var half := all.size / 2
	# Where the part of one player ends and that of the next begins. We are at the bottom left, and turns go as the clock does.
	var top: Array[float] = []
	var bottom: Array[float] = []
	for place in players:
		var end := board.at(Vector2(board.cells[place].end.x + Quarters.APART / 2, 0)).x - origin.x
		if end < half.x - BEYOND:
			(top if board.turns[place] else bottom).append(end)
	top.sort()
	bottom.sort()
	bottom.reverse()
	# Once around, from the corner at the lower right on
	var corners := [[half.x, half.y, ROUND]]
	corners.append_array(bottom.map(func(x: float) -> Array: return _mark(x, half.y)))
	var first := corners.size() - 1
	corners.append([-half.x, half.y, ROUND])
	if players > 1:
		corners.append(_mark(-half.x, 0))
	corners.append([-half.x, -half.y, ROUND])
	corners.append_array(top.map(func(x: float) -> Array: return _mark(x, -half.y)))
	corners.append([half.x, -half.y, ROUND])
	corners.append(_mark(half.x, 0))
	# It begins where our part does, see TableShape.
	if bottom.is_empty():
		first = corners.size() - 1
	corners = corners.slice(first) + corners.slice(0, first)
	_round(corners)
	_measure()
	for place in players:
		_sit_at(board.turns[place], Vector2(board.at(board.cells[place].get_center()).x - origin.x, -half.y if board.turns[place] else half.y))
	_found([Vector2(half.x + 0.2, -half.y * 0.55), Vector2(-half.x - 0.27, -half.y * 0.35), Vector2(-half.x - 0.1, half.y + 0.2), Vector2(half.x + 0.2, half.y * 0.45)])


## A point of a straight side where the next part begins. It sticks out by next to nothing, because a corner needs an angle.
static func _mark(x: float, y: float) -> Array:
	return [x + signf(x) * 0.001 if y == 0 else x, y + signf(y) * 0.001, 0.5, true]
