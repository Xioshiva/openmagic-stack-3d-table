class_name AttackWords
extends Node3D
## Writes above everybody who is attacked how much is coming: the damage, and what becomes of their life, or how many attack.
## While the player still makes up their mind, the words are gold.

const PLANNED := Color("ffe2a0")
const COMING := Color("ffb49c")
## Above the life total, so that both can be read.
const UP := 0.2
## From above they would lie on it, so there they stand below it on the screen, or above it in the lower half, where the name
## is below. This is how many metres they are away.
const BELOW := 0.15
## What the list of the steps covers at the left of the screen, and how near to another edge the words may come, in pixels.
const LIST := 142.0
const EDGE := 10.0

## How far from a life total they begin, where they stand beside it, in metres.
const ASIDE := 0.085

## What one's own hand covers at the lower edge of the screen, in pixels.
var hand_shows := 0.0

var _labels := {}  # target: [Label3D, where it stands]


## `words` are from Wording.over_players, `place_of` gives a function that finds a target.
func show_for(words: Dictionary, planned: bool, place_of: Callable) -> void:
	for target: Dictionary in _labels.keys():
		if not words.has(target):
			_labels[target][0].queue_free()
			_labels.erase(target)
	for target: Dictionary in words:
		if not _labels.has(target):
			_labels[target] = [_new_label(), Callable()]
			add_child(_labels[target][0])
		_labels[target][1] = place_of.call(target)
		var label: Label3D = _labels[target][0]
		label.text = words[target]
		label.modulate = PLANNED if planned else COMING
	_process(0)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	for one: Array in _labels.values():
		var life: Vector3 = one[1].call()
		one[0].position = place(camera, life, size_of(one[0]), hand_shows) if camera else life + Vector3(0, UP, 0)


## Where words of this size about this life total go. There may be no room for them between it and one's own hand, and then
## they stand at its right.
static func place(camera: Camera3D, life: Vector3, size: Vector2, covered := 0.0) -> Vector3:
	var at := beside(camera, life)
	var low := at - camera.global_basis.y * size.y / 2
	if covered and not camera.is_position_behind(low) and camera.unproject_position(low).y > camera.get_viewport().get_visible_rect().size.y - covered:
		at = life + camera.global_basis.x * (ASIDE + size.x / 2)
	return in_sight(camera, at, size)


## Where the words about this life total go.
static func beside(camera: Camera3D, life: Vector3) -> Vector3:
	var side := 1.0 if (life - camera.global_position).dot(camera.global_basis.y) < 0 else -1.0
	return life + Vector3(0, UP, 0).lerp(camera.global_basis.y * side * BELOW, smoothstep(0.8, 0.95, camera.global_basis.z.y))


## How large these words are, in metres.
static func size_of(label: Label3D) -> Vector2:
	return (label.font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size) + Vector2.ONE * label.outline_size) * label.pixel_size


## Moves words of this size so far that they lie neither under the list of the steps nor over the edge of the screen. Where
## we don't look, they stay where they are.
static func in_sight(camera: Camera3D, at: Vector3, size: Vector2) -> Vector3:
	var screen := camera.get_viewport().get_visible_rect().size
	if camera.is_position_behind(at) or not Rect2(Vector2.ZERO, screen).has_point(camera.unproject_position(at)):
		return at
	var now := camera.unproject_position(at)
	var metre := camera.unproject_position(at + camera.global_basis.x).x - now.x
	var half := size * metre / 2
	var goal := now.clamp(Vector2(LIST, EDGE) + half, (screen - Vector2.ONE * EDGE - half).max(Vector2(LIST, EDGE) + half))
	var by := (goal - now) / metre
	return at + camera.global_basis.x * by.x - camera.global_basis.y * by.y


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
