class_name CameraRig
extends Node3D
## A camera to move around the table with, as in Tabletop Simulator: hold the right button to turn,
## the middle one to move, the wheel to go closer. W A S D also move, X and C turn.

const FOV := 42.0
## The usual shape of a window.
const WIDE := 16.0 / 9
## How far the view moves aside so that the question in the corner does not lie on our own cards.
const ASIDE := 0.16

## The mouse is free for the camera only while this is on.
var active := true
## What it looks at. Large tables need more distance.
var shape := TableShape.of(4)

var _target := Vector3(0, Look.TABLE_HEIGHT, 0)
var _turn := 0.0
var _height := 0.8
var _distance := 2.0
var _fov := FOV
var _at_home := false
var _shaken := 0.0
var _time := 0.0
# Where the camera glides to.
var _to := {"target": _target, "turn": 0.0, "height": 0.8, "distance": 2.0, "fov": FOV}

@onready var camera: Camera3D = $Camera


## Goes to a view: around `target`, turned by `turn`, looking down by `height` (both in radians).
func go(target: Vector3, turn: float, height: float, distance: float, at_once := false, fov := FOV) -> void:
	_at_home = false
	# The short way around.
	turn = _turn + wrapf(turn - _turn, -PI, PI)
	_to = {"target": target, "turn": turn, "height": height, "distance": distance, "fov": fov}
	if at_once:
		_fov = fov
		_target = target
		_turn = turn
		_height = height
		_distance = distance
		_place()


## The usual view, from one's own seat.
func go_home(at_once := false) -> void:
	var there := home()
	go(there.target, there.turn, there.height, there.distance, at_once, there.fov)
	_at_home = true


func home() -> Dictionary:
	return {"target": Vector3(_aside(), Look.TABLE_HEIGHT + 0.1, shape.ahead), "turn": 0.0, "height": 0.65, "distance": shape.distance, "fov": FOV}


func _shape() -> float:
	return get_viewport().get_visible_rect().size.aspect() if is_inside_tree() else WIDE


## Wide windows have room for the question beside the table, high ones below it.
func _aside() -> float:
	return ASIDE * smoothstep(1.3, 1.5, _shape()) * (1 - smoothstep(WIDE, 2.1, _shape()))


## Straight from above.
func go_above() -> void:
	go(Vector3(0, Look.TABLE_HEIGHT, shape.ahead + 0.06), 0, 1.52, 2.35, false, shape.above)


## Closer to whoever sits on this chair.
func go_to_seat(chair: Transform3D) -> void:
	go(chair.origin + chair.basis.z * 0.525 + Vector3(0, 0.78, 0), chair.basis.get_euler().y, 0.24, 1.75)


## Shakes the view for a moment, from 0 to 1.
func shake(how: float) -> void:
	_shaken = minf(1, _shaken + how)


func _unhandled_input(event: InputEvent) -> void:
	if not active or _is_covered():
		return
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_to.turn -= event.relative.x * 0.006
			_to.height = clampf(_to.height + event.relative.y * 0.005, 0.06, 1.53)
		elif event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			_move(Vector2(-event.relative.x, -event.relative.y) * 0.0011 * _distance)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_to.distance = maxf(_to.distance * 0.9, 0.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_to.distance = minf(_to.distance * 1.1, 4.6)


func _move(by: Vector2) -> void:
	_at_home = false
	var around := Basis(Vector3.UP, _turn)
	_to.target += around * Vector3(by.x, 0, by.y)
	_to.target.x = clampf(_to.target.x, -1.4, 1.4)
	_to.target.z = clampf(_to.target.z, -1.4, 1.4)


func _process(delta: float) -> void:
	if active and not _is_covered() and not get_viewport().gui_get_focus_owner() is LineEdit and not get_viewport().gui_get_focus_owner() is TextEdit:
		var by := Vector2(_held(KEY_D) - _held(KEY_A), _held(KEY_S) - _held(KEY_W))
		if by:
			_move(by * delta * _distance * 0.6)
		_to.turn += (_held(KEY_C) - _held(KEY_X)) * delta * 1.6
	if _at_home:
		_to.target.x = _aside()
	var weight := 1 - exp(-7 * delta)
	_target = _target.lerp(_to.target, weight)
	_turn = lerpf(_turn, _to.turn, weight)
	_height = lerpf(_height, _to.height, weight)
	_distance = lerpf(_distance, _to.distance, weight)
	_fov = lerpf(_fov, _to.fov, weight)
	_shaken = move_toward(_shaken, 0, delta * 1.7)
	_time += delta
	_place()


func _is_covered() -> bool:
	return get_tree().get_node_count_in_group(GameMenu.GROUP) > 0


static func _held(key: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(key) else 0.0


func _place() -> void:
	camera.fov = rad_to_deg(2 * atan(tan(deg_to_rad(_fov) / 2) * maxf(1, shape.wide / _shape())))
	var around := Basis(Vector3.UP, _turn) * Basis(Vector3.RIGHT, -_height)
	var by := _shaken * _shaken
	var turned := around * Basis.from_euler(Vector3(sin(_time * 41), sin(_time * 53), sin(_time * 37)) * Vector3(0.006, 0.005, 0.01) * by)
	camera.transform = Transform3D(turned, _target + around * Vector3(0, 0, _distance))
