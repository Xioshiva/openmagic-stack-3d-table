class_name TableView
extends Node3D
## Shows a TableGame on the table and turns clicks into choices. It has no rules: everything
## that glows is an option that the engine offers. TableInput has the mouse and the keyboard.

## How thick a card in a library is, compared to one that lies alone.
const THICK := 0.45

var game: TableGame
var look: Look
var hud: Hud
var rig: CameraRig
var faces: CardFaces
var sounds: Sounds
## The characters by seat.
var people: Array[TableCharacter] = []
## Characters who sit beside the table and only look.
var watchers: Array[TableCharacter] = []

var _layout: TableLayout
var _back: StandardMaterial3D
var _cards := {}  # id: Card3D
var _hands: Array[Array] = []  # the cards that others hold, by seat
var _libraries: Array[Card3D] = []
var _lives: Array[Label3D] = []
var _pile_counts := {}
var _arrows := Arrow3D.new()
var _came_from := {}  # id: [zone, seat], for cards that are new on the table
var _was := {}  # id before this change: Card3D
var _effects := Effects.new()
## The cards that take off in this change, so that they leave one after the other.
var _starts := 0
## Life totals on the table, which wait for a blow to hit.
var _shown_life: Array = []
var _over := false

var _by_object := {}
var _by_player := {}
var _plain: Array = []

var _input := TableInput.new(self)
var _hand_down := 0.0
var _look_time := 0.0


func _init(with_game: TableGame, with_look: Look, with_rig: CameraRig, with_hud: Hud, with_faces: CardFaces, with_sounds: Sounds, sitting: Array[TableCharacter]) -> void:
	game = with_game
	look = with_look
	rig = with_rig
	hud = with_hud
	faces = with_faces
	sounds = with_sounds
	people = sitting


func _ready() -> void:
	_layout = TableLayout.new(game.setup.seats.size(), game.seat)
	_layout.facing = game.settings.get("facing", true)
	_back = StandardMaterial3D.new()
	_back.albedo_texture = faces.back
	_back.roughness = 0.5
	_back.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	add_child(_arrows)
	add_child(_effects)
	add_child(_input)
	_effects.strong = game.settings.get("effects", true)
	for seat in game.setup.seats.size():
		people[seat].global_transform = _layout.chair(seat)
		_hands.append([])
		var library := _new_card(-1000 - seat)
		library.dress(null, _back)
		library.jump_to(_layout.pile(seat, "library", 0, true))
		_libraries.append(library)
		_lives.append(_life_counter(_layout.life(seat), look.characters()[_who(seat)].color))
	game.changed.connect(_on_changed)
	hud.chosen.connect(_use)
	hud.card_picked.connect(pick)
	hud.pile_wanted.connect(_show_pile)
	sounds.play("shuffle", _layout.pile(game.seat, "library").origin)
	refresh([])


## After the player changed something in the options.
func use_settings() -> void:
	# Whether blows, sparks and a shaking view show what happens, or only numbers.
	_effects.strong = game.settings.get("effects", true)
	if _layout.facing != game.settings.get("facing", true):
		_layout.facing = not _layout.facing
		refresh([])


## A round token with the life total, which faces our side of the table.
func _life_counter(at: Vector3, color: Color) -> Label3D:
	for ring: Array in [[0.066, 0.008, color], [0.056, 0.0095, Color("1b1722")]]:
		var token := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = ring[0]
		disc.bottom_radius = ring[0]
		disc.height = ring[1]
		token.mesh = disc
		var paint := StandardMaterial3D.new()
		paint.albedo_color = ring[2]
		paint.roughness = 0.4
		token.material_override = paint
		token.position = at + Vector3(0, ring[1] / 2, 0)
		add_child(token)
	var life := Label3D.new()
	life.font = Card3D._badge_font
	life.font_size = 120
	life.pixel_size = 0.00055
	life.outline_size = 0
	life.modulate = color.lightened(0.6)
	life.shaded = false
	life.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	life.rotation.x = -PI / 2
	life.position = at + Vector3(0, 0.0105, 0)
	add_child(life)
	return life


