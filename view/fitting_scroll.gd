class_name FittingScroll
extends ScrollContainer
## As high as what is in it. Scrolls only when the panel around it would be higher than the screen.

## What the panel leaves free above and below it, together.
@export var away := 60.0


static func around(what: Control) -> FittingScroll:
	var out := FittingScroll.new()
	out.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	out.follow_focus = true
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.add_child(what)
	return out


func _ready() -> void:
	(get_child(0) as Control).minimum_size_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var panel := get_parent() as Control
	while panel.get_parent() is Container:
		panel = panel.get_parent()
	var others := panel.get_combined_minimum_size().y - get_combined_minimum_size().y
	var room := get_viewport_rect().size.y - away - others
	custom_minimum_size.y = clampf((get_child(0) as Control).get_combined_minimum_size().y, 0.0, maxf(room, 80.0))
