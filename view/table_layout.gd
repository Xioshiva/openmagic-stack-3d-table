class_name TableLayout
extends RefCounted
## Decides where everything lies on the square table. Places are in the world; a seat's own
## space has +Z towards its player and the origin in the middle of the table.

const TOP := Look.TABLE_HEIGHT + 0.0015

## Turn of each seat around the table, starting with our own. Play goes clockwise.
const TURNS := {1: [0.0], 2: [0.0, PI], 3: [0.0, -PI / 2, PI], 4: [0.0, -PI / 2, PI, PI / 2]}

var players: int
var me: int
var size: float  # of a card
var _area: Dictionary


func _init(how_many: int, own_seat: int) -> void:
	players = how_many
	me = own_seat
	if players == 2:
		size = 1.65
		_area = {"left": -0.8, "right": 0.8, "creatures": 0.235, "others": 0.475, "lands": 0.715,
			"library": Vector2(0.9, 0.86), "graveyard": Vector2(0.9, 0.615), "exile": Vector2(0.9, 0.37), "command": Vector2(-0.9, 0.86)}
	else:
		# Everyone has a strip that reaches into the corner on their right, like a pinwheel.
		size = 1.15
		_area = {"left": -0.41, "right": 0.7, "creatures": 0.505, "others": 0.67, "lands": 0.835,
			"library": Vector2(0.92, 0.9), "graveyard": Vector2(0.92, 0.735), "exile": Vector2(0.92, 0.57), "command": Vector2(0.79, 0.9)}


func turn_of(seat: int) -> float:
	return TURNS[clampi(players, 1, 4)][posmod(seat - me, players)]


func seat_space(seat: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn_of(seat)), Vector3.ZERO)


## Where a character sits, looking at the table.
func chair(seat: int) -> Transform3D:
	return side(turn_of(seat))


## The same for any side of the table.
static func side(turn: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO) * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, Look.HALF + Look.FRAME + 0.15))


## "library", "graveyard", "exile" or "command"; `height` counts cards below this one.
func pile(seat: int, which: String, height := 0.0, face_down := false) -> Transform3D:
	var at: Vector2 = _area[which]
	var turned := Basis(Vector3.BACK, PI) if face_down else Basis.IDENTITY
	var up := TOP + height * Card3D.THICKNESS * size + (Card3D.THICKNESS * size if face_down else 0.0)
	return seat_space(seat) * Transform3D(turned.scaled(Vector3.ONE * size), Vector3(at.x, up, at.y))


## Where a player's life total lies.
func life(seat: int) -> Transform3D:
	var at := Vector2(-0.9, 0.62) if players == 2 else Vector2(0.79, 0.735)
	return seat_space(seat) * Transform3D(Basis.IDENTITY, Vector3(at.x, TOP, at.y))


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
	var attackers := {}
	for a: Dictionary in view.combat:
		attackers[a.attacker] = true
		for b: int in a.blockers:
			attackers[b] = true
	for seat in players:
		var rows := {"creatures": [], "others": [], "lands": []}
		for c: Dictionary in view.battlefield:
			if c.now.controller != seat or (c.attached_to != null and on_table.has(c.attached_to)):
				continue
			var types: Array = c.now.types
			var row := "creatures" if "creature" in types else "lands" if "land" in types else "others"
			_add_to_row(rows[row], c, hosts, attackers)
		for row: String in rows:
			_lay_row(out, rows[row], seat, _area[row], hosts, attackers)
	return out


func _add_to_row(row: Array, card: Dictionary, hosts: Dictionary, attackers: Dictionary) -> void:
	if not hosts.has(card.id) and not attackers.has(card.id):
		for group: Array in row:
			var first: Dictionary = group[0]
			if not hosts.has(first.id) and not attackers.has(first.id) and _alike(first, card):
				group.append(card)
				return
	row.append([card])


static func _alike(a: Dictionary, b: Dictionary) -> bool:
	return a.now.name == b.now.name and a.now.name != "" and a.tapped == b.tapped and a.sick == b.sick and a.damage == b.damage \
		and a.counters == b.counters and a.now.power == b.now.power and a.now.toughness == b.now.toughness and a.token == b.token