func _who(seat: int) -> int:
	return people[seat].get_meta("who", seat)


func _new_card(id: int) -> Card3D:
	var card := Card3D.new()
	card.id = id
	add_child(card)
	card.landed.connect(_on_landed.bind(card))
	return card


func _on_landed(card: Card3D) -> void:
	if not card.lies():
		return
	sounds.play("place", card.global_position)
	if card.data and "creature" in card.data.now.types and _cards.get(card.id) == card and not card.has_meta("pile"):
		_effects.puff(card.goal.origin, card.goal.basis.x.length() * Card3D.WIDTH * 0.6)


## Lets a card fly to its goal, a moment after the ones before it.
func _launch(card: Card3D) -> void:
	card.fly(minf(_starts * 0.07, 0.8))
	_starts += 1


# ---- Drawing the game ----

func _on_changed(events: Array) -> void:
	refresh(events)


func refresh(events: Array) -> void:
	_starts = 0
	_was.clear()
	_follow(events)
	_sort_options()
	_place_cards()
	_place_hidden_cards()
	_draw_arrows()
	_play_along(events)
	hud.show_game(game, _plain, _by_player, _loose_cards())


## Keeps cards the same thing when they change zones, although the engine numbers them anew.
func _follow(events: Array) -> void:
	for e: Dictionary in events:
		var about: Dictionary = e.event
		if about.type != "moved" or about.new == null:
			continue
		if about.old != null and _cards.has(about.old):
			var card: Card3D = _cards[about.old]
			_cards.erase(about.old)
			card.id = about.new
			card.set_meta("takes_off", true)
			_was[about.old] = card
			_cards[about.new] = card
		else:
			_came_from[about.new] = [about.from, about.owner]


func _place_cards() -> void:
	var view: Dictionary = game.state.view
	var wanted := {}
	var places := _layout.battlefield(view)
	for c: Dictionary in view.battlefield:
		_put(wanted, c, places[c.id].place, true, places[c.id].count)
	for p: Dictionary in view.players:
		_put_pile(wanted, p.graveyard, p.id, "graveyard")
		_put_pile(wanted, p.command, p.id, "command")
		_put_pile(wanted, view.exile.filter(func(c: Dictionary) -> bool: return c.owner == p.id), p.id, "exile")
	for i in view.stack.size():
		var item: Dictionary = view.stack[i]
		_put(wanted, _as_card(item), _layout.stack(rig.camera, i, view.stack.size()), false)
		_cards[item.id].set_meta("stack", [i, view.stack.size()])
	var being_cast: Variant = view.announcing
	for i in view.hand.size():
		var c: Dictionary = view.hand[i]
		_put(wanted, c, TableLayout.hand(rig.camera, i, view.hand.size(), false), false)
		var card: Card3D = _cards[c.id]
		card.set_meta("hand", [i, view.hand.size()])
		card.quick = true
	if being_cast != null and being_cast.card != null and not wanted.has(being_cast.source):
		var c := _as_card({"id": being_cast.source, "card": being_cast.card, "name": being_cast.name, "text": being_cast.text, "controller": being_cast.controller})
		_put(wanted, c, _layout.stack(rig.camera, 0, 1), false)
		_cards[being_cast.source].set_meta("stack", [view.stack.size(), view.stack.size() + 1])
	for id: int in _cards.keys():
		if not wanted.has(id):
			_send_away(_cards[id])
			_cards.erase(id)
	_came_from.clear()


