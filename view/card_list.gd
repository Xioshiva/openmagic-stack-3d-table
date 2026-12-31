class_name CardList
extends PanelContainer
## Cards side by side, such as a graveyard. Some of them can be chosen.

signal picked(id: int)
## The mouse is on this card, or on none.
signal pointed_at(card: Dictionary)
signal close_wanted

const CARD := Vector2(150, 210)
## How much of the screen's width the list takes at most.
const WIDEST := 0.6


func _ready() -> void:
	(%Close as Button).pressed.connect(close_wanted.emit)


## The cards in `usable` can be clicked. `stays` for a list that belongs to the current question.
func show_cards(title: String, cards: Array, usable: Dictionary, faces: CardFaces, stays: bool, screen: float) -> void:
	(%Title as Label).text = title
	(%Close as Button).text = "Hide" if stays else "Close"
	var all := cards.size() * (CARD.x + 8)
	var room := screen * WIDEST
	(%Scroll as Control).custom_minimum_size = Vector2(maxf(minf(room, all + 12), 320), CARD.y + 6 if all < room else CARD.y * 2 + 20)
	for c: Dictionary in cards:
		%Cards.add_child(_card(c, usable.has(c.id), faces))


## The ones that can be chosen.
func usable_cards() -> Array:
	return %Cards.get_children().filter(func(b: Button) -> bool: return b.has_meta("usable"))


func _card(card: Dictionary, can: bool, faces: CardFaces) -> Button:
	var out := Button.new()
	out.custom_minimum_size = CARD
	out.focus_mode = Control.FOCUS_NONE
	out.add_theme_stylebox_override("normal", Style.box(Color("0e181e"), 8, Style.GOLD if can else Color("2f4a54"), 5))
	var face := Style.card_picture(Vector2.ZERO)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	out.add_child(face)
	Style.follow(face, card, faces)
	out.mouse_entered.connect(func() -> void: pointed_at.emit(card))
	out.mouse_exited.connect(func() -> void: pointed_at.emit({}))
	if can:
		out.set_meta("usable", true)
		out.pressed.connect(func() -> void: picked.emit(card.id))
	return out
