class_name Idle
extends RefCounted
## What somebody does who has nothing to do. The hands lie in the lap, on the belly or on the edge of the table,
## and now and then they do something of their own: rub their face, scratch themselves, stretch, drum on the table
## or nod off. A TableCharacter moves this on and SkeletonCharacter puts it on the bones. All places are in the
## space of the character: X is to its left, Z to the table.

## How the hands rest, and how likely that is.
const POSES := {"lap": 3.0, "folded": 3.0, "crossed": 1.5, "table": 1.5}
## Big movements take their time, and a fright does not. This is how quick the hands are in them, instead of 9.5.
const SLOW := {"stretch": 4.2, "groom": 7.0, "scratch": 7.5, "wave": 7.5, "drum": 7.5, "flinch": 17.0, "pound": 15.0, "wipe": 7.5}
## What they do now and then: how likely it is, and how many seconds it takes.
const HABITS := {
	"stretch": [1.0, 3.2], "groom": [1.3, 2.9], "scratch": [1.3, 2.1], "chin": [1.5, 5.5], "drum": [1.2, 3.4], "doze": [0.8, 9.0],
	"ruffle": [1.0, 1.3], "wave": [0.7, 2.4],
	# Never by chance, see TableCharacter.give_up.
	"weep": [0.0, 5.6],
	# Only if the player says so, see TableCharacter.emote.
	"palm": [0.0, 3.0], "bow": [0.0, 2.8], "bump": [0.0, 2.6], "cheer": [0.0, 2.4], "gasp": [0.0, 2.6],
	# What happens in the game does these, see TableCharacter.react.
	"boast": [0.0, 2.6], "flinch": [0.0, 1.7], "pound": [0.0, 1.8], "scheme": [0.0, 3.0], "peer": [0.0, 2.6], "wipe": [0.0, 2.4], "shrug": [0.0, 2.0],
}
## Only the free hand is needed for these, or none.
const ONE_HANDED: Array[String] = ["scratch", "chin", "drum", "doze"]
const THINKING: Array[String] = ["chin", "drum"]
## When somebody who dozes wakes up with a start.
const WAKES := 7.2
## No hand comes closer to its shoulder than this.
const NEAR := 0.13
## How finely the body is measured.
const CELL := 0.05

class Hand:
	## Where the wrist is, where the fingers point, and where the palm looks.
	var at := Vector3.ZERO
	var along := Vector3.BACK
	var out := Vector3.DOWN
	var elbow := Vector3.DOWN
	## From 0, flat, to 1, a fist.
	var curl := 0.3
	## A quick movement on top of that place.
	var by := Vector3.ZERO
	## How much the fingers drum.
	var drum := 0.0
	## How far the hand goes with the chest and with the head.
	var chest := 0.0
	var head := 0.0
	## The same as `at`, before the body and the table push the hand away.
	var _place := Vector3.ZERO
	var _push := Vector3.ZERO
	var _speed := Vector3.ZERO
	var _spin := Vector3.ZERO

	## Goes on to another place, softly: it begins and ends slowly, also when it turns. This is a spring that never
	## swings past its goal, solved exactly, so it is as calm with few pictures per second as with many.
	func follow(to: Hand, quick: float, delta: float) -> void:
		var fade := exp(-quick * delta)
		var off := _place - to.at
		var pull := (_speed + off * quick) * delta
		_speed = (_speed - pull * quick) * fade
		_place = to.at + (off + pull) * fade
		# The same for the turn, as an axis whose length is the angle.
		var goal := to._turn().get_rotation_quaternion()
		var rest := _turn().get_rotation_quaternion() * goal.inverse()
		rest = rest if rest.w >= 0 else -rest
		off = rest.get_axis() * rest.get_angle() if rest.w < 0.999999 else Vector3.ZERO
		pull = (_spin + off * quick) * delta
		_spin = (_spin - pull * quick) * fade
		off = (off + pull) * fade
		var turned := Basis(Quaternion(off.normalized(), off.length()) * goal) if off.length() > 0.0001 else to._turn()
		along = turned.x
		out = turned.z
		_go_on(to, 1 - exp(-quick * 0.8 * delta))

	## Wants the same as another hand.
	func copy(of: Hand) -> void:
		for what: String in ["at", "along", "out", "elbow", "curl", "by", "drum", "chest", "head"]:
			set(what, of.get(what))

	## Is there at once.
	func jump(to: Hand) -> void:
		_place = to.at
		var turned := to._turn()
		along = turned.x
		out = turned.z
		_go_on(to, 1)

	## Keeps `at` where it may be. The push is soft and does not change where the hand wants to go. Otherwise it
	## would tremble.
	func keep(allowed: Vector3, weight: float) -> void:
		_push = _push.lerp(allowed - _place, weight)
		at = _place + _push

	func _turn() -> Basis:
		var x := along.normalized()
		var z := (out - x * out.dot(x)).normalized()
		return Basis(x, z.cross(x), z)

	func _go_on(to: Hand, weight: float) -> void:
		elbow = elbow.lerp(to.elbow.normalized(), weight)
		curl = lerpf(curl, to.curl, weight)
		drum = lerpf(drum, to.drum, weight)
		by = to.by
		chest = lerpf(chest, to.chest, weight)
		head = lerpf(head, to.head, weight)


