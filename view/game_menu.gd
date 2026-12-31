class_name GameMenu
extends PanelContainer
## What the player can set and do besides playing.

signal settings_changed
signal save_wanted
signal concede_wanted
signal leave_wanted


var _list: OptionList


## `over` when there is nothing left to give up.
func open(settings: Dictionary, over: bool) -> void:
	_list = OptionList.new(settings)
	_list.changed.connect(settings_changed.emit)
	%Options.add_child(_list)
	(%Save as Button).pressed.connect(save_wanted.emit)
	(%Leave as Button).pressed.connect(leave_wanted.emit)
	(%GiveUp as Button).visible = not over
	for one: Array in [[%Save, "save"], [%Leave, "leave"], [%GiveUp, "give_up"]]:
		Style.sign(one[0], one[1])
	Style.ask_again(%GiveUp, "Really give up?", concede_wanted.emit)


## With full control the game asks at every step, whatever is chosen here.
func always_asks(on: bool) -> void:
	_list.stops.disabled = on
	_list.stops.tooltip_text = "Full control is on, so the game asks you at every step" if on else ""
