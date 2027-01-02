class_name FromAbove
extends RefCounted
## Where the camera is for the view from above, and where the names go there. It looks straight down at the table from one's own
## seat: every card, every pile and every life total stays where it is, and only the camera moves. The table is as large as it
## can be without anything of the players being under the steps, the buttons, the question or one's own hand.
##
## Places on the table are in metres, and places on the screen in pixels while the whole table is to be seen.

## How much the camera sees, in degrees.
const FOV := 53.0
## Between the table and the edge of the screen or of something else.
const GAP := 6.0
## What else is on the screen, as wide and as high as it is: the steps of the turn at the lower left, the last lines of the
## journal at the upper left, the buttons at the upper right, and the question at the lower right.
const STEPS := Vector2(178, 430)
const LINES := Vector2(360, 52)
const BUTTONS := Vector2(592, 52)
const QUESTION := Vector2(TableLayout.QUESTION, 200)
## How much wider the question can become, for an answer with many words. Only the stack makes room for that.
const WIDE_QUESTION := 1.5
## On a smaller screen than this, all of these are smaller as well. Otherwise nothing would be left for the table.
const SMALLEST := Vector2(1280, 720)
## So much of the cloth may be beyond the upper edge of the screen, in metres, if nothing lies there. With six players, two
## long points go there.
const POINTS := 0.16
## How large a name is: with a line for each thing, or with all in one line below it.
const HIGH_NAME := Vector2(128, 88)
const LOW_NAME := Vector2(176, 56)
## How far apart the places for a name are that are tried, in pixels.
const STEP := 6.0
## Half of the room that a life total with three digits needs on the table, in metres.
const NUMBER := Vector2(0.13, 0.065)
## How large the words about an attack can be that stand above or below it, in metres, see AttackWords.
const WORDS := Vector2(0.42, 0.16)
## Further away from the life total than this, in pixels, a name does not tell whose it is. Then the camera goes a little
## further away, up to so many times.
const NEAR := 160.0
const TIMES := 8

var players: int
var shape: TableShape
## What it was made for.
var screen: Vector2
## How many metres one pixel is, and what is in the middle of the screen.
var dot: float
var middle: Vector2
## Where the name of each player goes, from us on. One's own name is beside the hand.
var names: Array[Rect2] = []

## What belongs to the players, as corners on the table: their fields, piles and life totals, and the places for attackers.
var _parts: Array[PackedVector2Array] = []
var _bounds: Array[Rect2] = []
## The parts of the screen that belong to something else, and the numbers of the life totals on it.
var _others: Array[Rect2] = []
var _numbers: Array[Rect2] = []
static var _last: FromAbove


## The one for so many players on a screen of this size.
static func of(how_many: int, on_screen: Vector2) -> FromAbove:
	how_many = clampi(how_many, 1, TableShape.MOST)
	if not _last or _last.players != how_many or _last.screen != on_screen.max(Vector2.ONE):
		_last = FromAbove.new(how_many, on_screen)
	return _last


func _init(how_many: int, on_screen: Vector2) -> void:
	players = how_many
	shape = TableShape.of(players)
	screen = on_screen.max(Vector2.ONE)
	_gather()
	var by := _small()
	var hand := _hand()
	_others = [
		Rect2(0, screen.y - STEPS.y * by, STEPS.x * by, screen.y),
		Rect2(Vector2.ZERO, LINES * by),
		Rect2(screen.x - BUTTONS.x * by, 0, screen.x, BUTTONS.y * by),
		Rect2(screen - QUESTION * by, screen),
		Rect2(0, hand, screen.x, screen.y),
	]
	_look(hand, 0)
	_name(by)
	var first := dot
	for i in TIMES + 1:
		if _far() <= NEAR * by:
			break
		_look(hand, dot * 1.02 if i < TIMES else first)
		_name(by)