func _put(wanted: Dictionary, data: Dictionary, place: Transform3D, on_battlefield: bool, count := 1) -> void:
	var card: Card3D = _cards.get(data.id)
	if not card:
		card = _new_card(data.id)
		_cards[data.id] = card
		card.jump_to(_start_of(data))
		card.set_meta("takes_off", true)
	wanted[data.id] = true
	_forget_place(card)
	card.quick = false
	card.goal = place
	card.dress(faces.front(data), _back)
	var printed: Dictionary = faces.definition.call(data.card)
	card.write(data, on_battlefield, "%s/%s" % [printed.get("power"), printed.get("toughness")], count)
	card.shine(_glow_of(data))
	if card.has_meta("takes_off"):
		card.remove_meta("takes_off")
		_launch(card)


func _forget_place(card: Card3D) -> void:
	for place: String in ["hand", "stack", "pile"]:
		if card.has_meta(place):
			card.remove_meta(place)


func _put_pile(wanted: Dictionary, cards: Array, seat: int, which: String) -> void:
	for i in cards.size():
		_put(wanted, cards[i], _layout.pile(seat, which, i), false)
		_cards[cards[i].id].set_meta("pile", true)


## Where a card that is new to us comes from.
func _start_of(data: Dictionary) -> Transform3D:
	var owner: int = data.get("owner", data.now.controller)
	var from: Array = _came_from.get(data.id, ["", owner])
	if not _came_from.has(data.id) and game.state.view.hand.has(data):
		from[0] = "library"  # the opening hand
	match from[0]:
		"library":
			return _layout.pile(from[1], "library", 24, true)
		"hand":
			if from[1] != game.seat:
				return people[from[1]].held_cards()
		"graveyard", "exile", "command":
			return _layout.pile(from[1], from[0], 10)
	return _layout.seat_space(owner) * Transform3D(Basis.IDENTITY, Vector3(0, Look.TABLE_HEIGHT + 0.5, 0.5))


## A card went where nobody sees it, or a token is gone.
func _send_away(card: Card3D) -> void:
	card.shine("none")
	card.collision_layer = 0
	card.quick = false
	card.raised = 0
	_forget_place(card)
	var owner: int = card.data.get("owner", game.seat)
	if card.data.get("token", false):
		# Not before a blow that it may still strike.
		create_tween().tween_callback(func() -> void: card.goal = card.goal.scaled_local(Vector3.ONE * 0.05)).set_delay(0.4)
	else:
		card.goal = _layout.pile(owner, "library", 24, true)
		_launch(card)
	create_tween().tween_callback(card.queue_free).set_delay(1.1)


## What is on the stack, in the shape of a card.
func _as_card(item: Dictionary) -> Dictionary:
	var number: Variant = item.get("card")
	if number == null:
		var source: Variant = find(item.source)
		number = source.card if source != null else null
	var printed: Dictionary = faces.definition.call(number) if number != null else {}
	var cost: Variant = printed.get("cost")
	var colors: Array = printed.get("colors", []) if printed.get("colors") else []
	if colors.is_empty() and cost is String:
		for c: String in ["W", "U", "B", "R", "G"]:
			if c in cost:
				colors.append(c)
	return {
		"id": item.id, "card": number if number != null else -1, "owner": item.controller, "mana_cost": cost, "text": item.get("text", printed.get("text", "")), "token": false,
		"counters": {}, "damage": 0, "sick": false, "tapped": false,
		"now": {
			"name": printed.get("name", item.name), "controller": item.controller, "colors": colors, "types": printed.get("types", []),
			"supertypes": printed.get("supertypes", []), "subtypes": printed.get("subtypes", []), "power": printed.get("power"), "toughness": printed.get("toughness"), "keywords": [],
		},
	}


