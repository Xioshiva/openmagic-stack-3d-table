class_name Hud
extends CanvasLayer
## The flat parts of the screen while playing: whose turn it is, the question with its buttons,
## names and life, a big view of a card, the log. How it looks is in hud.tscn and theme.tres.

signal chosen(option: Dictionary)
signal card_picked(id: int)
signal player_picked(seat: int)
## The creatures that are picked shall fight this: {"player": seat} or {"object": id}.
signal target_picked(target: Dictionary)
## All other creatures shall be picked as well, those that are picked go back, or the whole plan of the fight.
signal rest_picked
signal picked_put_back
signal all_resolve
signal plan_cleared
signal plan_undone
## Everybody who can attack this one does.
signal all_sent(target: Dictionary)
signal fight_confirmed
signal order_confirmed
## The hand is kept, if the cards that it costs are chosen first. Then not yet, or for good.
signal keep_wanted
signal mulligan_wanted_again
signal mulligan_ended
signal pile_wanted(seat: int, which: String)
signal concede_wanted
signal take_back
## The answer to a triggered ability for the rest of the game, or "" to be asked again.
signal always(answer: String)
signal skip_to(step: String)
signal settings_changed
signal save_wanted
signal leave_wanted
## Another view of the table, see TableView.look_from.
signal view_wanted(view: String)
signal again_wanted
## After the game: the next card of a library, or a whole hand, see LastCards.
signal last_cards_wanted(what: String, seat: int)
## To show one of Emotes.
signal emote_wanted(what: String)

const NAME_PLATE := preload("res://view/name_plate.tscn")
const SUMMARY := preload("res://view/summary.tscn")
const CARD_LIST := preload("res://view/card_list.tscn")
const ORDER_VIEW := preload("res://view/order_view.tscn")
const GAME_MENU := preload("res://view/game_menu.tscn")
const JOURNAL := preload("res://view/journal_page.tscn")
const BOARD := preload("res://view/board_page.tscn")
## The steps of a turn in the order of the buttons in the scene, with their signs.
const PHASES := [
	["Untap", "untap", "untap"], ["Upkeep", "upkeep", "upkeep"], ["Draw", "draw", "draw"], ["Main 1", "precombat_main", "sun"], ["Combat", "begin_combat", "combat"],
	["Attack", "declare_attackers", "attack"], ["Block", "declare_blockers", "block"], ["Damage", "combat_damage", "damage"], ["End combat", "end_combat", "combat_over"],
	["Main 2", "postcombat_main", "moon"], ["End", "end", "end"],
]
## From this many choices on, there is a box to search in.
const MANY := 12
## A list shows no more than these at once. Whoever names a card can choose from thousands.
const LISTED := 60
## How big the pictures beside the table are.
const PREVIEW := Vector2(286, 400)
const SHOWCASE := Vector2(257, 360)
## What the others play comes closer at first: so much larger, for so many seconds, see `grows_to`.
const CLOSE := 1.4
const CLOSE_FOR := 0.75
## Every play is seen for so long, in seconds, before the next one takes its place. With more waiting than this, the
## oldest are left out.
const SEEN := 0.9
const WAITING := 4
## The second one in the essential view, where it has its place over the steps.
const SHOWCASE_LEFT := Vector2(172, 241)
## And no less high than this with many words below it.
const LEAST_LEFT := 110.0
const AT_EDGE := 8.0
## Where the steps and their marks end.
const BESIDE_STEPS := 178.0
## How many lines of the log are always there to read, and in the essential view, where the board begins below them.
const LAST_LINES := 3
const LAST_ESSENTIAL := 2
## As TableLayout.QUESTION, while there are hints above the question.
const GUIDED := 446.0

var faces: CardFaces
var colors: Array[Color] = []
## Round pictures of the characters by seat, or nothing, see Portraits.
var portraits: Array[Texture2D] = []

var game_settings := {}
## Gives hints above the question, or null.
var guide: Guide
## What else there is to say about a player, for games with other people: func(seat: int) -> String.
var note_about: Callable
## The player uses the keyboard or a gamepad now, not the mouse.
var by_keys := false

var _main: Button
var _showcase_shows := {}
## The ability that the player chooses something for. It takes the place of what others do.
var _ability := {}
var _showcase_since := 0
var _showcase_until := 0
## What others played in the meantime, see `showcase`.
var _plays: Array[Dictionary] = []
var _comes_close: Tween
var _showcase_on := false
var _preview_right := false
## How far up from the lower edge the card in the hand reaches that the words are about, or 0.
var _preview_over := 0.0
## Where the card on the table is that the large picture is beside, what the picture rather leaves free, and its size when it
## got its place, see `preview_beside`.
var _preview_of := Rect2()
var _preview_keeps: Array[Array] = []
var _preview_was := Vector2.ZERO
var _nudge: Tween
## The big words that are there now.
var _announced: Array[Label] = []
var _over := false
var _summary: Summary
var _menu: Control
## The state of the game that the ways in the menu belong to.
var _menu_of := -1
var _tray: CardList
## What the tray shows for the current question: title, cards, and which can be chosen.
var _tray_shows: Array = []
## It is at the side, because it asks nothing.
var _beside := false
## Where the player puts cards into order, and the state of the game that this belongs to.
var _order: OrderView
## Whose cards were shown large the last time.
var _looked_at := -1
var _order_of := -1
var _plates: Array[NamePlate] = []
var _wheel: EmoteWheel
## What somebody shows now: {seat: SpeechBubble}.
var _bubbles := {}
## The same for what they think of the game, see Mood.
var _moods := {}
var _shown_card := {}
var _fight: TableGame  # the game, for who attacks together with whom
var _me := 0

## Whether this is the essential view, with a board that needs most of the screen.
var _essential := false

## Where to look from.
@onready var views: ViewMenu = %Views
@onready var _root: Control = $Root
@onready var _phases: VBoxContainer = %Steps
@onready var _turn: Label = %TurnWords
@onready var _prompt: PanelContainer = %Prompt
@onready var _question: Label = %Question
@onready var _buttons: HFlowContainer = %Buttons
@onready var _preview_box: VBoxContainer = %Preview
@onready var _preview: TextureRect = %PreviewCard
@onready var _preview_text: Label = %PreviewText
@onready var _explained: Label = %Explained
@onready var _last_lines: Label = %LastLines
@onready var _showcase: VBoxContainer = %Showcase
@onready var _showcase_card: TextureRect = %ShowcaseCard
@onready var _showcase_text: Label = %ShowcaseText


