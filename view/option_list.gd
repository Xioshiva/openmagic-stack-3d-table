class_name OptionList
extends VBoxContainer
## One page of what the player can set, for the start screen and for the game: "gameplay", "graphics" or "audio".

signal changed

const PARTS := {"size": "Picture size", "smooth": "Smooth edges", "fur": "Fur", "shadows": "Shadows", "light": "Light", "scenery": "Scenery", "keywords": "Keywords on cards", "limit": "Pictures a second"}
const SOUNDS := {"master": "Master", "music": "Music", "sound": "Effects", "room": "Ambience"}
## What the keys do while playing: actions of the Input Map, or words, and what for. An empty one begins the second column.
const KEYS: Array = [
	[["table_main"], "The main button"],
	[["pass_on"], "Pass until there is something to answer"],
	[["pass_turn"], "Pass the whole turn"],
	[["undo"], "Take back"],
	[["Ctrl"], "Full control for this step"],
	[["Shift + Ctrl", "full_control"], "Full control until you switch it off"],
	[["quick_tap", "quick_tap"], "Tap everything for mana"],
	[["Hold", "quick_tap"], "Tap one card for mana with a click"],
	[["emotes"], "Show the others what you feel"],
	[],
	[["table_back"], "Close, or open the options"],
	[["Arrows", "table_use"], "Choose a card or a button, and use it"],
	[["view_home", "view_above", "view_essential"], "Your seat, from above, essential"],
	[["cards_of_1", "cards_of_2", "cards_of_3", "cards_of_4", "cards_of_5"], "The cards of the others up close"],
	[["W", "A", "S", "D"], "Move the view"],
	[["Q", "E"], "Turn the view while you hold them"],
	[["show_phases"], "Show phases"],
	[["cards_large"], "The cards of the player under the mouse up close"],
	[["journal"], "Journal"],
	[["full_screen"], "Full screen"],
]
const WORDS := 21
const WIDE := {"gameplay": 1120.0, "graphics": 820.0, "audio": 1040.0}

var values: Dictionary
## When the game asks.
var stops: OptionButton
## The view in which a game begins.
var opens_with: OptionButton
## How large the cards in the player's hand are.
var hand: HSlider
## The level of the graphics, and the parts it is made of: {part: OptionButton}, see Quality.STEPS.
var level: OptionButton
var parts := {}


func _init(of: Dictionary, page: String, answers: Answers = null) -> void:
	values = of
	custom_minimum_size.x = WIDE[page]
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	match page:
		"gameplay":
			_gameplay(answers)
		"graphics":
			_graphics()
		"audio":
			_audio()


# ---- Gameplay ----

func _gameplay(answers: Answers) -> void:
	add_theme_constant_override("separation", 22)
	var boxes := GridContainer.new()
	boxes.columns = 3
	boxes.add_theme_constant_override("v_separation", 10)
	add_child(boxes)
	for one: Array in [
			["auto_pay", "Auto tap", "Pays mana for you. Without it you choose what to tap for every cost"],
			["end_turn", "Wait before my turn ends", "Your turn ends when you press End turn. Without it, it ends by itself when there is nothing left that you could use"],
			["explain", "Explain words on cards", "What flying, trample and the other short words mean, under the large picture of a card"],
			["phases", "Show phases", "The steps of the turn at the left, with their stops"],
			["toward_me", "Everyone's cards face me", "Cards of the others are turned to you, and not to their owner"],
			["order_triggers", "Auto order triggered abilities", "Your triggers go on the stack by themselves, and what triggered first happens first. Without it you choose the order"]]:
		var b := _box(one[0], one[1], one[2])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boxes.add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 46)
	add_child(row)
	var kinds := ["useful", "possible", "always"]
	stops = _choice(row, "Ask me", 90, ["at useful moments", "whenever I can do something", "at every step"], func(i: int) -> void: _set_to("stops", kinds[i]))
	stops.selected = kinds.find(values.stops)
	var views := [CameraRig.ESSENTIAL, CameraRig.ABOVE, CameraRig.HOME]
	opens_with = _choice(row, "Begin with", 110, ["the essential view", "the view from above", "the view from my seat"], func(i: int) -> void: _set_to("begins_with", views[i]))
	opens_with.selected = views.find(values.get("begins_with", CameraRig.ESSENTIAL))
	# Slow to quick. Even the quickest leaves a moment for each thing that happens.
	_slider(row, "Pace", 60, 1.45, 1.5 - values.delay, func(v: float) -> void: _set_to("delay", 1.5 - v))
	var large := HBoxContainer.new()
	large.add_theme_constant_override("separation", 22)
	add_child(large)
	var percent := Style.label("", WORDS)
	hand = _slider(large, "Size of my hand", 180, HandView.LARGEST, 1.0, func(v: float) -> void:
		percent.text = "%d %%" % roundi(v * 100)
		_set_to("hand", v))
	hand.min_value = HandView.LEAST
	hand.set_value_no_signal(values.get("hand", 1.0))
	percent.text = "%d %%" % roundi(hand.value * 100)
	percent.custom_minimum_size.x = 80
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	large.add_child(percent)
	if answers and answers.all:
		_answers(answers)
	var line := TextureRect.new()
	line.texture = Style.drawing("line")
	line.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	add_child(line)
	_keys()


