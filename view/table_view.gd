class_name TableView
extends Node3D
## Shows a TableGame on the table and turns clicks into choices. It has no rules: everything
## that glows is an option that the engine offers. TableInput has the mouse and the keyboard, and
## TableStory the sounds and effects.

## How thick a card in a library is, compared to one that lies alone.
const THICK := 0.45
## The same from above, where its sides would only be in the way.
const THIN := 0.05
## How far a creature is lifted while the player chooses whom it fights.
const PICKED_UP := 0.035
## How far inside the part of whoever is attacked an arrow ends in the essential view, in pixels.
const ARRIVES := 8.0
## And so far from its corners.
const ASIDE := 64.0
## How many seconds the cards still lie there that somebody put down who is out, if the others play on.
const LIES := 3.5
## From above somebody only makes a face, see Mood, at what matters to them this much, from 0 to 1.
const LOUD := 0.6
const LIFE_TOKEN := preload("res://view/life_token.tscn")

## Everything has another place on the table now.
signal laid_out

var game: TableGame
var look: Look
var hud: Hud
var rig: CameraRig
var faces: CardFaces
var sounds: Sounds
## The characters by seat.
var people: Array[TableCharacter] = []

var _layout: TableLayout
var _back: StandardMaterial3D
var cards := {}  # id: Card3D
var _hands: Array[Array] = []  # the cards that the characters hold, by seat: nobody can see which ones
var _clearing := {}  # seat: true, while the cards of somebody who is out still lie there
var _libraries: Array[Card3D] = []
var _attraction_decks := {}  # seat: Card3D, only for players who have one
var _lives: Array[LifeToken] = []
var _pile_counts := {}
var _arrows := Arrow3D.new()
var _veil := Veil.new()
var _coming := AttackWords.new()
var _fight_signs := FightSigns.new()
## Cards from elsewhere that are beside the hand, see _find_borrowed.
var _borrowed: Array[Dictionary] = []
var _came_from := {}  # id: [zone, seat], for cards that are new on the table
var _was := {}  # id before this change: Card3D
var effects := Effects.new()
var moments := KeywordMoments.new(effects)
## What the characters look at.
var attention: Attention
var _places := Places.new()
## The cards that take off in this change, so that they leave one after the other.
var _starts := 0

var _by_object := {}
## The ways to tap for mana before there is anything to pay, by the number of the card.
var _mana := {}
## While this is on, a click only taps for mana, and at once.
var quick := false
var _by_player := {}
var _plain: Array = []

## Where the cards on the battlefield lie, and for which cards and fights that is so. Most steps of a game move none.
var _laid := {}
var _laid_for := []
## The same for each pile: {[seat, which]: [cards, below, places]}.
var _piled := {}
## Cards that go with the view or with a hand, so they need a new place in every picture.
var _going_along: Array[Card3D] = []
## The one under the mouse, if it lies on the table, and wherever it is.
var _lifted: Card3D
var _told: Card3D
## Who fights and who can be fought, while the cards are placed.
var _fights: Array = []
var _foes: Array = []

var _input := TableInput.new(self)
## What will be tapped for the spell that the player is about to cast.
var payment_marks := PaymentMarks.new(self)
var _story := TableStory.new(self)
## Large spells and commanders.
var spectacle := Spectacle.new(self)
## The hand that lies before us.
var hand := HandView.new(self)
## Whether we look from above, where nobody is to be seen around the table.
var plain := false
## Where everything lies in the essential view.
var _plan: Quarters
## The tables of the two views from above, once they were needed: {view: WideTable}.
var _tables := {}
## Since when nobody has changed the size of the window.
var _pulled := Timer.new()
## While Opening shows the table, one's own character is there to be seen too.
var filming := false
## Before the cards are dealt, nobody holds any.
var _undealt := false
var _dealing := false
## Whose hand lies before us.
var _open_hand := 0
## The cards that were never played, as far as somebody turned them up or shows them after the game: {[seat, "hand" or
## "next", place]: card}
var _last := {}


func _init(with_game: TableGame, with_look: Look, with_rig: CameraRig, with_hud: Hud, with_faces: CardFaces, with_sounds: Sounds, sitting: Array[TableCharacter]) -> void:
	game = with_game
	look = with_look
	rig = with_rig
	hud = with_hud
	faces = with_faces
	sounds = with_sounds
	people = sitting
	_open_hand = game.seat


func _ready() -> void:
	_layout = TableLayout.new(game.setup.seats.size(), game.seat)
	for seat in people.size():
		people[seat].global_transform = _layout.chair(seat)
	plain = CameraRig.looks_down(rig.view)
	_layout.facing = _faces_me()
	_layout.shape = _shape_now()
	_layout.above = _above_now()
	_back = StandardMaterial3D.new()
	_back.albedo_texture = faces.back
	_back.roughness = 0.5
	_back.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	add_child(_places)
	add_child(_arrows)
	add_child(_veil)
	_veil.gone.connect(_spare.bind({}))
	add_child(_coming)
	add_child(_fight_signs)
	add_child(effects)
	add_child(moments)
	add_child(_input)
	add_child(payment_marks)
	add_child(_story)
	add_child(spectacle)
	add_child(hand)
	add_child(TargetSigns.new(self, _input))
	add_child(TurnRope.new(self))
	attention = Attention.new(people, rig, self)
	add_child(attention)
	_choose_effects()
	_pulled.one_shot = true
	_pulled.wait_time = 0.3
	_pulled.timeout.connect(func() -> void:
		if CameraRig.looks_down(rig.view):
			_build_table(rig.view)
		_show_tables()
		_show_turn())
	add_child(_pulled)
	_show_tables()
	for seat in game.setup.seats.size():
		_hands.append([])
		var library := _new_card(-1000 - seat)
		library.dress(null, _back)
		library.jump_to(_layout.pile(seat, "library", 0, true))
		_libraries.append(library)
		var life: LifeToken = LIFE_TOKEN.instantiate()
		life.color = color_of(seat)
		life.position = _layout.life(seat)
		life.plain = plain
		add_child(life)
		_lives.append(life)
	game.changed.connect(_on_changed)
	hud.chosen.connect(_use)
	hud.card_picked.connect(pick)
	hud.pile_wanted.connect(_show_pile)
	hud.view_wanted.connect(look_from)
	hud.last_cards_wanted.connect(_show_last)
	hud.emote_wanted.connect(game.emote)
	game.emoted.connect(_story.show_emote)
	hud.views.mark(rig.view)
	rig.view_changed.connect(hud.views.mark)
	rig.view_changed.connect(func(_view: String) -> void:
		spectacle.stop()
		_lay_out())
	get_viewport().size_changed.connect(_lay_out)
	refresh([])


func _faces_me() -> bool:
	return rig.view == CameraRig.ESSENTIAL or game.settings.get("toward_me", true)


## The table that people sit at, or for the essential view the one that is made for this screen.
func _shape_now() -> TableShape:
	return _plan_of(CameraRig.ESSENTIAL) as Quarters if rig.view == CameraRig.ESSENTIAL else TableShape.of(people.size())


func _above_now() -> FromAbove:
	return _plan_of(CameraRig.ABOVE) as FromAbove if rig.view == CameraRig.ABOVE else null


func _plan_of(which: String) -> RefCounted:
	var screen := get_viewport().get_visible_rect().size
	if which == CameraRig.ABOVE:
		return FromAbove.of(people.size(), screen)
	if not _plan or _plan.shown_on != screen:
		_plan = Quarters.new(people.size(), screen)
	return _plan