func _ready() -> void:
	for i in PHASES.size():
		(_phases.get_child(i) as Button).pressed.connect(func() -> void: skip_to.emit(PHASES[i][1]))
		Style.sign(_phases.get_child(i), PHASES[i][2], 15)
	Style.sign(_phases.get_child(-1), "next", 15)
	Style.sign(%CardsButton, "look")
	Style.sign(%LogButton, "log")
	Style.sign(%OptionsButton, "options")
	(%EmoteButton as Button).icon = Style.drawing("emote_nice", {}, 22)
	(_phases.get_child(-1) as Button).pressed.connect(func() -> void: skip_to.emit(""))
	(%CardsButton as Button).pressed.connect(open_board)
	(%NoHints as Button).pressed.connect(func() -> void:
		guide = null
		%Guide.hide())
	(%LogButton as Button).pressed.connect(open_journal)
	views.wanted.connect(view_wanted.emit)
	(%OptionsButton as Button).pressed.connect(_open_options)
	(%EmoteButton as Button).pressed.connect(open_emotes)
	if faces:
		faces.changed.connect(func(_key: String) -> void:
			_refresh_preview()
			_refresh_showcase())


# ---- Following the game ----

## Lets the player say where the game has to wait for them. Whoever only watches has nothing to say.
func offer_stops(game: TableGame) -> void:
	if game.is_bot(game.seat):
		return
	var marks := StopMarks.new(game, _phases, PHASES)
	marks.changed.connect(settings_changed.emit)
	add_child(marks)
	marks.full_control.toggled.connect(func(on: bool) -> void:
		if is_instance_valid(_menu) and _menu is GameMenu:
			_menu.always_asks(on))


## `piles` are two lists of cards while the player has to choose one of them, and `ordered` are the cards that they put
## into order, by their numbers, see TableView.
func show_game(game: TableGame, plain: Array, by_player: Dictionary, loose: Array, piles := [], ordered := {}) -> void:
	var view: Dictionary = game.state.view
	_fight = game
	_me = game.seat
	%EmoteButton.visible = game.has_emotes()
	var step: String = Stops.SHARES.get(view.step, view.step)
	var mine: bool = game.my_turn_to_choose()
	for i in PHASES.size():
		var pill: Button = _phases.get_child(i)
		pill.disabled = not game.can_skip() or i <= PHASES.map(func(p: Array) -> String: return p[1]).find(step)
		pill.theme_type_variation = &"StepNow" if PHASES[i][1] == step else &"StepButton"
	(_phases.get_child(-1) as Button).disabled = not game.can_skip()
	_turn.text = "Turn %d\n%s" % [game.table_turn, game.state.names[view.active]] if view.turn else "Opening\nhands"
	_turn.add_theme_color_override("font_color", colors[view.active].lerp(Style.CREAM, 0.3) if view.turn and view.active < colors.size() else Style.GOLD)
	# A few cards begin a game within the game.
	if view.get("within", 0):
		_turn.text = "Inner game\n" + _turn.text
	_show_order(game, ordered)
	_show_question(game, plain, by_player)
	_show_plates(game, by_player)
	if _menu is JournalPage:
		(_menu as JournalPage).follow()
	elif _menu is BoardPage:
		_tell_page()
	_write_last_lines()
	if is_instance_valid(_summary):
		_summary.follow(game)
	if view.result != null and not _over:
		_over = true
		# After everyone saw the last blow, and how who lost took it.
		get_tree().create_timer(3.4).timeout.connect(func() -> void:
			if is_inside_tree() and not is_instance_valid(_summary):
				show_summary(game))
	if piles:
		var now := [Wording.question(game), TableGame.piles_of(game.state.decision)]
		if now != _tray_shows:
			show_piles(now[0], piles, plain)
			_tray_shows = now
	elif loose:
		var usable := {}
		for o: Dictionary in game.state.decision.options if mine else []:
			var id := TableGame.object_of(o)
			if loose.any(func(c: Dictionary) -> bool: return c.id == id):
				usable[id] = [o]
		# Only a question about these cards comes before everything else.
		var asks: bool = usable and TableGame.kind_of(game.state.decision) != "priority"
		var title := Wording.question(game) if asks else Wording.shown(game, loose)
		var now := [title, loose.map(func(c: Dictionary) -> int: return c.id), usable.keys()]
		if now != _tray_shows:
			if asks:
				show_cards(title, loose, usable, true)
			else:
				_show_beside(title, loose, usable)
			_tray_shows = now
	elif _tray_shows:
		_close_tray()


func _write_last_lines() -> void:
	_last_lines.text = Signs.text("\n".join(PackedStringArray(_fight.log.slice(-LAST_ESSENTIAL if _essential else -LAST_LINES)))) if _fight else ""


