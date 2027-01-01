class_name Summary
extends PanelContainer
## The end of a game: who won, and what everyone did.

signal leave_wanted
signal again_wanted
signal journal_wanted


func _ready() -> void:
	(%Look as Button).pressed.connect(queue_free)
	(%Leave as Button).pressed.connect(leave_wanted.emit)
	(%Again as Button).pressed.connect(again_wanted.emit)
	(%Journal as Button).pressed.connect(journal_wanted.emit)
	for one: Array in [[%Look, "look"], [%Journal, "log"], [%Leave, "leave"], [%Again, "again"]]:
		Style.sign(one[0], one[1])


## `colors` and `portraits` by seat.
func show_game(game: TableGame, colors: Array[Color], portraits: Array[Texture2D]) -> void:
	(%Result as Label).text = Wording.result(game)
	var turns := game.table_turn
	(%Turns as Label).text = "after %d turns" % turns if turns != 1 else "after one turn"
	# Who is still in needs no reason why not.
	var somebody_out: bool = game.state.view.players.any(func(p: Dictionary) -> bool: return p.lost)
	(%Table as GridContainer).columns = 6 if somebody_out else 5
	%Why.visible = somebody_out
	for p: Dictionary in game.state.view.players:
		var did := game.tally[p.id]
		var face := Style.card_picture(Vector2(44, 44) if portraits.size() > p.id and portraits[p.id] else Vector2.ZERO)
		face.texture = portraits[p.id] if portraits.size() > p.id else null
		face.modulate = Color(0.55, 0.55, 0.65) if p.lost else Color.WHITE
		%Table.add_child(face)
		_add(game.state.names[p.id], &"Caption").add_theme_color_override("font_color", colors[p.id].lightened(0.4))
		for number: int in [p.life, did.spells, did.damage]:
			_add(str(number)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if somebody_out:
			_add(Wording.WHY_OUT.get(did.out, "") if p.lost else "", &"Quiet")


func _add(text: String, kind := &"") -> Label:
	var out := Label.new()
	out.text = text
	out.theme_type_variation = kind
	%Table.add_child(out)
	return out
