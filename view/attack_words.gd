class_name AttackWords
extends Node3D
## Writes above everybody who is attacked how much is coming: the damage, and how many attack. While the player still
## makes up their mind, the words are gold.

const PLANNED := Color("ffe2a0")
const COMING := Color("ffb49c")
## Above the life total, so that both can be read.
const UP := 0.2

var _labels := {}  # target: [Label3D, where it stands]


## `sums` are from Wording.attacks, `place_of` gives a function that finds a target.
func show_for(sums: Dictionary, planned: bool, place_of: Callable) -> void:
	for target: Dictionary in _labels.keys():
		if not sums.has(target):
			_labels[target][0].queue_free()
			_labels.erase(target)
	for target: Dictionary in sums:
		if not _labels.has(target):
			_labels[target] = [_new_label(), Callable()]
			add_child(_labels[target][0])
		_labels[target][1] = place_of.call(target)
		var label: Label3D = _labels[target][0]
		label.text = Wording.coming(sums[target])
		label.modulate = PLANNED if planned else COMING
	_process(0)


func _process(_delta: float) -> void:
	for one: Array in _labels.values():
		one[0].position = one[1].call() + Vector3(0, UP, 0)


static func _new_label() -> Label3D:
	var label := Label3D.new()
	label.font = Style.numbers()
	label.font_size = 72
	label.pixel_size = 0.00068
	label.line_spacing = -14
	label.outline_size = 30
	label.outline_modulate = Color("2a0d0a")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 5
	label.outline_render_priority = 4
	label.shaded = false
	return label
