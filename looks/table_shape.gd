class_name TableShape
extends RefCounted
## The table for a number of players: the outline of its cloth, who sits where, what each part is for, and where the
## worlds of the island are. Every number of players has a shape of its own, and everything that is built for the
## table follows it: cloth, rim, land, chairs, cards and camera.
##
## A point of the table is a Vector2: X to our right, and Y towards us, which is Z in the world. Everything that goes
## around the table begins at our right hand and goes on past us to our left, the way turns go.

const MOST := 6
## In a seat's own space: +Z leads to whoever sits there, and the cloth ends at 1. So their chair is always here.
const CHAIR := Look.HALF + Look.FRAME + 0.2
## How many directions are known. See `edge`.
const COLUMNS := 640

var players: int
## What it looks like, in words.
var name := ""
## Each seat's own space, from ours on, and how far it is turned around the table.
var seats: Array[Transform3D] = []
var turns: Array[float] = []
## Cards lie so far inside the edge of a field, and so far from the next line of cards.
const MARGIN := 0.014
const BETWEEN := 0.012
## See `has_to_show`.
const SHOWS := 0.6

## In each seat's own space: the field where permanents lie, and where those stand who attack this player. With two players,
## nobody needs a place to attack from.
var fields: Array[Rect2] = []
var middles: Array[Rect2] = []
## The same while nobody else is attacked, with room for two rows.
var alone: Array[Rect2] = []
## Parts of a field where no permanent may lie, because a pile or the life total is there. See TableLayout.
var taken: Array[Array] = []
## Whether the cards of a player look towards the middle of the table. Then what is attached to them looks out behind them.
var away: Array[bool] = []
## In each seat's own space, the middle of each pile and of the life total.
var piles: Array[Dictionary] = []
## Of a card on a pile, and the largest and the smallest on the battlefield.
var size := 1.3
var most := 2.4
var least := 1.0
## How many metres one unit of `lines` is.
var dot := 1.0
## Where the middle of each world is, by its number, and the order in which they lie around the table. See Island.
var worlds: Array[Vector2] = []
var order: Array[int] = []
## Where nobody has cards, for the dice.
var free: Array[Vector2] = []
## How far the next card of a pile of equal ones sticks out, for a card of size 1.
var step := Vector2(0.01, 0.011)
## How far away the camera is at home, and how far from the middle towards us it looks.
var distance := 2.55
var ahead := 0.07
## How far it looks to the right there, so that the question in the corner of the screen does not lie on our own cards.
var aside := 0.16
## All of it fits into a window of this shape. A narrower one shows more above and below it instead.
var wide := 16.0 / 9
## Whether there is only the cloth with its rim, and no island around it.
var bare := false
## On the start screen, two share a place. This is how far each of them moves aside.
var beside_you := 0.46

var _corners: Array[Bend] = []
var _edge := PackedFloat32Array()
var _line := Curve2D.new()
static var _made := {}


## Where cards of one size lie in the part of one player. The first line is at the outer edge.
class Lines:
	## Where the middle of the cards is, and where the room beside the piles begins and ends.
	var high: Array[float] = []
	var from: Array[float] = []
	var to: Array[float] = []
	## The middle of each pile, if they lie on the same lines.
	var piles: Array[Vector2] = []


## A corner of the outline. The cloth is round there.
class Bend:
	var at: Vector2
	var radius: float
	## Between the two sides that meet here
	var inwards: Vector2
	## Half of the angle between them
	var half: float
	var center: Vector2
	## Whether the cloth is between the two sides, and not beside them.
	var outer: bool
	## Whether the part of one player ends here and that of the next begins.
	var mark: bool
	var ways := PackedVector2Array()


## The table for so many players.
static func of(how_many: int) -> TableShape:
	how_many = clampi(how_many, 1, MOST)
	if not _made.has(how_many):
		_made[how_many] = TableShape.new(how_many)
	return _made[how_many]


func _init(how_many: int) -> void:
	players = how_many
	match players:
		0: return  # has a shape of its own, see WideShape and Quarters
		1, 2: _hourglass()
		3: _clover()
		4: _compass()
		5: _flower()
		_: _crown()
	_measure()


