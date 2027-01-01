class_name OrderView
extends PanelContainer
## Cards side by side that the player puts into order: the left one is the highest. They are dragged to their place, also
## over to the other side, which is the bottom of the library or the graveyard. A click sends a card there as well.
## Nothing of it counts before the button is pressed.

signal confirmed
## The player wants to see the table behind it.
signal hide_wanted
## The mouse is on this card, or on none.
signal pointed_at(card: Dictionary)

const CARD := CardList.CARD
const GAP := 8.0
## Around the cards on each side, and between the sides.
const ROOM := 12.0
## The words over and under the cards.
const HEAD := 34.0
const FOOT := 26.0
## A side is at least so wide that its name fits.
const NARROWEST := 280.0
## How fast cards make room, per second.
const SPEED := 16.0

var plan: OrderPlan

var _cards := {}  # id: its button
var _sides: Array[Panel] = []
var _held := 0
var _pressed := 0
## Where the mouse took the card, and where that was.
var _grip := Vector2.ZERO
var _from := Vector2.ZERO
## The end of a drag is no click.
var _was_dragged := false
## The library is the player's own.
var _own := true

@onready var _area: Control = %Area
@onready var _hint: Label = %Hint
## The space bar presses it too.
@onready var confirm: Button = %Confirm


func _ready() -> void:
	(%Hide as Button).pressed.connect(hide_wanted.emit)
	Style.sign(%Hide, "close")
	confirm.pressed.connect(confirmed.emit)


## `cards` are those of the plan by their number. `whose` is the name of whoever owns the library, or "" for the player.
func show_plan(for_plan: OrderPlan, title: String, cards: Dictionary, whose: String, faces: CardFaces, screen: float) -> void:
	plan = for_plan
	_own = whose == ""
	(%Title as Label).text = title
	_hint.text = Wording.order_hint(plan)
	var names := Wording.order_sides(plan, whose)
	# It is in the middle, and the question at the right stays free.
	var room := minf(screen * CardList.WIDEST, screen - 2 * TableLayout.QUESTION) - get_theme_stylebox("panel").get_minimum_size().x
	var wide := maxf(plan.size() * (CARD.x + GAP) - GAP + 2 * ROOM, NARROWEST)
	wide = minf(wide, (room - ROOM * (names.size() - 1)) / names.size())
	var high := HEAD + CARD.y + FOOT
	_area.custom_minimum_size = Vector2(names.size() * (wide + ROOM) - ROOM, high)
	for i in names.size():
		var side := Panel.new()
		side.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.position = Vector2(i * (wide + ROOM), 0)
		side.size = Vector2(wide, high)
		var words := Style.label(names[i], 16, Style.GOLD, true)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.position = Vector2(ROOM, 5)
		words.size = Vector2(wide - 2 * ROOM, HEAD - 10)
		side.add_child(words)
		_area.add_child(side)
		_sides.append(side)
	for id: int in plan.top + plan.away:
		_cards[id] = _card(id, cards.get(id, {}), faces)
		_area.add_child(_cards[id])
	_arrange()
	for id: int in _cards:
		_cards[id].position = _goal(id)


## The cards in their order, and the button at the end, for a player without a mouse.
func buttons() -> Array:
	return (plan.top + plan.away).map(func(id: int) -> Button: return _cards[id]) + [confirm]


func _card(id: int, card: Dictionary, faces: CardFaces) -> Button:
	var out := Button.new()
	out.size = CARD
	out.focus_mode = Control.FOCUS_NONE
	out.theme_type_variation = &"CardButtonOn"
	out.mouse_default_cursor_shape = Control.CURSOR_DRAG
	var face := Style.card_picture(Vector2.ZERO)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	out.add_child(face)
	if card.is_empty():
		face.texture = faces.back
	else:
		Style.follow(face, card, faces)
		out.mouse_entered.connect(func() -> void: pointed_at.emit(card))
		out.mouse_exited.connect(func() -> void: pointed_at.emit({}))
	var place := Style.label("", 14, Style.CREAM)
	place.name = "Place"
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place.position = Vector2(0, CARD.y + 1)
	place.size = Vector2(CARD.x, FOOT - 4)
	out.add_child(place)
	out.gui_input.connect(_on_card_input.bind(id))
	out.pressed.connect(func() -> void:
		if not _was_dragged:
			plan.turn(id)
			_arrange())
	return out


## It is heard before the button makes a click of it. While the mouse is pressed, all its movements go to this card.
func _on_card_input(event: InputEvent, id: int) -> void:
	if not event is InputEventMouse:
		return
	var point: Vector2 = _cards[id].position + event.position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = id
			_from = point
			_grip = event.position
		else:
			_was_dragged = _held > 0
			set_deferred("_was_dragged", false)
			_pressed = 0
			_let_go()
	elif event is InputEventMouseMotion and _pressed == id:
		_move_held(id, point)


## The mouse is at this point of the area with a card that it holds. The others make room at once.
func _move_held(id: int, point: Vector2) -> void:
	if not _held:
		if point.distance_to(_from) < TableInput.DRAG:
			return
		_held = id
		_cards[id].z_index = 1
	_cards[id].position = point - _grip
	var side := 1 if _sides.size() > 1 and _cards[id].position.x + CARD.x / 2 > _sides[1].position.x - ROOM / 2 else 0
	var there: Array[int] = plan.away if side else plan.top
	var others := there.size() - int(id in there)
	var at := clampi(roundi((_cards[id].position.x - _sides[side].position.x - ROOM) / _step(others + 1)), 0, others)
	if there.find(id) != at:
		plan.put(id, side == 1, at)
		_arrange()


func _let_go() -> void:
	if _held:
		_cards[_held].z_index = 0
		_held = 0
		_arrange()


## How far apart so many cards lie on a side. Many of them lie over each other.
func _step(count: int) -> float:
	return minf(CARD.x + GAP, (_sides[0].size.x - 2 * ROOM - CARD.x) / maxi(count - 1, 1))


func _goal(id: int) -> Vector2:
	var side := int(id in plan.away)
	var there: Array[int] = plan.away if side else plan.top
	return _sides[side].position + Vector2(ROOM + there.find(id) * _step(there.size()), HEAD)


## After the order changed: which card lies over which, and the words under them.
func _arrange() -> void:
	var on := 1 if _held and _held in plan.away else 0 if _held else -1
	for i in _sides.size():
		_sides[i].add_theme_stylebox_override("panel", get_theme_stylebox("hover" if i == on else "normal", "CardButton"))
	for there: Array[int] in [plan.top, plan.away]:
		for i in there.size():
			var card: Button = _cards[there[i]]
			if there[i] != _held:
				_area.move_child(card, -1)
			(card.get_node("Place") as Label).text = Wording.order_place(plan, i, there.size(), is_same(there, plan.away), _own)


func _process(delta: float) -> void:
	for id: int in _cards:
		if id != _held:
			var card: Button = _cards[id]
			card.position = card.position.lerp(_goal(id), 1 - exp(-SPEED * delta))
