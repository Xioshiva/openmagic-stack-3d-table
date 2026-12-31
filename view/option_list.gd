class_name OptionList
extends VBoxContainer
## What the player can set, for the start screen and for the game.

signal changed

var values: Dictionary
## When the game asks.
var stops := OptionButton.new()
## The level of the graphics, and the parts it is made of: {part: OptionButton}, see Quality.STEPS.
var level: OptionButton
var parts := {}
const PARTS := {"size": "Picture size", "smooth": "Smooth edges", "fur": "Fur", "shadows": "Shadows", "light": "Light", "scenery": "Scenery", "limit": "Pictures a second"}


func _init(of: Dictionary) -> void:
	values = of
	add_theme_constant_override("separation", 7)
	add_child(Style.label("Ask me", 14, Style.MINT))
	stops.focus_mode = Control.FOCUS_NONE
	var kinds := ["useful", "possible", "always"]
	for text: String in ["at useful moments", "whenever I can do something", "at every step"]:
		stops.add_item(text)
	stops.selected = kinds.find(values.stops)
	stops.item_selected.connect(func(i: int) -> void: _set_to("stops", kinds[i]))
	add_child(stops)
	_box("auto_pay", "Pay mana for me")
	_box("face_me", "Everyone's cards face me")
	# Slow to quick. Even the quickest leaves a moment for each thing that happens.
	_slider("Pace", 1.45, 1.5 - values.delay, func(v: float) -> void: _set_to("delay", 1.5 - v))
	for one: Array in [["sound", "Sounds of the game"], ["room", "Sounds of the room"], ["music", "Music"]]:
		_slider(one[1], 1.0, values[one[0]], func(v: float) -> void: _set_to(one[0], v))
	_box("effects", "Blows, sparks and a shaking view")
	_box("full", "Full screen (F11)")
	_quality()


func _quality() -> void:
	level = _choice("Graphics", ["Low, for a weak computer", "Medium", "High", "My own"], func(i: int) -> void:
		if i < Quality.LEVELS.size():
			_set_to("quality", Quality.LEVELS[i])
		else:
			_own(Quality.steps(values.quality, values.graphics)))
	for part: String in PARTS:
		parts[part] = _choice("   " + PARTS[part], Quality.STEPS[part], func(i: int) -> void:
			var steps := Quality.steps(values.quality, values.graphics).duplicate()
			steps[part] = i
			_own(steps))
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


func _choice(title: String, kinds: Array, chosen: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	var words := Style.label(title, 14)
	words.custom_minimum_size.x = 140
	row.add_child(words)
	var out := OptionButton.new()
	out.focus_mode = Control.FOCUS_NONE
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for text: String in kinds:
		out.add_item(text)
	out.item_selected.connect(chosen)
	row.add_child(out)
	add_child(row)
	return out


func _box(key: String, text: String) -> void:
	var out := CheckBox.new()
	out.text = text
	out.focus_mode = Control.FOCUS_NONE
	out.button_pressed = values[key]
	out.toggled.connect(func(on: bool) -> void: _set_to(key, on))
	add_child(out)


func _slider(title: String, most: float, value: float, moved: Callable) -> void:
	var row := HBoxContainer.new()
	var words := Style.label(title, 14)
	words.custom_minimum_size.x = 140
	row.add_child(words)
	var slider := HSlider.new()
	slider.focus_mode = Control.FOCUS_NONE
	slider.max_value = most
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size.x = 170
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(moved)
	row.add_child(slider)
	add_child(row)


func _set_to(key: String, value: Variant) -> void:
	values[key] = value
	changed.emit()
