class_name TableLayout
extends RefCounted
## Decides where everything lies on the square table. Places are in the world; a seat's own
## space has +Z towards its player and the origin in the middle of the table.

const TOP := Look.TABLE_HEIGHT + 0.0015

## Turn of each seat around the table, starting with our own. Play goes clockwise.
const TURNS := {1: [0.0], 2: [0.0, PI], 3: [0.0, -PI / 2, PI], 4: [0.0, -PI / 2, PI, PI / 2]}

## Cards on the battlefield are as big as there is room for, between these two.
const MOST := {2: 2.1, 3: 1.75}
const LEAST := {2: 1.25, 3: 1.0}
const GAP := 0.014
## How far the next card of a pile sticks out, for a card of size 1.
const STEP := Vector2(0.01, 0.011)

var players: int
var me: int
## Whether everyone's cards lie so that we can read them, instead of facing their owner.
var facing := false
## Of a card on a pile, or in the air.
var size: float
## Where permanents lie, in a seat's own space: from left to right, and from the front to the back.
var _zone: Dictionary
var _mine: Dictionary
var _theirs: Dictionary


func _init(how_many: int, own_seat: int) -> void:
	players = how_many
	me = own_seat
	if players == 2:
		size = 1.5
		_zone = {"left": -0.75, "right": 0.75, "front": 0.1, "back": 0.8}
		_mine = {"library": Vector2(0.86, 0.87), "graveyard": Vector2(0.86, 0.64), "exile": Vector2(0.86, 0.41), "command": Vector2(-0.9, 0.87), "life": Vector2(-0.9, 0.66)}
		_theirs = {"library": Vector2(0.9, 0.87), "graveyard": Vector2(0.9, 0.64), "exile": Vector2(0.9, 0.41), "command": Vector2(-0.9, 0.87), "life": Vector2(0, 0.905)}
	else:
		# Everyone has a strip that reaches into the corner on their right, like a pinwheel. The others'
		# piles lie along their own edge, so that both corners in front of us are ours.
		size = 1.15
		_zone = {"left": -0.33, "right": 0.76, "front": 0.33, "back": 0.8}
		_mine = {"library": Vector2(0.91, 0.88), "graveyard": Vector2(0.91, 0.7), "exile": Vector2(0.91, 0.52), "command": Vector2(-0.84, 0.86), "life": Vector2(-0.64, 0.86)}
		_theirs = {"library": Vector2(0.21, 0.905), "graveyard": Vector2(0.39, 0.905), "exile": Vector2(0.57, 0.905), "command": Vector2(-0.21, 0.905), "life": Vector2(0, 0.905)}


func turn_of(seat: int) -> float:
	return TURNS[clampi(players, 1, 4)][posmod(seat - me, players)]


func seat_space(seat: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn_of(seat)), Vector3.ZERO)


## Where a seat's permanents lie, in its own space.
func area() -> Rect2:
	return Rect2(_zone.left, _zone.front, _zone.right - _zone.left, _zone.back - _zone.front)


## Where a character sits, looking at the table.
func chair(seat: int) -> Transform3D:
	return side(turn_of(seat))


## The same for any side of the table.
static func side(turn: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO) * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, Look.HALF + Look.FRAME + 0.2))


## A point on the table in this seat's own space, as a point in the world.
func _point(seat: int, at: Vector2, up := 0.0) -> Vector3:
	return seat_space(seat) * Vector3(at.x, TOP + up, at.y)


## A battle is printed sideways, so it also lies like that.
static func is_wide(card: Dictionary) -> bool:
	return card.has("now") and "battle" in card.now.types


## The seat with whose cards this one lies: a battle is attacked in front of the player who protects it.
static func side_of(card: Dictionary) -> int:
	var protector: Variant = card.get("protector")
	return card.now.controller if protector == null else protector


## Which way this player's cards lie.
func _way(seat: int) -> Basis:
	return Basis.IDENTITY if facing else seat_space(seat).basis


## "library", "graveyard", "exile" or "command"; `height` counts cards below this one.
func pile(seat: int, which: String, height := 0.0, face_down := false) -> Transform3D:
	var at: Vector2 = (_mine if seat == me else _theirs)[which]
	var turned := Basis(Vector3.BACK, PI) if face_down else Basis.IDENTITY
	var up := height * Card3D.THICKNESS * size + (Card3D.THICKNESS * size if face_down else 0.0)
	return Transform3D((_way(seat) * turned).scaled(Vector3.ONE * size), _point(seat, at, up))


## Where a player's life total lies: in front of them, and beside our own cards.
func life(seat: int) -> Vector3:
	return _point(seat, (_mine if seat == me else _theirs).life)


