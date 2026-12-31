class_name GameMenu
extends PanelContainer
## What the player can set and do besides playing.

signal settings_changed
signal save_wanted
signal concede_wanted
signal leave_wanted


## `over` when there is nothing left to give up.
func open(settings: Dictionary, over: bool) -> void:
	var list := OptionList.new(settings)
	list.changed.connect(settings_changed.emit)
	%Options.add_child(list)
	(%Save as Button).pressed.connect(save_wanted.emit)
	(%Leave as Button).pressed.connect(leave_wanted.emit)
	(%GiveUp as Button).visible = not over
	Style.ask_again(%GiveUp, "Really give up?", concede_wanted.emit)