## How often this one does what: names of POSES and HABITS with numbers. 1 is the usual, 0 is never.
var likes := {}
var left := Hand.new()
var right := Hand.new()
## How far the body leans to the table, the head nods and tilts, and how fast it shakes.
var lean := 0.0
var nod := 0.0
var tilt := 0.0
var shake := 0.0
## How far the lids and the mouth are, and how much of a smile there is.
var lids := 0.0
var mouth := 0.0
var smile := 0.0

## What the body is like. `add` and `add_head` measure it.
var shoulder := Vector3(0.14, 0.74, -0.02)
var chin := Vector3(0, 0.84, 0.16)
var cheek := Vector3(0.16, 0.95, 0.1)
var hand_length := 0.07

## Whoever is out of the game does nothing of all this. The hands lie on the table.
var grieves := false

var pose := ""
var habit := ""
## Whether the player wants this one, so nothing but its end ends it.
var _wanted := false
var _time := 0.0
var _habit_time := 0.0
var _next_habit := randf_range(1.5, 6.0)
var _next_pose := 0.0
var _front := {}  # how far forward the body reaches: Vector2i of x and y in cells
var _top := {}  # how high the legs reach: Vector2i of x and z
var _begun := false


# ---- The body ----

## A point of the body without arms and head.
func add(p: Vector3) -> void:
	var at := Vector2i(roundi(absf(p.x) / CELL), roundi(p.y / CELL))
	_front[at] = maxf(_front.get(at, -1.0), p.z)
	if p.y < 0.66 and p.z > 0.05:
		at.y = roundi(p.z / CELL)
		_top[at] = maxf(_top.get(at, 0.0), p.y)


## After all points of the head are known: finds the chin and the cheeks.
func measure_head(points: PackedVector3Array) -> void:
	var low := INF
	for p in points:
		if absf(p.x) < 0.05 and p.z > 0.09 and p.z < 0.24:
			low = minf(low, p.y)
	if low == INF:
		return
	chin = Vector3(0, low, 0.16)
	var wide := 0.0
	for p in points:
		if absf(p.y - low - 0.08) < 0.04 and p.z > 0.02 and p.z < 0.2:
			wide = maxf(wide, minf(absf(p.x), 0.2))
	cheek = Vector3(wide, low + 0.08, 0.1)


## How far forward the body reaches here, without steps between the cells.
func front(x: float, y: float) -> float:
	return _between(_front, Vector2(absf(x), y), 0.02)


func top(x: float, z: float) -> float:
	return _between(_top, Vector2(absf(x), z), 0.0)


static func _between(all: Dictionary, at: Vector2, otherwise: float) -> float:
	var cell := Vector2i((at / CELL).floor())
	var rest := at / CELL - Vector2(cell)
	var low := lerpf(all.get(cell, otherwise), all.get(cell + Vector2i.RIGHT, otherwise), rest.x)
	var high := lerpf(all.get(cell + Vector2i.DOWN, otherwise), all.get(cell + Vector2i.ONE, otherwise), rest.x)
	return lerpf(low, high, rest.y)


