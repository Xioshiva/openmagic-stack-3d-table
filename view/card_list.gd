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
## The list at the side: how large a card is at most, the largest that fits is taken, and the gap between two.
const BESIDE := 92.0
const GAP := 4.0


func _ready() -> void:
	(%Close as Button).pressed.connect(close_wanted.emit)
	Style.sign(%Close, "close")


## A small list for the edge of the screen, in so much room. It is no question, so it must not cover anything.
func show_beside(title: String, cards: Array, usable: Dictionary, faces: CardFaces, room: Vector2) -> void:
	theme_type_variation = &""
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_END
	(%Title as Label).text = title
	(%Title as Label).add_theme_font_size_override("font_size", 15)
	(%Title as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(%Title as Label).custom_minimum_size.x = 92
	(%Close as Button).text = ""
	(%Close as Button).tooltip_text = "Hide"
	# The frame, and two lines with the title
	room -= Vector2(36, 72)
	var size := size_beside(cards.size(), room)
	(%Cards as HFlowContainer).add_theme_constant_override("h_separation", int(GAP))
	(%Cards as HFlowContainer).add_theme_constant_override("v_separation", int(GAP))
	var columns := maxi(1, int((room.x + GAP) / (size.x + GAP)))
	(%Scroll as Control).custom_minimum_size = Vector2(mini(columns, cards.size()) * (size.x + GAP), minf(ceili(float(cards.size()) / columns) * (size.y + GAP), room.y))
	_add(cards, usable, faces, size)


## The largest cards of which so many fit. With very many, the list is scrolled.
static func size_beside(count: int, room: Vector2) -> Vector2:
	var out := Vector2.ZERO
	for columns in range(1, 6):
		var wide := minf(BESIDE, floorf((room.x + GAP) / columns - GAP))
		out = Vector2(wide, roundf(wide * CARD.y / CARD.x))
		if ceili(float(count) / columns) * (out.y + GAP) <= room.y:
			break
	return out


## The cards in `usable` can be clicked. `stays` for a list that belongs to the current question.
func show_cards(title: String, cards: Array, usable: Dictionary, faces: CardFaces, stays: bool, screen: float) -> void:
	(%Title as Label).text = title
	(%Close as Button).text = "Hide" if stays else "Close"
	var all := cards.size() * (CARD.x + 8)
	var room := screen * WIDEST
	(%Scroll as Control).custom_minimum_size = Vector2(maxf(minf(room, all + 12), 320), CARD.y + 6 if all < room else CARD.y * 2 + 20)
	_add(cards, usable, faces)


func _add(cards: Array, usable: Dictionary, faces: CardFaces, size := CARD) -> void:
	for c: Dictionary in cards:
		var b := _card(c, usable.has(c.id), faces)
		b.custom_minimum_size = size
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