# ---- The five shapes ----
# Corners are [x, y, radius], and those where the part of the next player begins have a `true` behind. The first one is
# between the last player and us.

## Two bowls, and a waist between the two players. Two worlds lie in each bay.
func _hourglass() -> void:
	name = "Hourglass"
	var right := [[0.76, 0, 0.38, true], [1.2, 0.36, 0.2], [1.2, 1.0, 0.2]]
	_round(right + _mirrored(right.slice(1)) + _turned(right, PI) + _turned(_mirrored(right.slice(1)), PI))
	for turn: float in [0.0, PI]:
		_sit(turn, 1.0)
	size = 1.7
	most = 2.8
	least = 1.25
	# On each side of the cards there is room for a column, and both have to be seen beside what the screen shows there.
	aside = 0.06
	var own := _column(0.965, [1.0, 0.99, 0.95]).merged({"command": Vector2(-0.95, 0.345), "life": Vector2(-0.93, 0.68)})
	_lay(Rect2(-0.83, 0.06, 1.66, 0.91), Rect2(), Rect2(), own, own)
	_found([Vector2(1.5, 0.4), Vector2(-1.5, 0.4), Vector2(-1.5, -0.4), Vector2(1.5, -0.4)])
	for i in 4:
		free.append(Vector2(-0.42 - i * 0.055, 0.025 * (i % 2 * 2 - 1)))


## Three leaves that grow together.
func _clover() -> void:
	name = "Clover"
	var all := []
	for i in 3:
		all += _turned([[0.80, 0.462, 0.13, true], [0.86, 1.02, 0.36], [-0.86, 1.02, 0.36]], i * TAU / 3)
		_sit(-i * TAU / 3, 1.0)
	_round(all)
	size = 1.1
	var own := _column(0.895, [0.655, 0.655, 0.655]).merged({"command": Vector2(-0.57, 0.85), "life": Vector2(-0.74, 0.64)})
	_lay(Rect2(-0.655, 0.385, 1.215, 0.57), Rect2(-0.2, 0.12, 0.54, 0.24), Rect2(-0.42, -0.06, 0.84, 0.42), own, own)
	_found([Vector2(1.42, 0.42), Vector2(-1.42, 0.42), Vector2(-0.44, -1.42), Vector2(0.44, -1.42)])
	free = [Vector2(-0.3, 0.31), Vector2(0.43, 0.33), Vector2(0.0, -0.62), Vector2(0.0, -0.7)]
	distance = 2.6


## A rose of the winds that points into the four corners.
func _compass() -> void:
	name = "Compass"
	var all := []
	for i in 4:
		all += _turned([[1.17, 1.17, 0.08, true], [0.56, 1.0, 0.5], [-0.56, 1.0, 0.5]], i * TAU / 4)
		_sit(-i * TAU / 4, 1.0)
	_round(all)
	# Everyone has a strip that reaches into the corner on their right, like a pinwheel. The others' piles lie along
	# their own edge, so that both corners in front of us are ours.
	var theirs := _column(0.965, [0.903, 0.903, 0.903]).merged({"command": Vector2(-0.01, 0.865), "life": Vector2(-0.185, 0.88)})
	_lay(Rect2(-0.275, 0.285, 1.075, 0.685), Rect2(-0.09, 0.09, 0.36, 0.185), Rect2(-0.27, -0.27, 0.54, 0.545),
		_column(0.965, [0.905, 0.905, 0.905]).merged({"command": Vector2(-0.68, 0.912), "life": Vector2(-0.47, 0.9)}), theirs)
	# In front of whoever sits at our left, the corner has our own life total.
	piles[1] = theirs.merged(_column(0.95, [0.69, 0.69, 0.69]), true)
	_found([Vector2(1.33, 1.33), Vector2(-1.33, 1.33), Vector2(-1.33, -1.33), Vector2(1.33, -1.33)])
	free = [Vector2(1.03, -1.04), Vector2(1.02, -0.88), Vector2(-1.03, -1.04), Vector2(-1.02, -0.88)]