func _show_question(game: TableGame, plain: Array, by_player: Dictionary) -> void:
	# The ways of another question would be taken for ways of this one.
	if _menu and _menu is not GameMenu and _menu is not JournalPage and _menu is not BoardPage and _menu_of != game.state.revision:
		close_menu()
	for b in _buttons.get_children():
		b.queue_free()
	_main = null
	(%Hint as Label).text = guide.hint(game) if guide else game.bot_trouble
	%Guide.visible = (%Hint as Label).text != ""
	%NoHints.visible = guide != null
	var view: Dictionary = game.state.view
	if view.result != null:
		_question.text = Wording.result(game)
		for way: Array in LastCards.ways(game):
			if way[3] == game.seat:
				Style.sign(_add_button(way[0], func() -> void: last_cards_wanted.emit(way[2], way[3])), way[1])
		_add_button("How it went", func() -> void: show_summary(game))
		Style.sign(_add_button("Back to the start", func() -> void: leave_wanted.emit()), "leave")
		Style.sign(_add_button("Play again", func() -> void: again_wanted.emit(), true), "again")
		return
	if view.players[game.seat].lost and not game.is_bot(game.seat):
		if view.get("within", 0):
			_question.text = "You lost the inner game. The others play on, and then the outer game goes on for everybody."
		else:
			_question.text = "You are out. The others play on."
			_add_button("Leave the game", func() -> void: leave_wanted.emit())
		if not game.rush:
			_add_button("Go to the end", func() -> void: game.rush = true)
		return
	if game.problem:
		_question.text = game.problem
	elif not game.my_turn_to_choose():
		var who: Variant = view.waiting_for
		var ours: bool = who != null and view.players[game.seat].get("controlled_by") == who
		_question.text = "…" if who == null or who == game.seat else ("%s decides for you this turn…" if ours else "%s is thinking…") % game.state.names[who]
		return
	else:
		_question.text = Wording.question(game)
	if game.fight.is_on():
		_show_fight(game)
		return
	if game.mulligan.is_on():
		_show_mulligan(game.mulligan)
		return
	if game.state.can_take_back:
		Style.sign(_add_button("Take back", func() -> void: take_back.emit()), "untap")
	if game.order.is_on():
		# The button for the end of it is beside the cards.
		if _order and not _order.visible:
			_add_button("Show the cards", _show_order_again, true)
		return
	for seat: int in by_player:
		for o: Dictionary in by_player[seat]:
			_add_button(game.state.names[seat], func() -> void: chosen.emit(o))
	if plain.size() > MANY:
		_add_button("Choose…", func() -> void: open_menu(game, plain), true)
		return
	for i in plain.size():
		var o: Dictionary = plain[i]
		if TableGame.choice_of(o) == "keep" and game.mulligan.need:
			_add_button(Wording.button(game, o), keep_wanted.emit, true)
			continue
		var last := TableGame.choice_of(o) in ["pass", "done", "keep", "auto_pay", "yes"]
		_add_button(Wording.button(game, o), func() -> void: chosen.emit(o), last and not _main and not Wording.gives_up(game, o))
	var alike := game.in_a_row().size()
	if alike:
		var all := _add_button("Resolve all %d" % alike, func() -> void: all_resolve.emit())
		Style.sign(all, "again")
		all.tooltip_text = "One after the other, until something else happens that you can answer"
	var again := game.asks_again()
	var answered := game.answers.of(again.get("key", ""))
	for answer: String in again.get("ways", []):
		if answer != answered:
			_add_button(Answers.WORDS[answer], func() -> void: always.emit(answer)).tooltip_text = "Whenever this ability asks, until the game is over. You can change it in the options, under Gameplay"
	if answered:
		_add_button("Ask me again", func() -> void: always.emit(""))


## Which cards go to the bottom for a mulligan: they are clicked in the hand, and nothing counts before the button for it.
func _show_mulligan(plan: MulliganPlan) -> void:
	if plan.can_go_back:
		Style.sign(_add_button("Back", mulligan_wanted_again.emit), "untap")
	var end := _add_button("End mulligan", mulligan_ended.emit, true)
	end.disabled = not plan.is_done()
	if end.disabled:
		end.tooltip_text = "First choose what goes to the bottom of your library"
		_main = null


## Who attacks or blocks: first a creature, then whom it fights, and at the end one button for all of it.
func _show_fight(game: TableGame) -> void:
	var plan := game.fight
	if plan.picked:
		var whom := plan.targets()
		if plan.attacks():
			for target: Dictionary in whom:
				var seat: int = target.player if target.has("player") else TableLayout.side_of(game.permanent(target.object))
				Style.mark(_add_button(Wording.target(game, target), func() -> void: target_picked.emit(target)), colors[seat])
		var rest := plan.rest().size()
		if rest and plan.attacks():
			_add_button("Pick all", func() -> void: rest_picked.emit())
		_add_button("Put it back" if plan.picked.size() == 1 else "Put them back", func() -> void: picked_put_back.emit())
		return
	if plan.attacks() and plan.rest():
		# With several players to attack, one click is enough as well.
		var players := plan.everybody().filter(func(target: Dictionary) -> bool: return target.has("player"))
		if plan.size() == 0 and players.size() > 1:
			for target: Dictionary in players:
				Style.mark(_add_button("All attack %s" % game.state.names[target.player], func() -> void: all_sent.emit(target)), colors[target.player])
		else:
			Style.sign(_add_button("Attack with the others" if plan.size() else "Attack with all", func() -> void: rest_picked.emit()), "attack")
	if plan.can_undo():
		Style.sign(_add_button("Undo", func() -> void: plan_undone.emit()), "untap")
	if plan.size() > 1:
		_add_button("Start over", func() -> void: plan_cleared.emit())
	for o: Dictionary in game.state.decision.options:
		if TableGame.choice_of(o) == "done":
			_add_button(Wording.button(game, o), func() -> void: fight_confirmed.emit(), not Wording.gives_up(game, o))
			return
	if plan.size():
		_add_button(Wording.fight_button(game), func() -> void: fight_confirmed.emit(), true)


func _add_button(text: String, pressed: Callable, main := false) -> Button:
	var b := Style.button(text, pressed, main)
	_buttons.add_child(b)
	if main:
		_main = b
	return b


## The space bar presses the main button. Where there is none, the player has to choose.
func press_main() -> void:
	if _order and _order.visible:
		_order.confirm.pressed.emit()
	elif _main and is_instance_valid(_main) and not _main.is_queued_for_deletion():
		_main.pressed.emit()
	else:
		nudge()


## Lets the question shine up: something else has to be clicked first.
func nudge() -> void:
	if _nudge:
		_nudge.kill()
	_nudge = create_tween()
	_prompt.modulate = Color(1.6, 1.4, 1.0)
	_nudge.tween_property(_prompt, "modulate", Color.WHITE, 0.5)


func show_summary(game: TableGame) -> void:
	# Whoever reads the journal finds it behind that.
	var reads := _menu is JournalPage
	if not reads:
		close_menu()
	_close_tray()
	if is_instance_valid(_summary):
		_summary.queue_free()
	_summary = SUMMARY.instantiate()
	_summary.leave_wanted.connect(leave_wanted.emit)
	_summary.again_wanted.connect(again_wanted.emit)
	_summary.journal_wanted.connect(open_journal)
	_summary.cards_wanted.connect(last_cards_wanted.emit)
	# At the left, the picture would cover the names.
	_summary.pointed_at.connect(func(card: Dictionary) -> void: preview(card, true))
	_root.add_child(_summary)
	# It has the same buttons.
	_prompt.hide()
	_summary.tree_exited.connect(func() -> void: _prompt.visible = not is_instance_valid(_summary) or _summary.is_queued_for_deletion())
	_summary.show_game(game, colors, portraits, faces)
	if reads:
		_root.move_child(_menu, -1)
		return
	Polish.appear(_summary)
	_enter(_summary)


# ---- Names and life ----

