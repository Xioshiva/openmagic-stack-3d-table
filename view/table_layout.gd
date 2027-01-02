class_name TableLayout
extends RefCounted
## Decides where everything lies on the table, whose shape depends on the number of players: see TableShape. Places are
## in the world; a seat's own space has +Z towards its player, and the cloth ends there at Look.HALF.

const TOP := Look.TABLE_HEIGHT + 0.0015
const GAP := 0.014
## How far the next card of a pile sticks out, for a card of size 1.
const STEP := Vector2(0.01, 0.011)
## How far what flies hovers over the cloth, for a card of size 1.
const HOVER := 0.02
## How deep a row is that stands in the middle before a player.
const ROW := 0.215

var players: int
var me: int
var shape: TableShape
## Whether everyone's cards lie so that we can read them, instead of facing their owner.
var facing := false
## Of a card on a pile, or in the air.
var size: float
## How wide the whole stack can be, with up to eight cards and with more, as a part of the picture's height.
const STACK_WIDE := [0.72, 0.9]
const STACK_GAP := 1.06
## Whether the middle of the table is needed for a fight.
var in_fight := false
## How high a card on the stack is, as a part of the picture's height.
var stack_high: float:
	get: return 0.15 if in_fight else 0.21


func _init(how_many: int, own_seat: int) -> void:
	players = how_many
	me = own_seat
	shape = TableShape.of(players)
	size = shape.size


## How many seats after ours this one is, the way turns go.
func place_of(seat: int) -> int:
	return posmod(seat - me, players)


func turn_of(seat: int) -> float:
	return shape.turns[place_of(seat)]


func seat_space(seat: int) -> Transform3D:
	return shape.seats[place_of(seat)]


## Where a seat's permanents lie, in its own space.
func area(seat: int) -> Rect2:
	return shape.fields[place_of(seat)]


## Where a character sits, looking at the table.
func chair(seat: int) -> Transform3D:
	return shape.chair(place_of(seat))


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


## Which way this player's cards lie in a row on the part of the table of `where`. They always lie straight in the
## row, as upright as that allows for whoever is to read them.
func _way(seat: int, where := seat) -> Basis:
	var row := turn_of(where)
	return Basis(Vector3.UP, row + _quarters(row, 0.0 if facing else turn_of(seat)) * PI / 2)


## How many quarter turns to the left come closest to the way from one direction to another.
static func _quarters(from: float, to: float) -> int:
	return roundi(angle_difference(from, to) / (PI / 2))


## "library", "graveyard", "exile" or "command"; `height` counts cards below this one.
func pile(seat: int, which: String, height := 0.0, face_down := false) -> Transform3D:
	var at: Vector2 = shape.piles[place_of(seat)][which]
	var turned := Basis(Vector3.BACK, PI) if face_down else Basis.IDENTITY
	var up := height * Card3D.THICKNESS * size + (Card3D.THICKNESS * size if face_down else 0.0)
	return Transform3D((_way(seat) * turned).scaled(Vector3.ONE * size), _point(seat, at, up))


## Where a player's life total lies: in front of them, and beside our own cards.
func life(seat: int) -> Vector3:
	return _point(seat, shape.piles[place_of(seat)].life)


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
	# Whoever fights or is picked for it does not lie on a pile.
	var fighting := {}
	for id: int in view.get("picked", []):
		fighting[id] = true
	var before := {}  # attacker: the seat in front of which it stands
	for a: Dictionary in view.combat:
		fighting[a.attacker] = true
		for b: int in a.blockers:
			fighting[b] = true
		if players > 2:
			if a.defender.has("player"):
				before[a.attacker] = a.defender.player
			elif on_table.has(a.defender.object):
				before[a.attacker] = side_of(on_table[a.defender.object])
	var on_side: Array[Array] = []
	on_side.resize(players)
	for c: Dictionary in view.battlefield:
		if c.attached_to == null or not on_table.has(c.attached_to):
			on_side[side_of(c)].append(c)
	var attackers := {}  # [seat in front of which they stand, whose they are]: rows
	for seat in players:
		var creatures: Array = []
		var battles: Array = []
		var lands: Array = []
		var others: Array = []
		for c: Dictionary in on_side[seat]:
			if before.has(c.id):
				_add_to_row(attackers.get_or_add([before[c.id], seat], []), c, hosts, fighting)
				continue
			var types: Array = c.now.types
			_add_to_row(battles if "battle" in types else creatures if "creature" in types else lands if "land" in types else others, c, hosts, fighting)
		for row: Array in [creatures, battles, lands, others]:
			row.sort_custom(_by_name)
		_lay_row(out, _bring_together(creatures, view) + battles, seat, true, hosts, fighting)
		_lay_row(out, lands + others, seat, false, hosts, fighting)
	for key: Array in attackers:
		var row: Array = attackers[key]
		row.sort_custom(_by_name)
		row = _bring_together(row, view)
		var middle := shape.middles[place_of(key[0])]
		if not attackers.keys().all(func(other: Array) -> bool: return other[0] == key[0]):
			_lay_row(out, row, key[0], true, hosts, {}, middle, 1, key[1])
			continue
		# Nobody else is attacked, so the whole middle is free for them.
		middle = shape.alone[place_of(key[0])]
		var in_a_row := maxi(1, floori((middle.size.x + GAP) / (Card3D.HEIGHT * shape.least + GAP)))
		if row.size() <= in_a_row:
			_lay_row(out, row, key[0], true, hosts, {}, Rect2(middle.position.x, middle.end.y - ROW, middle.size.x, ROW), 1, key[1])
		else:
			# Rather two rows than cards that hide each other
			var half := Vector2(middle.size.x, middle.size.y / 2)
			var first := ceili(row.size() / 2.0)
			_lay_row(out, row.slice(0, first), key[0], true, hosts, {}, Rect2(middle.position + Vector2(0, half.y), half), 1, key[1])
			_lay_row(out, row.slice(first), key[0], true, hosts, {}, Rect2(middle.position, half), 1, key[1])
	return out


