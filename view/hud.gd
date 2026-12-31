class_name Hud
extends CanvasLayer
## The flat parts of the screen while playing: whose turn it is, the question with its buttons,
## names and life, a big view of a card, the log.

signal chosen(option: Dictionary)
signal card_picked(id: int)
signal player_picked(seat: int)
signal pile_wanted(seat: int, which: String)
signal attack_all
signal concede_wanted
signal take_back
signal skip_to(step: String)
signal settings_changed
signal save_wanted
signal leave_wanted

const PHASES := [
	["Untap", "untap"], ["Upkeep", "upkeep"], ["Draw", "draw"], ["Main 1", "precombat_main"], ["Combat", "begin_combat"],
	["Attack", "declare_attackers"], ["Block", "declare_blockers"], ["Damage", "combat_damage"], ["Main 2", "postcombat_main"], ["End", "end"],
]
const PHASE_OF := {"first_strike_damage": "combat_damage", "end_combat": "combat_damage", "cleanup": "end"}
const MANA := ["W", "U", "B", "R", "G", "C"]
## From this many choices on, there is a box to search in.
const MANY := 12
## How many lines of the log are always there to read.
const LAST_LINES := 3

var faces: CardFaces
var colors: Array[Color] = []

var _root := Control.new()
var _phases := VBoxContainer.new()
var _turn: Label
var _prompt := PanelContainer.new()
var _question: Label
var _buttons := HFlowContainer.new()
var _main: Button
var _preview := TextureRect.new()
var _preview_text: Label
var _preview_box := VBoxContainer.new()
var _preview_key := ""
var _log := RichTextLabel.new()
var _log_box := PanelContainer.new()
var _log_lines := 0
var _last_lines := Label.new()
var _showcase := VBoxContainer.new()
var _showcase_card := TextureRect.new()
var _showcase_text: Label
var _showcase_shows := {}
var _showcase_until := 0
var _showcase_on := false
var _preview_right := false
var _nudge: Tween
var _over := false
var _menu: PanelContainer
var _tray: PanelContainer
## What the tray shows for the current question: title, cards, and which can be chosen.
var _tray_shows: Array = []
var _plates: Array[PanelContainer] = []
var _shown_card := {}


func _ready() -> void:
	_root.theme = Style.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var turn := VBoxContainer.new()
	turn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	turn.offset_bottom -= 78
	turn.offset_top -= 78
	turn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	turn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn.add_theme_constant_override("separation", 6)
	_turn = Style.label("", 18, Style.GOLD, true)
	_turn.add_theme_constant_override("outline_size", 6)
	_turn.add_theme_constant_override("line_spacing", -2)
	_turn.add_theme_color_override("font_outline_color", Style.NIGHT)
	turn.add_child(_turn)
	turn.add_child(_phases)
	_phases.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_phases.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phases.add_theme_constant_override("separation", 3)
	for p: Array in PHASES:
		var pill := Style.button(p[0], func() -> void: skip_to.emit(p[1]))
		_make_small(pill)
		pill.tooltip_text = "Go on to this step"
		_phases.add_child(pill)
	var next := Style.button("Next turn", func() -> void: skip_to.emit(""))
	_make_small(next)
	_phases.add_child(next)
	_root.add_child(turn)

	_prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt.custom_minimum_size.x = TableLayout.QUESTION - 22
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 10)
	_question = Style.label("", 17)
	_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_question.custom_minimum_size.x = TableLayout.QUESTION - 52
	inside.add_child(_question)
	_buttons.alignment = FlowContainer.ALIGNMENT_END
	_buttons.add_theme_constant_override("h_separation", 8)
	_buttons.add_theme_constant_override("v_separation", 8)
	inside.add_child(_buttons)
	_prompt.add_child(inside)
	_root.add_child(_prompt)

	_preview_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.custom_minimum_size = Vector2(286, 400)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_box.add_child(_preview)
	var text_panel := PanelContainer.new()
	text_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_text = Style.label("", 15)
	_preview_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_text.custom_minimum_size.x = 258
	text_panel.add_child(_preview_text)
	_preview_box.add_child(text_panel)
	_put_preview(false)
	_preview_box.hide()
	_root.add_child(_preview_box)

	# The last thing that happened, always. The whole log opens with its button.
	_last_lines.position = Vector2(16, 12)
	_last_lines.add_theme_font_size_override("font_size", 14)
	_last_lines.add_theme_constant_override("outline_size", 5)
	_last_lines.add_theme_color_override("font_outline_color", Color(Style.NIGHT, 0.9))
	_last_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_last_lines)

	# What an opponent does, large enough to read.
	_showcase.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_showcase.offset_top += 48
	_showcase.offset_bottom += 48
	_showcase.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_showcase.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_showcase_card.custom_minimum_size = Vector2(257, 360)
	_showcase_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_showcase_card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_showcase_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_showcase.add_child(_showcase_card)
	var caption := PanelContainer.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_showcase_text = Style.label("", 16)
	_showcase_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_showcase_text.custom_minimum_size.x = 229
	_showcase_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_child(_showcase_text)
	_showcase.add_child(caption)
	_showcase.hide()
	_root.add_child(_showcase)

	var corner := VBoxContainer.new()
	corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(Style.button("Log", func() -> void: _log_box.visible = not _log_box.visible))
	row.add_child(Style.button("Options", _open_options))
	corner.add_child(row)
	_log.bbcode_enabled = false
	_log.scroll_following = true
	_log.custom_minimum_size = Vector2(300, 260)
	_log.add_theme_font_size_override("normal_font_size", 14)
	_log.add_theme_color_override("default_color", Style.CREAM)
	_log_box.add_child(_log)
	_log_box.hide()
	corner.add_child(_log_box)
	_root.add_child(corner)
	if faces:
		faces.changed.connect(func(_key: String) -> void:
			_refresh_preview()
			_refresh_showcase())