## Five petals, and a fifth world between the two players across from us.
func _flower() -> void:
	name = "Flower"
	const ASIDE := 0.11
	var all := []
	for i in 5:
		all += _turned([[0.541, 0.728, 0.035, true], [0.775, 1.13, 0.14], [0.055, 1.19, 1.2], [-0.625, 1.13, 0.16]], i * TAU / 5)
		_sit(-i * TAU / 5, 1.15, ASIDE)
	_round(all)
	size = 1.05
	var own := _column(0.965, [0.335, 0.335, 0.335]).merged({"command": Vector2(-0.38, 0.88), "life": Vector2(-0.57, 0.84)})
	_lay(Rect2(-0.465, 0.4, 0.89, 0.58), Rect2(-0.27, 0.24, 0.54, 0.145), Rect2(-0.42, -0.02, 0.72, 0.405), own, own)
	least = 0.95
	_found([54, 126, 198, 342, 270].map(func(a: int) -> Vector2: return Vector2.from_angle(deg_to_rad(a)) * 1.66))
	for i in range(1, 5):
		free.append(Vector2(0.62, 0.99).rotated(i * TAU / 5))
	distance = 2.8
	beside_you = 0.34
	wide = 1.8
	ahead = 0.15
	aside = 0.06


## We sit at its foot, and the three across from us between its points.
func _crown() -> void:
	name = "Crown"
	var right := [[1.42, 1.0, 0.3, true]]
	var side := [[1.40, -0.38, 0.5], [1.72, -1.02, 0.06, true], [1.05, -0.93, 0.5], [0.5, -1.5, 0.06, true], [0.34, -1.12, 0.3]]
	_round(right + _mirrored(right) + _mirrored(side, false) + _reversed(side))
	for one: Array in [[0.0, 0.0, 1.0], [-90.0, -1.4, 0.42], [-162.0, -1.035, -0.9], [180.0, 0.0, -1.11], [162.0, 1.035, -0.9], [90.0, 1.4, 0.42]]:
		_sit_at(deg_to_rad(one[0]), Vector2(one[1], one[2]))
	size = 1.1
	var theirs := _column(0.955, [0.325, 0.325, 0.325]).merged({"command": Vector2(-0.16, 0.87), "life": Vector2(-0.33, 0.88)})
	_lay(Rect2(-0.415, 0.28, 0.825, 0.69), Rect2(-0.3, 0.12, 0.6, 0.145), Rect2(-0.3, -0.13, 0.6, 0.395),
		_column(0.955, [0.595, 0.595, 0.595]).merged({"command": Vector2(-0.52, 0.87), "life": Vector2(-0.683, 0.9)}), theirs)
	# The middle of this table is large, so our own field reaches far into it.
	piles[1] = theirs.merged(_column(0.955, [0.29, 0.29, 0.29]), true)
	fields[0] = Rect2(-0.6, 0.2, 1.28, 0.77)
	fields[1] = Rect2(-0.45, 0.28, 0.84, 0.69)
	fields[5] = Rect2(-0.43, 0.28, 0.84, 0.69)
	middles[0] = Rect2(-0.3, 0.045, 0.6, 0.145)
	middles[1] = Rect2(-0.53, 0.12, 0.3, 0.145)
	middles[2] = Rect2(-0.47, 0.12, 0.33, 0.145)
	middles[4] = Rect2(0.14, 0.12, 0.33, 0.145)
	middles[5] = Rect2(0.23, 0.12, 0.3, 0.145)
	for i in 6:
		alone[i] = Rect2(middles[i].position.x, -0.13, middles[i].size.x, 0.395)
	alone[0] = Rect2(-0.55, -0.23, 1.1, 0.42)
	least = 0.95
	_found([Vector2(1.35, 1.38), Vector2(-1.35, 1.38), Vector2(-1.84, -0.47), Vector2(1.84, -0.47)])
	free = [Vector2(-0.58, -1.18), Vector2(0.58, -1.18), Vector2(-1.5, -0.86), Vector2(1.5, -0.86)]
	distance = 2.8
	beside_you = 0.3
	wide = 2.12
	ahead = -0.01
	aside = -0.05