func _show_plates(game: TableGame, by_player: Dictionary) -> void:
	var view: Dictionary = game.state.view
	while _plates.size() < view.players.size():
		var plate: NamePlate = NAME_PLATE.instantiate()
		var seat := _plates.size()
		plate.picked.connect(func() -> void: player_picked.emit(seat))
		_root.add_child(plate)
		_root.move_child(plate, 0)
		plate.belongs_to(game.state.names[seat], colors[seat], portraits[seat] if seat < portraits.size() else null, seat == game.seat)
		_plates.append(plate)
	for p: Dictionary in view.players:
		var hardest := 0
		for other: Dictionary in view.players:
			for c: Dictionary in other.commanders:
				hardest = maxi(hardest, c.damage[p.id])
		_plates[p.id].show_player(p, hardest, by_player.has(p.id) or {"player": p.id} in game.fight.targets(), view.active == p.id)
		if p.get("controlled_by") != null:
			_plates[p.id].add_fact("controlled by %s" % game.state.names[p.controlled_by])
		if note_about and note_about.call(p.id):
			_plates[p.id].add_fact(note_about.call(p.id))
		if game.is_muted(p.id):
			_plates[p.id].add_fact("muted")


## The name of whoever is speaking stands at their character.
func show_speaking(seat: int, on: bool) -> void:
	if seat < _plates.size():
		_plates[seat].speaking = on


## Shows what is to be known about this player, or -1 for nobody. `all` is for whoever plays without a mouse and cannot
## point at anybody. `unseen` are the players whose life total cannot be seen on the table, and `named` those who can be
## chosen.
func tell_about(seat: int, all := false, unseen: Array[int] = [], named: Array[int] = []) -> void:
	for i in _plates.size():
		_plates[i].tell(all or i == seat, i in unseen, i in named)


## Whether the question or the steps of the turn lie over this point of the screen.
func covers(point: Vector2) -> bool:
	return [_prompt, _phases].any(func(one: Control) -> bool: return one.is_visible_in_tree() and one.get_global_rect().has_point(point))


## How much of the lower edge the question covers at the right, in pixels. Hints for a first game make it wider.
func covered_at_right() -> float:
	return GUIDED if guide else TableLayout.QUESTION


## Puts every name above or beside its character, and one's own into the corner. `aims` is where everything is that can
## be chosen for an ability now. `board` is for the essential view, where every player has a place for their name. `hand` is
## where one's own cards are while they are up, or nothing.
func place_plates(camera: Camera3D, people: Array[TableCharacter], own: int, aims := PackedVector2Array(), board: Quarters = null, hand := Rect2()) -> void:
	if _essential != (board != null):
		_essential = board != null
		_write_last_lines()
		_refresh_showcase()
	var screen := _root.size
	var free := Rect2(8, 8, screen.x - 16, screen.y - 136)
	# The buttons in the corner and the last lines of the log.
	var corner := ($Root/Corner as Control).get_global_rect().grow(6)
	var taken: Array[Rect2] = [corner, Rect2(0, 0, _last_lines.position.x + _last_lines.size.x + 8, _last_lines.position.y + _last_lines.size.y + 6)]
	for seat in _plates.size():
		var plate := _plates[seat]
		if not board or not hand or seat == own:
			plate.covered = false
		if not plate.visible and not plate.covered:
			continue
		plate.width = Quarters.PLATE / board.zoom if board and seat != own else 0.0
		if seat == own:
			plate.position = Vector2(16, screen.y - plate.size.y - 16)
			continue
		if board:
			var place := posmod(seat - own, _plates.size())
			var room := board.names[place]
			# It goes along when the player looks closer. The edge that is at the outside of the board stays where it is.
			var outer := Vector2(room.position.x, room.position.y if board.turns[place] else room.end.y)
			var there := board.at(outer)
			plate.position = camera.unproject_position(Vector3(there.x, Look.TABLE_HEIGHT, there.y)) - (Vector2.ZERO if board.turns[place] else Vector2(0, plate.size.y))
			plate.covered = hand.intersects(plate.get_rect())
			continue
		var top := people[seat].top()
		var at := camera.unproject_position(top) - Vector2(plate.size.x / 2, plate.size.y)
		if camera.is_position_behind(top):
			at = Vector2(16, 100)
		elif at.y < 8 and absf(at.x + plate.size.x / 2 - screen.x / 2) < screen.x * 0.3:
			# No room above: next to the head, so that the face stays free.
			at = camera.unproject_position(top - Vector3(0, 0.22, 0) + camera.global_basis.x * 0.36)
		plate.position = free_place(Rect2(at, plate.size), taken, free)
		taken.append(Rect2(plate.position, plate.size).grow(4))
	var right := screen.x - 16
	for one: Control in [_showcase, _preview_box] if _preview_right else [_showcase]:
		one.position = beside_corner(corner, taken.slice(2), right, one.size, _prompt.position.y - 8)
		if board or not _ability and not _is_new():
			continue
		if one == _showcase and _ability:
			# Beside the steps, if it would be over something that can be chosen.
			one.position = clear_of(aims, [one.position, Vector2(BESIDE_STEPS, one.position.y)], one.size)
			if one.position.x == BESIDE_STEPS and not _preview_of:
				_preview_box.position.x = maxf(_preview_box.position.x, BESIDE_STEPS + one.size.x + 8)
				continue
		right = one.position.x - one.size.x * (one.scale.x - 1) - 8
	_showcase.pivot_offset = Vector2(_showcase.size.x, grows_from(_showcase.position.y, _showcase.size.y, _prompt.position.y - 8))
	if board:
		# At the left, over the steps of the turn, nobody has cards.
		_showcase.position = Vector2(AT_EDGE, _above_steps())
		_showcase.pivot_offset = Vector2.ZERO
		_keep_above_steps()
	if _preview_of and _preview_box.visible:
		_place_beside()
	if _tray and _beside:
		_tray.position = Vector2(AT_EDGE, _above_steps())
		_tray.visible = not (board and _showcase.visible)


## Many words about a play take room from its picture, and not from the steps of the turn, which one wants to read just then.
func _keep_above_steps() -> void:
	var over := _showcase.position.y + _showcase.size.y + 4 - _turn.global_position.y
	var high := _showcase_card.custom_minimum_size.y
	if over > 0 and high > LEAST_LEFT:
		_showcase_card.custom_minimum_size.y = maxf(LEAST_LEFT, high - over)
		_showcase.reset_size()


