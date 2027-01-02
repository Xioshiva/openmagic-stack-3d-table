class_name TableLayout
extends RefCounted
## Decides where everything lies on the table, whose shape depends on the number of players: see TableShape, and Quarters
## for the essential view. From above, everything lies as it does for one's own seat. Places are in the world; a seat's own
## space has +Z towards its player, and the cloth ends there at Look.HALF.

const TOP := Look.TABLE_HEIGHT + 0.0015
const GAP := 0.014
## How far what flies hovers over the cloth, for a card of size 1.
const HOVER := 0.02
## The room around the middle of a life total in which no card may lie.
const LIFE := 0.078
## In so many rows at most stand those who attack the same player.
const MOST_ROWS := 3
## How far an aura or equipment looks out from under its creature, for a card of size 1.
const UNDER := 0.024
## How far those who fight step forward, if they stay on their own side.
const FORWARD := 0.03
## In the views from above: how much a card shows at least that lies under the next, if there is not enough room. See
## Quarters.EASY.
const SHOWS := 0.5

var players: int
var me: int
## The names of the piles that this game has.
var piles: Array[String] = Quarters.PILES.duplicate()
var shape: TableShape:
	set(now):
		shape = now
		size = shape.size
## In the view from above: where everything is on the screen. Otherwise null.
var above: FromAbove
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
## In the views from above: the middle of the stack on the screen, and for what it was chosen, see `make_room`.
var _stack_at := Vector2.ZERO
var _stack_for := []


func _init(how_many: int, own_seat: int) -> void:
	players = how_many
	me = own_seat
	shape = TableShape.of(players)


## Whether the cards lie on the board of the essential view.
func is_flat() -> bool:
	return shape is Quarters


## With more than two players, attackers step in front of whoever they attack. In the essential view there is no room for
## that, and arrows show it.
func go_to_defender() -> bool:
	return players > 2 and not is_flat()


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


## The whole part of the table that belongs to a seat, in its own space.
func ground(seat: int) -> Rect2:
	return shape.ground(place_of(seat))


## Where a character sits, looking at the table.
func chair(seat: int) -> Transform3D:
	return shape.chair(place_of(seat))


## A point on the table in this seat's own space, as a point in the world.
func _point(seat: int, at: Vector2, up := 0.0) -> Vector3:
	return seat_space(seat) * Vector3(at.x, TOP + up, at.y)


## A battle is printed sideways, so it also lies like that. What it does is on an upright card, see CardBook.as_ability.
static func is_wide(card: Dictionary) -> bool:
	return card.has("now") and "battle" in card.now.types and not card.has("says")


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
	var at := _spot(seat, which)
	var turned := Basis(Vector3.BACK, PI) if face_down else Basis.IDENTITY
	var up := height * Card3D.THICKNESS * size + (Card3D.THICKNESS * size if face_down else 0.0)
	return Transform3D((_way(seat) * turned).scaled(Vector3.ONE * size), _point(seat, at, up))


