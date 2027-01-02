class_name Quarters
extends TableShape
## Where everything lies in the essential view. Its table is made for the screen and not for people who sit around it: everybody has an equal
## part of it, like four who each take a quarter of a square table. We are at the bottom left, and turns go around the way
## the hands of a clock do. In every part the lands lie at the outer edge and the creatures towards the middle, and a strip
## at the left has the name and the life of that player. All cards are equally large, also those on the piles, which lie
## on the same lines as the others.
##
## Everything here is in pixels first, as large as they are on the screen for a camera that looks straight down. `at` makes them
## places on the table. The camera leans a little, so that one sees that it is a real table, and `seen` says where a place
## is on the screen then: what is further away is a little smaller.

## How far the camera would be away if it looked straight down, how much it sees in degrees, and how far it leans.
const FAR := 2.35
const FOV := 53.0
const LEAN := 11.0
## What other parts of the screen need: the steps at the left, the last lines of the journal and the buttons at the top, and
## one's own hand at the bottom, as a part of the height. At the right, one sees a little of the world beside the table.
const LEFT := 214.0
const TOP := 78.0
const RIGHT := 58.0
const HAND := 0.163
## Between two parts, and between the edge of a part and what lies in it.
const APART := 18.0
const INSIDE := 9.0
## How wide the strip of a player is, and how much of it the name and the life need.
const STRIP := 136.0
const NAME := 92.0
const LIFE := 70.0
## What the words about an attack need beyond the life. Where a part is wide, no pile lies there.
const WORDS := 46.0
const WIDE_PARTS := 3
## How wide a name is on the screen.
const PLATE := STRIP - INSIDE
## Between two lines of cards, and between two piles.
const GAP := 7.0
## Those who fight step forward by so much.
const STEP := 13.0
## How high a card is at most, and at least.
const HIGHEST := 200.0
const LOWEST := 52.0
## On a smaller screen than this, everything is as large as on this one, and then drawn smaller.
const SMALLEST := Vector2(1280, 720)
## Cards rather lie on each other than be less high than this, and one that lies under the next still shows half of itself.
const EASY := 92.0
const PILES: Array[String] = ["command", "library", "graveyard", "exile"]

## The same for this table.
var easy := EASY
## The size of the screen, and how many metres one pixel is. It is `zoom` times as large as the one that is `shown_on`.
var screen: Vector2
var dot: float
var shown_on: Vector2
var zoom: float
## How far the camera leans here, in degrees, and where it is, see `pose`.
var lean: float
var _camera: Dictionary
var _largest := 0.0
## The part of each player, and where their name goes, both on the screen. One's own name has its place beside the hand.
var cells: Array[Rect2] = []
var names: Array[Rect2] = []


## How much smaller things are on the screen at the outer edge of each part.
var shrinks: Array[float] = []


## Where cards of one size lie in the part of one player. The first line is at the outer edge.
class Lines:
	## How high the middle of the cards is on the screen, and where the room beside the piles begins and ends.
	var high: Array[float] = []
	var from: Array[float] = []
	var to: Array[float] = []
	## The middle of each pile.
	var piles: Array[Vector2] = []


func _init(how_many: int, on_screen: Vector2, leans := LEAN) -> void:
	super(0)
	players = how_many
	name = "Quarters"
	shown_on = on_screen
	screen = planned(on_screen)
	zoom = screen.y / maxf(on_screen.y, 1)
	dot = 2 * FAR * tan(deg_to_rad(FOV) / 2) / screen.y
	step = Vector2(0.013, 0.002)
	lean = leans
	_camera = pose(screen, lean)
	var at_top := _divide()
	for place in cells.size():
		_settle(place, at_top[place])
	most = largest() * dot / Card3D.HEIGHT
	size = most
	least = LOWEST * dot / Card3D.HEIGHT
	for place in cells.size():
		put_piles(place, lines(place, largest(), [0, 0], PILES.size()), PILES)


## The screen for which everything is planned, with the same shape as this one.
static func planned(on_screen: Vector2) -> Vector2:
	var real := on_screen.max(Vector2.ONE)
	return real * maxf(1, maxf(SMALLEST.x / real.x, SMALLEST.y / real.y))