func _sit(turn: float, far: float, aside := 0.0) -> void:
	_sit_at(turn, Vector2(sin(turn) * far + cos(turn) * aside, cos(turn) * far - sin(turn) * aside))


## Somebody sits at this point of the edge and looks over the table.
func _sit_at(turn: float, edge: Vector2) -> void:
	var turned := Basis(Vector3.UP, turn)
	turns.append(turn)
	seats.append(Transform3D(turned, Vector3(edge.x, 0, edge.y) - turned.z * Look.HALF))


## What the parts of the table are for: the same for everybody, except that our piles may lie elsewhere.
func _lay(field: Rect2, middle: Rect2, wide: Rect2, own: Dictionary, theirs: Dictionary) -> void:
	for i in seats.size():
		fields.append(field)
		middles.append(middle)
		alone.append(wide)
		taken.append([])
		away.append(false)
		piles.append(own if i == 0 else theirs)


## Places for the library, the graveyard and the exile above each other, whose lower end is at `low`. Each has its own X,
## because the edge of the cloth is not straight.
func _column(low: float, x: Array) -> Dictionary:
	var high := Card3D.HEIGHT * size
	var out := {}
	for i in x.size():
		out[["library", "graveyard", "exile"][i]] = Vector2(x[i], low - high / 2 - i * (high + 0.016))
	return out


## Places for the worlds, by their number.
func _found(places: Array) -> void:
	worlds.assign(places)
	order.assign(range(worlds.size()))
	order.sort_custom(func(a: int, b: int) -> bool: return fposmod(worlds[a].angle(), TAU) < fposmod(worlds[b].angle(), TAU))


static func _turned(corners: Array, angle: float) -> Array:
	return corners.map(func(c: Array) -> Array:
		var at := Vector2(c[0], c[1]).rotated(angle)
		return [at.x, at.y] + c.slice(2))


static func _reversed(corners: Array) -> Array:
	var out := corners.duplicate()
	out.reverse()
	return out


## The same on the other side, in the order in which one passes it there.
static func _mirrored(corners: Array, turn_around := true) -> Array:
	var out := corners.map(func(c: Array) -> Array: return [-c[0]] + c.slice(1))
	return _reversed(out) if turn_around else out


# ---- Lines of cards ----

## In which order so many lines are tried for cards that are so high, which are of so many kinds. Here creatures always have
## the line in front for themselves, and there are rather few lines than many.
func line_counts(place: int, high: float, _kinds: int) -> Array:
	return range(2, floori((fields[place].size.y - 2 * MARGIN + BETWEEN) / (high + BETWEEN) + 0.001) + 1)


## Whether other cards may lie in front while there are no creatures.
func front_is_free() -> bool:
	return false


## How much of each card has to show at least in a row that has no creatures, when they are so high. Large cards do not lie on
## each other, and others rather do that a little than be even smaller.
func has_to_show(high: float) -> float:
	return lerpf(SHOWS, 1, clampf(inverse_lerp(least, most, high * dot / Card3D.HEIGHT), 0, 1))


## The lines for cards that are so high, or null if there is no room, in the own space of this player. What is attached to
## them looks out beyond them by so much on each line.
func lines(place: int, high: float, above: PackedFloat32Array, _many: int) -> Lines:
	var field := fields[place].grow(-MARGIN)
	var count := above.size()
	var apart := field.size.y - count * high
	for one in above:
		apart -= one
	apart /= maxi(count - 1, 1)
	# One line of the smallest cards has to fit, whatever is attached to them.
	if apart < (BETWEEN - 0.0001 if count > 1 else 0.0) and (count > 1 or high > least * Card3D.HEIGHT + 0.0001):
		return null
	var out := Lines.new()
	var at := field.end.y
	for one in above:
		if away[place]:
			at -= one
		var line := Rect2(field.position.x, at - high, field.size.x, high)
		out.high.append(at - high / 2)
		out.from.append(line.position.x)
		out.to.append(line.end.x)
		for part: Rect2 in taken[place]:
			if not part.grow_individual(0, BETWEEN / 2, 0, BETWEEN / 2).intersects(line):
				continue
			if part.get_center().x < field.get_center().x:
				out.from[-1] = maxf(out.from[-1], part.end.x + BETWEEN)
			else:
				out.to[-1] = minf(out.to[-1], part.position.x - BETWEEN)
		at -= high + apart + (0.0 if away[place] else one)
	return out