func _make_small(b: Button) -> void:
	b.add_theme_font_size_override("font_size", 13)
	b.custom_minimum_size.x = 88
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box: StyleBoxFlat = _root.theme.get_stylebox(state, "Button").duplicate()
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		b.add_theme_stylebox_override(state, box)


# ---- Following the game ----

func show_game(game: TableGame, plain: Array, by_player: Dictionary, loose: Array) -> void:
	var view: Dictionary = game.state.view
	var step: String = PHASE_OF.get(view.step, view.step)
	var mine: bool = game.my_turn_to_choose()
	for i in PHASES.size():
		var pill: Button = _phases.get_child(i)
		pill.disabled = not mine or i <= PHASES.map(func(p: Array) -> String: return p[1]).find(step)
		pill.modulate = Color(1.5, 1.25, 0.9) if PHASES[i][1] == step else Color.WHITE
		pill.add_theme_color_override("font_disabled_color", Style.GOLD if PHASES[i][1] == step else Color("8fa3a8"))
	(_phases.get_child(-1) as Button).disabled = not mine
	_turn.text = "Turn %d\n%s" % [view.turn, game.state.names[view.active]] if view.turn else "Opening\nhands"
	_show_question(game, plain, by_player)
	_show_plates(game, by_player)
	for i in range(_log_lines, game.log.size()):
		_log.append_text(game.log[i] + "\n")
	_log_lines = game.log.size()
	_last_lines.text = "\n".join(PackedStringArray(game.log.slice(-LAST_LINES)))
	_over = view.result != null
	if loose:
		var usable := {}
		if mine:
			for o: Dictionary in game.state.decision.options:
				if TableGame.object_of(o) >= 0:
					usable[TableGame.object_of(o)] = [o]
		var title := Wording.question(game) if usable else "Shown to you"
		var now := [title, loose.map(func(c: Dictionary) -> int: return c.id), usable.keys()]
		if now != _tray_shows:
			show_cards(title, loose, usable, true)
			_tray_shows = now
	elif _tray_shows:
		_close_tray()