## Shows the table of each view from above there, and hides it in every other view. Building one takes half a second. So it is
## built with the game if that begins there, and while somebody pulls at the edge of the window the old one stays.
func _show_tables() -> void:
	for which: String in [CameraRig.ABOVE, CameraRig.ESSENTIAL]:
		var on := rig.view == which
		if (on or rig.usual == which and not _tables.has(which)) and not (_tables.has(which) and _tables[which].fits(_plan_of(which))):
			if _tables.has(which) and _tables[which].visible:
				_pulled.start()
			else:
				_build_table(which)
		if _tables.has(which):
			_tables[which].visible = on
			_tables[which].process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _build_table(which: String) -> void:
	if _tables.has(which):
		if _tables[which].fits(_plan_of(which)):
			return
		_tables[which].queue_free()
	var made := WideTable.new(look, _plan_of(which))
	made.board.sounded.connect(sounds.play)
	add_child(made)
	# Cards hear of the mouse before the worlds do.
	move_child(made, 0)
	_tables[which] = made


## The essential view has its own way to lay out the cards, and they glide there and back. From above, they lie where they lie
## for one's own seat.
func _lay_out() -> void:
	plain = CameraRig.looks_down(rig.view)
	var shape := _shape_now()
	var above := _above_now()
	_show_tables()
	if _layout.shape == shape and _layout.above == above and _layout.facing == _faces_me() and _lives[0].plain == plain:
		return
	_layout.shape = shape
	_layout.above = above
	_layout.facing = _faces_me()
	for seat in _lives.size():
		_lives[seat].plain = plain
		_lives[seat].position = _layout.life(seat)
	for card: Node in get_children():
		if card is Card3D:
			card.shape = shape
	_piled.clear()
	refresh([])
	laid_out.emit()


## Before a game begins: no fire burns, and nobody holds cards until `deal`. Waking lights every fire
## that `wake_life` has not lit yet.
func sleep(now: bool) -> void:
	for life in _lives:
		if life.asleep != now:
			life.asleep = now
	if now:
		_undealt = true
		refresh([])


func wake_life(seat: int) -> void:
	_lives[seat].asleep = false


## Deals the first hands, a card to everybody in turn.
func deal() -> void:
	_undealt = false
	_dealing = true
	refresh([])
	_dealing = false
	for i in Sounds.LONGEST:
		sounds.play("draw", _layout.pile(i % people.size(), "library").origin)


## After the game: turns up the next card of a library, or a hand.
func _show_last(what: String, seat: int) -> void:
	sounds.play("draw", _layout.pile(seat, "library").origin)
	if what == "next_card":
		game.turn_up(seat)
	else:
		game.show_hand(seat)


## The cards that a character holds.
func held_by(seat: int) -> Array:
	return _hands[seat]


## The card that follows the mouse, or null.
func dragged() -> Card3D:
	return _input.dragged if is_instance_valid(_input.dragged) else null


## The player whose cards, character, name or life total are under the mouse, or -1. One's own hand is always there, so it says
## nothing.
func seat_pointed_at() -> int:
	var card := _input.hovered if is_instance_valid(_input.hovered) else null
	if card and card.data and card.lies():
		return TableLayout.side_of(card.data) if card.data.has("now") else -1
	return _input.seat_pointed_at()


## The number of the card on the table under the mouse, or 0.
func pointed_at() -> int:
	var card := _input.hovered if is_instance_valid(_input.hovered) else null
	return card.id if card and card.lies() and card.id > 0 else 0


## Goes to a view: CameraRig.ESSENTIAL, CameraRig.ABOVE or CameraRig.HOME.
func look_from(which: String) -> void:
	match which:
		CameraRig.ABOVE:
			rig.go_above()
		CameraRig.ESSENTIAL:
			rig.go_essential()
		CameraRig.HOME:
			rig.go_home()


## After the player changed something in the options.
func use_settings() -> void:
	var had_letters := Zzz.are_shown
	_choose_effects()
	_lay_out()
	_show_lands()
	if had_letters != Zzz.are_shown:
		for card: Card3D in cards.values():
			card.write_again()


## Whether blows, sparks and a shaking view show what happens, or only numbers and words.
func _choose_effects() -> void:
	effects.strong = game.settings.get("effects", true)
	spectacle.large_spells = game.settings.get("large_spells", true)
	spectacle.entrances = game.settings.get("entrances", true)
	Zzz.show_all(effects.strong)
	KeywordSigns.use(Quality.now.keywords, effects.strong)


func color_of(seat: int) -> Color:
	return look.about(people[seat].get_meta("who", seat)).color


func _new_card(id: int) -> Card3D:
	var card := Card3D.new()
	card.id = id
	card.shape = _layout.shape
	add_child(card)
	card.landed.connect(_on_landed.bind(card))
	return card


func _on_landed(card: Card3D) -> void:
	if not card.lies():
		return
	var heavy := card.weight() if cards.get(card.id) == card and not card.has_meta("pile") else 0.0
	sounds.play("place", card.global_position, heavy * 7, 1 - heavy * 0.4)
	if heavy > 0:
		effects.land(card.goal.origin, card.goal.basis.x.length() * Card3D.WIDTH * 0.6, heavy)
	if heavy > 0.45 and effects.strong:
		rig.shake(heavy * 0.35)


## Lets a card fly to its goal, a moment after the ones before it.
func _launch(card: Card3D, seat := 0, number := -1) -> void:
	card.fly((number * people.size() + posmod(seat - game.seat, people.size())) * 0.045 if _dealing and number >= 0 else minf(_starts * 0.07, 0.8))
	_starts += 1


# ---- Drawing the game ----

func _on_changed(events: Array) -> void:
	refresh(events)


func refresh(events: Array) -> void:
	_starts = 0
	_was.clear()
	_going_along.clear()
	_follow(events)
	_sort_options()
	game.foresee()
	_place_cards()
	_place_hidden_cards()
	_draw_arrows()
	_fight_signs.show_for(game.outcome, cards)
	darken()
	_show_turn()
	_story.tell(events)
	hud.show_game(game, _plain, _by_player, _loose_cards(), _piles(), _ordered())
	hud.show_ability(_asking())


## The places on the cloth, and whose turn it is.
func _show_turn() -> void:
	var colors: Array[Color] = []
	for seat in _lives.size():
		# From above, the part of a player who is out turns grey.
		colors.append(Places.OUT if plain and game.state.view.players[seat].lost else color_of(seat))
		_lives[seat].active = seat == game.state.view.active
	_places.show_for(_layout, colors, _kinds_of_piles(), game.state.view.active)
	_show_lands()


## What grows on the island for the lands of everybody, from us on.
func _show_lands() -> void:
	var lands: Array[Dictionary] = []
	if game.settings.get("lands_grow", true):
		lands = Growth.lands_of(game.state.view)
	get_tree().call_group("board", "show_lands", lands.slice(game.seat) + lands.slice(0, game.seat))


## The piles that this game has. Every one takes room from other cards, so exile is there as soon as somebody has a card
## in it.
func _kinds_of_piles() -> Array[String]:
	var out: Array[String] = ["library", "graveyard"]
	if game.state.view.players.any(func(p: Dictionary) -> bool: return p.get("commanders") or _command(p) or p.get("attractions_left")):
		out.push_front("command")
	if game.state.view.exile:
		out.append("exile")
	return out


## Keeps cards the same thing when they change zones, although the engine numbers them anew.
func _follow(events: Array) -> void:
	for e: Dictionary in events:
		var about: Dictionary = e.event
		if about.type != "moved" or about.new == null:
			continue
		if about.old != null and cards.has(about.old):
			var card: Card3D = cards[about.old]
			cards.erase(about.old)
			card.id = about.new
			card.set_meta("takes_off", true)
			_was[about.old] = card
			cards[about.new] = card
		else:
			_came_from[about.new] = [about.from, about.owner]