## Where a large picture at the right goes, which ends at `right` if it can. What stands in the corner may be long in a
## game with others. The picture goes below it, or to its left if there is no room for that.
static func beside_corner(corner: Rect2, names: Array[Rect2], right: float, size: Vector2, end: float) -> Vector2:
	var all: Array[Rect2] = names.duplicate()
	all.append(corner)
	var at := Vector2(right - size.x, 0)
	at.y = top_below(all, at.x, size.y, end)
	if corner.intersects(Rect2(at, size)):
		at.x = corner.position.x - size.x
		at.y = top_below(names, at.x, size.y, end)
	return at


## How much larger a picture gets while it is new, if it has so much room. No room is asked for if it is zero.
static func grows_to(size: Vector2, room := Vector2.ZERO) -> float:
	return clampf(minf(room.x / size.x, room.y / size.y), 1, CLOSE) if room else CLOSE


## From where a picture grows by CLOSE, so that it neither ends below this nor begins above the screen: how far below its
## upper edge.
static func grows_from(top: float, height: float, end: float) -> float:
	return clampf((top + height * CLOSE - end) / (CLOSE - 1), 0, minf(height, (top - 8) / (CLOSE - 1)))


## The first of these places where a picture of this size is over none of these points, or the first one of all.
static func clear_of(points: PackedVector2Array, places: Array[Vector2], size: Vector2) -> Vector2:
	for at in places:
		var area := Rect2(at, size).grow(36)
		if not Array(points).any(area.has_point):
			return at
	return places[0]


## Where a large picture at the right starts, so that it leaves the names above it free. `left` is where it
## begins, `end` where the question does. If there is no room for both, the picture stays at the top.
static func top_below(names: Array[Rect2], left: float, height: float, end: float) -> float:
	const TOP := 64.0
	var top := TOP
	names.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.y < b.position.y)
	for one in names:
		if one.end.x > left and one.position.y < top + height and one.end.y > top:
			top = one.end.y + 2
	return top if top + height <= end else TOP


## The nearest place for `wanted` that covers nothing in `taken` and lies within `free`.
static func free_place(wanted: Rect2, taken: Array[Rect2], free: Rect2) -> Vector2:
	var within := func(at: Vector2) -> Vector2: return at.clamp(free.position, (free.end - wanted.size).max(free.position))
	var start: Vector2 = within.call(wanted.position)
	var columns: Array[float] = [start.x]
	var rows: Array[float] = [start.y]
	for one in taken:
		columns.append_array([one.position.x - wanted.size.x, one.end.x])
		rows.append_array([one.position.y - wanted.size.y, one.end.y])
	var best := start
	var least := INF
	for x in columns:
		for y in rows:
			var at := Vector2(x, y)
			var far := at.distance_squared_to(start)
			if far < least and at.is_equal_approx(within.call(at)) and not taken.any(func(one: Rect2) -> bool: return one.intersects(Rect2(at, wanted.size))):
				best = at
				least = far
	return best


## The seat whose name is at this point of the screen, or -1.
func seat_at(point: Vector2) -> int:
	for seat in _plates.size():
		if _plates[seat].wanted and _plates[seat].get_global_rect().has_point(point):
			return seat
	return -1


# ---- What somebody else does ----

## Shows a spell or ability large for a while, with words about it.
## Several that happened at once come one after the other, so that none is missed: {card, text, seconds, color}.
func showcase(plays: Array[Dictionary]) -> void:
	_plays.append_array(plays)
	_plays = _plays.slice(-WAITING)
	# What was there before does not hold up the new one for long.
	_showcase_until = mini(_showcase_until, _showcase_since + int(SEEN * 1000))


