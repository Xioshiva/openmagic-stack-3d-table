class_name Gaze
extends RefCounted
## How eyes and head go to what somebody looks at. Eyes jump there and then rest, or follow it if it moves.
## The head comes a moment later and only as far as it is comfortable, while the eyes stay on the point.
## Angles are x to the character's left and y up, compared to straight ahead of the body.

## How far the head and the eyes in it can turn.
const HEAD := Vector2(1.05, 0.5)
## Smaller differences are followed without a jump.
const SMALL := 0.04

## Where the head points, where the eyes look, and how far they are turned in the head for that.
var head := Vector2.ZERO
var line := Vector2.ZERO
var eyes := Vector2.ZERO
var tilt := 0.0
## The body follows last, and only a little.
var body := 0.0
## How fast the head turns now, for what hangs on it.
var speed := Vector2.ZERO
## From 0, open, to 1, closed.
var closed := 0.0
## How far the eyes can turn. Beyond that the head has to help.
var reach := Vector2(0.35, 0.3)

var _from := Vector2.ZERO
var _jump := -1.0
var _jump_time := 0.05
var _late := 0.0
var _delay := 0.15
var _goal_before := Vector2.INF
var _wander := Vector2.ZERO
var _next_wander := 0.4
var _rests := 0.0
var _head_goal := Vector2.ZERO
var _head_waits := 0.0
var _tilt_goal := 0.0
var _tilt_speed := 0.0
var _body_speed := 0.0
var _blink := -1.0
var _slow := 1.0
var _since_blink := 0.0
var _next_blink := randf_range(0.5, 4.0)


## `goal` is where the point is, `wide` how large it looks, as an angle: the eyes wander over it. `temper` is
## that of the character.
func follow(goal: Vector2, wide: float, temper: Dictionary, delta: float) -> void:
	delta = minf(delta, 0.05)
	var pace: float = temper.pace
	if _goal_before == Vector2.INF:
		_goal_before = goal
		line = goal
		head = _within(goal, HEAD)
		_head_goal = head
	var moved := goal - _goal_before
	_goal_before = goal
	_next_wander -= delta * pace
	if _next_wander < 0:
		# Eyes never rest on one spot. Mostly to the side, as when one reads.
		_next_wander = randf_range(0.25, 1.1)
		_wander = Vector2(randfn(0, 0.5), randfn(0, 0.25)).limit_length(1) * wide
	goal += _wander

	if _jump >= 0:
		_jump += delta / _jump_time
		_from += moved
		var t := clampf(_jump, 0, 1)
		line = _from.lerp(goal, t * t * (3 - 2 * t))
		if _jump >= 1:
			_jump = -1.0
			_late = 0.0
			_delay = randf_range(0.1, 0.22) / pace
	else:
		# What moves is followed smoothly, with small jumps to catch up.
		if moved.length() < 0.12:
			line += moved * 0.88
		var off := goal - line
		if off.length() > SMALL:
			_late += delta
			if _late > _delay:
				_start_jump(off, temper)
		else:
			_late = 0.0
			line += off * (1 - exp(-7 * delta))
	_rests = 0.0 if moved.length() > 0.03 else _rests + delta

	_turn_head(goal, temper, delta)
	eyes = _within(line - head, reach)
	_close(temper, delta)


func _start_jump(off: Vector2, temper: Dictionary) -> void:
	var far := off.length()
	_from = line
	_jump = 0.0
	# Far jumps take longer, but none takes a tenth of a second.
	_jump_time = clampf(0.028 + 0.075 * far, 0.03, 0.095)
	_head_waits = randf_range(0.03, 0.11) / temper.pace
	if far > 0.12:
		_rests = 0.0
	if _since_blink > 0.9 and randf() < clampf((far - 0.15) * 1.1, 0, 0.45):
		blink()
	if far > 0.2 and randf() < 0.45:
		_tilt_goal = randfn(0, 0.55) * temper.tilt


func _turn_head(goal: Vector2, temper: Dictionary, delta: float) -> void:
	_head_waits -= delta
	if _head_waits < 0:
		# How far the eyes may stay turned. The longer one looks, the more the head comes along.
		var lazy: float = temper.get("eyes", 0.55)
		var free := reach * lazy * lerpf(0.35, 1.0, exp(-_rests / 1.4))
		var off := goal - _head_goal
		_head_goal = _within(_head_goal + Vector2(_beyond(off.x, free.x), _beyond(off.y, free.y)), HEAD)
	var quick: float = 6.5 * temper.pace * temper.get("snap", 1.0)
	var before := head
	var x := _spring(head.x, speed.x, _head_goal.x, quick, delta)
	var y := _spring(head.y, speed.y, _head_goal.y, quick, delta)
	head = Vector2(x[0], y[0])
	speed = (head - before) / maxf(delta, 0.0001)
	var lean := _spring(tilt, _tilt_speed, _tilt_goal - head.x * 0.06, quick * 0.55, delta)
	tilt = lean[0]
	_tilt_speed = lean[1]
	var turn := _spring(body, _body_speed, head.x, 2.6 * temper.pace, delta)
	body = turn[0]
	_body_speed = turn[1]


func blink(slow := 1.0) -> void:
	if _blink < 0:
		_blink = 0.0
		_slow = slow


## Lids close quickly and open slower.
func _close(temper: Dictionary, delta: float) -> void:
	_next_blink -= delta * temper.pace
	if _next_blink < 0:
		blink(1.0 if randf() < 0.85 else 2.2)
		_next_blink = 0.35 if randf() < 0.14 else clampf(exp(randfn(1.45, 0.5)), 1.4, 10.0)
	closed = 0.0
	_since_blink += delta
	if _blink >= 0:
		_since_blink = 0.0
		_blink += delta / _slow
		closed = smoothstep(0, 0.075, _blink) * (1 - smoothstep(0.1, 0.27, _blink))
		if _blink > 0.27:
			_blink = -1.0


static func _beyond(off: float, free: float) -> float:
	return off - clampf(off, -free, free)


static func _within(a: Vector2, most: Vector2) -> Vector2:
	return Vector2(clampf(a.x, -most.x, most.x), clampf(a.y, -most.y, most.y))


## A spring that does not swing over. Returns the new place and speed.
static func _spring(at: float, going: float, goal: float, quick: float, delta: float) -> Array[float]:
	var off := at - goal
	var push := (going + quick * off) * delta
	var fade := exp(-quick * delta)
	return [goal + (off + push) * fade, (going - quick * push) * fade]