func _place_cards() -> void:
	var view: Dictionary = game.state.view
	var wanted := {}
	# What phased out keeps its place, but is only half there.
	var on_table: Array = view.battlefield + view.get("phased_out", []).map(func(c: Dictionary) -> Dictionary: return c.merged({"phased_out": true}))
	var picked := game.fight.picked
	_fights = _combat()
	_foes = game.fight.targets()
	var piles := _kinds_of_piles()
	if _laid_for.is_empty() or not _same_cards(on_table, _laid_for[0]) or _laid_for[1] != _fights or _laid_for[2] != picked or _laid_for[3] != _layout.facing or _laid_for[4] != _layout.shape or _laid_for[5] != piles:
		_layout.piles = piles
		_laid = _layout.battlefield(view.merged({"battlefield": on_table, "combat": _fights, "picked": picked}, true))
		_laid_for = [on_table, _fights.duplicate(true), picked.duplicate(), _layout.facing, _layout.shape, piles]
		# In the essential view the piles lie on the same lines.
		_piled.clear()
	var places := _laid
	for c: Dictionary in on_table:
		var place: Transform3D = places[c.id].place
		if c.id in picked:
			place.origin.y += PICKED_UP
		_put(wanted, c, place, true, places[c.id].count)
	for p: Dictionary in view.players:
		_put_pile(wanted, p.graveyard, p.id, "graveyard")
		_put_pile(wanted, _command(p), p.id, "command")
		_put_pile(wanted, view.exile.filter(func(c: Dictionary) -> bool: return c.owner == p.id), p.id, "exile")
	_choose_hand()
	_place_hands(wanted)
	_place_stack(wanted)
	for id: int in cards.keys():
		if not wanted.has(id):
			# A token that is gone may still strike.
			_was[id] = cards[id]
			_send_away(cards[id])
			cards.erase(id)
	_came_from.clear()


## All cards in hands that we see. One's own wait below the edge of the screen while another hand is open.
func _place_hands(wanted: Dictionary) -> void:
	var open: Array[Card3D] = []
	var others: Array[Card3D] = []
	hand.asked_for = false
	for p: Dictionary in game.state.view.players:
		var held := _hand_of(p.id)
		for i in held.size():
			var c: Dictionary = held[i]
			var before_us: bool = p.id == _open_hand or p.id == game.seat
			_put(wanted, c, cards[c.id].goal if before_us and cards.has(c.id) else _held(p.id, i, held.size()), false)
			var card: Card3D = cards[c.id]
			card.set_meta("hand" if before_us else "held", [i, held.size(), p.id])
			card.quick = before_us
			card.mark("To the\nbottom" if before_us and c.id in game.mulligan.chosen else "")
			_going_along.append(card)
			if before_us:
				(open if p.id == _open_hand else others).append(card)
				hand.asked_for = hand.asked_for or p.id == _open_hand and _by_object.has(c.id)
	_find_borrowed()
	for i in _borrowed.size():
		var c: Dictionary = _borrowed[i]
		_put(wanted, c, cards[c.id].goal if cards.has(c.id) else _held(c.owner, i, _borrowed.size()), false)
		var card: Card3D = cards[c.id]
		card.set_meta("hand", [open.size(), open.size() + 1, c.owner])
		card.quick = true
		card.mark(Wording.comes_from(game, c), true)
		_going_along.append(card)
		open.append(card)
	# What can be cast is no question about the hand.
	hand.asked_for = game.my_turn_to_choose() and (hand.asked_for and TableGame.kind_of(game.state.decision) != "priority" or game.mulligan.is_on() or TableGame.kind_of(game.state.decision) == "mulligan")
	hand.hold(open, others)
	for card: Card3D in open + others:
		card.goal = hand.place_of(card, false)


## Cards that the player may play from a place where they cannot be clicked, such as the top of a library, are beside those
## in their hand. Once one was there, it stays as long as it can be seen, and does not come and go with every question.
func _find_borrowed() -> void:
	var view: Dictionary = game.state.view
	var asks_now: bool = game.my_turn_to_choose() and TableGame.kind_of(game.state.decision) == "priority"
	var may: Array = view.get("may_play", []).map(func(one: Array) -> int: return one[0])
	var before := _borrowed.map(func(c: Dictionary) -> int: return c.id)
	_borrowed.assign(view.looking_at.filter(func(c: Dictionary) -> bool:
		return not _is_held(c) and (c.id in before or c.id in may or asks_now and _by_object.has(c.id))))


## Whether this card is in the hand of somebody for whom the player decides.
func _is_held(card: Dictionary) -> bool:
	return card in TableGame.hand_of(game.state.view, card.owner)


## The engine gives the same dictionary again for a card that did not change.
static func _same_cards(now: Array, before: Array) -> bool:
	if now.size() != before.size():
		return false
	for i in now.size():
		if not is_same(now[i], before[i]):
			return false
	return true


## The part of the screen that a card covers now.
func seen_box(card: Card3D) -> Rect2:
	return _box_at(card.global_transform)


## The same for a card that lies there.
func _box_at(place: Transform3D) -> Rect2:
	var out := Rect2(rig.camera.unproject_position(place.origin), Vector2.ZERO)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			out = out.expand(rig.camera.unproject_position(place * Vector3(x * Card3D.WIDTH, 0, z * Card3D.HEIGHT)))
	return out


## What a large picture should leave free, each with how bad it is to cover it, see FreeRoom: the life totals, whoever fights,
## what can be chosen and the stack, and rather also all other cards but this one.
func keeps(but: Card3D) -> Array[Array]:
	var out: Array[Array] = []
	for seat in _lives.size():
		var there := life_point(seat)
		if not rig.camera.is_position_behind(there):
			out.append([Rect2(rig.camera.unproject_position(there), Vector2.ZERO).grow(42), 5.0])
	var matters := _to_be_seen()
	for a: Dictionary in _combat():
		matters.append_array([a.attacker] + a.blockers)
	for id: int in cards:
		var card: Card3D = cards[id]
		if card != but and card.visible and not rig.camera.is_position_behind(card.global_position):
			out.append([seen_box(card), 4.0 if id in matters or card.has_meta("stack") else 0.7])
	return out


## The same for words that stand there for a moment: they cover no card at all if there is any other room, neither where it
## is nor where it is on its way to.
func keeps_all() -> Array[Array]:
	var out: Array[Array] = []
	for one in keeps(null):
		out.append([one[0], maxf(one[1], 3.0)])
	for card: Card3D in cards.values():
		if card.visible and not card.goal.origin.is_equal_approx(card.global_position) and not rig.camera.is_position_behind(card.goal.origin):
			out.append([_box_at(card.goal), 3.0])
	return out


## The ids of the cards that one has to see now: what can be chosen, and the targets of what is on the stack.
func _to_be_seen() -> Array:
	var out := []
	for item: Dictionary in game.state.view.stack:
		out.append_array(item.targets)
	return (out + game.fight.targets()).filter(func(one: Dictionary) -> bool: return one.has("object")).map(func(one: Dictionary) -> int: return one.object)


## Everything on the stack, and what is being cast just now.
func _place_stack(wanted: Dictionary) -> void:
	var view: Dictionary = game.state.view
	_layout.in_fight = not _combat().is_empty()
	var items: Array = view.stack.map(as_card)
	var being_cast: Variant = view.announcing
	if being_cast != null and being_cast.card != null and not wanted.has(being_cast.source):
		items.append(as_card({"id": being_cast.source, "card": being_cast.card, "name": being_cast.name, "text": being_cast.text, "controller": being_cast.controller}))
	_layout.make_room(_laid, items.size(), _to_be_seen())
	# That all of them resolve goes without saying.
	var fate := Forecast.of(view) if Forecast.matters(view) else {}
	for i in items.size():
		var c: Dictionary = items[i]
		_put(wanted, c, _layout.stack(rig.camera, i, items.size(), TableLayout.is_wide(c)), false)
		var card: Card3D = cards[c.id]
		card.set_meta("stack", [i, items.size()])
		_going_along.append(card)
		card.tag(items.size() - i if items.size() > 1 else 0, game.state.names[c.now.controller], color_of(c.now.controller).lightened(0.45), fate.get(c.id, Forecast.OPEN), _layout.stack_seen(items.size()) if i < items.size() - 1 else 1.0)


## Whoever decides for somebody else sees their hand instead of the own one. It stays open until there is
## something to decide for another player, so that hands do not change places at every step.
func _choose_hand() -> void:
	if game.my_turn_to_choose():
		_open_hand = game.whose()
	if game.state.view.players[_open_hand].get("controlled_by") != game.seat:
		_open_hand = game.seat


