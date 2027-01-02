class_name Quarters
extends TableShape
## The board of the essential view. It is made for the screen and not for people who sit around it: everybody has an equal
## part of it, like four who each take a quarter of a square table. We are at the bottom left, and turns go around the way
## the hands of a clock do. In every part the lands lie at the outer edge and the creatures towards the middle, and a strip
## beside them has the name, the life and the piles of that player.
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
## A card on a pile.
const PILE := Vector2(50, 70)
const PILE_GAP := 7.0

## The size of the screen, and how many metres one pixel is.
var screen: Vector2
var dot: float
## The part of each player, and where their name goes, both on the screen. One's own name has its place beside the hand.
var cells: Array[Rect2] = []
var names: Array[Rect2] = []


func _init(how_many: int, on_screen: Vector2) -> void:
	super(how_many)
	name = "Quarters"
	screen = on_screen
	dot = 2 * FAR * tan(deg_to_rad(FOV) / 2) / screen.y
	size = PILE.x * dot / Card3D.WIDTH
	least = 52 * dot / Card3D.HEIGHT
	most = 200 * dot / Card3D.HEIGHT
	step = Vector2(0.013, 0.004)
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
	# From the outer edge towards the middle: the name, the life, the piles.
	var outer := cell.position.y if at_top else cell.end.y
	var inwards := 1.0 if at_top else -1.0
	var strip := cell.position.x + STRIP / 2
	var far := INSIDE
	names.append(Rect2(cell.position.x + INSIDE / 2, outer + INSIDE if at_top else outer - INSIDE - NAME, STRIP - INSIDE, NAME))
	if place > 0:
		far += NAME
	var there := {"life": Vector2(strip, outer + inwards * (far + LIFE / 2))}
	far += LIFE + PILE.y / 2
	for row: Array in [["library", "graveyard"], ["command", "exile"]]:
		for i in 2:
			there[row[i]] = Vector2(strip + (i - 0.5) * (PILE.x + PILE_GAP), outer + inwards * far)
		far += PILE.y + PILE_GAP
	var to_seat := seats[-1].affine_inverse()
	for which: String in there:
		var on_table := at(there[which])
		var own := to_seat * Vector3(on_table.x, 0, on_table.y)
		there[which] = Vector2(own.x, own.z)
	piles.append(there)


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
