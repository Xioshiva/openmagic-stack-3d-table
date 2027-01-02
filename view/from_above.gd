class_name FromAbove
extends Quarters
## Where everything lies in the view from above. It shows the real table, with the outline that it has for this number of
## players, and everybody has the part of it at which they sit: we are at the bottom, and turns go around the way the hands of
## a clock do. The cards lie as in the essential view, upright, equally large and in rows, as far as the cloth reaches there.
## Who sits at the side with four players has a part that is higher than wide, with the name and the life at its top.

## Everything needs to lie so far inside the edge of the cloth, in metres. And how round the corners of a part are.
const BEYOND := 0.045
const ROUND := 0.055
## With so many players, which part of the real table belongs to whom, from us on: left, top, right and bottom, in metres from
## its middle. The outer ones go as far as the table does.
const ALL := 9.0
const PARTS := [[], [[-ALL, -ALL, ALL, ALL]],
	[[-ALL, 0.0, ALL, ALL], [-ALL, -ALL, ALL, 0.0]],
	[[-ALL, 0.2, ALL, ALL], [-ALL, -ALL, 0.0, 0.2], [0.0, -ALL, ALL, 0.2]],
	[[-SIDE, 0.0, SIDE, ALL], [-ALL, -ALL, -SIDE, ALL], [-SIDE, -ALL, SIDE, 0.0], [SIDE, -ALL, ALL, ALL]],
	[[-0.34, -0.18, 0.4, ALL], [-ALL, -0.18, -0.34, ALL], [-ALL, -ALL, 0.02, -0.18], [0.02, -ALL, ALL, -0.18], [0.4, -0.18, ALL, ALL]],
	[[-0.44, 0.0, 0.44, ALL], [-ALL, 0.0, -0.44, ALL], [-ALL, -ALL, -0.44, 0.0], [-0.44, -ALL, 0.44, 0.0], [0.44, -ALL, ALL, 0.0], [0.44, 0.0, ALL, ALL]]]
const SIDE := 0.46
## Those whose lands lie at the top, and those at the side.
const AT_TOP := [[], [], [1], [1, 2], [2], [2, 3], [2, 3, 4]]
const AT_SIDE := [[], [], [], [], [1, 3], [], []]
## In so many steps, from the top to the bottom, is measured how far a part reaches.
const TRIES := 44
## How high the name and the life need to be at the side, with the words about an attack below the life.
const HEAD := 118.0
## Between two lines at the side there is never more than this.
const LOOSE := 24.0
## The places of the piles have a frame that is so wide.
const FRAME := 5.0

var outline: StretchedShape
## The part of everybody as it is painted, on the screen.
var parts: Array[PackedVector2Array] = []
var _belongs: Array[Rect2] = []
## For each part: where it begins at the `top`, how `high` each step of TRIES is, and how far it reaches there to the `left` and
## the `right`. What is `known` about several steps together is not searched again.
var _reaches: Array[Dictionary] = []


func _init(how_many: int, on_screen: Vector2) -> void:
	super(how_many, on_screen, 0.0)
	name = outline.name
	# The parts are smaller than in the essential view, and have room for a third line then.
	easy = 78.0


func table() -> TableShape:
	return outline


func middle_of_table() -> Vector2:
	return outline.origin


func _divide() -> Array[bool]:
	var room := Rect2(at(Vector2(LEFT, TOP)), Vector2(screen.x - LEFT - RIGHT, screen.y * (1 - HAND) - TOP) * dot)
	outline = StretchedShape.new(players, room.grow(BEYOND))
	var cloth := PackedVector2Array()
	for p in outline.ring(-BEYOND):
		cloth.append(on_screen(p + outline.origin))
	cloth.remove_at(cloth.size() - 1)
	for one: Array in PARTS[players]:
		var from := on_screen(Vector2(one[0], one[1]) * outline.scale + outline.origin)
		var to := on_screen(Vector2(one[2], one[3]) * outline.scale + outline.origin)
		_belongs.append(Rect2(from, to - from))
		var own := _belongs[-1].grow(-APART / 2)
		var cut := Geometry2D.intersect_polygons(cloth, PackedVector2Array([own.position, Vector2(own.end.x, own.position.y), own.end, Vector2(own.position.x, own.end.y)]))
		parts.append(_rounded(_biggest(cut)))
	var out: Array[bool] = []
	for place in players:
		out.append(place in AT_TOP[players])
		cells.append(_room_in(place, out[place]))
	return out


func _at_side(place: int) -> bool:
	return place in AT_SIDE[players]


static func _biggest(of: Array[PackedVector2Array]) -> PackedVector2Array:
	var out := of[0]
	for one in of:
		if absf(_size_of(one)) > absf(_size_of(out)):
			out = one
	return out