func _hand_of(seat: int) -> Array:
	if _undealt:
		return []
	var hand: Array = game.state.view.hand if seat == game.seat else TableGame.hand_of(game.state.view, seat)
	return hand + _last_cards(seat, hand.is_empty())


## What somebody shows after the game. What they drew since then goes into their hand as well.
func _last_cards(seat: int, with_hand: bool) -> Array:
	var all := game.unplayed()
	var out := []
	for which: String in ["hand", "next"] if with_hand else ["next"]:
		var numbers: Array = all[seat].get(which, []) if all else []
		for i in numbers.size():
			if not _last.has([seat, which, i]):
				# The engine has no numbers for these any more. Ours are below all others.
				var card := CardBook.as_card(faces.definition.call(numbers[i]), numbers[i])
				card.id = -10000 - _last.size()
				card.owner = seat
				card.now.controller = seat
				_last[[seat, which, i]] = card
				_came_from[card.id] = ["hand" if which == "hand" else "library", seat]
			out.append(_last[[seat, which, i]])
	return out


## The command zone, with the companion beside it, which waits outside the game.
static func _command(p: Dictionary) -> Array:
	return p.command + ([p.companion] if p.get("companion") != null else [])


func _put(wanted: Dictionary, data: Dictionary, place: Transform3D, on_battlefield: bool, count := 1) -> void:
	var card: Card3D = cards.get(data.id)
	if not card:
		card = _new_card(data.id)
		cards[data.id] = card
		card.jump_to(_start_of(data))
		card.set_meta("takes_off", true)
	wanted[data.id] = true
	var in_heap := count if on_battlefield else -1
	var same := is_same(card.data, data) and card.in_heap == in_heap
	if not same or not on_battlefield:
		_forget_place(card)
		card.quick = false
	card.goal = place
	if not same:
		card.in_heap = in_heap
		card.dress(faces.front(data), _back)
		# Loyalty and defense go up and down all the time, so only a creature that changed stands out.
		var printed := faces.printed(data)
		var usual := Wording.printed_strength(printed) if "creature" in data.now.types else Wording.strength(data)
		card.write(data, on_battlefield, usual, count, Gained.words(data, printed))
		card.fade(data.has("phased_out"))
	card.shine(_glow_of(data, _fights, _foes))
	if card.has_meta("takes_off"):
		card.remove_meta("takes_off")
		_launch(card, game.seat, game.state.view.hand.find(data))


func _forget_place(card: Card3D) -> void:
	for place: String in ["hand", "held", "stack", "pile"]:
		if card.has_meta(place):
			card.remove_meta(place)
	card.untag()
	card.on_screen = false


func _put_pile(wanted: Dictionary, pile: Array, seat: int, which: String) -> void:
	# The Attraction deck belongs to the command zone. It lies under everything else there.
	var below: float = game.state.view.players[seat].get("attractions_left", 0) * _thick() if which == "command" else 0.0
	var key := [seat, which]
	var laid: Array = _piled.get(key, [[], -1.0, []])
	if laid[1] != below or not _same_cards(pile, laid[0]):
		laid = [pile, below, range(pile.size()).map(func(i: int) -> Transform3D: return _layout.pile(seat, which, below + i))]
		_piled[key] = laid
	for i in pile.size():
		_put(wanted, pile[i], laid[2][i], false)
		cards[pile[i].id].set_meta("pile", true)


## Where a card that is new to us comes from.
func _start_of(data: Dictionary) -> Transform3D:
	var owner: int = data.get("owner", data.now.controller)
	var from: Array = _came_from.get(data.id, ["", owner])
	if not _came_from.has(data.id) and game.state.view.hand.has(data):
		from[0] = "library"  # the opening hand
	elif not _came_from.has(data.id) and data.get("zone") == "hand":
		from[0] = "hand"
	match from[0]:
		"library":
			return _layout.pile(from[1], "library", 24, true)
		"hand":
			if from[1] != game.seat:
				return _hand_place(from[1])
		"graveyard", "exile", "command":
			return _layout.pile(from[1], from[0], 10)
	return _layout.seat_space(owner) * Transform3D(Basis.IDENTITY, Vector3(0, Look.TABLE_HEIGHT + 0.5, 0.5))


## A card went where nobody sees it, or a token is gone.
func _send_away(card: Card3D) -> void:
	card.shine("none")
	card.collision_layer = 0
	card.quick = false
	card.raised = 0
	var owner: int = card.data.get("owner", game.seat)
	var to_hand: bool = owner != game.seat and card.data.get("zone") == "hand" and (card.has_meta("hand") or card.has_meta("held"))
	_forget_place(card)
	if card.data.get("token", false):
		# Not before a blow that it may still strike.
		create_tween().tween_callback(func() -> void: card.goal = card.goal.scaled_local(Vector3.ONE * 0.05)).set_delay(0.4)
	else:
		card.goal = _hand_place(owner) if to_hand else _layout.pile(owner, "library", 24, true)
		_launch(card)
	create_tween().tween_callback(card.queue_free).set_delay(1.1)


## What is on the stack, in the shape of a card.
func as_card(item: Dictionary) -> Dictionary:
	var source: Variant = find(item.source) if item.get("card") == null else null
	var number: Variant = source.card if source != null else item.get("card")
	# What an ability comes from may be gone.
	var printed: Dictionary = faces.definition.call(number) if number != null else faces.called.call(item.name) if faces.called.is_valid() else {}
	var card := CardBook.as_card(printed, number if number != null else -1, item)
	if item.get("card") != null:
		return card
	var choosing: bool = game.my_turn_to_choose() and TableGame.kind_of(game.state.decision) == "choose_mode"
	return CardBook.as_ability(card, source, item, Wording.ability(item, printed, choosing))


## Where the targets are that you can choose for an ability now, on the screen.
func _aims(camera: Camera3D) -> PackedVector2Array:
	var out := PackedVector2Array()
	if hud.shows_ability() and game.my_turn_to_choose():
		for o: Dictionary in game.state.decision.options:
			var aim := TableGame.aim_of(o)
			if aim:
				out.append(camera.unproject_position(_point_of(aim).call()))
	return out


## The ability for which you choose targets or a mode now, as a card, or {}. A spell lies on the stack already.
func _asking() -> Dictionary:
	var played: Variant = game.state.view.get("announcing")
	if played == null or played.card != null or not game.my_turn_to_choose():
		return {}
	return as_card(played.merged({"id": played.source}))


func _place_hidden_cards() -> void:
	for p: Dictionary in game.state.view.players:
		_stack_up(_libraries[p.id], p.id, "library", p.library_size)
		if p.get("attractions_left") and not _attraction_decks.has(p.id):
			_attraction_decks[p.id] = _new_card(-2000 - p.id)
			_attraction_decks[p.id].dress(null, _back)
			_attraction_decks[p.id].jump_to(_layout.pile(p.id, "command", 0, true))
		if _attraction_decks.has(p.id):
			_stack_up(_attraction_decks[p.id], p.id, "command", p.get("attractions_left", 0))
		var held: Array = _hands[p.id]
		# The cards of a hand that lies open before us are on the screen, so its player holds as many blank ones.
		var on_screen: bool = p.id == game.seat or p.id == _open_hand
		var hidden: int = 0 if _undealt else maxi(0, p.hand_size - (0 if on_screen else _hand_of(p.id).size()))
		if p.lost and held and not hidden:
			_clear_away(p.id)
			continue
		while held.size() < hidden:
			var card := _new_card(-1)
			card.collision_layer = 0
			# Both sides show the back.
			card.dress(null, _back)
			held.append(card)
			if on_screen:
				card.jump_to(TableLayout.held(_hand_place(p.id), held.size() - 1, hidden))
				continue
			card.jump_to(_layout.pile(p.id, "library", p.library_size * _thick(), true))
			_launch(card, p.id, held.size() - 1)
		while held.size() > hidden:
			held.pop_back().queue_free()


