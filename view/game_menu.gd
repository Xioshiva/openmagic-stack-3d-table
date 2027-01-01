class_name GameMenu
extends Control
## The options, over the whole screen: first the way to each page, then the pages. While a game runs, saving it, giving
## up and leaving are here too.

signal settings_changed
signal save_wanted
signal concede_wanted
signal leave_wanted
## Back to what is behind it.
signal close_wanted

const PAGES := {"gameplay": "Gameplay", "graphics": "Graphics", "audio": "Audio"}
## CameraRig keeps still while something of this group is there.
const GROUP := &"covers_table"

## {name: OptionList}
var pages := {}
## The page that is open, or "" for the first one.
var page := ""


func _ready() -> void:
	add_to_group(GROUP)


## `over` when there is nothing left to give up. `answers` are those to triggered abilities. Without a game there is also nothing to save or leave.
func open(settings: Dictionary, over: bool, playing := true, answers: Answers = null) -> void:
	for name: String in PAGES:
		var list := OptionList.new(settings, name, answers)
		list.changed.connect(settings_changed.emit)
		%Lists.add_child(list)
		pages[name] = list
		(get_node("%" + PAGES[name]) as Button).pressed.connect(turn_to.bind(name))
	%OfGame.visible = playing
	(%Save as Button).pressed.connect(save_wanted.emit)
	(%Leave as Button).pressed.connect(leave_wanted.emit)
	(%GiveUp as Button).visible = not over
	(%Back as Button).pressed.connect(back)
	for one: Array in [[%Save, "save"], [%Leave, "leave"], [%GiveUp, "give_up"], [%Back, "back"]]:
		Style.sign(one[0], one[1])
	Style.ask_again(%GiveUp, "Really give up?", concede_wanted.emit)
	Style.let_focus(self)
	turn_to("")


func turn_to(name: String) -> void:
	var from := page
	page = name
	(%Title as Label).text = PAGES.get(name, "Options")
	%Ways.visible = name == ""
	%Scroll.visible = name != ""
	for other: String in pages:
		pages[other].visible = other == name
	(%Scroll as ScrollContainer).scroll_vertical = 0
	# Where the keyboard and a gamepad go on. The mark shows once they are used.
	var first: Control = get_node("%" + PAGES.get(from, "Gameplay")) if name == "" else pages[name].find_next_valid_focus()
	first.grab_focus(true)
	if from != name:
		_fade_in(%Ways if name == "" else %Scroll)


static func _fade_in(what: Control) -> void:
	what.modulate.a = 0
	what.create_tween().tween_property(what, "modulate:a", 1.0, 0.16)


## One page back, and from the first one to what is behind.
func back() -> void:
	if page:
		turn_to("")
	else:
		close_wanted.emit()


## With full control the game asks at every step, whatever is chosen here.
func always_asks(on: bool) -> void:
	var stops: OptionButton = pages.gameplay.stops
	stops.disabled = on
	stops.tooltip_text = "Full control is on, so the game asks you at every step" if on else ""


## No key means the table while this is before it.
func _shortcut_input(event: InputEvent) -> void:
	if event.is_action("full_screen"):
		return
	if event.is_action_pressed("table_back"):
		back()
	get_viewport().set_input_as_handled()