## Places for all permanents: {id: {place, count}}. Equal ones lie on a pile, and `count` of the
## top one says how many there are.
func battlefield(view: Dictionary) -> Dictionary:
	var out := {}
	var hosts := {}
	var on_table := {}
	for c: Dictionary in view.battlefield:
		on_table[c.id] = c
	for c: Dictionary in view.battlefield:
		if c.attached_to != null and on_table.has(c.attached_to):
			hosts.get_or_add(c.attached_to, []).append(c)
	var fighting := {}
	for a: Dictionary in view.combat:
		fighting[a.attacker] = true
		for b: int in a.blockers:
			fighting[b] = true
	for seat in players:
		var creatures: Array = []
		var battles: Array = []
		var lands: Array = []
		var others: Array = []
		for c: Dictionary in view.battlefield:
			if side_of(c) != seat or (c.attached_to != null and on_table.has(c.attached_to)):
				continue
			var types: Array = c.now.types
			_add_to_row(battles if "battle" in types else creatures if "creature" in types else lands if "land" in types else others, c, hosts, fighting)
		for row: Array in [creatures, battles, lands, others]:
			row.sort_custom(func(a: Array, b: Array) -> bool: return String(a[0].now.name) < String(b[0].now.name) if a[0].now.name != b[0].now.name else a[0].id < b[0].id)
		_lay_row(out, _bring_together(creatures, view) + battles, seat, true, hosts, fighting)
		_lay_row(out, lands + others, seat, false, hosts, fighting)
	return out


## Those that attack as a band lie side by side, and so do two that are paired.
static func _bring_together(row: Array, view: Dictionary) -> Array:
	var out := []
	for group: Array in row:
		if group in out:
			continue
		var band := TableGame.band_of(view, group[0].id)
		if band.is_empty() and group[0].get("paired_with") != null:
			band = [group[0].id, group[0].paired_with]
		out.append_array(row.filter(func(other: Array) -> bool: return other[0].id in band) if band else [group])
	return out


func _add_to_row(row: Array, card: Dictionary, hosts: Dictionary, fighting: Dictionary) -> void:
	if not hosts.has(card.id) and not fighting.has(card.id):
		for group: Array in row:
			var first: Dictionary = group[0]
			if not hosts.has(first.id) and not fighting.has(first.id) and _alike(first, card):
				group.append(card)
				return
	row.append([card])


static func _alike(a: Dictionary, b: Dictionary) -> bool:
	return a.now.name == b.now.name and a.now.name != "" and a.tapped == b.tapped and a.sick == b.sick and a.damage == b.damage \
		and a.counters == b.counters and a.now.power == b.now.power and a.now.toughness == b.now.toughness and a.token == b.token \
		and a.has("phased_out") == b.has("phased_out") and a.get("paired_with") == null and b.get("paired_with") == null \
		and a.get("lights", []) == b.get("lights", []) and a.get("stickers", []) == b.get("stickers", [])


## Lays piles side by side along a player's edge of the table, near the middle or near the player.
func _lay_row(out: Dictionary, row: Array, seat: int, in_front: bool, hosts: Dictionary, fighting: Dictionary) -> void:
	if row.is_empty():
		return
	var space := seat_space(seat)
	# Cards that we can read lie across the row of someone who sits at the side.
	var across := facing and absf(space.basis.x.x) < 0.5
	var sticks_out := STEP.y if across else STEP.x
	var piles := 0.0
	for group: Array in row:
		piles += mini(group.size() - 1, 5) * sticks_out
	# The size does not depend on what is tapped, so that cards do not grow and shrink all the time.
	var usual := lerpf(Card3D.WIDTH, Card3D.HEIGHT, 0.75 if across else 0.35)
	var all := piles
	for group: Array in row:
		all += usual if not is_wide(group[0]) else Card3D.WIDTH if across else Card3D.HEIGHT
	var room: float = _zone.right - _zone.left
	var fits := (room - (row.size() - 1) * GAP) / all
	var many := clampi(players, 2, 3)
	var big := clampf(snappedf(fits - 0.02, 0.05), LEAST[many], MOST[many])
	var deep: float = _zone.back - _zone.front
	# Also a card that is turned has to fit between the front and the back.
	big = minf(big, (deep - GAP) / 2 / Card3D.HEIGHT)

	var lengths: Array[float] = []
	var total := -GAP
	for group: Array in row:
		var lies_long := (_turns_of(group[0], seat) % 2 != 0) != across
		lengths.append(((Card3D.HEIGHT if lies_long else Card3D.WIDTH) + mini(group.size() - 1, 5) * sticks_out) * big)
		total += lengths[-1] + GAP
	var last := lengths[-1]
	var squeeze := minf(1.0, (room - last) / maxf(total - last, 0.001))
	total = (total - last) * squeeze + last
	# In the middle in front of the player, for as long as there is room.
	var x: float = clampf(-total / 2, _zone.left, maxf(_zone.left, _zone.right - total))
	var half := Card3D.HEIGHT * big / 2
	var z: float = _zone.front + half if in_front else _zone.back - half
	var way := _way(seat)
	# Where cards must overlap, the title of the lower one stays free.
	var forward := (space.basis.x * Vector3(1, 0, 1)).dot(Vector3.ONE) > 0
	for i in row.size():
		var group: Array = row[i]
		var first: Dictionary = group[0]
		var under: Array = hosts.get(first.id, [])
		var level := (i if forward else row.size() - 1 - i) % 24 * 0.6 if squeeze < 1 else 0.0
		var ahead := 0.03 if fighting.has(first.id) else 0.0
		var middle := space * Vector3(x + lengths[i] / 2, TOP, z - ahead)
		var pile_size := mini(group.size() - 1, 5)
		for k in group.size():
			var up := (k + under.size() * 2 + level) * Card3D.THICKNESS * big
			var by := way * Vector3(STEP.x, 0, STEP.y) * big * (mini(k, 5) - pile_size / 2.0)
			out[group[k].id] = _placed(way, _turns_of(group[k], seat), big, middle + by + Vector3(0, up, 0), group.size() if k == group.size() - 1 else 0)
		for k in under.size():
			var up := (under.size() - k - 1) * 2 * Card3D.THICKNESS * big
			var by := way * Vector3(0.012, 0, -0.024 * big) * (k + 1)
			out[under[k].id] = _placed(way, _turns_of(under[k], seat), big, middle + by + Vector3(0, up, 0), 0)
		x += (lengths[i] + GAP) * squeeze


