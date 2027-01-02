class_name Attention
extends Node
## Decides what every character looks at. Each has a mind of its own: somebody who thinks reads their hand and
## goes over the table, the others watch faces and cards, and what suddenly happens catches all eyes, but not
## all at the same moment. Gaze moves the eyes there.

## What a player does with the mouse is worth a look too.
const HOVER := 0.35

class Mind:
	var who: TableCharacter
	var seat := -1
	## What to look at next: [a function that finds the point or null, how wide it is, how many seconds].
	var plan: Array[Array] = []
	var now: Array = []
	var left := 0.0
	## What just happened, noticed in so many seconds.
	var sudden: Array = []
	var sudden_in := 0.0
	var last := ""

var rig: CameraRig
## Without one, people only look around.
var view: TableView
## Functions that return a point while somebody moves something there, and otherwise null.
var moving: Array[Callable] = []

var _minds: Array[Mind] = []
var _hovered := 0
var _hover_time := 0.0
var _follows := {}  # what moves now: true


func _init(people: Array[TableCharacter], with_rig: CameraRig, for_view: TableView = null) -> void:
	rig = with_rig
	view = for_view
	for i in people.size():
		_add(people[i], i if view else -1)


func _add(who: TableCharacter, seat: int) -> void:
	var mind := Mind.new()
	mind.who = who
	mind.seat = seat
	mind.left = randf()
	_minds.append(mind)


func _process(delta: float) -> void:
	if view:
		_watch_mouse(delta)
	for i in moving.size():
		var there: Variant = _find(moving[i])
		if there != null and not _follows.has(i):
			notice(moving[i], 0.04, 1.6, [], 0.8)
			_follows[i] = true
		elif there == null:
			_follows.erase(i)
	for mind in _minds:
		if mind.sudden:
			mind.sudden_in -= delta
			if mind.sudden_in < 0:
				mind.plan.push_front(mind.sudden)
				mind.sudden = []
				mind.left = 0
		mind.left -= delta
		var there: Variant = _find(mind.now[0]) if mind.now else null
		if mind.left <= 0 or there == null:
			there = _next(mind)
		if there != null:
			mind.who.looking_at = there
			mind.who.wide = mind.now[1]


## Where this function says, or null. What gave it may be gone, such as the opening, which a click ends early.
static func _find(where: Callable) -> Variant:
	return where.call() if where.is_valid() else null


## Something happens at a point that this function finds. All but these seats notice it, if they do.
func notice(where: Callable, wide := 0.1, seconds := 1.2, not_by: Array = [], chance := 1.0, later := 0.0) -> void:
	for mind in _minds:
		# Somebody sad does not look up for everything.
		if mind.who.beaten and randf() < 0.75:
			continue
		if randf() < chance and (mind.seat < 0 or mind.seat not in not_by):
			_catch(mind, where, wide, seconds, later)


## Only this seat looks there.
func turn_to(seat: int, where: Callable, wide := 0.1, seconds := 1.2, later := 0.0) -> void:
	for mind in _minds:
		if mind.seat == seat:
			_catch(mind, where, wide, seconds, later)


func _catch(mind: Mind, where: Callable, wide: float, seconds: float, later: float) -> void:
	mind.who.idle.wake()
	mind.sudden = [where, wide, seconds * randf_range(0.7, 1.35)]
	mind.sudden_in = later + randf_range(0.04, 0.34) / mind.who.temper.pace


# ---- Points ----

func card(id: int) -> Callable:
	return func() -> Variant:
		var one: Variant = view.card_of(id)
		return one.global_position if is_instance_valid(one) and not one.has_meta("stack") else null


## The eyes of a seat. The player who sits here is where the camera is.
func face(seat: int) -> Callable:
	if seat == view.game.seat:
		return func() -> Variant: return rig.camera.global_position
	return face_of(view.people[seat])


static func face_of(who: TableCharacter) -> Callable:
	return func() -> Variant: return who.face() if who.is_visible_in_tree() else null


## Down on the table before this seat, but not so close that nobody could see the face any more.
func before(seat: int) -> Callable:
	return point(view.people[seat].global_transform * Vector3(0, Look.TABLE_HEIGHT, 0.95))


static func point(at: Vector3) -> Callable:
	return func() -> Variant: return at


# ---- What to look at ----

func _next(mind: Mind) -> Variant:
	for i in 4:
		if mind.plan.is_empty():
			_think(mind)
		if mind.plan.is_empty():
			break
		mind.now = mind.plan.pop_front()
		mind.left = mind.now[2]
		var there: Variant = _find(mind.now[0])
		if there != null:
			return there
	mind.left = 0.5
	return null


