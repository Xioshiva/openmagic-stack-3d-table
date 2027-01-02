class_name StretchedShape
extends TableShape
## The table for a number of players as the view from above shows it: with the outline that it has, but pulled so wide that it
## fills the screen. Nobody sits at it, and nothing is around it.

## Pulled wider than this, it would be another table.
const WIDER := 1.9
## What is round is pushed into the corners by so much, from 0 to 1, for each number of players.
const SQUARE: Array[float] = [0, 0, 0, 1, 0, 1, 0]
## The points of the crown are so much lower than they would be. They take room from everybody.
const POINTS := 0.3
const CROWN := -0.93

## Where its middle is.
var origin: Vector2
## How many metres one metre of the real table is here.
var scale: Vector2
## The real outline goes from here to there.
var _real: Rect2


## Made to fit into `room`, in metres.
func _init(how_many: int, room: Rect2) -> void:
	super(0)
	var real := TableShape.of(how_many)
	players = real.players
	name = real.name
	bare = true
	for p in real.ring(0):
		_real = _real.expand(p)
	var corners: Array = real._corners.map(func(c: Bend) -> Vector2: return _moved(c.at))
	var all := Rect2()
	for p in real.ring(0):
		all = all.expand(_moved(p))
	scale.y = minf(room.size.y / all.size.y, room.size.x / all.size.x)
	scale.x = minf(room.size.x / all.size.x, scale.y * WIDER)
	origin = room.get_center() - all.get_center() * scale
	corners.assign(corners.map(func(at: Vector2) -> Vector2: return at * scale))
	var round := _rounds(corners, real._corners.map(func(c: Bend) -> float: return c.radius * sqrt(scale.x * scale.y)))
	_round(range(corners.size()).map(func(i: int) -> Array: return [corners[i].x, corners[i].y, round[i]] + ([true] if real._corners[i].mark else [])))
	_measure()
	var outline := ring(0)
	for seat in real.seats:
		# Where they would sit, and which way is out there
		var edge := seat * Vector3(0, 0, Look.HALF)
		var there := _moved(Vector2(edge.x, edge.z)) * scale
		var nearest := 0
		for i in outline.size():
			if outline[i].distance_squared_to(there) < outline[nearest].distance_squared_to(there):
				nearest = i
		var before := outline[posmod(nearest - 1, outline.size() - 1)]
		var along := outline[(nearest + 1) % (outline.size() - 1)] - before
		var out := along.orthogonal()
		out *= signf(out.dot(there))
		_sit_at(atan2(out.x, out.y), Geometry2D.get_closest_point_to_segment(there, before, before + along))


## Where a point of the real table goes before all of it is pulled.
func _moved(at: Vector2) -> Vector2:
	if players == 6 and at.y < CROWN:
		at.y = CROWN + (at.y - CROWN) * POINTS
	var half := _real.size / 2
	var out := (at - _real.get_center()) / half
	var far := maxf(absf(out.x), absf(out.y))
	if SQUARE[players] and far > 0:
		out *= lerpf(1, maxf(1, minf(out.length() / far, 1 / far)), SQUARE[players])
	return out * half + _real.get_center()


## How round each corner can be, so that the round parts of two neighbours do not meet.
static func _rounds(corners: Array, wanted: Array) -> Array:
	var long := []
	for i in corners.size():
		var before: Vector2 = (corners[i - 1] - corners[i]).normalized()
		var after: Vector2 = (corners[(i + 1) % corners.size()] - corners[i]).normalized()
		# How long the round part is along each side, for a radius of 1
		long.append(1 / tan(acos(clampf(before.dot(after), -1, 1)) / 2))
	var out := wanted.duplicate()
	for i in corners.size():
		var next := (i + 1) % corners.size()
		var both: float = (wanted[i] * long[i] + wanted[next] * long[next]) * 1.02
		var room: float = corners[i].distance_to(corners[next])
		if both > room:
			for one: int in [i, next]:
				out[one] = minf(out[one], wanted[one] * room / both)
	return out
