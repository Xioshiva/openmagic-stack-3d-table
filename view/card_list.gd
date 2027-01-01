class_name CardList
extends PanelContainer
## Cards side by side, such as a graveyard. Some of them can be chosen.

## A card by its number, or one of the piles.
signal picked(id: int)
## The mouse is on this card, or on none.
signal pointed_at(card: Dictionary)
signal close_wanted

const CARD := Vector2(150, 210)
## How much of the screen's width the list takes at most.
const WIDEST := 0.6
## Two piles beside each other may take more.
const WIDEST_PILES := 0.72


func _ready() -> void:
	(%Close as Button).pressed.connect(close_wanted.emit)
	Style.sign(%Close, "close")


## The cards in `usable` can be clicked. `stays` for a list that belongs to the current question.
func show_cards(title: String, cards: Array, usable: Dictionary, faces: CardFaces, stays: bool, screen: float) -> void:
	(%Title as Label).text = title
	(%Close as Button).text = "Hide" if stays else "Close"
	var all := cards.size() * (CARD.x + 8)
	var room := screen * WIDEST
	(%Scroll as Control).custom_minimum_size = Vector2(maxf(minf(room, all + 12), 320), CARD.y + 6 if all < room else CARD.y * 2 + 20)
	for c: Dictionary in cards:
		var b := _card(c, usable.has(c.id), faces)
		if usable.has(c.id):
			b.pressed.connect(func() -> void: picked.emit(c.id))
		%Cards.add_child(b)


## Two piles, side by side if there is room. A click on any card chooses its pile. What nobody may see is null.
func show_piles(title: String, piles: Array, faces: CardFaces, screen: float) -> void:
	(%Title as Label).text = title
	(%Close as Button).text = "Hide"
	const STEP := Vector2(CARD.x + 8, CARD.y + 8)
	const WORDS := 34.0
	var room := screen * WIDEST_PILES - 12
	var each := maxi(1, int(room / STEP.x))
	var sizes := piles.map(func(cards: Array) -> Vector2:
		return Vector2(clampi(cards.size(), 1, each) * STEP.x, WORDS + maxi(1, ceili(float(cards.size()) / each)) * STEP.y))
	var beside: bool = sizes[0].x + sizes[1].x + 8 <= room
	var all := Vector2(sizes[0].x + sizes[1].x + 8, maxf(sizes[0].y, sizes[1].y)) if beside else Vector2(maxf(sizes[0].x, sizes[1].x), sizes[0].y + sizes[1].y)
	(%Scroll as Control).custom_minimum_size = Vector2(maxf(all.x + 12, 320), minf(all.y, (STEP.y + WORDS) * 2) + 6)
	for number in piles.size():
		var pile := VBoxContainer.new()
		pile.custom_minimum_size.x = sizes[number].x
		pile.add_child(Style.label("%s, %s" % [Wording.pile_title(number), Wording.counted(piles[number].size())], 16, Style.GOLD))
		var flow := HFlowContainer.new()
		pile.add_child(flow)
		for c: Variant in piles[number]:
			var b := _card(c if c != null else {}, true, faces)
			b.pressed.connect(func() -> void: picked.emit(number))
			flow.add_child(b)
		%Cards.add_child(pile)


## The ones that can be chosen.
func usable_cards() -> Array:
	return %Cards.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.has_meta("usable"))


## A frame with room for the picture of a card, which is its only child. It is lit up if the card can be chosen.
static func button(can: bool) -> Button:
	var out := Button.new()
	out.focus_mode = Control.FOCUS_NONE
	out.theme_type_variation = &"CardButtonOn" if can else &"CardButton"
	var face := Style.card_picture(Vector2.ZERO)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	out.add_child(face)
	return out


func _card(card: Dictionary, can: bool, faces: CardFaces) -> Button:
	var out := button(can)
	out.custom_minimum_size = CARD
	var face: TextureRect = out.get_child(0)
	if can:
		out.set_meta("usable", true)
	if card.is_empty():
		face.texture = faces.back
		return out
	Style.follow(face, card, faces)
	out.mouse_entered.connect(func() -> void: pointed_at.emit(card))
	out.mouse_exited.connect(func() -> void: pointed_at.emit({}))
	return out
