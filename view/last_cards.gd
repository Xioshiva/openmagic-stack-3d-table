class_name LastCards
extends VBoxContainer
## The cards that were never played, under the result of a game: the next ones that each player would have drawn, one after
## the other, and the hands that they show.

## `what` is "next_card" or "show_hand", and `seat` whose cards are meant.
signal wanted(what: String, seat: int)
signal pointed_at(card: Dictionary)

const CARD := Vector2(92, 129)
## Between the cards of two players.
const GAP := 18

var _buttons := HFlowContainer.new()
var _flow := HFlowContainer.new()
var _scroll := FittingScroll.around(_flow)
## What is there already: {key: how many cards}
var _shown := {}


func _init() -> void:
	add_theme_constant_override("separation", 10)
	_buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	add_child(_buttons)
	_scroll.hide()
	_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	_flow.add_theme_constant_override("h_separation", GAP)
	add_child(_scroll)


## What the player can ask for now, as [words, sign, what, seat, hint]. Everybody shows their own cards, and bots theirs to
## whoever asks.
static func ways(game: TableGame) -> Array:
	var out := []
	var all := game.unplayed()
	for seat in all.size():
		var own := seat == game.seat and not game.is_bot(seat)
		if own and all[seat].left > 0:
			out.append(["Draw a card", "draw", "next_card", seat, "See what you would have drawn next. %s left" % Wording.counted(all[seat].left)])
		if own and not all[seat].shown:
			out.append(["Reveal my hand", "look", "show_hand", seat, "Everybody sees your hand, and the cards that you draw now"])
		elif game.is_bot(seat) and not all[seat].shown:
			out.append(["See %s's hand" % game.state.names[seat], "look", "show_hand", seat, ""])
	return out


## Shows what everybody may know now. What was there before stays, so that only new cards turn over.
func follow(game: TableGame, faces: CardFaces) -> void:
	var all := game.unplayed()
	visible = not all.is_empty()
	for b in _buttons.get_children():
		b.queue_free()
	for way: Array in ways(game):
		var b := Style.button(way[0], func() -> void: wanted.emit(way[2], way[3]))
		b.tooltip_text = way[4]
		Style.sign(b, way[1])
		_buttons.add_child(b)
	for seat in all.size():
		var own := seat == game.seat and not game.is_bot(seat)
		var who: String = "You" if own else game.state.names[seat]
		if all[seat].shown:
			_add([seat, "hand"], "Your hand" if own else who + "'s hand", all[seat].hand, faces)
		if all[seat].get("next"):
			_add([seat, "next"], who + " would have drawn", all[seat].next, faces)


## A group of cards with its words. Groups stand side by side as long as there is room.
func _add(key: Array, words: String, numbers: Array, faces: CardFaces) -> void:
	var group: VBoxContainer = _shown.get(key)
	if not group:
		group = VBoxContainer.new()
		group.add_child(Style.label(words, 15, Style.GOLD))
		var cards := HFlowContainer.new()
		group.add_child(cards)
		_flow.add_child(group)
		_shown[key] = group
		if numbers.is_empty():
			cards.add_child(Style.label("no cards", 15))
	var row: HFlowContainer = group.get_child(1)
	var late := 0.0
	for number: int in numbers.slice(row.get_child_count() if numbers else 0):
		_turn_over(row, CardBook.as_card(faces.definition.call(number), number), faces, late)
		late += 0.07
	var each := maxi(1, int(_room() / (CARD.x + 4)))
	row.custom_minimum_size.x = clampi(numbers.size(), 1, each) * (CARD.x + 4)
	if late:
		_fit.call_deferred(group)


## A card that comes face down and turns over.
func _turn_over(row: HFlowContainer, card: Dictionary, faces: CardFaces, late: float) -> void:
	var b := CardList.button(false)
	b.custom_minimum_size = CARD
	b.mouse_entered.connect(func() -> void: pointed_at.emit(card))
	b.mouse_exited.connect(func() -> void: pointed_at.emit({}))
	row.add_child(b)
	var face: TextureRect = b.get_child(0)
	face.texture = faces.back
	b.pivot_offset = CARD / 2
	b.scale = Vector2.ONE * 0.9
	var turn := b.create_tween()
	turn.tween_property(b, "scale:x", 0.0, 0.14).set_delay(late).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	turn.tween_callback(Style.follow.bind(face, card, faces))
	turn.tween_property(b, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _room() -> float:
	return minf(get_viewport_rect().size.x * 0.66, 1100)


## As wide as the groups beside each other. The newest card is to be seen.
func _fit(newest: VBoxContainer) -> void:
	_scroll.show()
	var wide: float = _flow.get_children().reduce(func(sum: float, one: Control) -> float: return sum + one.get_combined_minimum_size().x + GAP, 0.0)
	_scroll.custom_minimum_size.x = minf(_room(), wide)
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		_scroll._fit()
		_scroll.ensure_control_visible(newest.get_child(1).get_child(-1))
