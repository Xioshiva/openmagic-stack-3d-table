class_name CameraRig
extends Node3D
## A camera to move around the table with, as in Tabletop Simulator: hold the right button to turn,
## the middle one to move, the wheel to go closer. W A S D also move, Q and E turn.
## From above and in the essential view, the cards lie for us to read: there the camera looks down and does not turn, and stays
## over the table.

## Another view now: ABOVE, ESSENTIAL, HOME, the number of the seat that we look at, or "" after the player moved it by hand.
signal view_changed(view: String)
## Somebody wants to turn a view from above, which stays as it is.
signal not_turned

const ABOVE := "above"
## Also from above, at a table that gives everybody an equal part of the screen. See Quarters.
const ESSENTIAL := "essential"
const HOME := "seat"
const FOV := 42.0
## How fast the keys turn the view, in radians a second.
const TURNS := 1.6
## Looking straight down: how close one can go, as a part of the usual distance.
const CLOSEST := 0.3
## The usual shape of a window.
const WIDE := 16.0 / 9
## How far the view moves aside so that the question in the corner does not lie on our own cards.
const ASIDE := 0.16
## And how far down, so that one's own life total and lands stay above the hand.
const DOWN := 0.13

## The mouse is free for the camera only while this is on.
var active := true
## What it looks at. Large tables need more distance.
var shape := TableShape.of(4)
## How a game begins: ABOVE, ESSENTIAL or HOME.
var usual := ABOVE
var view := "":
	set(now):
		if view != now:
			view = now
			view_changed.emit(now)

var _target := Vector3(0, Look.TABLE_HEIGHT, 0)
var _turn := 0.0
var _height := 0.8
var _distance := 2.0
var _fov := FOV
## All of the table fits into a window of this shape, see TableShape.
var _wide := WIDE
var _at_home := false
var _refused := false
var _shaken := 0.0
var _time := 0.0
# Where the camera glides to.
var _to := {"target": _target, "turn": 0.0, "height": 0.8, "distance": 2.0, "fov": FOV, "wide": WIDE}

@onready var camera: Camera3D = $Camera


## Goes to a view: around `target`, turned by `turn`, looking down by `height` (both in radians). `named` is what it is
## called, if it is one of the known ones.
func go(target: Vector3, turn: float, height: float, distance: float, at_once := false, fov := FOV, named := "") -> void:
	_at_home = named == HOME
	view = named
	# The short way around.
	turn = _turn + wrapf(turn - _turn, -PI, PI)
	# The essential board is made for the screen.
	_to = {"target": target, "turn": turn, "height": height, "distance": distance, "fov": fov, "wide": 0.0 if named == ESSENTIAL else shape.wide}
	if at_once:
		_wide = _to.wide
		_fov = fov
		_target = target
		_turn = turn
		_height = height
		_distance = distance
		_place()


## To the view that a game begins with.
func go_usual(at_once := false) -> void:
	_go_to(usual_place(), at_once, usual)


## Where that is, in the words of `go`.
func usual_place() -> Dictionary:
	return _place_of(usual)


## From one's own seat.
func go_home(at_once := false) -> void:
	_go_to(home(), at_once, HOME)


func _go_to(there: Dictionary, at_once: bool, named: String) -> void:
	go(there.target, there.turn, there.height, there.distance, at_once, there.fov, named)


func home() -> Dictionary:
	return {"target": Vector3(_aside(), Look.TABLE_HEIGHT + 0.1, shape.ahead + DOWN), "turn": 0.0, "height": 0.65, "distance": shape.distance, "fov": FOV}


func _shape() -> float:
	return get_viewport().get_visible_rect().size.aspect() if is_inside_tree() else WIDE


## Wide windows have room for the question beside the table, high ones below it.
func _aside() -> float:
	return ASIDE * smoothstep(1.3, 1.5, _shape()) * (1 - smoothstep(WIDE, 2.1, _shape()))


## Straight from above.
func go_above(at_once := false) -> void:
	_go_to(above(), at_once, ABOVE)


func above() -> Dictionary:
	return {"target": Vector3(0, Look.TABLE_HEIGHT, shape.ahead + 0.06), "turn": 0.0, "height": PI / 2, "distance": 2.35, "fov": shape.above}


func go_essential(at_once := false) -> void:
	_go_to(essential(), at_once, ESSENTIAL)


func essential() -> Dictionary:
	var seen := Quarters.pose(get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1600, 900))
	return {"target": Vector3(0, Look.TABLE_HEIGHT, seen.ahead), "turn": 0.0, "height": PI / 2 - deg_to_rad(Quarters.LEAN), "distance": seen.distance, "fov": Quarters.FOV}


func _place_of(one: String) -> Dictionary:
	match one:
		HOME: return home()
		ESSENTIAL: return essential()
		_: return above()


## Whether this is one of the views down at the table, without anybody around it.
static func looks_down(one: String) -> bool:
	return one in [ABOVE, ESSENTIAL]