func _place_hidden_cards() -> void:
	for p: Dictionary in game.state.view.players:
		_libraries[p.id].visible = p.library_size > 0
		_libraries[p.id]._body.scale.y = maxf(1, p.library_size * THICK)
		_libraries[p.id].goal = _layout.pile(p.id, "library", p.library_size * THICK - 1, true)
		_shown_life.resize(maxi(_shown_life.size(), p.id + 1))
		if p.id == game.seat:
			continue
		var held: Array = _hands[p.id]
		while held.size() < p.hand_size:
			var card := _new_card(-1)
			card.collision_layer = 0
			card.dress(null, _back)
			card.jump_to(_layout.pile(p.id, "library", p.library_size * THICK, true))
			held.append(card)
			_launch(card)
		while held.size() > p.hand_size:
			held.pop_back().queue_free()


func _glow_of(card: Dictionary) -> String:
	for a: Dictionary in game.state.view.combat:
		if a.attacker == card.id:
			return "attack"
		if card.id in a.blockers:
			return "block"
	return "usable" if _by_object.has(card.id) else "none"


func _draw_arrows() -> void:
	_arrows.clear()
	var view: Dictionary = game.state.view
	_arrows.add(_aim_from, _aim_to, Color("ffd76b"))
	for a: Dictionary in view.combat:
		_arrows.add(_point_of({"object": a.attacker}), _point_of(a.defender), Color("e8371a"))
		for b: int in a.blockers:
			_arrows.add(_point_of({"object": b}), _point_of({"object": a.attacker}), Color("2f8fe0"))
	var items: Array = view.stack.duplicate()
	if view.announcing != null:
		items.append(view.announcing.merged({"id": view.announcing.source}))
	for item: Dictionary in items:
		for t: Dictionary in item.targets:
			_arrows.add(_point_of({"object": item.id}), _point_of(t), Color("e8b02a"))


## The arrow that follows the mouse. While nothing is aimed it has no length, and is not drawn.
func _aim_from() -> Vector3:
	return _input.aiming.global_position if is_instance_valid(_input.aiming) else Vector3.ZERO


func _aim_to() -> Vector3:
	if not is_instance_valid(_input.aiming):
		return Vector3.ZERO
	var place := _under_mouse(_input.aiming)
	return place.origin if place != _input.aiming.goal else _input.aiming.global_position


## A function that finds a card or a player, wherever they are by then.
func _point_of(target: Dictionary) -> Callable:
	if target.has("player"):
		return func() -> Vector3: return _life_point(target.player)
	return func() -> Vector3:
		var card: Variant = _cards.get(target.object)
		return card.global_position + Vector3(0, 0.01, 0) if card else Vector3(0, Look.TABLE_HEIGHT + 0.1, 0)


func _hand_point(seat: int) -> Vector3:
	return _life_point(seat) + Vector3(0, 0.1, 0) if seat == game.seat else people[seat].held_cards().origin


func _life_point(seat: int) -> Vector3:
	return _lives[seat].global_position


# ---- What others do ----

## Shows spells and abilities of the others large, and gives time to read them.
func _tell(events: Array) -> void:
	for e: Dictionary in events:
		var about: Dictionary = e.event
		if about.type not in ["spell_cast", "ability_activated", "ability_triggered", "stack_copied"] or about.player == game.seat:
			continue
		var number: int = about.get("spell", about.get("item", -1))
		var items: Array = game.state.view.stack.filter(func(i: Dictionary) -> bool: return i.id == number)
		var item: Dictionary = items[0] if items else {}
		var source: Variant = find(about.get("source", -1))
		if item.is_empty() and source == null:
			continue
		var card: Dictionary = _as_card(item) if item else source
		var words := game.with_names(e.text) if e.text else "%s: %s" % [game.state.names[about.player], card.now.name]
		var at := PackedStringArray((about.get("targets", []) as Array).map(_name_of))
		if at and not "target" in words:
			words += "\nat " + ", ".join(at)
		var spell: bool = about.type == "spell_cast"
		hud.showcase(card, words, 1.9 if spell else 1.3)
		game.hold = maxf(game.hold, 2.4 if spell else 1.4)