func _show_question(game: TableGame, plain: Array, by_player: Dictionary) -> void:
	for b in _buttons.get_children():
		b.queue_free()
	_main = null
	var view: Dictionary = game.state.view
	if view.result != null:
		var won: bool = view.result is Dictionary and view.result.get("won") == game.seat
		_question.text = "You win!" if won else "%s wins." % game.state.names[view.result.won] if view.result is Dictionary else "The game is a draw."
		_add_button("Back to the start", func() -> void: leave_wanted.emit(), true)
		return
	if view.players[game.seat].lost and not game.is_bot(game.seat):
		_question.text = "You are out. The others play on."
		_add_button("Leave the game", func() -> void: leave_wanted.emit(), true)
		return
	if game.problem:
		_question.text = game.problem
	elif not game.my_turn_to_choose():
		var who: Variant = view.waiting_for
		_question.text = "%s is thinking…" % game.state.names[who] if who != null and who != game.seat else "…"
		return
	else:
		_question.text = Wording.question(game)
	var whom := game.defenders()
	if whom.size() > 1:
		# Whoever is chosen here is attacked by a click on a creature.
		for target: Dictionary in whom:
			if target.has("player"):
				var seat: int = target.player
				var b := _add_button(game.state.names[seat], func() -> void: player_picked.emit(seat))
				if target == game.defender():
					Style.mark(b, colors[seat])
	if game.attacks().size() > 1:
		_add_button("Attack with all" if whom.size() == 1 else "All attack %s" % game.name_of(game.defender()), func() -> void: attack_all.emit())
	if game.state.can_take_back:
		_add_button("Take back", func() -> void: take_back.emit())
	for seat: int in by_player:
		for o: Dictionary in by_player[seat]:
			_add_button(game.state.names[seat], func() -> void: chosen.emit(o))
	if plain.size() > MANY:
		_add_button("Choose…", func() -> void: open_menu(game, plain), true)
		return
	for i in plain.size():
		var o: Dictionary = plain[i]
		var last := TableGame.choice_of(o) in ["pass", "done", "keep", "auto_pay", "yes"]
		_add_button(Wording.button(game, o), func() -> void: chosen.emit(o), last and not _main and not Wording.gives_up(game, o))


func _add_button(text: String, pressed: Callable, main := false) -> Button:
	var b := Style.button(text, pressed, main)
	_buttons.add_child(b)
	if main:
		_main = b
	return b


## The space bar presses the main button. Where there is none, the player has to choose.
func press_main() -> void:
	if _main and is_instance_valid(_main) and not _main.is_queued_for_deletion():
		_main.pressed.emit()
	else:
		if _nudge:
			_nudge.kill()
		_nudge = create_tween()
		_prompt.modulate = Color(1.6, 1.4, 1.0)
		_nudge.tween_property(_prompt, "modulate", Color.WHITE, 0.5)


# ---- Names and life ----

func _show_plates(game: TableGame, by_player: Dictionary) -> void:
	var view: Dictionary = game.state.view
	while _plates.size() < view.players.size():
		var plate := PanelContainer.new()
		var seat := _plates.size()
		var line := VBoxContainer.new()
		line.add_theme_constant_override("separation", 0)
		var first := HBoxContainer.new()
		first.add_child(Style.label(game.state.names[seat], 18, colors[seat].lightened(0.4), true))
		first.add_child(Style.label("", 24, Style.CREAM, true))
		first.add_theme_constant_override("separation", 12)
		line.add_child(first)
		line.add_child(Style.label("", 13, Style.MINT))
		plate.add_child(line)
		plate.mouse_filter = Control.MOUSE_FILTER_STOP
		plate.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				player_picked.emit(seat))
		_root.add_child(plate)
		_root.move_child(plate, 0)
		_plates.append(plate)
	for p: Dictionary in view.players:
		var plate := _plates[p.id]
		var marked := by_player.has(p.id) or game.defender() == {"player": p.id}
		var edge := Style.GOLD if marked else colors[p.id] if view.active == p.id else colors[p.id].darkened(0.55)
		var box := Style.box(Style.PANEL, 10, edge, 8)
		box.set_border_width_all(3 if marked else 2)
		plate.add_theme_stylebox_override("panel", box)
		var line := plate.get_child(0)
		(line.get_child(0).get_child(1) as Label).text = "out" if p.lost else "♥ %d" % p.life
		var facts := PackedStringArray(["hand %d" % p.hand_size, "library %d" % p.library_size])
		if p.poison:
			facts.append("poison %d" % p.poison)
		for kind: String in p.get("counters", {}):
			if kind != "poison":
				facts.append("%s %d" % [kind, p.counters[kind]])
		var hardest := 0
		for other: Dictionary in view.players:
			for c: Dictionary in other.commanders:
				hardest = maxi(hardest, c.damage[p.id])
		if hardest:
			facts.append("commander damage %d" % hardest)
		var mana := ""
		for i in mini(p.mana.size(), MANA.size()):
			mana += MANA[i].repeat(p.mana[i])
		if mana:
			facts.append("mana " + mana)
		(line.get_child(1) as Label).text = "   ".join(facts)