## How many quarter turns to the right a permanent lies turned.
func _turns_of(card: Dictionary, seat: int) -> int:
	# Cards that face us would stand on their head before whoever sits at the right if they turned to the
	# right as well, so there they turn to the left.
	var tap := -1 if facing and seat_space(seat).basis.z.x > 0.5 else 1
	return int(card.tapped) * tap + int(is_wide(card))


static func _placed(way: Basis, turns: int, big: float, at: Vector3, count: int) -> Dictionary:
	var turned := way * Basis(Vector3.UP, -PI / 2 * turns)
	return {"place": Transform3D(turned.scaled(Vector3.ONE * big), at), "count": count}


## What the name at the left and the question at the right cover of the lower edge of the screen, see Hud.
const PLATE := 236.0
const QUESTION := 322.0

## A fan of `count` cards in front of the camera, for one's own hand. `down` from 0 to 1 makes room to
## see the table; `raised` is for the card under the mouse.
static func hand(camera: Camera3D, index: float, count: int, raised: bool, down := 0.0) -> Transform3D:
	const DISTANCE := 0.8
	const SCALE := 0.92
	var screen := camera.get_viewport().get_visible_rect().size
	var half := DISTANCE * tan(deg_to_rad(camera.fov) / 2)
	var wide := half * screen.aspect()
	var card := Card3D.WIDTH * SCALE
	# Between the name and the question, and in the middle of the screen if it fits.
	var left := -wide * (1 - 2 * PLATE / screen.x)
	var right := maxf(wide * (1 - 2 * QUESTION / screen.x), left + card * 2.5)
	var spacing := minf(minf(0.079, 0.8 / maxf(count, 1)), (right - left - card) / maxf(count - 1, 1))
	var reach := (spacing * (count - 1) + card) / 2
	var middle := clampf(0.0, left + reach, maxf(left + reach, right - reach))
	var from_middle := index - (count - 1) / 2.0
	var lean := from_middle * minf(0.035, 0.3 / maxf(count, 1))
	var at := Vector3(middle + from_middle * spacing, -half + 0.026 - down * 0.028 - absf(from_middle * lean) * 0.09, -DISTANCE + index * 0.0014)
	var scale := SCALE
	if raised:
		at += Vector3(0, 0.088, 0.05)
		scale = 1.25
		lean = 0
	var facing_us := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	return camera.global_transform * Transform3D((Basis(Vector3.BACK, -lean) * facing_us).scaled(Vector3.ONE * scale), at)


## How large the cards are that others hold.
const HELD := 0.7

## Cards that others hold, as a fan of backs. One of them can be pulled up, from 0 to 1.
static func held(fan: Transform3D, index: int, count: int, lifted := 0.0) -> Transform3D:
	var from_middle := index - (count - 1) / 2.0
	var angle := from_middle * minf(0.17, 1.15 / maxf(count, 1))
	# The backs look along +Z of the fan, so the fronts look at whoever holds them.
	var fronts := Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN)
	const PIVOT := 0.075
	var turned := Transform3D(Basis(Vector3.BACK, -angle), Vector3(0, -PIVOT, 0)) * Transform3D(fronts, Vector3(0, PIVOT + 0.022 * lifted, (index - count / 2.0) * 0.0012))
	turned.basis = turned.basis.scaled_local(Vector3.ONE * HELD)
	return fan * turned


## What is on the stack floats over the table, where it hides the fewest cards.
func stack(camera: Camera3D, index: int, count: int, wide := false) -> Transform3D:
	var middle := Vector3(0.56 if players == 2 else 0.0, Look.TABLE_HEIGHT + 0.13, 0)
	var turned := camera.global_basis * Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN) * Basis(Vector3.UP, -PI / 2 * int(wide))
	var from_middle := index - (count - 1) / 2.0
	var at := middle + camera.global_basis * Vector3(from_middle * minf(0.155, 0.75 / count), 0, index * 0.004)
	return Transform3D(turned.scaled_local(Vector3.ONE * 1.4), at)