## Closer to whoever sits on this chair.
func go_to_seat(chair: Transform3D, seat: int) -> void:
	go(chair.origin + chair.basis.z * 0.525 + Vector3(0, 0.78, 0), chair.basis.get_euler().y, 0.24, 1.75, false, FOV, str(seat))


## Shakes the view for a moment, from 0 to 1.
func shake(how: float) -> void:
	_shaken = minf(1, _shaken + how)


func _unhandled_input(event: InputEvent) -> void:
	if not active or _is_covered():
		return
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT and not looks_down(view):
			_to.turn -= event.relative.x * 0.006
			_to.height = clampf(_to.height + event.relative.y * 0.005, 0.06, 1.53)
			view = ""
		elif event.button_mask & (MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_RIGHT):
			_move(Vector2(-event.relative.x, -event.relative.y) * 0.0011 * _distance)
	elif event is InputEventMouseButton and event.pressed:
		if looks_down(view):
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_go_closer(0.85 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / 0.85, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_to.distance = maxf(_to.distance * 0.9, 0.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_to.distance = minf(_to.distance * 1.1, 4.6)


## From above: closer to what is under the mouse, or back until the whole table can be seen.
func _go_closer(by: float, mouse: Vector2) -> void:
	var all := _place_of(view)
	var was: float = _to.distance
	_to.distance = clampf(was * by, all.distance * CLOSEST, all.distance)
	var from_middle := (mouse / get_viewport().get_visible_rect().size - Vector2(0.5, 0.5)) * Vector2(_shape(), -1) * 2 * tan(deg_to_rad(camera.fov) / 2)
	var around := Basis(Vector3.RIGHT, -_to.height)
	var way := around * Vector3(from_middle.x, from_middle.y, -1)
	# The point of the table under the mouse stays there.
	var there: Vector3 = around.z * was - way * (around.z.y * was / way.y)
	_to.target += there * (1 - _to.distance / was)
	_to.target.y = all.target.y
	_keep_over_board()


## The closer one is, the further from the middle one can go.
func _keep_over_board() -> void:
	var all := _place_of(view)
	var reach: Vector2 = Vector2(_shape(), 1) * tan(deg_to_rad(all.fov) / 2) * (all.distance - _to.distance)
	_to.target.x = clampf(_to.target.x, all.target.x - reach.x, all.target.x + reach.x)
	_to.target.z = clampf(_to.target.z, all.target.z - reach.y, all.target.z + reach.y)


func _move(by: Vector2) -> void:
	if looks_down(view):
		_to.target += Vector3(by.x, 0, by.y)
		_keep_over_board()
		return
	_at_home = false
	view = ""
	var around := Basis(Vector3.UP, _turn)
	_to.target += around * Vector3(by.x, 0, by.y)
	_to.target.x = clampf(_to.target.x, -1.4, 1.4)
	_to.target.z = clampf(_to.target.z, -1.4, 1.4)


func _process(delta: float) -> void:
	if active and not _is_covered() and not get_viewport().gui_get_focus_owner() is LineEdit and not get_viewport().gui_get_focus_owner() is TextEdit:
		var by := Vector2(_held(KEY_D) - _held(KEY_A), _held(KEY_S) - _held(KEY_W))
		if by:
			_move(by * delta * _distance * 0.6)
		var by_keys := minf(_held(KEY_E) + _held(KEY_C), 1) - minf(_held(KEY_Q) + _held(KEY_X), 1)
		if by_keys and looks_down(view):
			if not _refused:
				not_turned.emit()
		elif by_keys:
			_to.turn += by_keys * delta * TURNS
			view = ""
		_refused = by_keys != 0 and looks_down(view)
	if _at_home:
		_to.target.x = _aside()
	var weight := 1 - exp(-7 * delta)
	_target = _target.lerp(_to.target, weight)
	_turn = lerpf(_turn, _to.turn, weight)
	_height = lerpf(_height, _to.height, weight)
	_distance = lerpf(_distance, _to.distance, weight)
	_fov = lerpf(_fov, _to.fov, weight)
	_wide = lerpf(_wide, _to.wide, weight)
	_shaken = move_toward(_shaken, 0, delta * 1.7)
	_time += delta
	_place()


func _is_covered() -> bool:
	return get_tree().get_node_count_in_group(GameMenu.GROUP) > 0


static func _held(key: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(key) else 0.0


func _place() -> void:
	camera.fov = rad_to_deg(2 * atan(tan(deg_to_rad(_fov) / 2) * maxf(1, _wide / _shape())))
	var around := Basis(Vector3.UP, _turn) * Basis(Vector3.RIGHT, -_height)
	var by := _shaken * _shaken
	var turned := around * Basis.from_euler(Vector3(sin(_time * 41), sin(_time * 53), sin(_time * 37)) * Vector3(0.006, 0.005, 0.01) * by)
	camera.transform = Transform3D(turned, _target + around * Vector3(0, 0, _distance))
