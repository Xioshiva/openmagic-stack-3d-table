class_name Herald
extends VBoxContainer
## The name of a commander that comes to the table, in gold, with a line below it that says whose it is. It stands where it
## covers the least, and is gone after a moment. See Entrance.

## How long it is there, in seconds.
const STAYS := 2.1

var _name: Label


func _init(title: String, line: String, color: Color) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", -2)
	_name = Style.label(title, 38, Style.GOLD, true)
	Polish.gild(_name)
	var below := Style.label(line, 17, color.lerp(Style.CREAM, 0.45))
	for words: Label in [_name, below]:
		words.mouse_filter = MOUSE_FILTER_IGNORE
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_theme_constant_override("outline_size", 12 if words == _name else 8)
		words.add_theme_color_override("font_outline_color", Color(Style.NIGHT, 0.9))
		add_child(words)
	modulate.a = 0


func _ready() -> void:
	reset_size()
	pivot_offset = size / 2
	var move := create_tween().set_parallel()
	move.tween_property(self, "modulate:a", 1.0, 0.22)
	move.tween_property(self, "scale", Vector2.ONE, 0.5).from(Vector2.ONE * 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move.tween_property(self, "modulate:a", 0.0, 0.45).set_delay(STAYS - 0.45)
	move.chain().tween_callback(queue_free)