## Keeps a hand out of the body and the table, and away from its own shoulder: an arm that is folded up would
## jump from one side to the other.
func outside(hand: Hand, side: float) -> Vector3:
	var at := hand._place
	var from := shoulder * Vector3(side, 1, 1)
	if at.distance_to(from) < NEAR:
		at = from + ((at - from).normalized() + Vector3(side * 0.1, 0, 0.2)).normalized() * NEAR
	for far: float in [0.0, hand_length / 2, hand_length]:
		var p := at + hand.along * far
		if p.y > 0.5 and p.y < shoulder.y + 0.05:
			at.z += maxf(0, front(p.x, p.y) + 0.022 - p.z)
		if p.y < 0.66:
			at.y += maxf(0, top(p.x, p.z) + 0.03 - p.y) * smoothstep(0.05, 0.1, p.z)
		at.y += maxf(0, Look.TABLE_HEIGHT + 0.035 - p.y) * smoothstep(0.15, 0.19, p.z)
	return at


# ---- What to do ----

## Moves on. `holds` is whether the left hand has cards, `busy` whether it is this one's turn to think, and `calm`
## whether nothing else moves the body now. `alone` is whether no game is going on.
func step(delta: float, temper: Dictionary, holds: bool, busy: bool, calm: bool, alone: bool) -> void:
	delta = minf(delta, 0.05)
	var pace: float = lerpf(1.0, temper.pace, 0.7)
	_time += delta
	_choose(delta, temper.lively, holds, busy, calm, alone)
	_habit_time += delta * pace
	if habit and _habit_time > HABITS[habit][1]:
		_end()
	var goals: Array[Hand] = [_rest(1.0, holds), _rest(-1.0, holds)]
	var goal := {"lean": 0.24 if pose == "table" else 0.02 if holds else -0.03, "nod": 0.0, "tilt": 0.0, "shake": 0.0, "lids": 0.0, "mouth": 0.0, "smile": 0.0}
	var quick := 7.0
	if habit:
		quick = SLOW.get(habit, 9.5) if _habit_time < HABITS[habit][1] - 0.5 else 5.0 if habit in SLOW else 6.0
		_do(goals, goal, _habit_time, HABITS[habit][1])
	quick *= pace
	for i in 2:
		var hand: Hand = [left, right][i]
		if _begun:
			hand.follow(goals[i], quick, delta)
		else:
			hand.jump(goals[i])
		hand.keep(outside(hand, 1.0 - 2.0 * i), 1 - exp(-25 * delta) if _begun else 1.0)
	_begun = true
	var weight := 1 - exp(-quick * delta)
	lean = lerpf(lean, goal.lean, 1 - exp(-3.5 * pace * delta))
	nod = lerpf(nod, goal.nod, weight)
	tilt = lerpf(tilt, goal.tilt, weight)
	shake = goal.shake
	lids = lerpf(lids, goal.lids, 1 - exp(-14 * delta))
	mouth = lerpf(mouth, goal.mouth, weight)
	smile = lerpf(smile, goal.smile, weight)


## Begins with something now, or "" stops with everything. See HABITS. With `wanted` it goes on whatever happens.
func begin(what: String, wanted := false) -> void:
	habit = what
	_wanted = wanted
	_habit_time = 0.0


## What happens at the table wakes everybody up.
func wake() -> void:
	if habit == "doze" and _habit_time > 1.5:
		_habit_time = maxf(_habit_time, WAKES)


func _end() -> void:
	habit = ""
	_next_habit = randf_range(3.0, 9.0)


func _choose(delta: float, lively: float, holds: bool, busy: bool, calm: bool, alone: bool) -> void:
	if habit and not _wanted and (not calm or holds and habit not in ONE_HANDED or busy and habit not in THINKING):
		_end()
	if grieves:
		pose = "table"
		return
	_next_pose -= delta * lively
	if _next_pose < 0 or not pose or holds and pose == "crossed":
		_next_pose = randf_range(9, 22)
		var ways := POSES.duplicate()
		ways.erase(pose)
		if holds:
			ways.erase("crossed")
		pose = _pick(ways)
	if habit or not calm:
		return
	# Whoever plays has less time for this.
	_next_habit -= delta * lively * (1.0 if alone else 0.55)
	if _next_habit < 0:
		var ways := {}
		for what: String in HABITS:
			if (not holds or what in ONE_HANDED) and (not busy or what in THINKING) and (alone or what != "wave"):
				ways[what] = HABITS[what][0]
		begin(_pick(ways))


func _pick(ways: Dictionary) -> String:
	var all := 0.0
	for way: String in ways:
		all += ways[way] * likes.get(way, 1.0)
	var at := randf() * all
	for way: String in ways:
		at -= ways[way] * likes.get(way, 1.0)
		if at < 0:
			return way
	return ways.keys()[0]


