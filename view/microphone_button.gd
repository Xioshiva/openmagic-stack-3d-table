class_name MicrophoneButton
extends Button
## Turns the microphone on and off. While it is on, the others see the mouth of the player's character move.

const ABOUT := "Your character moves its mouth when you speak. Nobody hears you: only how loud you are leaves this computer"

var _microphone: Microphone


func _init(microphone: Microphone) -> void:
	_microphone = microphone
	focus_mode = Control.FOCUS_NONE
	tooltip_text = ABOUT
	pressed.connect(func() -> void:
		if microphone.is_on:
			microphone.turn_off()
		else:
			microphone.turn_on()
		_show())


func _ready() -> void:
	_microphone.turned.connect(func(_on: bool) -> void: _show())
	_show()


func _show() -> void:
	text = "Microphone is on" if _microphone.is_on else "Microphone is off"
	if _microphone.problem:
		text = "No microphone"
		tooltip_text = _microphone.problem
	Style.mark(self, Style.MINT, _microphone.is_on)