## What the player always answers in this game, and the way back.
func _answers(answers: Answers) -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	add_child(list)
	list.add_child(Style.label("Your answers in this game", WORDS, Style.GOLD))
	for key: String in answers.all:
		var one: Dictionary = answers.all[key].merged({"key": key})
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 22)
		list.add_child(row)
		var ways: Array = one.ways + [""]
		var choice := _choice(row, "%s: %s" % [one.name, one.text] if one.text else one.name, 760, ways.map(func(way: String) -> String: return Answers.WORDS.get(way, "Ask me")),
			func(i: int) -> void: answers.give(one, ways[i]))
		choice.select(ways.find(one.answer))
		var words: Label = row.get_child(0)
		words.tooltip_text = words.text
		words.mouse_filter = Control.MOUSE_FILTER_PASS
		words.clip_text = true
		words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _keys() -> void:
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 40)
	add_child(sides)
	var column: GridContainer
	for one: Array in [[]] + KEYS:
		if one.is_empty():
			column = GridContainer.new()
			column.columns = 2
			column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			column.add_theme_constant_override("h_separation", 14)
			column.add_theme_constant_override("v_separation", 10)
			sides.add_child(column)
			continue
		var cap := PanelContainer.new()
		cap.theme_type_variation = &"KeyCap"
		cap.custom_minimum_size = Vector2(196, 34)
		var names := Style.label(", ".join(one[0].map(name_of)), 17, Style.GOLD)
		names.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		names.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_child(names)
		column.add_child(cap)
		column.add_child(Style.label(one[1], 17))


## What is written on the key of this action, on the player's own keyboard. Other words stay as they are.
static func name_of(action: String) -> String:
	if action.length() == 1:
		return _on_keyboard(OS.find_keycode_from_string(action))
	if not InputMap.has_action(action):
		return action
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return ("Shift + " if event.shift_pressed else "") + _on_keyboard(event.physical_keycode)
	return ""


static func _on_keyboard(place: Key) -> String:
	var key := DisplayServer.keyboard_get_label_from_physical(place) if DisplayServer.get_name() != "headless" else place
	return OS.get_keycode_string(key if key != KEY_NONE else place)


# ---- Graphics ----

func _graphics() -> void:
	add_theme_constant_override("separation", 12)
	level = _line("Quality level", ["Low, for a weak computer", "Medium", "High", "My own"], func(i: int) -> void:
		if i < Quality.LEVELS.size():
			_set_to("quality", Quality.LEVELS[i])
		else:
			_own(Quality.steps(values.quality, values.graphics)))
	for part: String in PARTS:
		parts[part] = _line(PARTS[part], Quality.STEPS[part], func(i: int) -> void:
			var steps := Quality.steps(values.quality, values.graphics).duplicate()
			steps[part] = i
			_own(steps))
	var boxes := GridContainer.new()
	boxes.columns = 2
	boxes.add_theme_constant_override("h_separation", 34)
	boxes.add_theme_constant_override("v_separation", 12)
	add_child(boxes)
	for box: CheckBox in [
		_box("full", "Full screen (F11)"),
		_box("calm", "Calm surroundings while I decide", "Everything around the table then moves slower and shines less while you decide or fight, so that the cards stand out"),
		_box("effects", "Blows, sparks and a shaking view"),
		_box("reactions", "Characters react to the game", "They cheer, start back or strike the table. In the views from above, a small face shows beside a name at the strongest moments."),
		_box("large_spells", "Waves of large spells", "A circle opens under a large spell while it waits, and a wave runs over the table when it happens. Needs \"Blows, sparks and a shaking view\"."),
		_box("entrances", "Entrance of commanders", "Needs \"Blows, sparks and a shaking view\"."),
		_box("lands_grow", "The island grows with the lands", "Beside every player stands a tree, a volcano, wheat and so on for each of their lands"),
	]:
		boxes.add_child(box)
	changed.connect(_show_graphics)
	_show_graphics()


