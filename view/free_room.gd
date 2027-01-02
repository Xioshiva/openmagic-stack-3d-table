class_name FreeRoom
## Finds where something large covers the least that matters, such as the picture of a card or the stack.

## Places are tried so many pixels apart.
const STEP := Vector2(46, 42)
## Going away by the whole width of the room counts as much as covering so much of the thing that is placed.
const FAR := 0.3


## The best upper left corner for something of this size within `room`, for which `wanted` would be the nicest place. Each of
## `taken` is a rectangle and how bad it is to cover it, where 1 is as bad as covering any card.
static func find(size: Vector2, wanted: Vector2, room: Rect2, taken: Array[Array]) -> Vector2:
	var last := (room.end - size).max(room.position)
	wanted = wanted.clamp(room.position, last)
	var best := wanted
	var least := cost(Rect2(wanted, size), wanted, room, taken)
	var columns := _steps(room.position.x, last.x, wanted.x, STEP.x)
	var rows := _steps(room.position.y, last.y, wanted.y, STEP.y)
	for x in columns:
		for y in rows:
			var at := Vector2(x, y)
			var now := cost(Rect2(at, size), wanted, room, taken, least)
			if now < least:
				least = now
				best = at
	return best


## How bad this place is. Whoever only looks for one that is better than `least` does not need to know more.
static func cost(there: Rect2, wanted: Vector2, room: Rect2, taken: Array[Array], least := INF) -> float:
	var out := there.position.distance_to(wanted) / room.size.x * FAR
	for one in taken:
		if out >= least:
			break
		out += one[1] * there.intersection(one[0]).get_area() / there.get_area()
	return out


## From one end to the other, with `middle` among them.
static func _steps(from: float, to: float, middle: float, step: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([middle])
	for way: float in [-step, step]:
		var at := middle + way
		while at > from and at < to:
			out.append(at)
			at += way
	if from < middle:
		out.append(from)
	if to > middle:
		out.append(to)
	return out
