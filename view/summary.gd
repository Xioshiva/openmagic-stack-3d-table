class_name Summary
extends PanelContainer
## The end of a game: who won, what stood out, what everyone did, and the cards that were never played.

signal leave_wanted
signal again_wanted
signal journal_wanted
## See LastCards.
signal cards_wanted(what: String, seat: int)
signal pointed_at(card: Dictionary)

## How large the cards are of what stood out.
const TILE := Vector2(74, 103)
## With more players than this, their table is so high that the rest stands beside it.
const FEW := 3

var _last := LastCards.new()
var _faces: CardFaces


func _ready() -> void:
	(%Look as Button).pressed.connect(queue_free)
	(%Leave as Button).pressed.connect(leave_wanted.emit)
	(%Again as Button).pressed.connect(again_wanted.emit)
	(%Journal as Button).pressed.connect(journal_wanted.emit)
	for one: Array in [[%Look, "look"], [%Journal, "log"], [%Leave, "leave"], [%Again, "again"]]:
		Style.sign(one[0], one[1])
	_last.wanted.connect(cards_wanted.emit)
	_last.pointed_at.connect(pointed_at.emit)
	%Middle.add_sibling(_last)


## `colors` and `portraits` by seat.
func show_game(game: TableGame, colors: Array[Color], portraits: Array[Texture2D], faces: CardFaces = null) -> void:
	_faces = faces
	(%Result as Label).text = Wording.result(game)
	var turns := game.table_turn
	(%Turns as Label).text = "after %d turns" % turns if turns != 1 else "after one turn"
	# Who is still in needs no reason why not.
	var somebody_out: bool = game.state.view.players.any(func(p: Dictionary) -> bool: return p.lost)
	(%Table as GridContainer).columns = 7 if somebody_out else 6
	%Why.visible = somebody_out
	var many: bool = game.tally.size() > FEW
	(%Middle as BoxContainer).vertical = not many
	(%Moments as BoxContainer).vertical = many
	(%Middle as BoxContainer).add_theme_constant_override("separation", 44 if many else 16)
	for p: Dictionary in game.state.view.players:
		var did := game.tally[p.id]
		var face := Style.card_picture(Vector2(44, 44) if portraits.size() > p.id and portraits[p.id] else Vector2.ZERO)
		face.texture = portraits[p.id] if portraits.size() > p.id else null
		face.modulate = Color(0.55, 0.55, 0.65) if p.lost else Color.WHITE
		%Table.add_child(face)
		_add(game.state.names[p.id], &"Caption").add_theme_color_override("font_color", colors[p.id].lightened(0.4))
		for number: int in [p.life, did.spells, game.highlights.dealt[p.id].all, did.damage]:
			_add(str(number)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if somebody_out:
			_add(Wording.WHY_OUT.get(did.out, "") if p.lost else "", &"Quiet")
	_show_moments(game, colors, portraits)
	follow(game)


## After somebody turned up a card or showed a hand.
func follow(game: TableGame) -> void:
	if _faces:
		_last.follow(game, _faces)


func _show_moments(game: TableGame, colors: Array[Color], portraits: Array[Texture2D]) -> void:
	var name_of := func(seat: int) -> String: return game.state.names[seat]
	var hitter := game.highlights.hardest_hitter()
	if hitter:
		var by := "%d of it by %s" % [hitter.by_it, hitter.name] if hitter.by_it else ""
		_moment("Most damage", "%s, %d" % [name_of.call(hitter.seat), hitter.amount], by, colors[hitter.seat], hitter.get("card"))
	var biggest := game.highlights.biggest
	if biggest:
		var who: String = biggest.name if biggest.name else "A face-down card"
		_moment("Biggest creature", "%d/%d" % [biggest.power, biggest.toughness], "%s, %s" % [who, name_of.call(biggest.seat)], colors[biggest.seat], biggest.card)
	var turn := Highlights.longest_turn(game.journal.lines)
	if turn:
		_moment("Longest turn", Wording.time(turn.seconds), "turn %d of %s" % [turn.turn, name_of.call(turn.seat)], colors[turn.seat], null, portraits[turn.seat] if turn.seat < portraits.size() else null)
	%Moments.visible = %Moments.get_child_count() > 0


## One thing that stood out, with the card that did it or the face of the player.
func _moment(title: String, what: String, more: String, color: Color, number: Variant, face: Texture2D = null) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	if _faces and number is int and number >= 0:
		var picture := Style.card_picture(TILE)
		var card := CardBook.as_card(_faces.definition.call(number), number)
		Style.follow(picture, card, _faces)
		picture.mouse_filter = Control.MOUSE_FILTER_STOP
		picture.mouse_entered.connect(func() -> void: pointed_at.emit(card))
		picture.mouse_exited.connect(func() -> void: pointed_at.emit({}))
		row.add_child(picture)
	elif face:
		var picture := Style.card_picture(Vector2(TILE.x, TILE.x))
		picture.texture = face
		row.add_child(picture)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(Style.label(title, 15, Style.GOLD))
	words.add_child(Style.label(what, 24, color.lightened(0.45), true))
	var last := Style.label(more, 14)
	last.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	last.custom_minimum_size.x = 150
	words.add_child(last)
	row.add_child(words)
	%Moments.add_child(row)


func _add(text: String, kind := &"") -> Label:
	var out := Label.new()
	out.text = text
	out.theme_type_variation = kind
	%Table.add_child(out)
	return out