## Where a pile lies in this seat's own space. Above each other, cards that lie across the seat need less room.
func _spot(seat: int, which: String) -> Vector2:
	var all := shape.piles[place_of(seat)]
	var at: Vector2 = all[which]
	if not is_flat() and _lies_across(seat, seat):
		var end: float = all.library.y + Card3D.HEIGHT * size / 2
		at.y = end - (end - at.y) * (Card3D.WIDTH * size + 0.016) / (Card3D.HEIGHT * size + 0.016)
	return at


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
		if go_to_defender():
			if a.defender.has("player"):
				before[a.attacker] = a.defender.player
			elif on_table.has(a.defender.object):
				before[a.attacker] = side_of(on_table[a.defender.object])
	var on_side: Array[Array] = []
	on_side.resize(players)
	for c: Dictionary in view.battlefield:
		if c.attached_to == null or not on_table.has(c.attached_to):
			on_side[side_of(c)].append(c)
	var parts: Array[Array] = []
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
		parts.append([_bring_together(creatures, view) + battles, others, lands])
	if is_flat():
		_lay_parts(out, parts, hosts, fighting)
	else:
		for seat in players:
			_lay_field(out, seat, parts[seat], hosts, fighting)
	for key: Array in attackers:
		var row: Array = attackers[key]
		row.sort_custom(_by_name)
		row = _bring_together(row, view)
		var middle := shape.middles[place_of(key[0])]
		if not attackers.keys().all(func(other: Array) -> bool: return other[0] == key[0]):
			_lay_row(out, row, key[0], hosts, {}, middle, key[1])
			continue
		# Nobody else is attacked, so the whole middle is free for them, in as many rows as make them the largest.
		middle = shape.alone[place_of(key[0])]
		var rows := 1
		var largest := 0.0
		for count in range(1, mini(row.size(), MOST_ROWS) + 1):
			var one := Rect2(middle.position, middle.size / Vector2(1, count))
			var big := _fits(row.slice(0, ceili(float(row.size()) / count)), key[0], key[1], one)
			if big > largest:
				largest = big
				rows = count
		var each := ceili(float(row.size()) / rows)
		var deep := middle.size.y / rows
		for i in rows:
			_lay_row(out, row.slice(i * each, (i + 1) * each), key[0], hosts, {}, Rect2(middle.position.x, middle.end.y - (i + 1) * deep, middle.size.x, deep), key[1])
	return out


static func _by_name(a: Array, b: Array) -> bool:
	return String(a[0].now.name) < String(b[0].now.name) if a[0].now.name != b[0].now.name else a[0].id < b[0].id


## The player on whose part of the table this point is, or before whom it is in the middle, or -1.
func seat_on(place: Vector3) -> int:
	if is_flat():
		var there := (shape as Quarters).place_at(Vector2(place.x, place.z))
		return posmod(me + there, players) if there >= 0 else -1
	if shape.beside(Vector2(place.x, place.z)) > 0:
		return -1
	var out := -1
	var nearest := 0.04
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
	# How long something has been there only matters for creatures.
	var as_old: bool = a.sick == b.sick or not "creature" in a.now.types and not "creature" in b.now.types
	return a.now.name == b.now.name and a.now.name != "" and a.tapped == b.tapped and as_old and a.damage == b.damage \
		and a.counters == b.counters and a.now.power == b.now.power and a.now.toughness == b.now.toughness and a.token == b.token \
		and a.has("phased_out") == b.has("phased_out") and a.get("paired_with") == null and b.get("paired_with") == null \
		and a.now.get("keywords") == b.now.get("keywords") and a.now.get("restrictions") == b.now.get("restrictions") \
		and a.now.get("given", []).size() == b.now.get("given", []).size() and a.get("lights", []) == b.get("lights", []) and a.get("stickers", []) == b.get("stickers", [])


## In the essential view: what everybody has, as [creatures, other things, lands] for each seat. All cards are equally large,
## as large as everybody's part allows.
func _lay_parts(out: Dictionary, parts: Array[Array], hosts: Dictionary, fighting: Dictionary) -> void:
	var board := shape as Quarters
	var all: Array[Rows] = []
	for part: Array in parts:
		all.append(Rows.new(part, board, hosts))
	var high := board.largest()
	while _fit_all(all, high) < (1.0 if high >= Quarters.EASY else SHOWS) and high > Quarters.LOWEST:
		high = maxf(high * 0.96, Quarters.LOWEST)
	size = high * board.dot / Card3D.HEIGHT
	for seat in players:
		var place := place_of(seat)
		var lines := all[seat].lines
		board.put_piles(place, lines, piles)
		# The rows of a player have the same middle.
		var middle := board.in_space(place, Vector2((lines.from.max() + lines.to.min()) / 2, 0)).x
		for i: int in all[seat].rows:
			var ends := [board.in_space(place, Vector2(lines.from[i], lines.high[i])), board.in_space(place, Vector2(lines.to[i], lines.high[i]))]
			var zone := Rect2(minf(ends[0].x, ends[1].x), ends[0].y, absf(ends[1].x - ends[0].x), size * Card3D.HEIGHT)
			_lay_row(out, all[seat].rows[i], seat, hosts, fighting, zone, seat, Vector3(size, ends[0].y, middle))