func _lay_row(out: Dictionary, row: Array, seat: int, z: float, hosts: Dictionary, attackers: Dictionary) -> void:
	if row.is_empty():
		return
	row.sort_custom(func(a: Array, b: Array) -> bool: return String(a[0].now.name) < String(b[0].now.name) if a[0].now.name != b[0].now.name else a[0].id < b[0].id)
	var gap := 0.014
	var step := Vector2(0.01, 0.011) * size  # how far the next card of a pile sticks out
	var widths: Array[float] = []
	var total := -gap
	for group: Array in row:
		var width := (Card3D.HEIGHT if group[0].tapped else Card3D.WIDTH) * size + mini(group.size() - 1, 5) * step.x
		widths.append(width)
		total += width + gap
	var room: float = _area.right - _area.left
	var squeeze := minf(1.0, room / total)
	var x: float = (_area.left + _area.right) / 2 - total * squeeze / 2
	var space := seat_space(seat)
	for i in row.size():
		var group: Array = row[i]
		var tapped := Basis(Vector3.UP, -PI / 2) if group[0].tapped else Basis.IDENTITY
		var width := (Card3D.HEIGHT if group[0].tapped else Card3D.WIDTH) * size
		var under: Array = hosts.get(group[0].id, [])
		for k in group.size():
			var deep := mini(k, 5)
			var forward := -0.045 if attackers.has(group[k].id) else 0.0
			# Overlapping piles must not lie in the same plane.
			var up := TOP + (k + under.size() * 2 + (i % 24 if squeeze < 1 else 0) * 0.6) * Card3D.THICKNESS * size
			var at := Vector3(x + width / 2 + deep * step.x, up, z + forward + deep * step.y)
			out[group[k].id] = {"place": space * Transform3D(tapped.scaled(Vector3.ONE * size), at), "count": group.size() if k == group.size() - 1 else 0}
		for k in under.size():
			var at := Vector3(x + width / 2 + 0.012 * (k + 1), TOP + (under.size() - k - 1) * 2 * Card3D.THICKNESS * size, z - 0.024 * size * (k + 1))
			var turned := Basis(Vector3.UP, -PI / 2) if under[k].tapped else Basis.IDENTITY
			out[under[k].id] = {"place": space * Transform3D(turned.scaled(Vector3.ONE * size), at), "count": 0}
		x += (widths[i] + gap) * squeeze


## A fan of `count` cards in front of the camera, for one's own hand. `down` from 0 to 1 makes room to
## see the table; `raised` is for the card under the mouse.
static func hand(camera: Camera3D, index: float, count: int, raised: bool, down := 0.0) -> Transform3D:
	var distance := 0.8
	var half := distance * tan(deg_to_rad(camera.fov) / 2)
	var spacing := minf(0.079, 0.8 / maxf(count, 1))
	var from_middle := index - (count - 1) / 2.0
	var lean := from_middle * minf(0.035, 0.3 / maxf(count, 1))
	var at := Vector3(from_middle * spacing, -half + 0.026 - down * 0.028 - absf(from_middle * lean) * 0.09, -distance + index * 0.0014)
	var scale := 0.92
	if raised:
		at += Vector3(0, 0.088, 0.05)
		scale = 1.25
		lean = 0
	var facing := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	return camera.global_transform * Transform3D((Basis(Vector3.BACK, -lean) * facing).scaled(Vector3.ONE * scale), at)


## Cards that others hold, as a fan of backs.
static func held(fan: Transform3D, index: int, count: int) -> Transform3D:
	var from_middle := index - (count - 1) / 2.0
	var angle := from_middle * minf(0.2, 1.3 / maxf(count, 1))
	# The backs look along +Z of the fan, so the fronts look at whoever holds them.
	var facing := Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN)
	var pivot := Vector3(0, -0.07, 0)
	var turned := Transform3D(Basis(Vector3.BACK, -angle), pivot) * Transform3D(facing, Vector3(0, 0.07, index * 0.0016))
	turned.basis = turned.basis.scaled_local(Vector3.ONE * 0.62)
	return fan * turned


## What is on the stack floats over the table, where it hides the fewest cards.
func stack(camera: Camera3D, index: int, count: int) -> Transform3D:
	var middle := Vector3(0.56 if players == 2 else 0.0, Look.TABLE_HEIGHT + 0.13, 0)
	var facing := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	var turned := camera.global_basis * facing
	var from_middle := index - (count - 1) / 2.0
	var at := middle + camera.global_basis * Vector3(from_middle * minf(0.19, 0.9 / count), 0, index * 0.004)
	return Transform3D(turned.scaled_local(Vector3.ONE * 1.7), at)