## Fills the plan with the next thing or things. They differ in how likely they are.
func _think(mind: Mind) -> void:
	if not view:
		return _look_around(mind)
	var state: Dictionary = view.game.state.view
	var thinks: int = state.waiting_for if state.waiting_for != null else state.active
	if mind.seat >= 0 and state.players[mind.seat].lost:
		# Mostly down, and now and then at those who still play.
		if randf() < 0.3 and mind.last != "others":
			mind.last = "others"
			return _look_around(mind)
		mind.last = "down"
		mind.plan.append([before(mind.seat), 0.25, randf_range(2.5, 6.0)])
		return
	var ways := {"cards": 5.0, "table": 3.5, "study": 2.5, "face": 1.3, "away": 1.2} if mind.seat == thinks \
		else {"thinker": 5.0, "table": 2.0, "cards": 2.0, "study": 1.6, "face": 1.4, "around": 0.6}
	if mind.seat < 0:
		ways.erase("cards")
	# Nobody does the same twice in a row.
	ways.erase(mind.last)
	mind.last = _pick(ways)
	match mind.last:
		"cards":
			_read_hand(mind)
		"study":
			_study(mind)
		"table":
			mind.plan.append([point(_somewhere()), 0.25, randf_range(0.5, 1.4)])
		"thinker":
			mind.plan.append([face(thinks) if thinks != mind.seat else point(_somewhere()), 0.09, randf_range(0.9, 2.4)])
			if randf() < 0.4:
				mind.plan.append([_hand_of(thinks), 0.12, randf_range(0.5, 1.1)])
		"face":
			var others := range(view.people.size()).filter(func(i: int) -> bool: return i != mind.seat)
			mind.plan.append([face(others.pick_random()), 0.09, randf_range(0.6, 1.6)])
		"away":
			mind.plan.append([_up_of(mind.who), 0.3, randf_range(0.6, 1.5)])
		_:
			_look_around(mind)


## From card to card, and back to one of them.
func _read_hand(mind: Mind) -> void:
	var count: int = view.held_by(mind.seat).size()
	if not count:
		return
	var seat := mind.seat
	var at := randi_range(0, mini(count - 1, 2))
	if randf() < 0.3:
		mind.who.consider(randi_range(0, count - 1), randf_range(0.9, 2.0))
	for i in randi_range(2, 5):
		var which := at
		mind.plan.append([func() -> Variant:
			var held := view.held_by(seat)
			return held[mini(which, held.size() - 1)].global_position if held else null, 0.035, randf_range(0.28, 0.75)])
		at = clampi(at + (1 if randf() < 0.75 else -2), 0, count - 1)


## A few cards on the table, one after the other.
func _study(mind: Mind) -> void:
	var all: Array = view.game.state.view.battlefield
	if all.is_empty():
		mind.plan.append([point(_somewhere()), 0.25, randf_range(0.5, 1.2)])
		return
	var whose: int = all.pick_random().now.controller
	var some := all.filter(func(c: Dictionary) -> bool: return c.now.controller == whose)
	some.shuffle()
	for c: Dictionary in some.slice(0, randi_range(1, 4)):
		mind.plan.append([card(c.id), 0.08, randf_range(0.35, 1.0)])


func _look_around(mind: Mind) -> void:
	var others := _minds.filter(func(m: Mind) -> bool: return m != mind and m.who.is_visible_in_tree())
	match _pick({"you": 3.0, "other": 4.0 if others else 0.0, "table": 2.5, "up": 1.0}):
		"you":
			mind.plan.append([func() -> Variant: return rig.camera.global_position, 0.09, randf_range(1.0, 2.8)])
		"other":
			mind.plan.append([face_of(others.pick_random().who), 0.09, randf_range(0.8, 2.4)])
		"up":
			mind.plan.append([_up_of(mind.who), 0.4, randf_range(0.6, 1.6)])
		_:
			mind.plan.append([point(_somewhere()), 0.25, randf_range(0.7, 1.8)])


func _hand_of(seat: int) -> Callable:
	return func() -> Variant: return view.hand_point(seat)


## Into the air, as one does while thinking.
static func _up_of(who: TableCharacter) -> Callable:
	var by := Vector3(randf_range(0.35, 0.8) * (1 if randf() < 0.5 else -1), randf_range(0.15, 0.5), 1.4)
	return func() -> Variant: return who.face() + who.global_basis * by


static func _somewhere() -> Vector3:
	return Vector3(randf_range(-0.55, 0.55), Look.TABLE_HEIGHT, randf_range(-0.55, 0.55))


static func _pick(ways: Dictionary) -> String:
	var all := 0.0
	for way: String in ways:
		all += ways[way]
	var at := randf() * all
	for way: String in ways:
		at -= ways[way]
		if at < 0:
			return way
	return ways.keys()[-1]


# ---- What the player does ----

## Eyes go to the card that the player drags, and sometimes to one that the mouse rests on.
func _watch_mouse(delta: float) -> void:
	var me: int = view.game.seat
	var dragged := view.dragged()
	if dragged:
		if not _follows.has("card"):
			_follows["card"] = true
			notice(func() -> Variant:
				var one := view.dragged()
				return one.global_position if one else null, 0.03, 6.0, [me], 0.85)
		return
	_follows.erase("card")
	var over := view.pointed_at()
	if over != _hovered:
		_hovered = over
		_hover_time = 0.0
	elif over:
		var before := _hover_time
		_hover_time += delta
		if before < HOVER and _hover_time >= HOVER:
			notice(card(over), 0.08, 0.9, [me, view.game.state.view.waiting_for], 0.35)