## A point of `lines` in the own space of a player.
func in_space(_place: int, point: Vector2) -> Vector2:
	return point


# ---- The outline ----

func _round(corners: Array) -> void:
	# The part of the first player begins with the first corner.
	for i in corners.size():
		var c: Array = corners[i]
		var one := Bend.new()
		one.at = Vector2(c[0], c[1])
		one.radius = c[2]
		one.mark = c.size() > 3
		var before := (_point(corners[i - 1]) - one.at).normalized()
		var after := (_point(corners[(i + 1) % corners.size()]) - one.at).normalized()
		one.half = acos(clampf(before.dot(after), -1, 1)) / 2
		one.inwards = (before + after).normalized()
		one.outer = before.cross(after) < 0
		one.center = one.at + one.inwards * one.radius / sin(one.half)
		# From where the round part begins to where it ends, as seen from its middle
		var first := one.at + before * one.radius / tan(one.half) - one.center
		var last := one.at + after * one.radius / tan(one.half) - one.center
		var all := first.angle_to(last)
		var many := maxi(4, int(maxf(absf(all) / 0.12, absf(all) * one.radius / 0.03)))
		many += many % 2
		for k in many + 1:
			one.ways.append(first.normalized().rotated(all * k / many))
		_corners.append(one)


static func _point(c: Array) -> Vector2:
	return Vector2(c[0], c[1])


## The outline, moved outwards by so much, or inwards below 0. Every ring has the same number of points, and points of
## the same number belong together. It is closed: the last point is the first one.
func ring(out: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for c in _corners:
		var wide := c.radius + (out if c.outer else -out)
		for way in c.ways:
			if wide > 0:
				points.append(c.center + way * wide)
			else:
				# No longer round: the two sides meet in a point.
				points.append(c.at - c.inwards * out / sin(c.half) * (1 if c.outer else -1))
	# From the middle of the first corner on
	var start := _corners[0].ways.size() / 2
	points = points.slice(start) + points.slice(0, start + 1)
	return points


## Where the part of each player begins on a ring, as the number of a point. The last one is the end of the ring.
func starts() -> PackedInt32Array:
	var out := PackedInt32Array()
	var at := -_corners[0].ways.size() / 2
	for c in _corners:
		if c.mark:
			out.append(at + c.ways.size() / 2)
		at += c.ways.size()
	out.append(at + _corners[0].ways.size() / 2)
	return out


func _measure() -> void:
	var points := ring(0)
	for p in points:
		_line.add_point(p)
	_line.bake_interval = 0.02
	# How far away the cloth ends in each direction. Seen from the middle, no part of it hides another.
	_edge.resize(COLUMNS)
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var from := a.angle()
		var wide := angle_difference(from, b.angle())
		var first := ceili(from / TAU * COLUMNS - 0.0001)
		for k in range(first, floori((from + wide) / TAU * COLUMNS + 0.0001) + 1):
			var way := Vector2.from_angle(TAU * k / COLUMNS)
			_edge[posmod(k, COLUMNS)] = a.cross(b - a) / way.cross(b - a)


## How far from the middle the cloth ends in this direction.
func edge(angle: float) -> float:
	return look_up(_edge, angle)


## A value for this direction, from a row with one for each of the COLUMNS.
static func look_up(row: PackedFloat32Array, angle: float) -> float:
	var at := fposmod(angle / TAU, 1.0) * COLUMNS
	var i := int(at)
	return lerpf(row[i % COLUMNS], row[(i + 1) % COLUMNS], at - i)


## How far beside the cloth a point is. On the cloth, it is below 0.
func beside(at: Vector2) -> float:
	var far := at.distance_to(_line.get_closest_point(at))
	return far if at.length() > edge(at.angle()) else -far


## Where a player sits and looks at the table.
func chair(place: int) -> Transform3D:
	return seats[place] * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, CHAIR))