## Gives everybody a part. Returns who has their outer edge at the top.
func _divide() -> Array[bool]:
	var across := ceili(players / 2.0)  # at the top
	var near := maxi(1, players - across)
	var low := screen.y * (1 - HAND)
	# The lower edge is the nearest one, so there the table can be less wide to reach as far on the screen.
	var by := 1 / _shrink(low)
	var board := Rect2(screen.x / 2 + (LEFT - screen.x / 2) * by, TOP, (screen.x - LEFT - RIGHT) * by, low - TOP)
	# Whoever shares their row with fewer others has a wider part, so the row is a little less high.
	var high := (board.size.y - APART) * (0.5 if near == across else 0.46)
	var bottom := _row(Rect2(board.position.x, board.end.y - high, board.size.x, high), near)
	var top := _row(Rect2(board.position, Vector2(board.size.x, board.size.y - APART - high)), across)
	cells.append(bottom.pop_front())
	if players > 1:
		cells.append_array(top)
	bottom.reverse()
	cells.append_array(bottom)
	var out: Array[bool] = []
	out.assign(range(cells.size()).map(func(place: int) -> bool: return place > 0 and place <= across))
	return out


## The table that all of this lies on.
func table() -> TableShape:
	return WideShape.new(self)


## Where the middle of that table is, in metres.
func middle_of_table() -> Vector2:
	return at(all().get_center())