func _name_of(target: Dictionary) -> String:
	if target.has("player"):
		return "you" if target.player == game.seat else game.state.names[target.player]
	var card: Variant = find(target.object)
	return card.now.name if card != null and card.now.name else "a card"


## Whether the top of the stack is somebody else's and we may answer.
func _may_answer() -> bool:
	var stack: Array = game.state.view.stack
	return stack and stack[-1].controller != game.seat and game.my_turn_to_choose()


# ---- The characters ----

## Shows, sounds and plays what happens. The state is drawn already; this only tells the story.
func _play_along(events: Array) -> void:
	_tell(events)
	var blows := 0
	var later := {}  # seat: when the last blow hits it
	var last_hit := []
	for e: Dictionary in events:
		var about: Dictionary = e.event
		match about.type:
			"turn_began":
				if about.player == game.seat and not game.is_bot(game.seat):
					hud.announce("Your turn")
					sounds.play("turn")
			"spell_cast", "land_played", "ability_activated":
				people[about.player].reach()
				if about.type != "land_played":
					sounds.play("cast", _life_point(about.player))
			"attackers_declared":
				if about.attackers:
					sounds.play("slide", Vector3(0, Look.TABLE_HEIGHT, 0), 4, 0.8)
			"tapped", "untapped":
				if _cards.has(about.object):
					_cards[about.object].bump()
					sounds.play("tap", _cards[about.object].global_position)
			"drew":
				sounds.play("slide", _layout.pile(about.player, "library").origin)
			"shuffled":
				sounds.play("shuffle", _layout.pile(about.player, "library").origin)
			"destroyed", "sacrificed", "countered":
				var card := _card_of(about.get("object", about.get("item")))
				if card:
					_later(0.3 if blows else 0.0, _show_end.bind(card.global_position, _color_of(card.data)))
			"damage":
				var wait := _strike(about, blows)
				blows += 1
				if about.to.has("player"):
					later[about.to.player] = wait
					people[about.to.player].feel("surprised" if about.amount >= 5 else "angry", 2.2)
					var by: Variant = find(about.source)
					if by != null and by.now.controller != about.to.player:
						people[by.now.controller].feel("happy", 2.2)
					last_hit = [about.to.player, about.amount]
			"life_lost":
				# Damage says so itself.
				if last_hit != [about.player, about.amount]:
					people[about.player].feel("sad", 1.6)
					sounds.play("hit", _life_point(about.player), -9, 0.8)
					_effects.number("-%d" % about.amount, Color("d98cff"), _life_point(about.player))
				last_hit = []
			"discarded":
				_effects.number("discards", Color("d8c9ae"), _hand_point(about.player), 0.5)
			"counters_added":
				if _cards.has(about.object):
					_effects.number(about.kind if about.count == 1 else "%d × %s" % [about.count, about.kind], Color("9df0a8"), _cards[about.object].global_position, 0.55)
			"dice_rolled":
				sounds.play("dice")
				_effects.number("rolls %d" % about.result, Color("ffe2a0"), _life_point(about.player), 0.8)
			"coin_flipped":
				_effects.number("wins the flip" if about.won else "loses the flip", Color("ffe2a0"), _life_point(about.player), 0.6)
			"player_lost":
				if about.player != game.seat and game.state.view.result == null:
					hud.announce("%s is out" % game.state.names[about.player])
				people[about.player].feel("sad", 1000)
			"life_gained":
				people[about.player].feel("relaxed", 2.0)
				sounds.play("heal", _life_point(about.player))
				_effects.number("+%d" % about.amount, Color("9df0a8"), _life_point(about.player))
				_effects.sparks(_life_point(about.player), Color("7fe59a"), 14, 0.4)
	for p: Dictionary in game.state.view.players:
		if later.has(p.id):
			_later(later[p.id], _show_life.bind(p.id))
		else:
			_show_life(p.id)
	var result: Variant = game.state.view.result
	if result != null and not _over:
		_over = true
		_end(result.won if result is Dictionary else -1)


