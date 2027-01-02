class_name NameTags
extends Control
## The names of those who sit at the table, over their heads, while friends gather there.

const LETTERS := 17

var _people: Array[TableCharacter] = []


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


## `names` in the order of `people`. Without names, nothing is shown.
func show_names(people: Array[TableCharacter], names: Array[String]) -> void:
	for old in get_children():
		old.free()
	_people.assign(people.slice(0, names.size()))
	for named in names:
		add_child(Style.plate(named.left(24), LETTERS))


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	for i in _people.size():
		var tag: Control = get_child(i)
		var who := _people[i]
		tag.visible = camera != null and is_instance_valid(who) and who.visible and not camera.is_position_behind(who.top())
		if tag.visible:
			var at := camera.unproject_position(who.top())
			tag.position = (at - Vector2(tag.size.x / 2, tag.size.y)).round()