static func _row(room: Rect2, count: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var wide := (room.size.x - APART * (count - 1)) / count
	for i in count:
		out.append(Rect2(room.position.x + i * (wide + APART), room.position.y, wide, room.size.y))
	return out


## What lies where in the part of one player. Those at the top have everything the other way around from top to bottom.
func _settle(place: int, at_top: bool) -> void:
	var cell := cells[place]
	var field := cell.grow_individual(-STRIP, -INSIDE, -INSIDE, -INSIDE)
	var middle := at(field.get_center())
	turns.append(PI if at_top else 0.0)
	seats.append(Transform3D(Basis(Vector3.UP, turns[-1]), Vector3(middle.x, 0, middle.y)))
	fields.append(Rect2(-field.size * dot / 2, field.size * dot))
	middles.append(Rect2())
	alone.append(Rect2())
	# From the outer edge towards the middle: the name and the life, and beyond them there may be room for a pile.
	var outer := cell.position.y if at_top else cell.end.y
	var inwards := 1.0 if at_top else -1.0
	shrinks.append(_shrink(outer))
	var name_size := Vector2(PLATE, NAME) / shrinks[-1]
	names.append(Rect2(Vector2(cell.position.x + INSIDE / 2, outer + INSIDE if at_top else outer - INSIDE - name_size.y), name_size))
	piles.append({"life": in_space(place, Vector2(cell.position.x + STRIP / shrinks[-1] / 2, outer + inwards * (_covered(place) - LIFE / 2)))})


## How much of the strip the name and the life need, from the outer edge on. Our own name is beside the hand.
func _covered(place: int) -> float:
	return INSIDE + LIFE + (NAME / shrinks[place] if place > 0 else 0.0)


## How high cards can be so that two lines of them always fit.
func largest() -> float:
	if not _largest:
		_largest = HIGHEST
		for place in cells.size():
			while _largest > LOWEST and not _has_room(place, _largest):
				_largest -= 1
	return _largest


## Whether two lines fit for cards that are so high, with something on them beside all piles.
func _has_room(place: int, high: float) -> bool:
	var there := lines(place, high, [0, 0], PILES.size())
	return there != null and range(2).all(func(i: int) -> bool: return there.to[i] - there.from[i] >= high * Card3D.WIDTH / Card3D.HEIGHT)


## How many lines there can be for cards that are so high.
func most_lines(place: int, high: float) -> int:
	return floori((cells[place].size.y - 2 * INSIDE - STEP + GAP) / (high + GAP) + 0.001)


## In which order so many lines are tried for the cards of a player, which are of so many kinds: rather all than few.
func line_counts(place: int, high: float, _kinds: int) -> Array:
	return range(maxi(most_lines(place, high), 1), 0, -1)


## Whether the table reaches there. Here all parts have four corners.
func _has_cloth(_place: int, _there: Rect2) -> bool:
	return true


## The lines for cards that are so high, or null if there is no room. What is attached to them looks out above them by so
## much on each line. So many piles lie beyond the life total if they fit there, and otherwise beside the cards, from the
## outer edge on.
func lines(place: int, high: float, above: PackedFloat32Array, many: int) -> Lines:
	var out := Lines.new()
	var cell := cells[place]
	var at_top := turns[place] != 0
	var wide := high * Card3D.WIDTH / Card3D.HEIGHT
	var strip := maxf(STRIP / shrinks[place], wide + 2 * INSIDE)
	var count := above.size()
	var apart := cell.size.y - 2 * INSIDE - STEP - count * high
	for i in count:
		apart -= above[i]
	apart /= maxi(count - 1, 1)
	if not _fits(count, apart, high):
		return null
	var beside: Array[int] = []
	beside.resize(count)
	var from_edge := INSIDE
	for i in count:
		if at_top:
			from_edge += above[i]
		out.high.append(cell.position.y + from_edge + high / 2 if at_top else cell.end.y - from_edge - high / 2)
		if out.piles.size() < many and from_edge >= _covered(place) + (WORDS if players <= WIDE_PARTS else 0.0) and _has_cloth(place, Rect2(cell.position.x + (strip - wide) / 2, out.high[i] - high / 2, wide, high)):
			out.piles.append(Vector2(cell.position.x + strip / 2, out.high[i]))
		from_edge += high + apart + (0.0 if at_top else above[i])
	while out.piles.size() < many:
		for i in mini(count, many - out.piles.size()):
			out.piles.append(Vector2(cell.position.x + strip + beside[i] * (wide + GAP) + wide / 2, out.high[i]))
			beside[i] += 1
	for i in count:
		out.from.append(cell.position.x + strip + beside[i] * (wide + GAP) + (GAP if beside[i] else 0.0))
		out.to.append(cell.end.x - INSIDE)
	return out


## Whether so many lines are as far `apart` as they have to be. One line of the smallest cards has to fit wherever it is.
func _fits(count: int, apart: float, high: float) -> bool:
	return apart >= GAP - 0.01 if count > 1 else apart >= 0 or high <= LOWEST


## Puts the piles with these names there.
func put_piles(place: int, where: Lines, which: Array[String]) -> void:
	for i in which.size():
		piles[place][which[i]] = in_space(place, where.piles[i])


## A point of the screen in the own space of a player.
func in_space(place: int, point: Vector2) -> Vector2:
	var there := at(point)
	var own := seats[place].affine_inverse() * Vector3(there.x, 0, there.y)
	return Vector2(own.x, own.z)


## Where the camera goes for a screen of this size, so that the table reaches from TOP to the hand: how far beyond the middle
## of the screen it looks, towards us, and how far it is from there.
static func pose(on_screen: Vector2, leans := LEAN) -> Dictionary:
	on_screen = planned(on_screen)
	var turned := deg_to_rad(leans)
	var half := on_screen.y / 2
	# How many pixels high something is that is as far away as it is high.
	var focal := half / tan(deg_to_rad(FOV) / 2)
	var edges := [TOP - half, on_screen.y * (1 - HAND) - half]
	# For a camera one metre from where it looks: how far from there both edges are.
	var near := edges.map(func(y: float) -> float: return y / (focal * cos(turned) + y * sin(turned)))
	var metres := FAR / focal
	var distance: float = (edges[1] - edges[0]) * metres / (near[1] - near[0])
	return {"ahead": edges[0] * metres - near[0] * distance, "distance": distance}


## How large things are on the screen at this height of the board, compared to `dot`.
func _shrink(y: float) -> float:
	return FAR / (_camera.distance - (at(Vector2(0, y)).y - _camera.ahead) * sin(deg_to_rad(lean)))


## Where a point of the board is on the screen while all of it is to be seen.
func seen(point: Vector2) -> Vector2:
	var by := _shrink(point.y)
	return Vector2(screen.x / 2 + (point.x - screen.x / 2) * by, screen.y / 2 + (at(point).y - _camera.ahead) * cos(deg_to_rad(lean)) * by / dot)


## The same for a part of the board, on the real screen.
func shown(there: Rect2) -> Rect2:
	return Rect2(seen(there.position) / zoom, Vector2.ZERO).expand(seen(there.end) / zoom)


## All parts together.
func all() -> Rect2:
	return cells.reduce(func(sum: Rect2, cell: Rect2) -> Rect2: return sum.merge(cell), cells[0])


## A point of the board as a place on the table.
func at(point: Vector2) -> Vector2:
	return (point - screen / 2) * dot


func on_screen(on_table: Vector2) -> Vector2:
	return on_table / dot + screen / 2


## Where all parts meet.
func middle() -> Vector2:
	return at(Vector2(all().get_center().x, cells[0].position.y - APART / 2))


## The place whose part this point of the table belongs to, or -1.
func place_at(on_table: Vector2) -> int:
	var point := on_screen(on_table)
	return cells.find_custom(func(cell: Rect2) -> bool: return cell.grow(APART / 2).has_point(point))


## The whole part of a player, in their own space.
func ground(place: int) -> Rect2:
	var cell := cells[place]
	var middle := seats[place].affine_inverse() * Vector3(at(cell.get_center()).x, 0, at(cell.get_center()).y)
	return Rect2(Vector2(middle.x, middle.z) - cell.size * dot / 2, cell.size * dot)


## Nothing ends here that could throw a shadow or hide a card.
func edge(_angle: float) -> float:
	return INF


func beside(on_table: Vector2) -> float:
	return -1.0 if place_at(on_table) >= 0 else 1.0