# ---- Poses. `side` is 1 for the left hand and -1 for the right one. ----

func _rest(side: float, holds: bool) -> Hand:
	var out := Hand.new()
	var breath := sin(_time * 1.6)
	var waist := lerpf(0.5, shoulder.y, 0.42)
	match pose:
		"folded":
			# One hand on the other.
			var over := 1.0 if side > 0 else 0.0
			out.at = Vector3(side * 0.06, waist + 0.02 * over, front(0.03, waist) + 0.03 + 0.022 * over)
			out.along = Vector3(-side, 0.12, 0.12)
			out.out = Vector3(0, -0.1, -1)
			out.elbow = Vector3(side, -0.75, 0.05)
			out.curl = 0.45
			out.chest = 0.6
		"crossed":
			var over := 1.0 if side > 0 else 0.0
			out.at = Vector3(side * 0.012, waist + 0.055 + 0.015 * over, front(0.0, waist + 0.05) + 0.03 + 0.03 * over)
			out.along = Vector3(-side, 0.35, -0.1)
			out.out = Vector3(0, -0.2, -1)
			out.elbow = Vector3(side, -0.55, 0.2)
			out.curl = 0.5
			out.chest = 0.9
		"table":
			out.at = Vector3(side * 0.12, Look.TABLE_HEIGHT + 0.052, 0.2)
			out.along = Vector3(-side * 0.35, -0.12, 1)
			out.out = Vector3(0, -1, -0.12)
			out.elbow = Vector3(side, -0.6, -0.2)
			out.curl = 0.15
		_ when top(0.125, 0.1) > Look.TABLE_HEIGHT + 0.03:
			# Legs fit under the table, so this is a belly that hides them: the hands lie on it.
			var low := waist - 0.035
			out.at = Vector3(side * 0.1, low, front(0.1, low) + 0.026)
			out.along = Vector3(-side, -0.3, 0.3)
			out.out = Vector3(-side * 0.2, -0.15, -1)
			out.elbow = Vector3(side, -0.6, -0.15)
			out.curl = 0.3
			out.chest = 0.4
		_:
			var x := 0.125
			out.at = Vector3(side * x, maxf(top(x, 0.1), 0.5) + 0.045, 0.1)
			out.along = Vector3(-side * 0.45, -0.3, 1)
			out.out = Vector3(-side * 0.15, -1, -0.3)
			out.elbow = Vector3(side, -0.35, -0.5)
			out.curl = 0.4
			out.chest = 0.2
	out.at.y += 0.003 * breath
	if holds and side < 0 and pose == "folded":
		# Not behind the cards.
		out.at += Vector3(-0.03, -0.03, 0)
	return out


# ---- Habits. `t` is the time since it began, `all` how long it takes. ----