## Does it a moment later, unless this view is gone by then.
func _later(seconds: float, what: Callable) -> void:
	if seconds <= 0:
		what.call()
	else:
		create_tween().tween_callback(what).set_delay(seconds)


## The card with this number, also if it had it only before this change.
func _card_of(id: int) -> Card3D:
	return _was[id] if _was.has(id) else _cards.get(id)


## Damage: a creature that fights strikes, everything else hits from where it is. Returns when it hits.
func _strike(about: Dictionary, before: int) -> float:
	var target := _card_of(about.to.object) if about.to.has("object") else null
	if not target and not about.to.has("player"):
		return 0.0
	var at := target.global_position if target else _life_point(about.to.player)
	var by := _card_of(about.source)
	var wait := minf(before * 0.09, 0.6)
	if by and about.combat and _effects.strong and not by.is_queued_for_deletion():
		wait = by.strike(at, wait)
	_later(wait, _hit.bind(at, about.amount, target, about.to.has("player")))
	return wait


func _hit(at: Vector3, amount: int, target: Card3D, is_player: bool) -> void:
	var heavy := is_player and amount >= 5
	sounds.play("big_hit" if heavy else "hit", at, 0.0 if is_player else -5.0)
	_effects.number("-%d" % amount, Color("ff7a5c"), at, 1.35 if heavy else 1.0)
	_effects.sparks(at, Color("ff9a4d"), mini(10 + amount * 4, 44), 0.5 + minf(amount, 10) * 0.05)
	if is_instance_valid(target):
		target.bump()
	if is_player and _effects.strong:
		rig.shake(minf(0.12 + amount * 0.06, 0.75))


func _show_end(at: Vector3, color: Color) -> void:
	sounds.play("destroy", at)
	_effects.sparks(at, color, 26, 0.45, 0.014)