## Around the table: what one player has, as [creatures, other things, lands]. Their cards are equally large, and as large as
## their own field allows, whatever the others have: the creatures in front, and the lands at the edge.
func _lay_field(out: Dictionary, seat: int, part: Array, hosts: Dictionary, fighting: Dictionary) -> void:
	var place := place_of(seat)
	shape.taken[place] = _taken(seat)
	# For cards that lie along the row, it does not matter what looks out behind them.
	var across := _lies_across(seat, seat)
	var up := seat_space(seat).basis.inverse() * _way(seat) * Vector3.FORWARD
	shape.away[place] = up.z > 0.5
	var rows := Rows.new(part, shape, hosts, across, 0.65)
	var high := shape.most * Card3D.HEIGHT
	var lowest := shape.least * Card3D.HEIGHT
	while rows.fit(shape, place, high, 0) < 1 and high > lowest:
		high = maxf(high * 0.97, lowest)
	var lines := rows.lines
	# The rows of a player have the same middle, as far as the piles allow.
	var middle: float = (lines.from.max() + lines.to.min()) / 2
	for i: int in rows.rows:
		var zone := Rect2(lines.from[i], lines.high[i] - high / 2, lines.to[i] - lines.from[i], high)
		_lay_row(out, rows.rows[i], seat, hosts, fighting, zone, seat, Vector3(high / Card3D.HEIGHT, lines.high[i], middle))


## Where a pile or the life total covers a part of this seat's own space.
func _taken(seat: int) -> Array:
	var half := Vector2(Card3D.WIDTH, Card3D.HEIGHT) * size / 2
	if _lies_across(seat, seat):
		half = Vector2(half.y, half.x)
	var out := piles.map(func(which: String) -> Rect2: return Rect2(_spot(seat, which) - half, half * 2))
	out.append(Rect2(shape.piles[place_of(seat)].life, Vector2.ZERO).grow(LIFE))
	return out


## Whether the cards of `owner` lie along their row before this seat, as those of whoever sits at the side do when we can
## read them.
func _lies_across(owner: int, seat: int) -> bool:
	return absf(seat_space(seat).basis.x.dot(_way(owner, seat).x)) < 0.5


## Chooses rows for everybody, for cards that are so high. Returns how much of each card shows at least, from 0 to 1.
func _fit_all(all: Array[Rows], high: float) -> float:
	var shows := 1.0
	for seat in players:
		shows = minf(shows, all[seat].fit(shape, place_of(seat), high, piles.size()))
	return shows