static func _by_name(a: Array, b: Array) -> bool:
	return String(a[0].now.name) < String(b[0].now.name) if a[0].now.name != b[0].now.name else a[0].id < b[0].id


## The player on whose part of the table this point is, or before whom it is in the middle, or -1.
func seat_on(place: Vector3) -> int:
	if shape.beside(Vector2(place.x, place.z)) > 0:
		return -1
	var out := -1
	var nearest := 0.08
	for seat in players:
		var there := seat_space(seat).affine_inverse() * place
		var at := Vector2(there.x, there.z)
		# As far as the edge, where the piles lie. Two players share the whole table.
		var own := area(seat)
		own.size.y = 1.2
		if players == 2:
			own = own.grow_individual(1, 0, 1, 0)
		var parts: Array = [own, shape.middles[place_of(seat)]]
		parts.append_array(shape.piles[place_of(seat)].values().map(func(pile: Vector2) -> Rect2: return Rect2(pile, Vector2.ZERO).grow(0.05)))
		for part: Rect2 in parts:
			var far := at.distance_to(at.clamp(part.position, part.end))
			if part.has_area() and far < nearest:
				nearest = far
				out = seat
	return out


## Those that attack as a band lie side by side, and so do two that are paired.
static func _bring_together(row: Array, view: Dictionary) -> Array:
	if not view.combat.any(func(a: Dictionary) -> bool: return a.get("band") != null) and not row.any(func(group: Array) -> bool: return group[0].get("paired_with") != null):
		return row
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
		and a.now.get("keywords") == b.now.get("keywords") and a.now.get("restrictions") == b.now.get("restrictions") \
		and a.now.get("given", []).size() == b.now.get("given", []).size() and a.get("lights", []) == b.get("lights", []) and a.get("stickers", []) == b.get("stickers", [])


## Lays piles side by side along a player's edge of the table, near the middle or near the player. `zone` has
## room for so many `rows`. With another one than the player's own, they can be the cards of somebody else.
func _lay_row(out: Dictionary, row: Array, seat: int, in_front: bool, hosts: Dictionary, fighting: Dictionary, zone := area(seat), rows := 2, owner := seat) -> void:
	if row.is_empty():
		return
	var space := seat_space(seat)
	var way := _way(owner, seat)
	# Cards that we can read lie across the row of someone who sits at the side, and so do attackers from there.
	var across := absf(space.basis.x.dot(way.x)) < 0.5
	var sticks_out := STEP.y if across else STEP.x
	var piles := 0.0
	for group: Array in row:
		piles += mini(group.size() - 1, 5) * sticks_out
	# The size does not depend on what is tapped, so that cards do not grow and shrink all the time.
	var usual := lerpf(Card3D.WIDTH, Card3D.HEIGHT, 0.75 if across else 0.35)
	var all := piles
	for group: Array in row:
		all += usual if not is_wide(group[0]) else Card3D.WIDTH if across else Card3D.HEIGHT
	var room := zone.size.x
	var fits := (room - (row.size() - 1) * GAP) / all
	var big := clampf(snappedf(fits - 0.02, 0.05), shape.least, shape.most)
	# Also a card that is turned has to fit between the front and the back.
	big = minf(big, (zone.size.y - GAP) / rows / Card3D.HEIGHT)

	var lengths: Array[float] = []
	var total := -GAP
	for group: Array in row:
		var lies_long := (_turns_of(group[0], owner) % 2 != 0) != across
		lengths.append(((Card3D.HEIGHT if lies_long else Card3D.WIDTH) + mini(group.size() - 1, 5) * sticks_out) * big)
		total += lengths[-1] + GAP
	var last := lengths[-1]
	var squeeze := minf(1.0, (room - last) / maxf(total - last, 0.001))
	total = (total - last) * squeeze + last
	# In the middle in front of the player, for as long as there is room.
	var x: float = clampf(-total / 2, zone.position.x, maxf(zone.position.x, zone.end.x - total))
	var half := Card3D.HEIGHT * big / 2
	var z := zone.end.y - half if rows == 1 or not in_front else zone.position.y + half
	# Where cards must overlap, the title of the lower one stays free.
	var forward := (space.basis.x * Vector3(1, 0, 1)).dot(Vector3.ONE) > 0
	for i in row.size():
		var group: Array = row[i]
		var first: Dictionary = group[0]
		var under: Array = hosts.get(first.id, [])
		var level := (i if forward else row.size() - 1 - i) % 24 * 0.6 if squeeze < 1 else 0.0
		# Where cards overlap, it would hide the title of the next one.
		if squeeze == 1 and CardPowers.of(first) & CardPowers.FLYING:
			level = HOVER / Card3D.THICKNESS
		var ahead := 0.03 if fighting.has(first.id) and players == 2 else 0.0
		var middle := space * Vector3(x + lengths[i] / 2, TOP, z - ahead)
		var pile_size := mini(group.size() - 1, 5)
		for k in group.size():
			var up := (k + under.size() * 2 + level) * Card3D.THICKNESS * big
			var by := way * Vector3(STEP.x, 0, STEP.y) * big * (mini(k, 5) - pile_size / 2.0)
			out[group[k].id] = _placed(way, _turns_of(group[k], owner), big, middle + by + Vector3(0, up, 0), group.size() if k == group.size() - 1 else 0)
		for k in under.size():
			var up := (under.size() - k - 1) * 2 * Card3D.THICKNESS * big
			var by := way * Vector3(0.012, 0, -0.024 * big) * (k + 1)
			out[under[k].id] = _placed(way, _turns_of(under[k], owner), big, middle + by + Vector3(0, up, 0), 0)
		x += (lengths[i] + GAP) * squeeze


