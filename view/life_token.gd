class_name LifeToken
extends Node3D
## A round token on the table with a player's life.

var color := Color.WHITE

@onready var _words: Label3D = $Words


func _ready() -> void:
	var paint: StandardMaterial3D = $Edge.material_override.duplicate()
	paint.albedo_color = color
	$Edge.material_override = paint
	_words.modulate = color.lightened(0.6)
	_words.font = Style.numbers()


func write(text: String) -> void:
	if text == _words.text:
		return
	var first := _words.text == ""
	_words.text = text
	if not first:
		_words.scale = Vector3.ONE * 1.7
		create_tween().tween_property(_words, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