## Finds out in which rows the cards of one player lie best.
class Rows:
	## The line and what lies on it
	var rows := {}
	var lines: TableShape.Lines
	## So few piles never lie on each other, and there is room for all of them to be tapped.
	const FEW := 3
	## Creatures, other things, lands, and the last two together
	var _kinds: Array[Array] = []
	## How long the first so many piles of each kind are together, for cards that are one pixel high.
	var _long: Array[PackedFloat32Array] = []
	## How far the cards that are attached to each pile look out, in the same way.
	var _above: Array[PackedFloat32Array] = []
	var _gap: float
	var _shows := 0.0

	## `across` and `upright` as in `_usual`
	func _init(part: Array, board: TableShape, hosts: Dictionary, across := false, upright := 0.3) -> void:
		_gap = GAP / board.dot
		_kinds.assign([part[0], part[1], part[2], part[1] + part[2]])
		for kind in _kinds:
			var few := kind.size() <= FEW and not board.front_is_free()
			var long := PackedFloat32Array([0.0])
			var above := PackedFloat32Array()
			for group: Array in kind:
				var one := TableLayout._usual(group, across, 0.0 if few else upright) + mini(group.size() - 1, 5) * (board.step.y if across else board.step.x)
				long.append(long[-1] + one / Card3D.HEIGHT)
				above.append(0.0 if across else hosts.get(group[0].id, []).size() * UNDER / Card3D.HEIGHT)
			_long.append(long)
			_above.append(above)

	## Chooses the best rows for cards that are so high, in the unit of `board.lines`: the creatures towards the middle, and the lands at the
	## outer edge. Returns how much of each card shows at least, from 0 to 1.
	func fit(board: TableShape, place: int, high: float, piles: int) -> float:
		_shows = -1
		for count: int in board.line_counts(place, high, _kinds.slice(0, 3).filter(func(kind: Array) -> bool: return not kind.is_empty()).size()):
			for front in range(1 if _kinds[0] or not board.front_is_free() else 0, count + 1):
				var back := count - front
				for lands in range(1 if _kinds[2] else 0, back + 1 if _kinds[2] else 1):
					_try(board, place, high, piles, [[0, back, front], [1, lands, back - lands], [2, 0, lands]])
				_try(board, place, high, piles, [[0, back, front], [3, 0, back]])
				if _shows == 1:
					return 1
		if _shows < 0 and high <= board.least * Card3D.HEIGHT / board.dot + 0.001:
			# All in one line, as in a hand that is much too full.
			_kinds = [[], [], _kinds[2] + _kinds[1] + _kinds[0], []]
			_long[2] = _joined(_long[2], _joined(_long[1], _long[0]))
			_above[2] = _above[2] + _above[1] + _above[0]
			_try(board, place, high, piles, [[0, 1, 0], [1, 1, 0], [2, 0, 1]])
		return _shows

	static func _joined(first: PackedFloat32Array, then: PackedFloat32Array) -> PackedFloat32Array:
		var out := first.duplicate()
		for i in range(1, then.size()):
			out.append(first[-1] + then[i])
		return out

	## Each of `ways` is which kind, the first line for it, and how many lines it may have.
	func _try(board: TableShape, place: int, high: float, piles: int, ways: Array) -> void:
		var now := {}
		var long := {}
		# The lines where cards may lie on each other a little, see `TableShape.has_to_show`
		var behind: Array[int] = []
		var above := PackedFloat32Array()
		above.resize(ways[0][1] + ways[0][2])
		for way: Array in ways:
			var kind := _kinds[way[0]]
			if kind and not way[2]:
				return
			var each := ceili(float(kind.size()) / maxi(way[2], 1))
			for i: int in way[2]:
				var row := kind.slice(i * each, (i + 1) * each)
				if not row:
					break
				var line: int = way[1] + i
				now[line] = row
				if way[0] > 0 and row.size() > FEW:
					behind.append(line)
				long[line] = (_long[way[0]][i * each + row.size()] - _long[way[0]][i * each]) * high + (row.size() - 1) * _gap
				for k in row.size():
					above[line] = maxf(above[line], _above[way[0]][i * each + k] * high)
		var there := board.lines(place, high, above, piles)
		if not there:
			return
		var shows := 1.0
		for line: int in now:
			var room := there.to[line] - there.from[line]
			if long[line] > room:
				shows = minf(shows, clampf((room - high) / (long[line] - high), 0, 1) / (board.has_to_show(high) if line in behind else 1.0))
		if shows > _shows:
			_shows = shows
			rows = now
			lines = there


