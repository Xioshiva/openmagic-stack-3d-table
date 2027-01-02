class_name Shortcuts
extends Node
## Keys for the whole game, as other card games on a computer have them: pass until something happens, pass the turn, take
## back, show the steps, and open the journal, the emotes or the cards of a player. TableInput has the keys for cards and for the view, and StopMarks those for full control.
## It has to come after the TableView in the tree, to hear of a key first.

signal changed

var game: TableGame
var view: TableView


func _init(for_view: TableView) -> void:
	view = for_view
	game = view.game


func _ready() -> void:
	use_settings()


func use_settings() -> void:
	(view.hud.get_node("%Steps") as Control).visible = game.settings.phases


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pass_turn", false, true):
		_go_on(true)
	elif event.is_action_pressed("pass_on", false, true) and not view._input.chosen_by_keys():
		_go_on(false)
	elif event.is_action_pressed("undo", false, true):
		if game.mulligan.is_on():
			view.plan_anew(game.mulligan.undo)
		elif game.state.can_take_back:
			game.take_back()
		elif game.fight.can_undo():
			view.plan_anew(game.fight.undo)
	elif event.is_action_pressed("journal", false, true):
		view.hud.open_journal()
	elif event.is_action_pressed("emotes", false, true):
		view.hud.open_emotes()
	elif event.is_action_pressed("cards_large", false, true):
		view.hud.open_board(BoardPage.whom(game, view.seat_pointed_at()))
	elif event.is_action_pressed("show_phases", false, true):
		game.settings.phases = not game.settings.phases
		use_settings()
		changed.emit()
	else:
		return
	get_viewport().set_input_as_handled()


## To the next turn. A question that needs an answer comes first. Who attacks or blocks is never settled by this key, only
## by the button for it.
func _go_on(whatever_happens: bool) -> void:
	if game.running:
		game.hurry()
	elif game.fight.is_on():
		view.hud.nudge()
	elif game.can_skip() and TableGame.kind_of(game.state.decision) == "priority":
		game.skip_to("", whatever_happens)
	else:
		view.hud.press_main()