## What belongs to a player and is painted in their color, in their own space.
func ground(place: int) -> Rect2:
	return fields[place]


## How far the cloth reaches before this seat, in its own space.
func edge_before(seat: Transform3D) -> float:
	var from := Vector2(seat.origin.x, seat.origin.z)
	var to := seat * Vector3(0, 0, 2)
	var points := ring(0)
	var out := Look.HALF
	for i in points.size() - 1:
		var met: Variant = Geometry2D.segment_intersects_segment(from, Vector2(to.x, to.z), points[i], points[i + 1])
		if met != null:
			out = from.distance_to(met)
	return out


## The world to the left of this player.
func world_left_of(place: int) -> int:
	var at := ring(0)[starts()[place + 1]]
	var own := chair(place).origin
	# If there are two, the one that is closer to the player.
	var far := worlds.map(func(world: Vector2) -> float: return world.distance_to(at) + 0.02 * world.distance_to(Vector2(own.x, own.z)))
	return far.find(far.min())


## A band that follows the outline, from points (distance outwards, height), from the inside to the outside. UV is how
## far along it is from the middle of its player, and how far out. UV2 is the place of that player, and how far
## along their part it is, from 0 to 1.
func band(outline: PackedVector2Array) -> ArrayMesh:
	var made := Shapes.Builder.new()
	var heights := Shapes._normals(outline, -1)
	var rings: Array[PackedVector2Array] = []
	for p in outline:
		rings.append(ring(p.x))
	var middle := ring((outline[0].x + outline[-1].x) / 2)
	var marks := starts()
	for place in marks.size() - 1:
		var from := marks[place]
		var to := marks[place + 1]
		var along := PackedFloat32Array([0.0])
		var own := seats[mini(place, seats.size() - 1)] * Vector3(0, 0, Look.HALF)
		var nearest := INF
		var at_middle := 0.0
		for i in range(from + 1, to + 1):
			var here := Geometry2D.get_closest_point_to_segment(Vector2(own.x, own.z), middle[i - 1], middle[i])
			if here.distance_to(Vector2(own.x, own.z)) < nearest:
				nearest = here.distance_to(Vector2(own.x, own.z))
				at_middle = along[-1] + here.distance_to(middle[i - 1])
			along.append(along[-1] + middle[i].distance_to(middle[i - 1]))
		var first := made.count()
		for i in range(from, to + 1):
			var side := _normal(i)
			for k in outline.size():
				var p := rings[k][i]
				made.add(Vector3(p.x, outline[k].y, p.y), Vector3(side.x * heights[k].x, heights[k].y, side.y * heights[k].x), Vector2(along[i - from] - at_middle, outline[k].x), Vector3(-side.y, 0, side.x), Vector2(place, along[i - from] / along[-1]))
		made.join(to - from, outline.size(), outline, first)
	return made.mesh()


var _normals := PackedVector2Array()

## Which way is out at this point of every ring.
func _normal(i: int) -> Vector2:
	if not _normals:
		for c in _corners:
			for way in c.ways:
				_normals.append(way if c.outer else -way)
		var start := _corners[0].ways.size() / 2
		_normals = _normals.slice(start) + _normals.slice(0, start + 1)
	return _normals[i]


## The cloth inside of a ring, lying flat.
func sheet(out: float) -> ArrayMesh:
	var made := Shapes.Builder.new()
	made.add(Vector3.ZERO, Vector3.UP, Vector2(0, out), Vector3.RIGHT)
	var points := ring(out)
	for p in points:
		made.add(Vector3(p.x, 0, p.y), Vector3.UP, Vector2(0, out), Vector3.RIGHT)
	for i in range(1, points.size()):
		made._triangle(0, i, i + 1)
	return made.mesh()