## How long a pile is in its row, whatever is tapped, so that cards do not grow and shrink all the time. `upright` is how
## much of the way from the long side to the short one is for cards that are not tapped.
static func _usual(group: Array, across: bool, upright := 0.3) -> float:
	if is_wide(group[0]):
		return Card3D.WIDTH if across else Card3D.HEIGHT
	return lerpf(Card3D.HEIGHT, Card3D.WIDTH, 0.25 if across else upright)


## How large the cards of a row in front of this seat could be, so that they fit into `zone` without hiding each other.
func _fits(row: Array, seat: int, owner: int, zone: Rect2) -> float:
	var across := _lies_across(owner, seat)
	var all := 0.0
	for group: Array in row:
		all += _usual(group, across, 0.65) + mini(group.size() - 1, 5) * (shape.step.y if across else shape.step.x)
	# Also a card that is turned has to fit between the front and the back.
	return minf((zone.size.x - (row.size() - 1) * GAP) / all, (zone.size.y - GAP) / Card3D.HEIGHT)


## Lays piles side by side along a player's edge of the table, in the part `zone`. If those are not the player's own, they can
## be the cards of somebody else. `fixed` is the size of the cards, how far from the middle the row is, and where its own
## middle is, if that is already known.
func _lay_row(out: Dictionary, row: Array, seat: int, hosts: Dictionary, fighting: Dictionary, zone: Rect2, owner := seat, fixed := Vector3.ZERO) -> void:
	if row.is_empty():
		return
	var space := seat_space(seat)
	var way := _way(owner, seat)
	var across := _lies_across(owner, seat)
	var sticks_out := shape.step.y if across else shape.step.x
	var room := zone.size.x
	var big := fixed.x if fixed else clampf(snappedf(_fits(row, seat, owner, zone) - 0.02, 0.05), shape.least, shape.most)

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
	var x: float = clampf(fixed.z - total / 2, zone.position.x, maxf(zone.position.x, zone.end.x - total))
	var z := fixed.y if fixed else zone.end.y - Card3D.HEIGHT * big / 2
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
		var ahead := FORWARD if fighting.has(first.id) and not go_to_defender() else 0.0
		var middle := space * Vector3(x + lengths[i] / 2, TOP, z - ahead)
		var pile_size := mini(group.size() - 1, 5)
		for k in group.size():
			var up := (k + under.size() * 2 + level) * Card3D.THICKNESS * big
			var by := way * Vector3(shape.step.x, 0, shape.step.y) * big * (mini(k, 5) - pile_size / 2.0)
			out[group[k].id] = _placed(way, _turns_of(group[k], owner), big, middle + by + Vector3(0, up, 0), group.size() if k == group.size() - 1 else 0)
		for k in under.size():
			var up := (under.size() - k - 1) * 2 * Card3D.THICKNESS * big
			var by := way * Vector3(0.012, 0, -UNDER * big) * (k + 1)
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


## The same with the fronts up, for a hand that somebody shows after the game. Whoever is still in has permanents lying
## there, so it lies beside their life, and smaller.
func laid_open(seat: int, is_out: bool) -> Transform3D:
	var has_room := is_out and players > 2
	var fan := Transform3D(laid_down(seat).basis, _point(seat, Vector2(0, 0.73) if has_room else Vector2(0.47, 0.9), 0.02))
	return fan.rotated_local(Vector3.UP, PI).scaled_local(Vector3.ONE * (1.5 if has_room else 1.0))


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
## The middle belongs to attackers in a fight, and then it is smaller and above the table. In the views from above it lies
## where `make_room` found room for it.
func stack(camera: Camera3D, index: int, count: int, wide := false) -> Transform3D:
	var eye := camera.global_transform
	var middle := stack_point()
	middle += (eye.origin - middle).normalized() * 0.34
	# How high the picture is there, in metres.
	var high := 2 * tan(deg_to_rad(camera.fov) / 2) * (middle - eye.origin).dot(-eye.basis.z)
	var step := high * stack_high * Card3D.WIDTH / Card3D.HEIGHT * STACK_GAP * stack_seen(count)
	var from_middle := index - (count - 1) / 2.0
	if is_flat() or above:
		pass
	elif in_fight:
		middle = eye * Vector3(0.34 * high, 0.3 * high, eye.basis.z.dot(middle - eye.origin))
		from_middle = index - count + 1
	elif players == 2:
		from_middle = index - (count - 1) / 2.0 * (1 + signf(eye.basis.x.x))
	var turned := eye.basis * Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN) * Basis(Vector3.UP, -PI / 2 * int(wide))
	return Transform3D(turned.scaled_local(Vector3.ONE * high * stack_high / Card3D.HEIGHT), middle + eye.basis * Vector3(from_middle * step, 0, index * 0.006))