static func _size_of(part: PackedVector2Array) -> float:
	var sum := 0.0
	for i in part.size():
		sum += part[i - 1].cross(part[i])
	return sum / 2


func _rounded(part: PackedVector2Array) -> PackedVector2Array:
	var inner := Geometry2D.offset_polygon(part, -ROUND / dot, Geometry2D.JOIN_ROUND)
	var out := Geometry2D.offset_polygon(_biggest(inner), ROUND / dot, Geometry2D.JOIN_ROUND) if inner else inner
	return _biggest(out) if out else part


## The best room for cards in a part, from where to where it goes. At its left is the strip with the name and the life, at the
## outer edge. The lines of cards may reach further than that, see `_lines_on_cloth`.
func _room_in(place: int, at_top: bool) -> Rect2:
	var part := parts[place]
	var all := Rect2(part[0], Vector2.ZERO)
	for p in part:
		all = all.expand(p)
	var left := PackedFloat32Array()
	var right := PackedFloat32Array()
	var high := all.size.y / TRIES
	for i in TRIES:
		var reach := Vector2(-INF, INF)
		for at: float in [0.02, 0.5, 0.98]:
			var there := _reach(part, all.position.y + (i + at) * high)
			reach = Vector2(maxf(reach.x, there.x), minf(reach.y, there.y))
		left.append(reach.x)
		right.append(reach.y)
	_reaches.append({"top": all.position.y, "high": high, "left": left, "right": right, "known": {}})
	if _at_side(place):
		return _largest_in(left, right, all.position.y, high)
	var covered := INSIDE + LIFE + (NAME if place > 0 else 0.0)
	var best := Rect2(all.get_center(), Vector2.ZERO)
	var most_room := 0.0
	for from in TRIES:
		for to in range(from, TRIES):
			var top := all.position.y + from * high
			var low := all.position.y + (to + 1) * high
			if low - top < 2 * LOWEST + covered / 2:
				continue
			var begins := _free(place, top, top + covered).x if at_top else _free(place, low - covered, low).x
			# Two lines of cards, and rather none that is short
			var long: Array[float] = []
			var ends := begins + STRIP
			var half := (low - top) / 2
			for i in 2:
				var reach := _free(place, top + i * half, top + (i + 1) * half)
				var beside := (i == 0) == at_top or covered > half * 1.2
				long.append(reach.y - (begins + STRIP if beside else reach.x))
				ends = maxf(ends, reach.y)
			var room := (long[0] + long[1] + 2 * minf(long[0], long[1])) * half
			if room > most_room:
				most_room = room
				best = Rect2(begins, top, ends - begins, low - top)
	return best


## The largest rectangle in a part that reaches so far at each step.
static func _largest_in(left: PackedFloat32Array, right: PackedFloat32Array, top: float, high: float) -> Rect2:
	var best := Rect2()
	for from in TRIES:
		var low := -INF
		var far := INF
		for to in range(from, TRIES):
			low = maxf(low, left[to])
			far = minf(far, right[to])
			var there := Rect2(low, top + from * high, maxf(0, far - low), (to - from + 1) * high)
			if there.get_area() > best.get_area():
				best = there
	return best


## From where to where a part reaches at this height, where it is the widest.
static func _reach(part: PackedVector2Array, y: float) -> Vector2:
	var edges := []
	for i in part.size():
		var a := part[i - 1]
		var b := part[i]
		if (a.y > y) != (b.y > y):
			edges.append(lerpf(a.x, b.x, (y - a.y) / (b.y - a.y)))
	edges.sort()
	var out := Vector2(INF, -INF)
	for i in range(1, edges.size(), 2):
		if edges[i] - edges[i - 1] > out.y - out.x:
			out = Vector2(edges[i - 1], edges[i])
	return out


func _settle(place: int, at_top: bool) -> void:
	super(place, at_top)
	if not _at_side(place):
		return
	# The name, and the life beside it
	var cell := cells[place]
	names[place] = Rect2(cell.position + Vector2.ONE * INSIDE, Vector2(PLATE, NAME))
	piles[place].life = in_space(place, Vector2((names[place].end.x + cell.end.x) / 2, cell.position.y + INSIDE + LIFE / 2))


func most_lines(place: int, high: float) -> int:
	if not _at_side(place):
		return super(place, high)
	return floori((cells[place].size.y - 2 * INSIDE - STEP - HEAD - _pile_lines(place, high, PILES.size()) * (high + GAP) + GAP) / (high + GAP) + 0.001)


