class_name Quarters
extends TableShape
## The board of the essential view. It is made for the screen and not for people who sit around it: everybody has an equal
## part of it, like four who each take a quarter of a square table. We are at the bottom left, and turns go around the way
## the hands of a clock do. In every part the lands lie at the outer edge and the creatures towards the middle, and a strip
## at the left has the name and the life of that player. All cards are equally large, also those on the piles, which lie
## on the same lines as the others.
##
## Everything here is in pixels of the screen first. `at` makes them places on the table.

## How far the camera is away and how much it sees, in metres and degrees.
const FAR := 2.35
const FOV := 53.0
## What other parts of the screen need: the steps at the left, the last lines of the journal and the buttons at the top, and
## one's own hand at the bottom, as a part of the height.
const LEFT := 200.0
const TOP := 54.0
const RIGHT := 10.0
const HAND := 0.15
## Between two parts, and between the edge of a part and what lies in it.
const APART := 8.0
const INSIDE := 9.0
## How wide the strip of a player is, and how much of it the name and the life need.
const STRIP := 136.0
const NAME := 84.0
const LIFE := 70.0
## Between two lines of cards, and between two piles.
const GAP := 7.0
## Those who fight step forward by so much.
const STEP := 13.0
## How high a card is at most, and at least.
const HIGHEST := 200.0
const LOWEST := 52.0
const PILES: Array[String] = ["command", "library", "graveyard", "exile"]

## The size of the screen, and how many metres one pixel is.
var screen: Vector2
var dot: float
## The part of each player, and where their name goes, both on the screen. One's own name has its place beside the hand.
var cells: Array[Rect2] = []
var names: Array[Rect2] = []


## Where cards of one size lie in the part of one player. The first line is at the outer edge.
class Lines:
	## How high the middle of the cards is on the screen, and where the room beside the piles begins and ends.
	var high: Array[float] = []
	var from: Array[float] = []
	var to := 0.0
	## The middle of each pile.
	var piles: Array[Vector2] = []


func _init(how_many: int, on_screen: Vector2) -> void:
	super(how_many)
	name = "Quarters"
	screen = on_screen
	dot = 2 * FAR * tan(deg_to_rad(FOV) / 2) / screen.y
	step = Vector2(0.013, 0.002)
	seats.clear()
	turns.clear()
	fields.clear()
	middles.clear()
	alone.clear()
	piles.clear()
	var across := ceili(players / 2.0)  # at the top
	var near := maxi(1, players - across)
	var board := Rect2(LEFT, TOP, screen.x - LEFT - RIGHT, screen.y * (1 - HAND) - TOP)
	# Whoever shares their row with fewer others has a wider part, so the row is a little less high.
	var high := (board.size.y - APART) * (0.5 if near == across else 0.46)
	var bottom := _row(Rect2(board.position.x, board.end.y - high, board.size.x, high), near)
	var top := _row(Rect2(board.position, Vector2(board.size.x, board.size.y - APART - high)), across)
	cells.append(bottom.pop_front())
	if players > 1:
		cells.append_array(top)
	bottom.reverse()
	cells.append_array(bottom)
	for place in cells.size():
		_settle(place, place > 0 and place <= across)
	most = largest() * dot / Card3D.HEIGHT
	size = most
	least = LOWEST * dot / Card3D.HEIGHT
	for place in cells.size():
		put_piles(place, lines(place, largest(), [0, 0], PILES.size()), PILES)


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
	names.append(Rect2(cell.position.x + INSIDE / 2, outer + INSIDE if at_top else outer - INSIDE - NAME, STRIP - INSIDE, NAME))
	piles.append({"life": in_space(place, Vector2(cell.position.x + STRIP / 2, outer + inwards * (_covered(place) - LIFE / 2)))})


## How much of the strip the name and the life need, from the outer edge on. Our own name is beside the hand.
func _covered(place: int) -> float:
	return INSIDE + LIFE + (NAME if place > 0 else 0.0)


## How high cards can be so that two lines of them always fit.
func largest() -> float:
	return minf(HIGHEST, (_deep() - GAP) / 2)


## How high the room for the lines is in the smallest part.
func _deep() -> float:
	return cells.map(func(cell: Rect2) -> float: return cell.size.y).min() - 2 * INSIDE - STEP


## How many lines there can be for cards that are so high.
func most_lines(place: int, high: float) -> int:
	return floori((cells[place].size.y - 2 * INSIDE - STEP + GAP) / (high + GAP) + 0.001)


## The lines for cards that are so high, or null if there is no room. What is attached to them looks out above them by so
## much on each line. So many piles lie beyond the life total if they fit there, and otherwise beside the cards, from the
## outer edge on.
func lines(place: int, high: float, above: PackedFloat32Array, many: int) -> Lines:
	var out := Lines.new()
	var cell := cells[place]
	var at_top := turns[place] != 0
	var wide := high * Card3D.WIDTH / Card3D.HEIGHT
	var strip := maxf(STRIP, wide + 2 * INSIDE)
	var count := above.size()
	var apart := cell.size.y - 2 * INSIDE - STEP - count * high
	for i in count:
		apart -= above[i]
	apart /= maxi(count - 1, 1)
	if apart < (GAP - 0.01 if count > 1 else 0.0):
		return null
	var beside: Array[int] = []
	beside.resize(count)
	var from_edge := INSIDE
	for i in count:
		if at_top:
			from_edge += above[i]
		out.high.append(cell.position.y + from_edge + high / 2 if at_top else cell.end.y - from_edge - high / 2)
		if out.piles.size() < many and from_edge >= _covered(place):
			out.piles.append(Vector2(cell.position.x + strip / 2, out.high[i]))
		from_edge += high + apart + (0.0 if at_top else above[i])
	while out.piles.size() < many:
		for i in mini(count, many - out.piles.size()):
			out.piles.append(Vector2(cell.position.x + strip + beside[i] * (wide + GAP) + wide / 2, out.high[i]))
			beside[i] += 1
	for i in count:
		out.from.append(cell.position.x + strip + beside[i] * (wide + GAP) + (GAP if beside[i] else 0.0))
	out.to = cell.end.x - INSIDE
	return out


## Puts the piles with these names there.
func put_piles(place: int, where: Lines, which: Array[String]) -> void:
	for i in which.size():
		piles[place][which[i]] = in_space(place, where.piles[i])


## A point of the screen in the own space of a player.
func in_space(place: int, point: Vector2) -> Vector2:
	var there := at(point)
	var own := seats[place].affine_inverse() * Vector3(there.x, 0, there.y)
	return Vector2(own.x, own.z)


## Where this point of the screen is on the table while the whole board is to be seen.
func at(point: Vector2) -> Vector2:
	return (point - screen / 2) * dot


func on_screen(on_table: Vector2) -> Vector2:
	return on_table / dot + screen / 2


## Where all parts meet.
func middle() -> Vector2:
	return at(Vector2((LEFT + screen.x - RIGHT) / 2, cells[0].position.y - APART / 2))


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