## Puts every name above or beside its character, and one's own into the corner.
func place_plates(camera: Camera3D, people: Array[TableCharacter], own: int) -> void:
	var screen := _root.size
	for seat in _plates.size():
		var plate := _plates[seat]
		if seat == own:
			plate.position = Vector2(16, screen.y - plate.size.y - 16)
			continue
		var top := people[seat].top()
		plate.visible = not camera.is_position_behind(top)
		var at := camera.unproject_position(top) - Vector2(plate.size.x / 2, plate.size.y)
		if at.y < 8 and absf(at.x + plate.size.x / 2 - screen.x / 2) < screen.x * 0.3:
			# No room above: next to the head, so that the face stays free.
			at = camera.unproject_position(top - Vector3(0, 0.22, 0) + camera.global_basis.x * 0.36)
		at = at.clamp(Vector2(8, 8), screen - plate.size - Vector2(8, 120))
		if at.x + plate.size.x > screen.x - 150:
			at.y = maxf(at.y, 60)  # below the buttons in the corner
		if at.x < _last_lines.position.x + _last_lines.size.x + 8:
			at.y = maxf(at.y, _last_lines.position.y + _last_lines.size.y + 6)
		plate.position = at


## The seat whose name is at this point of the screen, or -1.
func seat_at(point: Vector2) -> int:
	for seat in _plates.size():
		if _plates[seat].visible and _plates[seat].get_global_rect().has_point(point):
			return seat
	return -1


# ---- What somebody else does ----