func _show_life(seat: int) -> void:
	var p: Dictionary = game.state.view.players[seat]
	var text := "✕" if p.lost else str(p.life)
	if text == _shown_life[seat]:
		return
	var label := _lives[seat]
	label.text = text
	if _shown_life[seat] != null:
		label.scale = Vector3.ONE * 1.7
		create_tween().tween_property(label, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shown_life[seat] = text


static func _color_of(card: Dictionary) -> Color:
	const COLORS := {"W": "fff1c9", "U": "5fb4ff", "B": "a78bd0", "R": "ff7a45", "G": "7fd46b"}
	var colors: Array = card.now.colors if card else []
	return Color(COLORS.get(colors[0], "d8c9ae")) if colors else Color("d8c9ae")


func _end(winner: int) -> void:
	for seat in people.size():
		people[seat].feel("happy" if seat == winner else "sad", 1000)
	if winner >= 0:
		var color: Color = look.characters()[_who(winner)].color
		for i in 5:
			_later(0.3 + i * 0.35, func() -> void:
				var at := people[winner].global_position.lerp(Vector3.ZERO, 0.3) + Vector3(randf_range(-0.4, 0.4), 1.0 + randf() * 0.4, randf_range(-0.2, 0.2))
				_effects.sparks(at, [color, Color("ffd76b"), Color("fff4d0")][i % 3], 46, 0.95, 0.018))
	if not game.is_bot(game.seat):
		sounds.play("win" if winner == game.seat else "lose")


func _watch(delta: float) -> void:
	_look_time -= delta
	if _look_time > 0:
		return
	_look_time = randf_range(0.8, 2.6)
	var view: Dictionary = game.state.view
	var thinking: int = view.waiting_for if view.waiting_for != null else view.active
	for seat in people.size():
		var table := Vector3(randf_range(-0.3, 0.3), Look.TABLE_HEIGHT, randf_range(-0.3, 0.3))
		if seat == thinking:
			# Whoever decides looks at their own cards or the table.
			people[seat].looking_at = people[seat].held_cards().origin if randf() < 0.45 else table
		elif randf() < 0.55:
			people[seat].looking_at = rig.camera.global_position if thinking == game.seat else people[thinking].top() - Vector3(0, 0.3, 0)
		else:
			people[seat].looking_at = table
	for one in watchers:
		one.looking_at = people[thinking].top() - Vector3(0, 0.3, 0) if randf() < 0.4 else Vector3(randf_range(-0.4, 0.4), Look.TABLE_HEIGHT, randf_range(-0.4, 0.4))


func _process(delta: float) -> void:
	_watch(delta)
	var camera := rig.camera
	var hovered := _input.hovered if is_instance_valid(_input.hovered) else null
	var away := _input.at.y < get_viewport().get_visible_rect().size.y * 0.72 and not (hovered and hovered.has_meta("hand"))
	_hand_down = move_toward(_hand_down, 1.0 if away else 0.0, delta * 6)
	for card: Card3D in _cards.values():
		if card == _input.dragged:
			card.goal = _under_mouse(card)
		elif card.has_meta("hand"):
			var at: Array = card.get_meta("hand")
			card.goal = TableLayout.hand(camera, at[0], at[1], card == hovered, _hand_down)
		elif card.has_meta("stack"):
			var at: Array = card.get_meta("stack")
			card.goal = _layout.stack(camera, at[0], at[1])
		card.raised = 0.012 if card == hovered and card.lies() and not card.has_meta("pile") else 0.0
	for seat in _hands.size():
		var fan := people[seat].held_cards()
		for i in _hands[seat].size():
			_hands[seat][i].goal = TableLayout.held(fan, i, _hands[seat].size())
	# One's own character would sit in front of the camera.
	var own := people[game.seat]
	var there := camera.global_position - own.global_position
	own.visible = Vector2(there.x, there.z).length() > 1.0 and camera.global_position.z < own.global_position.z - 0.2
	hud.place_plates(camera, people, game.seat)
	hud.fade_showcase(_may_answer(), delta)


# ---- What the player can do ----

func _sort_options() -> void:
	_by_object.clear()
	_by_player.clear()
	_plain = []
	if not game.my_turn_to_choose():
		return
	var kind := TableGame.kind_of(game.state.decision)
	for option: Dictionary in game.state.decision.options:
		# Tapping for mana early is only useful when paying by hand.
		if kind == "priority" and game.settings.auto_pay and TableGame.choice_of(option) == "tap_for_mana":
			continue
		if TableGame.object_of(option) >= 0:
			_by_object.get_or_add(TableGame.object_of(option), []).append(option)
		elif TableGame.player_of(option) >= 0:
			_by_player.get_or_add(TableGame.player_of(option), []).append(option)
		else:
			_plain.append(option)


## Cards that can be chosen but do not lie on the table, for example while searching a library.
func _loose_cards() -> Array:
	var view: Dictionary = game.state.view
	var out: Array = view.looking_at.duplicate()
	if game.my_turn_to_choose():
		for p: Dictionary in view.players:
			for c: Dictionary in p.graveyard:
				if _by_object.has(c.id) and TableGame.kind_of(game.state.decision) != "priority":
					out.append(c)
	return out


func find(id: Variant) -> Variant:
	var view: Dictionary = game.state.view
	var all: Array = view.battlefield + view.hand + view.looking_at + view.exile
	for p: Dictionary in view.players:
		all += p.graveyard + p.command
	for c: Dictionary in all:
		if c.id == id:
			return c
	return null


func can_use(id: int) -> bool:
	return _by_object.has(id)


## Whether this card attacks or blocks now, so that an arrow can go from it to somebody.
func aims(id: int) -> bool:
	return can_use(id) and TableGame.choice_of(_by_object[id][0]) in ["attack", "block"]


## Everything on the table and in the hand that can be used, from the left to the right.
func usable_cards() -> Array:
	var out: Array = _by_object.keys().filter(func(id: int) -> bool: return _cards.has(id)).map(func(id: int) -> Card3D: return _cards[id])
	out.sort_custom(func(a: Card3D, b: Card3D) -> bool:
		if a.has_meta("hand") != b.has_meta("hand"):
			return a.has_meta("hand")
		return rig.camera.unproject_position(a.goal.origin).x < rig.camera.unproject_position(b.goal.origin).x)
	return out


func turn_of(seat: int) -> float:
	return _layout.turn_of(seat)


func _use(option: Dictionary) -> void:
	hud.close_menu()
	game.choose(option)


## A card was clicked: use it, or ask which way.
func pick(id: int) -> void:
	var options: Array = _by_object.get(id, [])
	if options.is_empty():
		return
	if TableGame.choice_of(options[0]) == "attack":
		# It attacks whoever was chosen, if it can.
		var there := options.filter(func(o: Dictionary) -> bool: return TableGame.aim_of(o) == game.defender())
		options = there if there else options
	var plain_way: bool = TableGame.choice_of(options[0]) not in ["cast_as", "play_land_as"]
	if options.size() == 1 and plain_way:
		_use(options[0])
	else:
		hud.open_menu(game, options)


## A character, a name or a button for somebody was clicked.
func pick_player(seat: int) -> void:
	var options: Array = _by_player.get(seat, [])
	if options.size() == 1:
		_use(options[0])
	elif options:
		hud.open_menu(game, options)
	else:
		attack_there({"player": seat})


## From now on creatures attack this player or permanent.
func attack_there(target: Dictionary) -> void:
	if target in game.defenders():
		game.against = target
		sounds.play("click")
		refresh([])


## An arrow from an attacker or blocker was let go over something.
func aim(id: int, target: Dictionary) -> void:
	var options: Array = _by_object.get(id, [])
	var fitting := options.filter(func(o: Dictionary) -> bool: return TableGame.aim_of(o) == target)
	if fitting.is_empty() and target.has("object") and options and TableGame.choice_of(options[0]) == "attack":
		# Any card of a player stands for that player.
		var card: Variant = find(target.object)
		if card != null:
			fitting = options.filter(func(o: Dictionary) -> bool: return TableGame.aim_of(o) == {"player": card.now.controller})
	if fitting:
		game.against = target if TableGame.choice_of(fitting[0]) == "attack" and target.has("player") else game.against
		_use(fitting[0])


## A card that cannot be used was clicked: shows the pile it lies on, or attacks it from now on.
func look_at_card(id: int) -> void:
	for p: Dictionary in game.state.view.players:
		for which: String in ["graveyard", "command"]:
			if p[which].any(func(c: Dictionary) -> bool: return c.id == id):
				_show_pile(p.id, which)
				return
	for c: Dictionary in game.state.view.exile:
		if c.id == id:
			_show_pile(c.owner, "exile")
			return
	attack_there({"object": id})


func _show_pile(seat: int, which: String) -> void:
	var view: Dictionary = game.state.view
	var cards: Array = view.exile.filter(func(c: Dictionary) -> bool: return c.owner == seat) if which == "exile" else view.players[seat][which]
	hud.show_cards("%s of %s" % [Wording.title(which), game.state.names[seat]], cards, _by_object)


## A dragged card floats over the table, under the mouse.
func _under_mouse(card: Card3D) -> Transform3D:
	var camera := rig.camera
	var place: Variant = Plane(Vector3.UP, Look.TABLE_HEIGHT + 0.09).intersects_ray(camera.project_ray_origin(_input.at), camera.project_ray_normal(_input.at))
	if place == null or place.length() > 2.5:
		return card.goal
	return Transform3D(Basis(Vector3.RIGHT, 0.25).scaled(Vector3.ONE * 1.5), place)