## How many quarter turns to the right a permanent lies turned.
func _turns_of(card: Dictionary, seat: int) -> int:
	# Cards that face us would stand on their head before whoever sits at the right if they turned to the
	# right as well, so there they turn to the left.
	var tap := -1 if facing and _quarters(0, turn_of(seat)) == 1 else 1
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


## Where somebody who is out has put down their cards, as a fan with the backs up: beside their life if only two play.
## With more, their permanents are gone, and the cards lie there.
func laid_down(seat: int) -> Transform3D:
	var at := Vector2(0.47, 0.9) if players == 2 else Vector2(0, 0.73)
	return Transform3D(seat_space(seat).basis * Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), _point(seat, at, 0.006))


## From above nobody is there to hold cards, so those that we may see lie open in a row over that player's part of the table.
func open_hand(seat: int, index: int, count: int) -> Transform3D:
	const SIZE := 1.5
	var field := area(seat)
	var middle := seat_space(seat) * Vector3(field.get_center().x, TOP + 0.1, field.get_center().y)
	var wide := field.size.x if absf(seat_space(seat).basis.x.x) > 0.5 else field.size.y
	var step := minf(Card3D.WIDTH * SIZE + GAP, (wide - Card3D.WIDTH * SIZE) / maxi(count - 1, 1))
	return Transform3D(Basis.from_scale(Vector3.ONE * SIZE), middle + Vector3((index - (count - 1) / 2.0) * step, index * 0.002, 0))


## What is on the stack floats over the middle of the table, as large as in a hand: the first thing at the left, and what
## resolves next at the right, before the others. Two players have cards in the middle, so there it begins at the right.
## The middle belongs to attackers in a fight, and then it is smaller and above the table.
func stack(camera: Camera3D, index: int, count: int, wide := false) -> Transform3D:
	var eye := camera.global_transform
	var middle := Vector3(0.56 if players == 2 else 0.0, Look.TABLE_HEIGHT, 0)
	middle += (eye.origin - middle).normalized() * 0.34
	# How high the picture is there, in metres.
	var high := 2 * tan(deg_to_rad(camera.fov) / 2) * (middle - eye.origin).dot(-eye.basis.z)
	var step := high * stack_high * Card3D.WIDTH / Card3D.HEIGHT * STACK_GAP * stack_seen(count)
	var from_middle := index - (count - 1) / 2.0
	if in_fight:
		middle = eye * Vector3(0.34 * high, 0.3 * high, eye.basis.z.dot(middle - eye.origin))
		from_middle = index - count + 1
	elif players == 2:
		from_middle = index - (count - 1) / 2.0 * (1 + signf(eye.basis.x.x))
	var turned := eye.basis * Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN) * Basis(Vector3.UP, -PI / 2 * int(wide))
	return Transform3D(turned.scaled_local(Vector3.ONE * high * stack_high / Card3D.HEIGHT), middle + eye.basis * Vector3(from_middle * step, 0, index * 0.006))


## How much of its width each card on the stack shows, from 0 to 1, when there are this many.
func stack_seen(count: int) -> float:
	var one := stack_high * Card3D.WIDTH / Card3D.HEIGHT
	return minf(1.0, (STACK_WIDE[int(count > 8)] - one) / one / STACK_GAP / maxi(count - 1, 1))