## Rather few lines at the side, so that they lie together.
func line_counts(place: int, high: float, kinds: int) -> Array:
	if not _at_side(place):
		return super(place, high, kinds)
	var most_of_them := most_lines(place, high)
	return range(clampi(kinds, 1, most_of_them), most_of_them + 1) if most_of_them > 0 else [1]


func _pile_lines(place: int, high: float, many: int) -> int:
	return ceili(float(many) / _piles_beside(place, high))


func _piles_beside(place: int, high: float) -> int:
	return maxi(1, floori((cells[place].size.x - 2 * INSIDE + GAP) / (high * Card3D.WIDTH / Card3D.HEIGHT + GAP) + 0.001))


func lines(place: int, high: float, above: PackedFloat32Array, many: int) -> Lines:
	if not _at_side(place):
		return _lines_on_cloth(place, high, above, many)
	var out := Lines.new()
	var cell := cells[place].grow(-INSIDE)
	var wide := high * Card3D.WIDTH / Card3D.HEIGHT
	var beside := _piles_beside(place, high)
	var y := cell.position.y + HEAD
	for i in many:
		out.piles.append(Vector2(cell.position.x + (i % beside) * (wide + GAP) + wide / 2, y + (i / beside) * (high + GAP) + high / 2))
	y += _pile_lines(place, high, many) * (high + GAP) + STEP
	var count := above.size()
	var apart := cell.end.y - y - count * high
	for i in count:
		apart -= above[i]
	apart /= maxi(count - 1, 1)
	if apart < (GAP - 0.01 if count > 1 else 0.0):
		return null
	apart = minf(apart, LOOSE)
	out.high.resize(count)
	out.from.resize(count)
	# The creatures are the first below the piles, and the lands the last.
	for i in range(count - 1, -1, -1):
		y += above[i]
		out.high[i] = y + high / 2
		out.from[i] = cell.position.x
		y += high + apart
	out.to.resize(count)
	out.to.fill(cell.end.x)
	return out


## The cloth is not equally wide everywhere, so each line goes as far as it reaches there.
func _lines_on_cloth(place: int, high: float, above: PackedFloat32Array, many: int) -> Lines:
	var out := Lines.new()
	var cell := cells[place]
	var at_top := turns[place] != 0
	var wide := high * Card3D.WIDTH / Card3D.HEIGHT
	var count := above.size()
	var apart := cell.size.y - 2 * INSIDE - STEP - count * high
	for i in count:
		apart -= above[i]
	apart /= maxi(count - 1, 1)
	if apart < (GAP - 0.01 if count > 1 else 0.0):
		return null
	var covered := _covered(place) + (WORDS / 2 if players <= WIDE_PARTS else 0.0)
	var from_edge := INSIDE
	for i in count:
		var top := cell.position.y + from_edge if at_top else cell.end.y - from_edge - high - above[i]
		var reach := _free(place, top, top + above[i] + high)
		out.high.append(top + above[i] + high / 2)
		out.from.append(maxf(reach.x + INSIDE, cell.position.x + STRIP if from_edge < covered else -INF) + FRAME)
		out.to.append(reach.y - INSIDE)
		from_edge += above[i] + high + apart
	# The piles lie where there is the most room, and rather at the outer edge.
	for i in many:
		var line := 0
		for k in count:
			if out.to[k] - out.from[k] > out.to[line] - out.from[line] + wide / 2:
				line = k
		out.piles.append(Vector2(out.from[line] + wide / 2, out.high[line]))
		out.from[line] += wide + GAP
	return out


## From where to where the part of a player reaches everywhere between these two heights.
func _free(place: int, top: float, low: float) -> Vector2:
	var all := _reaches[place]
	var from := clampi(floori((top - all.top) / all.high), 0, TRIES - 1)
	var to := clampi(ceili((low - all.top) / all.high) - 1, from, TRIES - 1)
	var key := from * TRIES + to
	if not all.known.has(key):
		var out := Vector2(-INF, INF)
		for i in range(from, to + 1):
			out = Vector2(maxf(out.x, all.left[i]), minf(out.y, all.right[i]))
		all.known[key] = out
	return all.known[key]


## The part of a player as it is painted, in metres from the middle of the table.
func cloth_of(place: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in parts[place]:
		out.append(at(p))
	return out


func _has_cloth(place: int, there: Rect2) -> bool:
	return [there.position.y, there.end.y].all(func(y: float) -> bool:
		var reach := _reach(parts[place], y)
		return reach.x <= there.position.x and there.end.x <= reach.y)


func middle() -> Vector2:
	return outline.origin


func place_at(on_table: Vector2) -> int:
	if outline.beside(on_table - outline.origin) > 0:
		return -1
	return _belongs.find_custom(func(own: Rect2) -> bool: return own.has_point(on_screen(on_table)))