## The cards of somebody who is out have left the game. They still lie where they were put down for a moment, and then
## they vanish.
func _clear_away(seat: int) -> void:
	if _clearing.has(seat):
		return
	_clearing[seat] = true
	create_tween().tween_callback(func() -> void:
		_clearing.erase(seat)
		if not game.state.view.players[seat].lost:
			return
		var gone: Array = _hands[seat]
		_hands[seat] = []
		for card: Card3D in gone:
			card.goal = card.goal.scaled_local(Vector3.ONE * 0.05)
			create_tween().tween_callback(card.queue_free).set_delay(0.5)).set_delay(LIES)


## One card that is as thick as a whole deck, face down.
func _stack_up(deck: Card3D, seat: int, which: String, count: int) -> void:
	deck.visible = count > 0
	deck._body.scale.y = maxf(1, count * _thick())
	deck.goal = _layout.pile(seat, which, count * _thick() - 1, true)


func _thick() -> float:
	return THIN if plain else THICK


func _glow_of(card: Dictionary, fights := _combat(), targets := game.fight.targets()) -> String:
	if game.mulligan.is_on():
		return "picked" if card.id in game.mulligan.chosen else "usable" if game.mulligan.can(card.id) else "none"
	if payment_marks.ids.has(card.id):
		return "pays"
	if aims(card.id) and TableGame.choice_of(_by_object[card.id][0]) == "band":
		return "usable"
	if card.id in game.fight.picked:
		return "picked"
	# Now is about whom the picked ones fight.
	if targets and {"object": card.id} in targets:
		return "usable"
	for a: Dictionary in fights:
		if a.attacker == card.id:
			return "attack"
		if card.id in a.blockers:
			return "block"
	if _mana.has(card.id) and _shows_mana() and (quick or not _by_object.has(card.id)):
		return "mana"
	return "usable" if _by_object.has(card.id) and not quick else "none"


## Cards that can be tapped early only glow for whoever pays by hand, or holds the key for it. Otherwise all lands would.
func _shows_mana() -> bool:
	return quick or not game.settings.auto_pay


## From now on a click only taps for mana, or does what it always does.
func tap_quickly(on: bool) -> void:
	quick = on
	cards.keys().map(glow_again)


## After something else changed the glow of this card.
func glow_again(id: int) -> void:
	var card: Card3D = cards.get(id)
	if card and card.data:
		card.shine(_glow_of(card.data))


## What happens if the player plays the card that they hold, or nothing. With several ways it is the usual one.
func option_in_hand() -> Dictionary:
	var card := _input.held_card()
	var ways: Array = _by_object.get(card.id, []).filter(TableGame.may_cost) if card else []
	for o: Dictionary in ways:
		if TableGame.choice_of(o) == "cast":
			return o
	return ways[0] if ways else {}


func gives_mana(id: int) -> bool:
	return _mana.has(id)


## Who fights whom, with what is only planned.
func _combat() -> Array:
	return game.fight.combat(game.state.view.combat)


func _draw_arrows() -> void:
	_arrows.clear()
	var view: Dictionary = game.state.view
	_arrows.add(_aim_from, _aim_to, Color("ffd76b"))
	for id: int in game.fight.picked:
		_arrows.add(_point_of({"object": id}), _spot_for.bind(id), Color("ffd76b"))
	if asks_for() >= 0:
		_arrows.add(_point_of({"object": asks_for()}), _spot_to_choose, Color("ffd76b"))
	_coming.hand_shows = hand.fan().shows
	_coming.show_for(Wording.over_players(game), game.fight.attacks(), _point_of)
	var combat := _combat()
	var by := {}  # target: who attacks it
	for a: Dictionary in combat:
		by.get_or_add(a.defender, []).append(a.attacker)
	for target: Dictionary in by:
		# With more than two players they stand together in front of whoever they attack, and one arrow is enough.
		for who: Array in ([by[target]] if _layout.go_to_defender() else by[target].map(func(id: int) -> Array: return [id])):
			_arrows.add(_middle_of(who), _before(target, _middle_of(who)), Color("e8371a"))
	for a: Dictionary in combat:
		var band := TableGame.band_of(view, a.attacker)
		if band and band[0] != a.attacker:
			_arrows.add(_point_of({"object": a.attacker}), _point_of({"object": band[0]}), Color("ffd76b"))
		for b: int in a.blockers:
			_arrows.add(_point_of({"object": b}), _point_of({"object": a.attacker}), Color("2f8fe0"))
	for c: Dictionary in view.battlefield:
		# Both know of each other, and one link is enough.
		if c.get("paired_with") != null and c.id < c.paired_with:
			_arrows.link(_point_of({"object": c.id}), _point_of({"object": c.paired_with}), Color("ff9fd0"))
	var items: Array = view.stack.duplicate()
	var fate := Forecast.of(view)
	if view.announcing != null:
		items.append(view.announcing.merged({"id": view.announcing.source}))
	for item: Dictionary in items:
		for t: Dictionary in item.targets:
			# What does nothing any more has a faint arrow.
			var strong := 0.3 if fate.get(item.id) in [Forecast.COUNTERED, Forecast.NO_TARGET] else 1.0
			if view.stack.any(func(other: Dictionary) -> bool: return {"object": other.id} == t):
				_arrows.hop(_over_card(item.id, -1), _over_card(t.object, 1), color_of(item.controller).lightened(0.35), strong)
			else:
				_arrows.add(_point_of({"object": item.id}), _point_of(t), Color("e8b02a"), strong)


## What the player has to choose from now, if something of it is on the table: {cards: {id: true}, seats: {seat: true}}, with the
## card for which they choose. Empty while they may do this and that.
func to_choose() -> Dictionary:
	var ids := {}
	var seats := {}
	var targets := _targets()
	if targets:
		for id: int in game.fight.picked + ([_input.aiming.id] if is_instance_valid(_input.aiming) else []):
			ids[id] = true
		for one: Dictionary in targets:
			if one.has("player"):
				seats[one.player] = true
			else:
				ids[one.object] = true
	elif game.my_turn_to_choose() and not game.fight.is_on() and TableGame.kind_of(game.state.decision) not in ["priority", "pay_mana"]:
		for seat: int in _by_player:
			seats[seat] = true
		for id: int in _by_object:
			ids[id] = true
		if seats.is_empty() and not ids.keys().any(func(id: int) -> bool: return cards.has(id) and not cards[id].has_meta("hand")):
			return {}
		var announced: Variant = game.state.view.announcing
		for id: int in [asks_for(), announced.source if announced != null else -1]:
			ids[id] = true
	return {"cards": ids, "seats": seats} if ids or seats else {}


## Everything that cannot be chosen goes dark.
func darken() -> void:
	var bright := to_choose()
	_veil.goal = 0.0 if bright.is_empty() else Veil.FIGHT if game.fight.is_on() else Veil.DARK
	# While the light comes back, those that had it keep it.
	if bright or not _veil.dark:
		_spare(bright)


## How much of the light is gone now.
func darkness() -> float:
	return _veil.dark


func _spare(bright: Dictionary) -> void:
	for id: int in cards:
		cards[id].spared = bright.get("cards", {}).has(id)
	hand.spared = bright.is_empty() or hand.cards.any(func(card: Card3D) -> bool: return card.spared)
	for seat in people.size():
		var yes: bool = bright.get("seats", {}).has(seat)
		if _lives[seat].spared != yes:
			_lives[seat].spared = yes
			Veil.spare(people[seat], yes)


## Where the arrow of a picked creature ends: at the mouse, or at whom it could fight there. While the mouse is
## somewhere else, there is no arrow.
func _spot_for(id: int) -> Vector3:
	var here := _point_of({"object": id}).call() as Vector3
	if _input.aiming or get_viewport().gui_get_hovered_control():
		return here
	var target := _meant(_input.foe_at(_input.at, null), [id])
	return _before(target, func() -> Vector3: return here).call() if target else _mouse_or(here)


## The card whose spell or ability has to get a target from the player now, or -1.
func asks_for() -> int:
	if not game.my_turn_to_choose() or TableGame.kind_of(game.state.decision) != "choose_target":
		return -1
	return TableGame.details_of(game.state.decision).get("source", -1)