func _show_play(play: Dictionary) -> void:
	_showcase_shows = play.card
	_showcase_text.text = Signs.text(play.text)
	_showcase_text.add_theme_color_override("font_color", play.color.lerp(Style.CREAM, 0.35))
	_showcase_since = Time.get_ticks_msec()
	_showcase_until = _showcase_since + int(play.seconds * 1000)
	_refresh_showcase()
	_showcase.reset_size()
	_showcase.modulate.a = 1.0
	_showcase.scale = Vector2.ONE
	_showcase_on = true
	if _comes_close:
		_comes_close.kill()
	# The ability that one chooses something for stays where it is.
	if _ability:
		return
	_showcase.scale = Vector2.ONE * 0.9
	# In the essential view it stays between the log and the steps, beside the board with the names and the life totals.
	var room := Vector2(Quarters.LEFT - 4 - AT_EDGE, _turn.global_position.y - _above_steps()) if _essential else Vector2.ZERO
	_comes_close = create_tween()
	_comes_close.tween_property(_showcase, "scale", Vector2.ONE * grows_to(_showcase.size, room), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_comes_close.tween_interval(CLOSE_FOR)
	_comes_close.tween_property(_showcase, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## Whether the player can hardly have read it yet.
func _is_new() -> bool:
	return _showcase_on and Time.get_ticks_msec() < _showcase_until


## Shows what one ability does, without the rest of its card, as long as the player chooses targets or a mode for it.
func show_ability(card: Dictionary) -> void:
	if card == _ability:
		return
	_ability = card
	_refresh_showcase()
	_put_preview(_preview_right, _preview_over)


func shows_ability() -> bool:
	return not _ability.is_empty()


func _refresh_showcase() -> void:
	var shows := _ability if _ability else _showcase_shows
	if shows:
		var large := SHOWCASE_LEFT if _essential else SHOWCASE
		_show_picture(_showcase_card, shows, large)
		_showcase_text.custom_minimum_size.x = large.x - 28
	# The question is in its own place.
	(_showcase_text.get_parent() as Control).visible = _ability.is_empty()
	_showcase.reset_size()


## `stays` while the player may still answer it.
func fade_showcase(stays: bool, delta: float) -> void:
	if _plays and not _is_new():
		_show_play(_plays.pop_front())
	if _showcase_on and not stays and Time.get_ticks_msec() > _showcase_until:
		_showcase.modulate.a = move_toward(_showcase.modulate.a, 0, delta * 5)
		_showcase_on = _showcase.modulate.a > 0
	# A card that the player looks at takes its place, but not that of an ability, whose targets one looks at, and not as
	# long as it is new.
	var before := _preview_box.visible and (_preview_right or _preview_of and _preview_box.get_rect().intersects(_showcase.get_rect()))
	_showcase.visible = not _ability.is_empty() or _showcase_on and (_is_new() or not before)
	if _ability:
		_showcase.modulate.a = 1.0


# ---- A big view of one card ----

## `on_right` for a card at the left, so that its picture does not cover it. A card that is large on the screen already, and
## reaches so many pixels up from the lower edge, needs only the words.
func preview(card: Dictionary, on_right := false, in_hand := 0.0) -> void:
	_shown_card = card
	if card and (on_right != _preview_right or in_hand != _preview_over or _preview_of):
		_preview_of = Rect2()
		_preview_box.modulate.a = 1
		_put_preview(on_right, in_hand)
	_refresh_preview()


## The same for a card on the table, which is there on the screen: its large picture is beside it, where it covers the least.
## Each of `keeps` is a part of the screen and how bad it is to cover it, see FreeRoom.
func preview_beside(card: Dictionary, there: Rect2, keeps: Array[Array]) -> void:
	_shown_card = card
	_preview_of = there
	_preview_keeps = keeps
	_preview_was = Vector2.ZERO
	_put_preview(false)
	_preview_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_preview_box.grow_vertical = Control.GROW_DIRECTION_END
	# If there is no other room, it covers names and lines, and they are not written across it.
	_preview_box.z_index = 1
	# How long its words are is only known when they are written.
	_preview_box.modulate.a = 0
	_refresh_preview()


func _place_beside() -> void:
	_preview_box.reset_size()
	var size := _preview_box.size
	if size == _preview_was:
		return
	_preview_was = size
	_preview_box.modulate.a = 1
	var taken := _preview_keeps + _taken()
	taken.append([_preview_of, 6.0])
	var room := Rect2(Vector2.ONE * 8, _root.size - Vector2.ONE * 16)
	var least := INF
	for x: float in [_preview_of.end.x + 8, _preview_of.position.x - size.x - 8]:
		var wanted := Vector2(x, _preview_of.get_center().y - size.y / 2)
		var at := FreeRoom.find(size, wanted, room, taken)
		var bad := FreeRoom.cost(Rect2(at, size), wanted, room, taken)
		if bad < least:
			least = bad
			_preview_box.position = at


## The flat parts of the screen that are there now, and how bad it is to cover each, see FreeRoom.
func _taken() -> Array[Array]:
	var out: Array[Array] = [[_prompt.get_global_rect(), 6.0], [_last_lines.get_global_rect(), 6.0], [_phases.get_global_rect(), 1.0], [($Root/Corner as Control).get_global_rect(), 1.0]]
	for plate in _plates:
		if plate.visible:
			out.append([plate.get_global_rect(), 2.0])
	if _showcase.visible:
		out.append([_showcase.get_rect(), 6.0 if _ability else 1.5])
	return out


func _put_preview(on_right: bool, over := 0.0) -> void:
	_preview_right = on_right
	_preview_over = over
	_preview_box.z_index = 0
	_preview.visible = over == 0
	_preview.custom_minimum_size = PREVIEW
	_preview_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN if on_right else Control.GROW_DIRECTION_END
	_preview_box.grow_vertical = Control.GROW_DIRECTION_END if on_right else Control.GROW_DIRECTION_BOTH
	_preview_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT if on_right else Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	if on_right:
		_preview_box.offset_top += 48
		_preview_box.offset_bottom += 48
	else:
		# Beside the steps and their marks.
		_preview_box.offset_left += BESIDE_STEPS - 16
		_preview_box.offset_right += BESIDE_STEPS - 16
	if over:
		_preview_box.anchor_top = 1
		_preview_box.anchor_bottom = 1
		_preview_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_preview_box.offset_bottom = -over - 24
		_preview_box.offset_top = _preview_box.offset_bottom


func previews(card: Variant) -> bool:
	return is_same(card, _shown_card)


## `size` is for a card that stands upright.
func _show_picture(where: TextureRect, card: Dictionary, size: Vector2) -> void:
	where.texture = faces.large_picture(card)
	where.custom_minimum_size = Vector2(size.y, size.x) if TableLayout.is_wide(card) else size


func _refresh_preview() -> void:
	_preview_box.visible = not _shown_card.is_empty()
	if _shown_card.is_empty():
		return
	_show_picture(_preview, _shown_card, PREVIEW)
	_preview_text.text = Wording.all_about(_fight, _shown_card, _me, faces.printed(_shown_card))
	_explain()


## What the short words on the card mean, as far as there is room under it.
func _explain() -> void:
	var out := PackedStringArray()
	if game_settings.get("explain", true):
		var high := func(words: Label, text: String) -> float:
			return words.get_theme_font("font").get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, _explained.custom_minimum_size.x, words.get_theme_font_size("font_size")).y + 4
		# At the right, the question is below it.
		var room: float = _root.size.y - (_preview_over if _preview_over else _preview.custom_minimum_size.y) - high.call(_preview_text, _preview_text.text) - (100.0 + _prompt.size.y if _preview_right else 70.0)
		for line in Keywords.lines(_shown_card):
			room -= high.call(_explained, line)
			if room > 0:
				out.append(line)
	_explained.text = "\n".join(out)
	_explained.visible = not out.is_empty()


# ---- Lists ----

## A panel that hides what is behind it.
func _panel() -> PanelContainer:
	var out := PanelContainer.new()
	out.theme_type_variation = &"SolidPanel"
	return out


## Asks which of several ways the player means.
## With a `question`, it stands above the options, and there is a button to do nothing. A single option is only `yes` then.
func open_menu(game: TableGame, options: Array, question := "", yes := "") -> void:
	close_menu()
	_menu_of = game.state.revision
	_menu = _panel()
	var column := VBoxContainer.new()
	if question:
		column.add_child(Style.label(question, 18, Style.GOLD))
	var list := VBoxContainer.new()
	if options.size() > MANY:
		var search := LineEdit.new()
		search.placeholder_text = "Search"
		search.text_changed.connect(func(text: String) -> void: _list(game, list, matching(options, text)))
		search.text_submitted.connect(func(text: String) -> void:
			var found := matching(options, text)
			if found and (found.size() == 1 or String(found[0].text).to_lower() == text.strip_edges().to_lower()):
				chosen.emit(found[0]))
		column.add_child(search)
		search.grab_focus.call_deferred()
	_list(game, list, options)
	if question:
		if options.size() == 1:
			var button: Button = list.get_child(0)
			button.text = yes
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER
			_menu.set_meta("option", options[0])
		list.add_child(Style.button("Cancel", close_menu))
	if options.size() > MANY:
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(320, 420)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		column.add_child(scroll)
	else:
		column.add_child(list)
	_menu.add_child(column)
	_root.add_child(_menu)
	Polish.appear(_menu)
	_enter(_menu)
	await get_tree().process_frame
	if _menu:
		var at := _root.get_local_mouse_position() + Vector2(12, -_menu.size.y / 2)
		_menu.position = at.clamp(Vector2(8, 8), (_root.size - _menu.size - Vector2(8, 8)).max(Vector2(8, 8)))


## The option of the open menu that the mouse or the keyboard is at, or that the menu is about, or nothing.
func option_pointed_at() -> Dictionary:
	if not _menu:
		return {}
	var under := get_viewport().gui_get_focus_owner() if by_keys else get_viewport().gui_get_hovered_control()
	if under and under.has_meta("option") and _menu.is_ancestor_of(under):
		return under.get_meta("option")
	return _menu.get_meta("option", {})


## The options with these words in them, first those that begin with them.
static func matching(options: Array, words: String) -> Array:
	words = words.strip_edges().to_lower()
	if words == "":
		return options
	var begin := []
	var other := []
	for o: Dictionary in options:
		var at := String(o.text).to_lower().find(words)
		if at == 0:
			begin.append(o)
		elif at > 0:
			other.append(o)
	# The whole name comes before longer ones.
	begin.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.text).length() < String(b.text).length())
	return begin + other