func _do(hands: Array[Hand], goal: Dictionary, t: float, all: float) -> void:
	var now := smoothstep(0, 0.45, t) * smoothstep(all, all - 0.5, t)
	# What moves back and forth begins when the hands are there.
	var there := smoothstep(0.4, 0.7, t) * smoothstep(all - 0.3, all - 0.6, t)
	var right_hand := hands[1]
	if now < 0.5 and t > 1 and habit != "doze":
		return
	match habit:
		"stretch":
			goal.lean = -0.14
			goal.nod = -0.32
			goal.lids = 1.0
			goal.mouth = sin(clampf((t - 0.5) / (all - 1.1), 0, 1) * PI)
			for i in 2:
				var side := 1.0 - 2.0 * i
				var up := smoothstep(0.1, 1.3, t)
				hands[i].at = shoulder * Vector3(side, 1, 1) + Vector3(side * lerpf(0.15, 0.17, up), lerpf(0.02, 0.13, up), 0.02)
				hands[i].by = Vector3(0, 0, 0.003 * sin(t * 40) * up * there)
				hands[i].along = Vector3(side * 0.75, 0.75, 0)
				hands[i].out = Vector3(-side * 0.2, 0.2, 1)
				hands[i].elbow = Vector3(side * 0.3, -1, -0.4)
				hands[i].curl = 1.0
				hands[i].chest = 1.0
				hands[i].head = 0.0
		"groom":
			goal.nod = 0.26
			goal.lean = 0.05
			goal.lids = 0.8
			goal.tilt = 0.05 * sin(t * 9) * there
			for i in 2:
				var side := 1.0 - 2.0 * i
				var turn := t * 15 + i * PI
				hands[i].at = chin + Vector3(side * 0.055, -0.055, 0.03)
				hands[i].by = Vector3(side * 0.012 * cos(turn), 0.022 * sin(turn), 0) * there
				hands[i].along = Vector3(-side * 0.25, 1, 0.15)
				hands[i].out = Vector3(-side * 0.35, 0, -1)
				hands[i].elbow = Vector3(side, -0.8, 0)
				hands[i].curl = 0.4
				hands[i].chest = 0.0
				hands[i].head = 1.0
		"scratch":
			goal.tilt = -0.16
			goal.nod = 0.08
			goal.lids = 0.55
			right_hand.at = Vector3(-cheek.x - 0.02, cheek.y - 0.075, cheek.z)
			right_hand.by = Vector3(0, 0.016, 0.008) * sin(t * 34) * there
			right_hand.along = Vector3(0.15, 1, 0.05)
			right_hand.out = Vector3(1, 0, 0)
			right_hand.elbow = Vector3(-0.6, -1, 0.1)
			right_hand.curl = 0.6
			right_hand.chest = 0.0
			right_hand.head = 1.0
		"chin":
			goal.nod = -0.07
			goal.tilt = 0.07
			goal.lean = 0.05
			right_hand.at = chin + Vector3(-0.045, -0.06, 0.0)
			right_hand.along = Vector3(0.45, 0.9, 0.1)
			right_hand.out = Vector3(0.2, 0.2, -1)
			right_hand.elbow = Vector3(-0.35, -1, 0.35)
			right_hand.curl = 0.75
			right_hand.chest = 0.0
			right_hand.head = 0.8
		"drum":
			goal.lean = 0.26
			right_hand.at = Vector3(-0.12, Look.TABLE_HEIGHT + 0.055, 0.205)
			right_hand.along = Vector3(0.25, -0.12, 1)
			right_hand.out = Vector3(0, -1, -0.12)
			right_hand.elbow = Vector3(-1, -0.6, -0.2)
			right_hand.curl = 0.3
			# In bursts, with a break between them.
			right_hand.drum = there * smoothstep(-0.2, 0.2, sin(t * 4.2))
			right_hand.chest = 0.0
			right_hand.head = 0.0
		"doze":
			if t < WAKES:
				var asleep := smoothstep(0.3, 3.5, t)
				goal.lids = clampf(asleep * 1.5 - 0.35 * maxf(0, sin(t * 2.6)) * (1 - asleep), 0, 1)
				goal.nod = 0.42 * asleep * (0.86 + 0.14 * sin(t * 1.5))
				goal.tilt = 0.12 * asleep
				goal.lean = 0.1 * asleep
			else:
				# Awake! And as if nothing had happened.
				var since := t - WAKES
				goal.nod = -0.16 * smoothstep(0.7, 0.0, since)
				goal.lean = -0.12
				goal.shake = 0.12 * sin(since * 30) * smoothstep(0.35, 0.5, since) * smoothstep(1.2, 0.7, since)
		"weep":
			# After a fright, the face sinks into both hands.
			if t > 0.45:
				for i in 2:
					var side := 1.0 - 2.0 * i
					hands[i].at = Vector3(side * (cheek.x + 0.012), chin.y - 0.005, cheek.z + 0.02)
					hands[i].by = Vector3(0, 0.0035 * sin(t * 21), 0) * there
					hands[i].along = Vector3(-side * 0.2, 1, 0.1)
					hands[i].out = Vector3(-side, 0, -0.35)
					hands[i].elbow = Vector3(side * 0.6, -1, 0.25)
					hands[i].curl = 0.3
					hands[i].chest = 0.0
					hands[i].head = 1.0
		"palm":
			# The hand goes to the forehead, and the head shakes slowly behind it.
			goal.nod = 0.3
			goal.lean = 0.08
			goal.lids = 1.0
			goal.shake = 0.07 * sin(t * 6.5) * there
			right_hand.at = chin + Vector3(-0.02, 0.1, 0.045)
			right_hand.along = Vector3(0.4, 1, -0.1)
			right_hand.out = Vector3(0, 0.1, -1)
			right_hand.elbow = Vector3(-0.7, -1, 0.3)
			right_hand.curl = 0.25
			right_hand.chest = 0.0
			right_hand.head = 1.0
		"bow":
			# A hand on the heart, and a bow over the table.
			var low := smoothstep(0.4, 1.0, t) * smoothstep(all - 0.4, all - 1.0, t)
			var heart := lerpf(0.5, shoulder.y, 0.62)
			goal.lean = 0.3 * low
			goal.nod = 0.34 * low
			goal.lids = 0.85 * low
			goal.smile = 1.0
			right_hand.at = Vector3(0.02, heart, front(0.03, heart) + 0.035)
			right_hand.along = Vector3(1, 0.3, 0.1)
			right_hand.out = Vector3(0, 0, -1)
			right_hand.elbow = Vector3(-1, -0.6, 0.05)
			right_hand.curl = 0.1
			right_hand.chest = 1.0
			right_hand.head = 0.0
		"bump":
			# A fist over the table for everybody there.
			var push := pow(maxf(0, sin(t * 7)), 3) * there
			goal.lean = 0.2
			goal.nod = 0.1 * push
			goal.smile = 1.0
			right_hand.at = Vector3(-0.15, Look.TABLE_HEIGHT + 0.27, 0.4)
			right_hand.by = Vector3(0, 0.01, 0.05) * push
			right_hand.along = Vector3(0.12, 0.05, 1)
			right_hand.out = Vector3(0.25, -1, 0)
			right_hand.elbow = Vector3(-1, -0.7, -0.2)
			right_hand.curl = 1.0
			right_hand.chest = 0.0
			right_hand.head = 0.0
		"cheer":
			# A fist goes up beside the head, and comes down hard, three times.
			var up := 0.5 + 0.5 * cos(t * 9)
			goal.lean = -0.04
			goal.nod = 0.1 * (1 - up) * there
			goal.smile = 1.0
			right_hand.at = Vector3(-0.3, chin.y + 0.02, 0.16)
			right_hand.by = Vector3(0, 0.1, -0.02) * up
			right_hand.along = Vector3(0.1, 1, 0.15)
			right_hand.out = Vector3(0, 0.1, 1)
			right_hand.elbow = Vector3(-0.7, -1, 0.1)
			right_hand.curl = 1.0
			right_hand.chest = 0.0
			right_hand.head = 0.0
		"gasp":
			# It starts back, with a hand at its cheek.
			goal.lean = -0.12
			goal.nod = -0.06
			right_hand.at = chin + Vector3(-0.1, 0.03, 0.03)
			right_hand.along = Vector3(0.25, 1, 0)
			right_hand.out = Vector3(-0.3, 0, 1)
			right_hand.elbow = Vector3(-0.7, -1, 0.3)
			right_hand.curl = 0.15
			right_hand.chest = 0.0
			right_hand.head = 1.0
		"boast":
			# The chin goes up, and the hand knocks on the chest twice.
			var heart := lerpf(0.5, shoulder.y, 0.66)
			var knock := pow(maxf(0, sin((t - 0.45) * 9)), 2) * there * smoothstep(1.3, 1.1, t)
			goal.lean = -0.12
			goal.nod = -0.17
			goal.smile = 1.0
			right_hand.at = Vector3(0.0, heart, front(0.03, heart) + 0.03)
			right_hand.by = Vector3(0, 0, 0.05 * knock)
			right_hand.along = Vector3(1, 0.35, 0.1)
			right_hand.out = Vector3(0, 0, -1)
			right_hand.elbow = Vector3(-1, -0.3, 0.1)
			right_hand.curl = 0.8
			right_hand.chest = 1.0
			right_hand.head = 0.0
		"flinch":
			# Back at once, with the eyes shut and a hand before the face. Then one eye after the other looks whether it is over.
			goal.lean = -0.24
			goal.nod = 0.1
			goal.tilt = 0.14
			goal.lids = smoothstep(1.15, 0.8, t)
			right_hand.at = chin + Vector3(-0.09, 0.0, 0.13)
			right_hand.along = Vector3(0.25, 1, 0.1)
			right_hand.out = Vector3(0.1, 0.1, 1)
			right_hand.elbow = Vector3(-0.9, -0.8, 0.2)
			right_hand.curl = 0.1
			right_hand.chest = 0.0
			right_hand.head = 0.7
		"pound":
			# A fist on the table, twice.
			var up := absf(cos((t - 0.3) * 7.2)) * smoothstep(1.2, 1.0, t)
			goal.lean = 0.2
			goal.nod = 0.14 - 0.1 * up
			right_hand.at = Vector3(-0.17, Look.TABLE_HEIGHT + 0.06, 0.29)
			right_hand.by = Vector3(0, 0.13, -0.02) * up
			right_hand.along = Vector3(0.2, -0.1, 1)
			right_hand.out = Vector3(0.3, -1, 0)
			right_hand.elbow = Vector3(-1, -0.6, -0.1)
			right_hand.curl = 1.0
			right_hand.chest = 0.0
			right_hand.head = 0.0
		"scheme":
			# The fingers play at the chin, and the eyes get narrow.
			goal.lean = 0.12
			goal.nod = 0.13
			goal.tilt = -0.1
			goal.lids = 0.42
			goal.smile = 1.0
			right_hand.at = chin + Vector3(-0.04, -0.055, 0.03)
			right_hand.by = Vector3(0.008 * sin(t * 9), 0.006 * cos(t * 9), 0) * there
			right_hand.along = Vector3(0.45, 0.9, 0.1)
			right_hand.out = Vector3(0.2, 0.2, -1)
			right_hand.elbow = Vector3(-0.5, -1, 0.3)
			right_hand.curl = 0.5
			right_hand.drum = there
			right_hand.chest = 0.0
			right_hand.head = 0.8
		"peer":
			# Over the table, to see that from close by.
			goal.lean = 0.36
			goal.nod = -0.04
			goal.tilt = 0.1 * sin(t * 2.2)
			right_hand.at = Vector3(-0.19, Look.TABLE_HEIGHT + 0.055, 0.27)
			right_hand.along = Vector3(0.3, -0.12, 1)
			right_hand.out = Vector3(0, -1, -0.12)
			right_hand.elbow = Vector3(-1, -0.4, -0.2)
			right_hand.curl = 0.1
			right_hand.chest = 0.0
			right_hand.head = 0.0
		"wipe":
			# That was close: the back of the hand goes over the forehead.
			var over := smoothstep(0.45, 1.5, t)
			goal.lean = -0.07
			goal.nod = -0.08
			goal.lids = 0.85 * smoothstep(1.8, 1.5, t)
			goal.mouth = 0.35 * there
			goal.smile = smoothstep(1.3, 1.6, t)
			right_hand.at = chin + Vector3(lerpf(0.04, -0.14, over), 0.13, lerpf(0.06, 0.0, over))
			right_hand.along = Vector3(1, 0.35, 0.05)
			right_hand.out = Vector3(0, 0.15, 1)
			right_hand.elbow = Vector3(-1, -0.3, 0.3)
			right_hand.curl = 0.25
			right_hand.chest = 0.0
			right_hand.head = 1.0
		"shrug":
			# An empty hand, and the head to one side.
			goal.tilt = 0.2
			goal.nod = 0.04
			goal.lids = 0.3
			right_hand.at = shoulder * Vector3(-1, 1, 1) + Vector3(-0.1, -0.04, 0.2)
			right_hand.by = Vector3(0, 0.012 * sin(t * 7), 0) * there
			right_hand.along = Vector3(-0.55, 0.2, 1)
			right_hand.out = Vector3(0, 1, 0.1)
			right_hand.elbow = Vector3(-0.5, -1, 0)
			right_hand.curl = 0.15
			right_hand.chest = 0.5
			right_hand.head = 0.0
		"ruffle":
			goal.shake = 0.13 * sin(t * 36) * smoothstep(0.1, 0.35, t) * smoothstep(all, all - 0.5, t)
			goal.lids = 0.9
			for i in 2:
				var side := 1.0 - 2.0 * i
				hands[i].at += Vector3(side * 0.05, 0.03, 0)
				hands[i].by = Vector3(0, 0.012 * sin(t * 36 + i * PI), 0) * there
		"wave":
			goal.smile = 1.0
			goal.tilt = 0.06
			var by := sin(t * 11) * there
			right_hand.at = shoulder * Vector3(-1, 1, 1) + Vector3(-0.155, 0.1, 0.06)
			right_hand.by = Vector3(-0.03 * by, 0, 0)
			right_hand.along = Vector3(-0.15 - 0.5 * by, 1, 0.05)
			right_hand.out = Vector3(0, 0, 1)
			right_hand.elbow = Vector3(-0.5, -1, -0.2)
			right_hand.curl = 0.0
			right_hand.chest = 1.0
			right_hand.head = 0.0