## Where the camera is, in the words of CameraRig.go.
func place() -> Dictionary:
	return {"target": Vector3(middle.x, Look.TABLE_HEIGHT, middle.y), "turn": 0.0, "height": PI / 2, "distance": screen.y * dot / 2 / tan(deg_to_rad(FOV) / 2), "fov": FOV}


## A point of the screen as a place on the table.
func at(point: Vector2) -> Vector2:
	return middle + (point - screen / 2) * dot


func on_screen(on_table: Vector2) -> Vector2:
	return (on_table - middle) / dot + screen / 2


## Where the stack can go: everywhere between the steps, the buttons and the hand, also beside the table, but rather not where
## the question is, see FreeRoom.
func room() -> Rect2:
	var by := _small()
	var from := Vector2(STEPS.x, BUTTONS.y) * by + Vector2.ONE * GAP * by
	return Rect2(from, (Vector2(screen.x - GAP * by, _hand()) - from).max(Vector2.ONE))


func keeps() -> Array[Array]:
	return [[Rect2(screen - QUESTION * Vector2(WIDE_QUESTION, 1) * _small(), screen), 6.0]]


## The table without the island around it.
func table() -> TableShape:
	var out := TableShape.new(players)
	out.bare = true
	return out


func middle_of_table() -> Vector2:
	return Vector2.ZERO


## How wide the name of a player is, which corner of it stays where it is on the table, and whether that is an upper one.
func name_wide(place: int) -> float:
	return names[place].size.x


func name_hangs(place: int) -> bool:
	return names[place].get_center().y < screen.y / 2


func name_corner(place: int) -> Vector2:
	return at(Vector2(names[place].position.x, names[place].position.y if name_hangs(place) else names[place].end.y))


## Whether its words are in two lines only.
func name_is_low(place: int) -> bool:
	return names[place].size.x > HIGH_NAME.x * _small()


func shown(there: Rect2) -> Rect2:
	return there


## How much smaller everything else is on a small screen.
func _small() -> float:
	return minf(1, minf(screen.x / SMALLEST.x, screen.y / SMALLEST.y))


## Where the room for one's own hand begins.
func _hand() -> float:
	return screen.y - minf(screen.y, screen.x / CameraRig.WIDE) * HandView.MOST_SHOWS - GAP * _small()


func _gather() -> void:
	for facing: bool in [true, false]:
		# The piles lie a little closer together if the cards face their owners.
		var layout := TableLayout.new(players, 0)
		layout.facing = facing
		for seat in players:
			for which in layout.piles:
				_add(layout.pile(seat, which), Rect2(-Card3D.WIDTH / 2, -Card3D.HEIGHT / 2, Card3D.WIDTH, Card3D.HEIGHT))
			if facing:
				_add(layout.seat_space(seat), layout.area(seat))
				_add(layout.seat_space(seat), shape.middles[seat])
				_add(Transform3D(layout.seat_space(seat).basis, layout.life(seat)), Rect2(Vector2.ONE * -TableLayout.LIFE, Vector2.ONE * 2 * TableLayout.LIFE))


func _add(space: Transform3D, part: Rect2) -> void:
	if not part.has_area():
		return
	var corners := PackedVector2Array()
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]:
		var there := space * Vector3(part.position.x + part.size.x * corner.x, 0, part.position.y + part.size.y * corner.y)
		corners.append(Vector2(there.x, there.z))
	var around := Rect2(corners[0], Vector2.ZERO)
	for corner in corners:
		around = around.expand(corner)
	_parts.append(corners)
	_bounds.append(around)


## Whether something of the players lies in this part of the table.
func _is_taken(there: Rect2) -> bool:
	for i in _parts.size():
		if there.intersects(_bounds[i]) and _meet(there, _parts[i]):
			return true
	return false


## Whether a rectangle and another one that may be turned have something in common. Their bounds meet already.
static func _meet(there: Rect2, other: PackedVector2Array) -> bool:
	for side in 2:
		var way := other[side + 1] - other[side]
		var ends := Vector2(way.dot(other[side]), way.dot(other[side + 1]))
		var middle := way.dot(there.get_center())
		var reach := (absf(way.x) * there.size.x + absf(way.y) * there.size.y) / 2
		if middle + reach <= ends.x or middle - reach >= ends.y:
			return false
	return true