## Shows a spell or ability large for a while, with words about it.
func showcase(card: Dictionary, text: String, seconds: float) -> void:
	_showcase_shows = card
	_showcase_text.text = text
	_showcase_until = Time.get_ticks_msec() + int(seconds * 1000)
	_refresh_showcase()
	_showcase.pivot_offset = Vector2(_showcase.size.x, 0)
	_showcase.modulate.a = 1.0
	_showcase.scale = Vector2.ONE * 0.9
	create_tween().tween_property(_showcase, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_showcase_on = true


func _refresh_showcase() -> void:
	if _showcase_shows:
		_showcase_card.texture = faces.picture(_showcase_shows)


## `stays` while the player may still answer it.
func fade_showcase(stays: bool, delta: float) -> void:
	if _showcase_on and not stays and Time.get_ticks_msec() > _showcase_until:
		_showcase.modulate.a = move_toward(_showcase.modulate.a, 0, delta * 5)
		_showcase_on = _showcase.modulate.a > 0
	# A card that the player looks at takes its place.
	_showcase.visible = _showcase_on and not (_preview_right and _preview_box.visible)


# ---- A big view of one card ----

## `on_right` for a card at the left, so that its picture does not cover it.
func preview(card: Dictionary, on_right := false) -> void:
	_shown_card = card
	if card and on_right != _preview_right:
		_put_preview(on_right)
	_refresh_preview()


func _put_preview(on_right: bool) -> void:
	_preview_right = on_right
	_preview_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN if on_right else Control.GROW_DIRECTION_END
	_preview_box.grow_vertical = Control.GROW_DIRECTION_END if on_right else Control.GROW_DIRECTION_BOTH
	_preview_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT if on_right else Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	if on_right:
		_preview_box.offset_top += 48
		_preview_box.offset_bottom += 48
	else:
		_preview_box.offset_left += 118
		_preview_box.offset_right += 118


func previews(card: Variant) -> bool:
	return is_same(card, _shown_card)


func _refresh_preview() -> void:
	_preview_box.visible = not _shown_card.is_empty()
	if _shown_card.is_empty():
		return
	_preview.texture = faces.picture(_shown_card)
	var lines := PackedStringArray()
	var now: Dictionary = _shown_card.now
	if now.name == "" and _shown_card.get("known_as"):
		lines.append(_shown_card.known_as)
	else:
		lines.append(now.name if now.name else "A face-down card")
		var strength := Wording.strength(_shown_card)
		lines.append(Wording.type_line(now, _shown_card.token) + ("   " + strength if strength else ""))
		if _shown_card.text:
			lines.append(_shown_card.text)
	for kind: String in _shown_card.counters:
		lines.append("%d × %s counter" % [_shown_card.counters[kind], kind])
	_preview_text.text = "\n".join(lines)


# ---- Lists ----

## A panel that hides what is behind it.
func _panel() -> PanelContainer:
	var out := PanelContainer.new()
	out.add_theme_stylebox_override("panel", Style.box(Color(Style.PANEL, 0.98), 12, Style.COPPER.darkened(0.3), 14))
	return out


## Asks which of several ways the player means.
func open_menu(game: TableGame, options: Array) -> void:
	close_menu()
	_menu = _panel()
	var column := VBoxContainer.new()
	var list := VBoxContainer.new()
	var labels := options.map(func(o: Dictionary) -> String: return Wording.button(game, o))
	if options.size() > MANY:
		var search := LineEdit.new()
		search.placeholder_text = "Search"
		search.text_changed.connect(func(text: String) -> void:
			for i in list.get_child_count():
				list.get_child(i).visible = text == "" or text.to_lower() in String(labels[i]).to_lower())
		column.add_child(search)
		search.grab_focus.call_deferred()
	for i in options.size():
		var b := Style.button(labels[i], func() -> void: chosen.emit(options[i]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		list.add_child(b)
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
	await get_tree().process_frame
	if _menu:
		var at := _root.get_local_mouse_position() + Vector2(12, -_menu.size.y / 2)
		_menu.position = at.clamp(Vector2(8, 8), (_root.size - _menu.size - Vector2(8, 8)).max(Vector2(8, 8)))


func close_menu() -> void:
	if _menu:
		_menu.queue_free()
		_menu = null


## Shows cards side by side. The ones in `usable` can be clicked.
func show_cards(title: String, cards: Array, usable: Dictionary, stays := false) -> void:
	_close_tray()
	if cards.is_empty():
		return
	_tray = _panel()
	var column := VBoxContainer.new()
	var head := HBoxContainer.new()
	var words := Style.label(title, 18, Style.GOLD, true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(words)
	head.add_child(Style.button("Hide" if stays else "Close", _hide_tray))
	column.add_child(head)
	var scroll := ScrollContainer.new()
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var width := minf(_root.size.x * 0.6, cards.size() * 158.0 + 12)
	scroll.custom_minimum_size = Vector2(maxf(width, 320), 216 if cards.size() * 158 < _root.size.x * 0.6 else 440)
	scroll.add_child(grid)
	column.add_child(scroll)
	for c: Dictionary in cards:
		var can: bool = usable.has(c.id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 210)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal", Style.box(Color("0e181e"), 8, Style.GOLD if can else Color("2f4a54"), 5))
		var face := TextureRect.new()
		face.texture = faces.picture(c)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(face)
		var key := CardFaces.key_of(c)
		var update := func(changed: String) -> void:
			if changed == key and is_instance_valid(face):
				face.texture = faces.picture(c)
		faces.changed.connect(update)
		face.tree_exiting.connect(func() -> void: faces.changed.disconnect(update))
		b.mouse_entered.connect(func() -> void: preview(c))
		b.mouse_exited.connect(func() -> void: preview({}))
		if can:
			b.pressed.connect(func() -> void:
				if not stays:
					_close_tray()
				card_picked.emit(c.id))
		grid.add_child(b)
	_tray.add_child(column)
	_tray.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_tray.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tray.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(_tray)


## Out of the way, until there is another question.
func _hide_tray() -> void:
	var shown := _tray_shows
	_close_tray()
	_tray_shows = shown


func _close_tray() -> void:
	if _tray:
		_tray.queue_free()
		_tray = null
	_tray_shows = []


# ---- Options ----

var game_settings := {}


func _open_options() -> void:
	close_menu()
	_log_box.hide()
	_menu = _panel()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.add_child(Style.label("Ask me", 14, Style.MINT))
	var stops := OptionButton.new()
	var kinds := ["useful", "possible", "always"]
	for text: String in ["at useful moments", "whenever I can do something", "at every step"]:
		stops.add_item(text)
	stops.selected = kinds.find(game_settings.stops)
	stops.item_selected.connect(func(i: int) -> void: _set_option("stops", kinds[i]))
	column.add_child(stops)
	var pay := CheckBox.new()
	pay.text = "Pay mana for me"
	pay.button_pressed = game_settings.auto_pay
	pay.toggled.connect(func(on: bool) -> void: _set_option("auto_pay", on))
	column.add_child(pay)
	# Slow to quick. Even the quickest leaves a moment for each thing that happens.
	_add_slider(column, "Pace", 1.45, 1.5 - game_settings.delay, func(v: float) -> void: _set_option("delay", 1.5 - v))
	_add_slider(column, "Sounds of the game", 1.0, game_settings.sound, func(v: float) -> void: _set_option("sound", v))
	_add_slider(column, "Sounds of the room", 1.0, game_settings.room, func(v: float) -> void: _set_option("room", v))
	for one: Array in [["facing", "Everyone's cards face me"], ["effects", "Blows, sparks and a shaking view"], ["fine", "Fine graphics, for a strong computer"], ["calm", "At most 60 pictures a second"], ["full", "Full screen"]]:
		var box := CheckBox.new()
		box.text = one[1]
		box.button_pressed = game_settings[one[0]]
		box.toggled.connect(func(on: bool) -> void: _set_option(one[0], on))
		column.add_child(box)
	column.add_child(Style.label("Right mouse button: turn the view. Wheel: closer.\nMiddle button or W A S D: move.\n1: my seat, 2: from above, 3 to 5: the others.\nSpace: the main button.", 13, Style.CREAM))
	column.add_child(Style.button("Save a record of this game", func() -> void: save_wanted.emit()))
	if not _over:
		column.add_child(_careful_button("Give up this game", "Really give up?", func() -> void:
			close_menu()
			concede_wanted.emit()))
	column.add_child(_careful_button("Leave the game", "Leave and lose it?", func() -> void: leave_wanted.emit()))
	_menu.add_child(column)
	_root.add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	_menu.position.y = 60


## A button for what cannot be undone: it asks once more.
func _careful_button(text: String, sure: String, pressed: Callable) -> Button:
	var out := Style.button(text, func() -> void: pass)
	out.pressed.connect(func() -> void:
		if out.text == sure or _over:
			pressed.call()
		else:
			out.text = sure)
	out.mouse_exited.connect(func() -> void: out.text = text)
	return out


func _add_slider(column: Control, title: String, most: float, value: float, changed: Callable) -> void:
	column.add_child(Style.label(title, 14, Style.MINT))
	var slider := HSlider.new()
	slider.max_value = most
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size.x = 220
	slider.value_changed.connect(changed)
	column.add_child(slider)


func _set_option(key: String, value: Variant) -> void:
	game_settings[key] = value
	settings_changed.emit()


## Big words over the table that fade by themselves.
func announce(text: String) -> void:
	var words := Style.label(text, 54, Style.GOLD, true)
	words.add_theme_constant_override("outline_size", 14)
	words.add_theme_color_override("font_outline_color", Color(Style.NIGHT, 0.85))
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(words)
	words.reset_size()
	words.pivot_offset = words.size / 2
	words.position = Vector2((_root.size.x - words.size.x) / 2, _root.size.y * 0.3)
	words.modulate.a = 0
	words.scale = Vector2.ONE * 0.85
	var move := create_tween().set_parallel()
	move.tween_property(words, "modulate:a", 1.0, 0.18)
	move.tween_property(words, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move.tween_property(words, "modulate:a", 0.0, 0.4).set_delay(0.95)
	move.chain().tween_callback(words.queue_free)


## A short message in the middle of the screen.
func say(text: String) -> void:
	var note := Style.label(text, 18, Style.GOLD)
	note.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_root.add_child(note)
	get_tree().create_timer(3).timeout.connect(note.queue_free)