## Where its arrow ends: at the target that a click would choose, or else at the mouse. There is none while the mouse is over
## something that has nothing to do with it.
func _spot_to_choose() -> Vector3:
	var here := _point_of({"object": asks_for()}).call() as Vector3
	var target := _input.target_now()
	if target.has("object") and _by_object.has(target.object) or target.has("player") and _by_player.has(target.player):
		return _point_of(target).call()
	return here if get_viewport().gui_get_hovered_control() else _mouse_or(here)


## The place on the table under the mouse, or this one if there is none.
func _mouse_or(here: Vector3) -> Vector3:
	var place: Variant = _on_table(_input.at) if get_viewport().get_visible_rect().has_point(_input.at) else null
	return place if place != null else here


## Where an attack ends that comes `from` there: right before the life total, so that its number can still be read. In the
## essential view that would be across lands and blockers, and the arrow ends where the part of that player begins.
func _before(target: Dictionary, from: Callable) -> Callable:
	if target.has("object"):
		return _point_of(target)
	if _layout.is_flat():
		var plan := _layout.shape as Quarters
		var part := plan.cells[_layout.place_of(target.player)].grow(-ARRIVES)
		return func() -> Vector3:
			var start: Vector3 = from.call()
			var at := plan.on_screen(Vector2(start.x, start.z))
			# Not in a corner, where the parts of several players meet and nobody can tell whose it is.
			var away := Vector2(ASIDE, 0) if at.y < part.position.y or at.y > part.end.y else Vector2(0, ASIDE)
			var there := plan.at(at.clamp(part.position + away, part.end - away))
			return Vector3(there.x, Look.TABLE_HEIGHT + 0.02, there.y)
	var there := life_point(target.player)
	var place := Vector3(there.x, Look.TABLE_HEIGHT + 0.02, there.z) - Vector3(there.x, 0, there.z).normalized() * 0.14
	return func() -> Vector3: return place


func _middle_of(who: Array) -> Callable:
	var points := who.map(func(id: int) -> Callable: return _point_of({"object": id}))
	return func() -> Vector3: return points.reduce(func(sum: Vector3, one: Callable) -> Vector3: return sum + one.call(), Vector3.ZERO) / points.size()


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
		return func() -> Vector3: return life_point(target.player)
	return func() -> Vector3:
		var card: Variant = cards.get(target.object)
		if card and card.on_screen:
			# The hand lies on the screen, in front of the table. There, this is the place behind it.
			var behind: Variant = _on_table(rig.camera.unproject_position(card.global_position))
			if behind != null:
				return behind
		return card.global_position + Vector3(0, 0.01, 0) if card else Vector3(0, Look.TABLE_HEIGHT + 0.1, 0)


## On the upper edge of a card on the stack, in the part of it that can be seen. Arrows begin on one side of that and
## end on the other, so that they do not cross.
func _over_card(id: int, side: int) -> Callable:
	return func() -> Vector3:
		var card: Card3D = cards.get(id)
		if not card or not card.has_meta("stack"):
			return _point_of({"object": id}).call()
		var at: Array = card.get_meta("stack")
		var seen := _layout.stack_seen(at[1]) if at[0] < at[1] - 1 else 1.0
		var half := Vector2(Card3D.WIDTH, Card3D.HEIGHT) / 2
		var along := half.x * (seen - 1) + side * half.x * seen * 0.3
		return card.global_transform * (Vector3(half.y, 0.002, along) if TableLayout.is_wide(card.data) else Vector3(along, 0.002, -half.y))


func hand_point(seat: int) -> Vector3:
	return life_point(seat) + Vector3(0, 0.1, 0) if seat == game.seat else _hand_place(seat).origin


## Where the cards are that somebody holds: in front of their character, or from above at their life total.
func _hand_place(seat: int) -> Transform3D:
	if plain:
		return Transform3D(Basis(Vector3.RIGHT, -PI / 2), life_point(seat))
	return _layout.laid_down(seat) if people[seat].beaten else people[seat].held_cards()


## The line before the cards of a player, from left to right for them: X is as long as it is. In the essential view it is
## still in their part, so that it is clear whose it is.
func rope_line(seat: int) -> Transform3D:
	var field := _layout.area(seat)
	var before := 0.0 if _layout.is_flat() else TurnRope.BEFORE
	var line := _layout.seat_space(seat) * Transform3D(Basis.IDENTITY, Vector3(field.position.x, TableLayout.TOP, field.position.y - before))
	return line.scaled_local(Vector3(field.size.x, 1, 1))


## Where the head of somebody is on the screen, or from above, where nobody sits, their life total, together with the name
## beside it.
func head_of(seat: int) -> Rect2:
	var camera := rig.camera
	if plain:
		var life := Rect2(camera.unproject_position(life_point(seat)), Vector2.ZERO).grow(32)
		var plan := _layout.seen_from()
		return life.merge(plan.shown(plan.names[_layout.place_of(seat)])) if plan and seat != game.seat else life
	var top := people[seat].top()
	# What is behind us would appear upside down.
	if camera.is_position_behind(top):
		return Rect2(camera.get_viewport().get_visible_rect().size / 2, Vector2.ZERO)
	var middle := camera.unproject_position(people[seat].face())
	# The top is where a name goes, which is above the hair.
	return Rect2(middle, Vector2.ZERO).grow(0.7 * (middle.y - camera.unproject_position(top).y))


## Somebody shows what they think of what happened, see Reactions. Where nobody sits, only what matters most shows, as a face.
func react(seat: int, what: String, power: float) -> void:
	if not game.settings.get("reactions", true):
		return
	if people[seat].is_visible_in_tree():
		people[seat].react(what)
	elif plain and seat != game.seat and power >= LOUD and not game.state.view.players[seat].lost:
		hud.show_mood(seat, what, head_of.bind(seat))


## Where the picture of somebody weeps on the screen whose character cannot be seen: in the middle of their part of the
## table from above, and at one's own seat at its far edge, beyond the cards. Null if the character is there.
func mourned_at(seat: int) -> Variant:
	if people[seat].is_visible_in_tree():
		return null
	var area := _layout.area(seat)
	var from_above := rig.camera.global_basis.z.y > 0.9
	var at := area.get_center() if from_above else Vector2(area.get_center().x, area.position.y)
	return rig.camera.unproject_position(_layout.seat_space(seat) * Vector3(at.x, TableLayout.TOP, at.y))


## A card that somebody else holds and that we may see. After the game such cards lie open on the table.
func _held(seat: int, index: int, count: int) -> Transform3D:
	if plain:
		return _layout.open_hand(seat, index, count)
	return TableLayout.held(_layout.laid_open(seat, people[seat].beaten) if game.is_over() else _hand_place(seat), index, count)


## In the flame, so that what points at it does not cover the number. From above there is none.
func life_point(seat: int) -> Vector3:
	return _lives[seat].global_position + Vector3(0, 0.03 if plain else 0.115, 0)


## The life total on the table. After a blow it waits until that hits.
func show_life(seat: int) -> void:
	var p: Dictionary = game.state.view.players[seat]
	_lives[seat].write("✕" if p.lost else str(p.life))


## The card with this number, also if it had it only before this change.
func card_of(id: int) -> Card3D:
	var card: Variant = _was.get(id, cards.get(id))
	return card if is_instance_valid(card) else null


## Whether the top of the stack is somebody else's and we may answer.
func _may_answer() -> bool:
	var stack: Array = game.state.view.stack
	return stack and stack[-1].controller != game.whose() and game.my_turn_to_choose()


## Whether the player has to look at the cards now.
func _must_look() -> bool:
	return game.settings.get("calm", true) and not game.is_over() and not _undealt and (_layout.in_fight or game.my_turn_to_choose())


func _exit_tree() -> void:
	Calm.want(false)
	# The island goes on without this game.
	get_tree().call_group("board", "show_lands", [])