func _own(steps: Dictionary) -> void:
	values.graphics = steps.duplicate()
	_set_to("quality", Quality.OWN)


func _show_graphics() -> void:
	var at := Quality.LEVELS.find(values.quality)
	level.select(at if at >= 0 else Quality.LEVELS.size())
	var steps := Quality.steps(values.quality, values.graphics)
	for part: String in parts:
		(parts[part] as OptionButton).select(steps[part])


# ---- Audio ----

func _audio() -> void:
	add_theme_constant_override("separation", 40)
	for key: String in SOUNDS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 22)
		add_child(row)
		var percent := Style.label("", WORDS)
		var slider := _slider(row, SOUNDS[key], 130, 1.0, values[key], func(v: float) -> void:
			percent.text = "%d %%" % roundi(v * 100)
			_set_to(key, v))
		percent.text = "%d %%" % roundi(slider.value * 100)
		percent.custom_minimum_size.x = 80
		percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(percent)
	var box := _box("background", "Play audio while you use another window")
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(box)
	var microphone := _box("microphone", "Microphone on from the start when I play with others", "Without it, the microphone is off in every game until you switch it on there. " + MicrophoneButton.ABOUT)
	microphone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(microphone)


# ---- What the pages are made of ----

func _line(title: String, kinds: Array, chosen: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	add_child(row)
	return _choice(row, title, 330, kinds, chosen)


func _choice(row: HBoxContainer, title: String, room: float, kinds: Array, chosen: Callable) -> OptionButton:
	row.add_child(_title(title, room))
	var out := OptionButton.new()
	out.focus_mode = Control.FOCUS_NONE
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.alignment = HORIZONTAL_ALIGNMENT_CENTER
	out.add_theme_font_size_override("font_size", WORDS - 2)
	for text: String in kinds:
		out.add_item(text)
	out.item_selected.connect(chosen)
	row.add_child(out)
	return out


func _title(text: String, room: float) -> Label:
	var out := Style.label(text, WORDS)
	out.custom_minimum_size.x = room
	return out


func _box(key: String, text: String, about := "") -> CheckBox:
	var out := CheckBox.new()
	out.text = text
	out.tooltip_text = about
	out.focus_mode = Control.FOCUS_NONE
	out.button_pressed = values[key]
	out.add_theme_font_size_override("font_size", WORDS)
	out.add_theme_constant_override("h_separation", 14)
	out.add_theme_constant_override("icon_max_width", 34)
	for state: String in ["checked", "unchecked"]:
		out.add_theme_icon_override(state, Style.drawing("box_on" if state == "checked" else "box", {}, 34))
	out.toggled.connect(func(on: bool) -> void: _set_to(key, on))
	return out


func _slider(row: HBoxContainer, title: String, room: float, most: float, value: float, moved: Callable) -> HSlider:
	row.add_child(_title(title, room))
	var out := HSlider.new()
	out.focus_mode = Control.FOCUS_NONE
	out.max_value = most
	out.step = 0.05
	out.value = value
	out.custom_minimum_size = Vector2(170, 44)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for state: String in ["grabber", "grabber_disabled", "grabber_highlight"]:
		out.add_theme_icon_override(state, Style.drawing("gem_over" if state == "grabber_highlight" else "gem"))
	out.value_changed.connect(moved)
	row.add_child(out)
	return out


func _set_to(key: String, value: Variant) -> void:
	values[key] = value
	changed.emit()