## Finds how close the camera can be: so that the table is as large as possible, and rather in the middle of the screen. One
## pixel is at least `closest` metres.
func _look(low: float, closest: float) -> void:
	var gap := GAP * _small()
	var content := _bounds[0]
	for part in _bounds:
		content = content.merge(part)
	var cloth := INF
	for point in shape.ring(0):
		cloth = minf(cloth, point.y)
	content = content.expand(Vector2(0, maxf(cloth, content.position.y - POINTS)))
	var least := maxf(closest, maxf(content.size.y / (low - 2 * gap), content.size.x / (screen.x - 2 * gap)))
	# Far enough away for every screen, if nothing else is.
	var best := least * 3
	var found := best
	var where := Vector2(0, content.end.y - (low - gap - screen.y / 2) * best)
	for i in 90:
		dot = least * pow(1.012, i)
		if dot >= best:
			break
		# On a high screen, as much room is left above the table as below it.
		var spare := low - 2 * gap - content.size.y / dot
		for k in 21:
			var aside := ceili(k / 2.0) * (1 if k % 2 else -1) * screen.x * 0.012
			var bad := dot * (1 + absf(aside) / screen.x)
			middle = Vector2(-aside * dot, content.end.y - (low - gap - spare / 2 - screen.y / 2) * dot)
			if bad < best and _is_free():
				best = bad
				found = dot
				where = middle
				break
	dot = found
	middle = where


## Whether nothing of the players is under anything else now.
func _is_free() -> bool:
	return not _others.any(func(other: Rect2) -> bool: return _is_taken(Rect2(at(other.position), other.size * dot)))


## Puts the name of everybody else as close to their life total as there is room, and rather at the outside of the table.
func _name(by: float) -> void:
	names.assign([Rect2()])
	_numbers.clear()
	var layout := TableLayout.new(players, 0)
	var room := Rect2(Vector2.ZERO, Vector2(screen.x, _hand())).grow(-GAP * by / 2)
	for place in players:
		var life := layout.life(place)
		_numbers.append(Rect2(on_screen(Vector2(life.x, life.z) - NUMBER), NUMBER * 2 / dot))
	for place in players:
		var life := layout.life(place)
		var side := -1 if life.z > middle.y else 1
		_numbers.append(Rect2(on_screen(Vector2(life.x, life.z + side * AttackWords.BELOW) - WORDS / 2), WORDS / dot))
	for place in range(1, players):
		var life := _numbers[place].get_center()
		names.append(_near(life, (life - on_screen(Vector2.ZERO)).angle(), room, by))


## How far away from their life total the name is that is the furthest away.
func _far() -> float:
	var out := 0.0
	for place in range(1, players):
		var life := _numbers[place].get_center()
		out = maxf(out, life.distance_to(life.clamp(names[place].position, names[place].end)))
	return out


func _near(life: Vector2, outwards: float, room: Rect2, by: float) -> Rect2:
	for far in range(0, int(screen.length()), int(maxf(STEP * by, 1))):
		for k in 24:
			var way := Vector2.from_angle(outwards + ceili(k / 2.0) * (1 if k % 2 else -1) * TAU / 24)
			for size: Vector2 in [HIGH_NAME * by, LOW_NAME * by]:
				# So that its nearest point is so far away
				var reach := (size / 2 / way.abs().max(Vector2.ONE * 0.001))
				var there := Rect2(life + way * (far + minf(reach.x, reach.y)) - size / 2, size)
				if room.encloses(there) and not (_others + _numbers).any(there.intersects) and not names.any(there.grow(GAP * by).intersects) and not _is_taken(Rect2(at(there.position), there.size * dot)):
					return there
	return Rect2(room.position, HIGH_NAME * by)