func _process(delta: float) -> void:
	Calm.want(_must_look())
	var camera := rig.camera
	var hovered := _input.hovered if is_instance_valid(_input.hovered) else null
	hand.follow(delta)
	for card in _going_along:
		if card == _input.dragged:
			continue
		if card.has_meta("hand"):
			card.goal = hand.place_of(card, card == hovered)
			card.on_screen = card.arrives()
		elif card.has_meta("held"):
			var at: Array = card.get_meta("held")
			card.goal = _held(at[2], at[0], at[1])
		elif card.has_meta("stack"):
			var at: Array = card.get_meta("stack")
			card.goal = _layout.stack(camera, at[0], at[1], TableLayout.is_wide(card.data))
	if is_instance_valid(_input.dragged) and cards.get(_input.dragged.id) == _input.dragged:
		_input.dragged.on_screen = hand.holds(_input.at)
		_input.dragged.goal = hand.place_under(_input.at) if _input.dragged.on_screen else _under_mouse(_input.dragged)
	var up := hovered if hovered and cards.get(hovered.id) == hovered and hovered.lies() and not hovered.has_meta("pile") else null
	if is_instance_valid(_lifted) and _lifted != up:
		_lifted.raised = 0.0
	_lifted = up
	if up:
		up.raised = 0.012
	var told := hovered if hovered and cards.get(hovered.id) == hovered else null
	if is_instance_valid(_told) and _told != told:
		_told.pointed_at = false
	_told = told
	if told:
		told.pointed_at = true
	var state: Dictionary = game.state.view
	var thinks: int = state.waiting_for if state.waiting_for != null else state.active
	for seat in _hands.size():
		var who := people[seat]
		var fan := _hand_place(seat)
		var count := _hands[seat].size()
		var shows: bool = game.is_over() and seat != game.seat and not _hand_of(seat).is_empty()
		who.holding = 0 if _undealt or who.beaten or shows else maxi(count, game.state.view.players[seat].hand_size)
		who.alone = false
		who.busy = seat == thinks
		for i in count:
			_hands[seat][i].goal = TableLayout.held(fan, i, count, who.lifted if i == who.lifted_card % count else 0.0)
			# From above, they are only seen on their way there. The name of the player says how many there are.
			_hands[seat][i].visible = not plain or _hands[seat][i].is_flying()
	# One's own character would sit in front of the camera, or cover a corner of the view from the next chair.
	var own := people[game.seat]
	var there := camera.global_position - own.global_position
	var from_above := camera.global_basis.z.y > 0.9
	own.visible = filming or not from_above and Vector2(there.x, there.z).length() > 1.3 and camera.global_position.z < own.global_position.z - 0.2
	_face_words(camera, delta)
	# Whoever is out sees their own cards lie there as well, once they are not on the screen any more.
	var put_down: bool = own.beaten and not game.state.view.players[game.seat].hand_size
	for card: Card3D in _hands[game.seat]:
		card.visible = (own.visible or put_down) and not plain
	hud.place_plates(camera, people, game.seat, _aims(camera), _layout.seen_from(), hand.fan().area(true) if hand.is_up else Rect2())
	hud.fade_showcase(_may_answer(), delta)


## Whoever looks from another side of the table, or from far away, can read the words on the cards too. They only turn when
## somebody else sits across, so that they lie still while the view moves a little.
func _face_words(camera: Camera3D, delta: float) -> void:
	var looks := atan2(-camera.global_basis.x.z, camera.global_basis.x.x)
	var goal := 0.0
	for one in people:
		var turn := one.global_rotation.y
		if absf(angle_difference(looks, turn)) < absf(angle_difference(looks, goal)) - 0.01:
			goal = turn
	var eye := camera.global_position
	var pixels := get_viewport().get_visible_rect().size.y * get_viewport().get_screen_transform().get_scale().y / (2 * tan(deg_to_rad(camera.fov) / 2))
	# Not for every small step of the camera.
	var moved := eye.distance_to(Card3D.eye) > 0.05 or not is_equal_approx(pixels, Card3D.pixels)
	if is_zero_approx(angle_difference(Card3D.facing, goal)) and not moved:
		return
	if moved:
		Card3D.eye = eye
		Card3D.pixels = pixels
	Card3D.facing = goal if absf(angle_difference(Card3D.facing, goal)) < 0.01 else lerp_angle(Card3D.facing, goal, 1 - exp(-9 * delta))
	KeywordSigns.face(Card3D.facing)
	for card: Card3D in cards.values():
		card.turn_words()


# ---- What the player can do ----

func _sort_options() -> void:
	_by_object.clear()
	_mana.clear()
	_by_player.clear()
	_plain = []
	# Cards are put into order beside each other, and not by clicking them where they lie.
	if not game.my_turn_to_choose() or game.order.is_on():
		return
	var kind := TableGame.kind_of(game.state.decision)
	for option: Dictionary in game.state.decision.options:
		if kind == "priority" and TableGame.choice_of(option) == "tap_for_mana":
			_mana.get_or_add(TableGame.object_of(option), []).append(option)
			continue
		if TableGame.object_of(option) >= 0:
			_by_object.get_or_add(TableGame.object_of(option), []).append(option)
			# Each pair comes once, but may begin with either of them.
			if kind == "form_bands":
				for id: int in _band_or_one(TableGame.aim_of(option).object):
					_by_object.get_or_add(id, []).append(option)
			# Such a card may lie anywhere, and its other side may be meant. What can save a creature
			# mostly lies under it, where little of it shows.
			if kind in ["may_cast", "save_it"]:
				_plain.append(option)
		elif TableGame.player_of(option) >= 0:
			_by_player.get_or_add(TableGame.player_of(option), []).append(option)
		else:
			_plain.append(option)


func _band_or_one(id: int) -> Array:
	var band := TableGame.band_of(game.state.view, id)
	return band if band else [id]


## Whose library or Attraction deck this is, or -1 for any other card.
func seat_of_library(card: Card3D) -> int:
	var seat: Variant = _attraction_decks.find_key(card)
	return seat if seat != null else _libraries.find(card)


## Cards that can be chosen but do not lie on the table, for example while searching a library.
func _loose_cards() -> Array:
	var view: Dictionary = game.state.view
	if game.order.is_on():
		return []
	var out: Array = view.looking_at.filter(func(c: Dictionary) -> bool: return c not in _borrowed and not _is_held(c))
	if game.my_turn_to_choose() and TableGame.kind_of(game.state.decision) != "priority":
		# From outside the game, such as a companion before it begins.
		for c: Dictionary in view.get("sideboard", []):
			if _by_object.has(c.id) and not out.any(func(other: Dictionary) -> bool: return other.id == c.id):
				out.append(c)
		for p: Dictionary in view.players:
			for c: Dictionary in p.graveyard + view.exile.filter(func(c: Dictionary) -> bool: return c.owner == p.id):
				if _by_object.has(c.id):
					out.append(c)
	return out


## The cards that the player puts into order, by their numbers.
func _ordered() -> Dictionary:
	var out := {}
	for id: int in game.order.top + game.order.away:
		var card: Variant = find(id)
		out[id] = card if card != null else {}
	return out


## The cards of both piles while one of them has to be chosen, with null for a card that we may not see.
func _piles() -> Array:
	return TableGame.piles_of(game.state.decision).map(func(ids: Array) -> Array: return ids.map(find)) if game.my_turn_to_choose() else []


func find(id: Variant) -> Variant:
	var view: Dictionary = game.state.view
	var all: Array = view.battlefield + view.get("phased_out", []) + view.hand + view.looking_at + view.exile + view.get("sideboard", [])
	for p: Dictionary in view.players:
		all += p.graveyard + _command(p)
	for c: Dictionary in all:
		if c.id == id:
			return c
	return null


func can_use(id: int) -> bool:
	return not _ways(id).is_empty() or game.mulligan.can(id)


## The options for this card, with those to tap it for mana.
func _ways(id: int) -> Array:
	return _mana.get(id, []) if quick else _by_object.get(id, []) + _mana.get(id, [])