func _list(game: TableGame, list: VBoxContainer, options: Array) -> void:
	for old in list.get_children():
		list.remove_child(old)
		old.queue_free()
	for o: Dictionary in options.slice(0, LISTED):
		var b := Style.button(Wording.button(game, o), func() -> void: chosen.emit(o))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.set_meta("option", o)
		list.add_child(b)
	if options.size() > LISTED:
		list.add_child(Style.label("%d more. Search for them above." % (options.size() - LISTED), 14))
	elif options.is_empty():
		list.add_child(Style.label("Nothing has these words in it.", 14))


## Without a mouse, the arrows go through what just opened.
func _enter(panel: Control) -> void:
	if by_keys:
		Style.let_focus(panel).grab_focus()


## Escape: closes what is open, or opens the options.
func back() -> void:
	if _menu:
		close_menu()
	elif _fight and _fight.fight.picked:
		picked_put_back.emit()
	elif is_instance_valid(_summary):
		_summary.queue_free()
		_summary = null
	elif _tray:
		_hide_tray()
	elif _order and _order.visible:
		_order.hide_wanted.emit()
	else:
		_open_options()


## The buttons that a player without a mouse can go to besides cards.
func buttons() -> Array:
	return (_tray.usable_cards() if _tray else []) + (_order.buttons() if _order and _order.visible else []) + _buttons.get_children().filter(func(b: Button) -> bool: return not b.is_queued_for_deletion())


func close_menu() -> void:
	if _menu:
		_menu.queue_free()
		_menu = null


## Shows cards side by side. The ones in `usable` can be clicked.
func show_cards(title: String, cards: Array, usable: Dictionary, stays := false) -> void:
	_close_tray()
	if cards.is_empty():
		return
	_open_tray()
	_tray.picked.connect(func(id: int) -> void:
		if not stays:
			_close_tray()
		card_picked.emit(id))
	_tray.show_cards(title, cards, usable, faces, stays, _root.size.x)
	Polish.appear(_tray)


## The same at the left edge, over the steps of the turn, where they cover nothing.
func _show_beside(title: String, cards: Array, usable: Dictionary) -> void:
	_close_tray()
	_open_tray()
	_beside = true
	_tray.picked.connect(card_picked.emit)
	_tray.show_beside(title, cards, usable, faces, Vector2(BESIDE_STEPS + 12, maxf(180, $Root/Turn.position.y - _above_steps() - 8)))
	_tray.position = Vector2(8, _above_steps())
	_tray.reset_size.call_deferred()


## Where the place over the steps of the turn begins, under the last lines of the log.
func _above_steps() -> float:
	return _last_lines.position.y + _last_lines.size.y + 6


## Two piles of which one is chosen, by a click on any card in it. `options` are for the first and the second.
func show_piles(title: String, piles: Array, options: Array) -> void:
	_close_tray()
	_open_tray()
	_tray.picked.connect(func(number: int) -> void: chosen.emit(options[number]))
	_tray.show_piles(title, piles, faces, _root.size.x)
	Polish.appear(_tray)


## The cards that the player puts into order, for as long as they are asked for it.
func _show_order(game: TableGame, cards: Dictionary) -> void:
	var on := game.order.is_on() and not cards.is_empty()
	if _order and (not on or _order_of != game.state.revision):
		_order.queue_free()
		_order = null
		preview({})
	if not on or _order:
		return
	_order_of = game.state.revision
	var owner: int = cards.values()[0].get("owner", game.seat)
	_order = ORDER_VIEW.instantiate()
	_order.confirmed.connect(order_confirmed.emit)
	# At the right, because this is wider than a list and the left edge has the steps of the turn.
	_order.pointed_at.connect(func(card: Dictionary) -> void: preview(card, true))
	_order.hide_wanted.connect(func() -> void:
		_order.hide()
		preview({})
		_show_question(game, [], {}))
	_root.add_child(_order)
	_order.show_plan(game.order, Wording.order_title(game.order), cards, "" if owner == game.seat else game.state.names[owner], faces, _root.size.x)
	Polish.appear(_order)


func _show_order_again() -> void:
	_order.show()
	Polish.appear(_order)
	_show_question(_fight, [], {})


func _open_tray() -> void:
	_tray = CARD_LIST.instantiate()
	_tray.close_wanted.connect(_hide_tray)
	_tray.pointed_at.connect(func(card: Dictionary) -> void: preview(card))
	_root.add_child(_tray)


## Out of the way, until there is another question.
func _hide_tray() -> void:
	var shown := _tray_shows
	_close_tray()
	_tray_shows = shown


func _close_tray() -> void:
	_beside = false
	if _tray:
		_tray.queue_free()
		_tray = null
	_tray_shows = []


# ---- Options and messages ----

func _open_options() -> void:
	close_menu()
	var menu: GameMenu = GAME_MENU.instantiate()
	_menu = menu
	menu.settings_changed.connect(settings_changed.emit)
	menu.save_wanted.connect(save_wanted.emit)
	menu.leave_wanted.connect(leave_wanted.emit)
	menu.close_wanted.connect(close_menu)
	menu.concede_wanted.connect(func() -> void:
		close_menu()
		concede_wanted.emit())
	_root.add_child(menu)
	menu.open(game_settings, _over, true, _fight.answers if _fight else null)
	menu.always_asks(_fight != null and _fight.full_control)
	Polish.appear(menu)
	_enter(menu)


