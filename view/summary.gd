class_name Summary
extends PanelContainer
## The end of a game: who won, and what everyone did.

signal leave_wanted
signal again_wanted


func _ready() -> void:
	(%Look as Button).pressed.connect(queue_free)
	(%Leave as Button).pressed.connect(leave_wanted.emit)
	(%Again as Button).pressed.connect(again_wanted.emit)


## `colors` by seat.
func show_game(game: TableGame, colors: Array[Color]) -> void:
	(%Result as Label).text = Wording.result(game)
	var turns: int = game.state.view.turn
	(%Turns as Label).text = "after %d turns" % turns if turns != 1 else "after one turn"
	for p: Dictionary in game.state.view.players:
		var did := game.tally[p.id]
		_add(game.state.names[p.id], &"Caption").add_theme_color_override("font_color", colors[p.id].lightened(0.4))
		for number: int in [p.life, did.spells, did.damage]:
			_add(str(number)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_add(Wording.WHY_OUT.get(did.out, "") if p.lost else "", &"Quiet")


func _add(text: String, kind := &"") -> Label:
	var out := Label.new()
	out.text = text
	out.theme_type_variation = kind
	%Table.add_child(out)
	return out