## Whether this card attacks, blocks or joins a band now, so that an arrow can go from it to somebody.
func aims(id: int) -> bool:
	return _by_object.has(id) and TableGame.choice_of(_by_object[id][0]) in ["attack", "block", "band"]


## Everything on the table and in the hand that can be used, from the left to the right.
func usable_cards() -> Array:
	var ids := _mana.keys() if quick else _by_object.keys()
	if _shows_mana() and not quick:
		ids += _mana.keys().filter(func(id: int) -> bool: return id not in ids)
	if game.fight.picked:
		# Now is about whom they fight. Players are among the buttons.
		ids = game.fight.targets().filter(func(t: Dictionary) -> bool: return t.has("object")).map(func(t: Dictionary) -> int: return t.object)
	if game.mulligan.is_on():
		ids = cards.keys().filter(game.mulligan.can)
	var out: Array = ids.filter(func(id: int) -> bool: return cards.has(id)).map(func(id: int) -> Card3D: return cards[id])
	out.sort_custom(func(a: Card3D, b: Card3D) -> bool:
		if a.has_meta("hand") != b.has_meta("hand"):
			return a.has_meta("hand")
		return rig.camera.unproject_position(a.goal.origin).x < rig.camera.unproject_position(b.goal.origin).x)
	return out


## The point of the cloth over which the stack is.
func stack_point() -> Vector3:
	return _layout.stack_point()


func pile_place(seat: int, which: String) -> Transform3D:
	return _layout.pile(seat, which)


func turn_of(seat: int) -> float:
	return _layout.turn_of(seat)


## How many seats after ours this one is.
func place_of(seat: int) -> int:
	return _layout.place_of(seat)


func _use(option: Dictionary) -> void:
	hud.close_menu()
	game.choose(option)


## A card was clicked: use it, or ask which way.
func pick(id: int) -> void:
	if game.mulligan.can(id):
		return plan_anew(game.mulligan.click.bind(id))
	var options := _ways(id)
	if options.is_empty():
		return
	if game.fight.can(id):
		return plan_anew(game.fight.pick.bind(id))
	var plain_way: bool = TableGame.choice_of(options[0]) not in ["cast_as", "play_land_as"]
	var commander := game.waiting_commander(id)
	if commander and options.all(func(o: Dictionary) -> bool: return TableGame.choice_of(o) in ["cast", "cast_as"]):
		var card: Variant = find(id)
		hud.open_menu(game, options, Wording.cast_commander(game, card.now.name, commander.casts, options), "Cast")
		return
	# A land that is tapped can be taken back. What costs life or the permanent itself first says so in the menu.
	var early: bool = options[0] in _mana.get(id, []) and not _shows_mana() and not TableGame.only_taps(options[0])
	if options.size() == 1 and plain_way and not early:
		_use(options[0])
	else:
		hud.open_menu(game, options)


## Whether a click on this player does something now: they can be chosen, or attacked by the creatures that are picked.
func can_pick(seat: int) -> bool:
	return _by_player.has(seat) or {"player": seat} in _targets()


func can_pick_somebody() -> bool:
	return not _by_player.is_empty() or not _targets().is_empty()


## Whom and what the creatures that are picked can fight, or the one from which an arrow reaches to the mouse.
func _targets() -> Array:
	return game.fight.targets_of(_input.aiming.id) if is_instance_valid(_input.aiming) else game.fight.targets()


## The seat whose life total this is, or -1.
func seat_of_life(token: Node) -> int:
	return _lives.find(token)


## A character, a life total, a name or a button for somebody was clicked. If the question has nothing to do with them, that
## gives a closer look at their cards.
func pick_player(seat: int) -> void:
	var options: Array = _by_player.get(seat, [])
	if options.size() == 1:
		_use(options[0])
	elif options:
		hud.open_menu(game, options)
	elif game.fight.picked or {"player": seat} in game.fight.everybody():
		fight_against({"player": seat})
	else:
		hud.open_board(seat)


## Changes who fights whom, before the player confirms it.
func plan_anew(change: Callable) -> void:
	change.call()
	sounds.play("click")
	refresh([])


## The creatures that are picked fight this player or permanent. Without any, the question shines up.
func fight_against(target: Dictionary) -> void:
	var plan := game.fight
	if not plan.is_on():
		return
	var whom := _meant(target, plan.picked)
	if whom:
		plan_anew(plan.aim.bind(whom))
	else:
		hud.nudge()
		if plan.picked.is_empty():
			for id: int in plan.rest():
				cards[id].bump()


## Whom these creatures fight when the player points at `target`: any card in front of a player stands for that player.
func _meant(target: Dictionary, who: Array) -> Dictionary:
	var can: Array = []
	for id: int in who:
		can.append_array(game.fight.targets_of(id))
	if target in can:
		return target
	if target.has("object") and game.fight.attacks():
		# Another attacker stands for whom it attacks.
		if game.fight.whom(target.object) in can:
			return game.fight.whom(target.object)
		var card: Variant = find(target.object)
		if card != null and card in game.state.view.battlefield and {"player": TableLayout.side_of(card)} in can:
			return {"player": TableLayout.side_of(card)}
	return {}


## An arrow from a creature that fights was let go over something.
func aim(id: int, target: Dictionary) -> void:
	if game.fight.can(id):
		var whom := _meant(target, [id])
		if whom:
			plan_anew(game.fight.aim.bind(whom, id))
		return
	var options: Array = _by_object.get(id, [])
	var fitting := options.filter(func(o: Dictionary) -> bool: return TableGame.aim_of(o) == target)
	if options and TableGame.choice_of(options[0]) == "band" and target.has("object"):
		var both := func(o: Dictionary, one: int, other: int) -> bool: return TableGame.object_of(o) == one and other in _band_or_one(TableGame.aim_of(o).object)
		fitting = options.filter(func(o: Dictionary) -> bool: return both.call(o, id, target.object) or both.call(o, target.object, id))
	if fitting:
		_use(fitting[0])


## A card that cannot be used was clicked: shows the pile it lies on, or those that are picked fight it.
func look_at_card(id: int) -> void:
	for p: Dictionary in game.state.view.players:
		for which: String in ["graveyard", "command"]:
			if (_command(p) if which == "command" else p[which]).any(func(c: Dictionary) -> bool: return c.id == id):
				_show_pile(p.id, which)
				return
	for c: Dictionary in game.state.view.exile:
		if c.id == id:
			_show_pile(c.owner, "exile")
			return
	if not show_why_not(id):
		fight_against({"object": id})


## Whether it was chosen for something that it is safe from. Then it shows that.
func show_why_not(id: int) -> bool:
	return _story.refuse(id)


func _show_pile(seat: int, which: String) -> void:
	var view: Dictionary = game.state.view
	var p: Dictionary = view.players[seat]
	var pile: Array = view.exile.filter(func(c: Dictionary) -> bool: return c.owner == seat) if which == "exile" else _command(p) if which == "command" else p[which]
	var title := "Companion" if which == "command" and p.command.is_empty() else Wording.title(which)
	hud.show_cards("%s of %s" % [title, game.state.names[seat]], pile, _by_object)


## The place on the table, or so far over it, under this point of the screen, or null.
func _on_table(point: Vector2, up := 0.0) -> Variant:
	var camera := rig.camera
	var place: Variant = Plane(Vector3.UP, Look.TABLE_HEIGHT + up).intersects_ray(camera.project_ray_origin(point), camera.project_ray_normal(point))
	return place if place != null and (plain or place.length() < 2.5) else null


## The player on whose part of the cloth this point of the screen is, or -1.
func seat_of_place(point: Vector2) -> int:
	var place: Variant = _on_table(point)
	return _layout.seat_on(place) if place != null else -1


## A dragged card floats over the table, under the mouse.
func _under_mouse(card: Card3D) -> Transform3D:
	var place: Variant = _on_table(_input.at, 0.09)
	if place == null:
		return card.goal
	return Transform3D(Basis(Vector3.RIGHT, 0.25).scaled(Vector3.ONE * 1.5), place)