## Everything that happened so far.
func open_journal() -> void:
	if not _fight:
		return
	close_menu()
	var page: JournalPage = JOURNAL.instantiate()
	_menu = page
	page.close_wanted.connect(close_menu)
	_root.add_child(page)
	page.open(_fight, faces, colors)
	Polish.appear(page)


## A closer look at the cards of one player. Without a seat, at both sides of a fight if there is one, or else at whoever was
## looked at the last time, or the next player.
func open_board(seat := -1) -> void:
	if not _fight:
		return
	close_menu()
	var count: int = _fight.state.view.players.size()
	var both := seat < 0 and BoardPage.in_fight(_fight)
	if seat < 0:
		seat = _looked_at
	if both:
		seat = BoardPage.FIGHT
	elif seat < 0 or seat >= count:
		seat = posmod(_fight.seat + 1, count)
		for i in range(1, count):
			if not _fight.state.view.players[posmod(_fight.seat + i, count)].lost:
				seat = posmod(_fight.seat + i, count)
				break
	var page: BoardPage = BOARD.instantiate()
	_menu = page
	page.close_wanted.connect(func() -> void:
		_looked_at = page.seat
		close_menu())
	page.card_picked.connect(func(id: int) -> void:
		_looked_at = page.seat
		# A fight takes many clicks, one after the other.
		if not _fight.fight.is_on():
			close_menu()
		card_picked.emit(id))
	page.foe_picked.connect(func(id: int) -> void: target_picked.emit({"object": id}))
	_root.add_child(page)
	page.open(_fight, seat, faces, colors, portraits, _usable_now())
	_tell_page()
	Polish.appear(page)


func _tell_page() -> void:
	var page := _menu as BoardPage
	page.offer(_buttons.get_children().filter(func(b: Node) -> bool: return b is Button and not b.is_queued_for_deletion()).map(func(b: Button) -> Array: return [b, b == _main]))
	page.follow(_usable_now())


## The cards that the question is about: {id: true}
func _usable_now() -> Dictionary:
	var out := {}
	if _fight.my_turn_to_choose():
		for o: Dictionary in _fight.state.decision.options:
			if TableGame.object_of(o) >= 0:
				out[TableGame.object_of(o)] = true
	return out


## Big words over the table that fade by themselves. What is told at the same time stands in lines below each other.
func announce(text: String) -> void:
	var words := Style.label(text, 60, Style.GOLD, true)
	Polish.gild(words)
	words.add_theme_constant_override("outline_size", 14)
	words.add_theme_color_override("font_outline_color", Color(Style.NIGHT, 0.85))
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(words)
	words.reset_size()
	words.pivot_offset = words.size / 2
	words.position = Vector2((_root.size.x - words.size.x) / 2, _root.size.y * 0.3)
	for other: Label in _announced:
		words.position.y = maxf(words.position.y, other.position.y + other.size.y * 0.85)
	_announced.append(words)
	words.modulate.a = 0
	words.scale = Vector2.ONE * 0.85
	var move := create_tween().set_parallel()
	move.tween_property(words, "modulate:a", 1.0, 0.18)
	move.tween_property(words, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move.tween_property(words, "modulate:a", 0.0, 0.4).set_delay(0.95)
	move.chain().tween_callback(func() -> void:
		_announced.erase(words)
		words.queue_free())


## The name of a commander that comes to this point of the screen, see Herald. Each of `keeps` is a part of the screen and how
## bad it is to cover it, see FreeRoom.
func herald(title: String, line: String, color: Color, at: Vector2, keeps: Array[Array]) -> void:
	var words := Herald.new(title, line, color)
	_root.add_child(words)
	# Below the names, the question and the menus.
	_root.move_child(words, 0)
	var size := words.size
	words.position = FreeRoom.find(size, at - Vector2(size.x / 2, size.y + 90), Rect2(Vector2.ONE * 8, _root.size - Vector2.ONE * 16), keeps + _taken())


## The face of somebody who is out, large and in tears, for a moment. `where` is as in Sorrow.
func mourn(seat: int, where: Callable) -> void:
	if seat < portraits.size() and portraits[seat] and where.call() != null:
		var face := Sorrow.new(portraits[seat], clampf(_root.size.y * 0.24, 120, 260), where)
		_root.add_child(face)
		# Below the names, the question and the menus.
		_root.move_child(face, 0)


## Opens the circle of Emotes around the mouse, or shuts it.
func open_emotes() -> void:
	if is_instance_valid(_wheel):
		_wheel.queue_free()
	elif _fight and _fight.has_emotes():
		_wheel = EmoteWheel.new(_fight, colors)
		_wheel.wanted.connect(func(what: String) -> void:
			_wheel.queue_free()
			emote_wanted.emit(what))
		_root.add_child(_wheel)
		_wheel.open(_root.get_local_mouse_position())
		_enter(_wheel)


## Somebody shows one of Emotes. `where` is where their head is on the screen, see SpeechBubble, but one's own comes from
## one's own name.
func show_emote(seat: int, what: String, where: Callable) -> void:
	if is_instance_valid(_bubbles.get(seat)):
		_bubbles[seat].queue_free()
	if seat == _me:
		where = _plates[seat].get_global_rect
	# In the essential view the cards of a player are beside their name.
	_bubbles[seat] = SpeechBubble.new(what, colors[seat], where, SpeechBubble.Where.BESIDE if seat == _me else SpeechBubble.Where.ABOVE, SpeechBubble.Where.BELOW if _essential else SpeechBubble.Where.BESIDE)
	_root.add_child(_bubbles[seat])


## Somebody makes a face at what has just happened, see Mood.
func show_mood(seat: int, what: String, where: Callable) -> void:
	if is_instance_valid(_moods.get(seat)):
		_moods[seat].queue_free()
	_moods[seat] = Mood.new(what, colors[seat], where)
	_root.add_child(_moods[seat])


## A short message in the middle of the screen.
func say(text: String) -> void:
	var note := PanelContainer.new()
	note.theme_type_variation = &"NotePanel"
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(Style.label(text, 18, Style.GOLD))
	note.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_root.add_child(note)
	Polish.appear(note)
	get_tree().create_timer(3).timeout.connect(note.queue_free)