## The point of the cloth over which the stack is.
func stack_point() -> Vector3:
	var board := seen_from()
	if board and _stack_for and _stack_for[0] == board:
		var at: Vector2 = board.at(_stack_at)
		return Vector3(at.x, Look.TABLE_HEIGHT, at.y)
	if is_flat():
		var middle := (shape as Quarters).middle()
		return Vector3(middle.x, Look.TABLE_HEIGHT, middle.y)
	return Vector3(0.56 if players == 2 else 0.0, Look.TABLE_HEIGHT, 0)


## What knows where everything is on the screen: Quarters or FromAbove, or null at one's own seat.
func seen_from() -> RefCounted:
	return shape if is_flat() else above


## In the views from above: looks for the place where so many cards on the stack cover the fewest cards, which lie as in
## `laid`, see `battlefield`. They rather stay where they are, and near the middle. `aims` are the ids of cards that one has to
## see now, such as their targets.
func make_room(laid: Dictionary, count: int, aims := []) -> void:
	var board := seen_from()
	if not board or not count:
		_stack_for = []
		return
	var now := [board, laid, count, in_fight, aims]
	if _stack_for and _stack_for[0] == board and is_same(_stack_for[1], laid) and _stack_for.slice(2) == now.slice(2):
		return
	var high: float = stack_high * board.screen.y
	var wide := high * Card3D.WIDTH / Card3D.HEIGHT
	# With what is written above and below them
	var size := Vector2(wide * (1 + STACK_GAP * stack_seen(count) * (count - 1)), high) + Vector2(8, 76)
	var taken: Array[Array] = board.keeps()
	for id: int in laid:
		taken.append([_seen_at(laid[id].place), 3.0 if id in aims else 1.0])
	for seat in players:
		taken.append([Rect2(board.on_screen(Vector2(life(seat).x, life(seat).z)), Vector2.ZERO).grow(34), 4.0])
		for which in piles:
			taken.append([_seen_at(pile(seat, which)), 0.7])
		if seat != me:
			taken.append([board.names[place_of(seat)], 1.5])
	# Another place than before only if that covers more.
	var usual := stack_point()
	var wanted: Vector2 = board.on_screen(Vector2(usual.x, usual.z)) - size / 2
	_stack_at = FreeRoom.find(size, wanted, board.room(), taken) + size / 2
	_stack_for = now


## The part of the screen that a card covers there, in the views from above.
func _seen_at(there: Transform3D) -> Rect2:
	var board := seen_from()
	var x := there.basis.x.abs() * Card3D.WIDTH
	var z := there.basis.z.abs() * Card3D.HEIGHT
	var extent: Vector2 = Vector2(x.x + z.x, x.z + z.z) / board.dot
	return Rect2(board.on_screen(Vector2(there.origin.x, there.origin.z)) - extent / 2, extent)


## How much of its width each card on the stack shows, from 0 to 1, when there are this many.
func stack_seen(count: int) -> float:
	var one := stack_high * Card3D.WIDTH / Card3D.HEIGHT
	return minf(1.0, (STACK_WIDE[int(count > 8)] - one) / one / STACK_GAP / maxi(count - 1, 1))
