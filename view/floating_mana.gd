class_name FloatingMana
extends Node3D
## Everyone's floating mana beside their life, and the key to tap for it: while it is held, a click on a card taps it at
## once, and pressed twice, it taps everything that gives mana for nothing. It has to come after the TableView has drawn
## a change, so add it to the tree as a child of it, later than the cards.

## Within how many milliseconds the second press has to come.
const TWICE := 350

var view: TableView
var pools: Array[ManaPool] = []

var _last_press := -TWICE
## The card under the mouse that glows because it could be tapped.
var _over := 0
## A land that the player was asked about after everything else was tapped, and how much mana there was then.
var _asked := 0
var _had := 0


func _init(for_view: TableView) -> void:
	view = for_view


func _ready() -> void:
	# While the table is set nobody sees that this takes longer than a picture. Later it would stop the game.
	ManaPool.prepare()
	for seat in view.people.size():
		var pool := ManaPool.new()
		add_child(pool)
		pools.append(pool)
		pool.floated.connect(_sound.bind("mana", pool))
		pool.lost.connect(_sound.bind("mana_gone", pool))
	_settle()
	view.laid_out.connect(_settle)
	view.game.changed.connect(_show)
	_show([])


## Over the life total of each player: away from the hands that hold the cards, and one's own away from the list of the
## steps. From above it floats at the life total.
func _settle() -> void:
	for seat in pools.size():
		var place := view.life_point(seat) - Vector3(0, 0.055, 0)
		if not view.plain:
			place += Vector3(0.16, 0, 0) if seat == view.game.seat else -Vector3(place.x, 0, place.z).normalized() * 0.07
		pools[seat].global_position = place


## A glass note for each, and not more than three when they fall.
func _sound(count: int, name: String, pool: ManaPool) -> void:
	for i in mini(count, 3 if name == "mana_gone" else Sounds.LONGEST):
		view.sounds.play(name, pool.global_position)


func _show(events: Array) -> void:
	for seat in pools.size():
		pools[seat].passing = view.effects.strong
		pools[seat].follow(view.game.state.view, seat, events, _place_of, _spent_at(seat))
	if _asked and view.game.my_turn_to_choose():
		var more := pools[view.game.whose()].total() > _had
		_asked = 0
		if more:
			_ask_about_next()


func _place_of(id: int) -> Variant:
	var card := view.card_of(id)
	return card.global_position if is_instance_valid(card) else null


## Where the mana goes that this player spends: to what is being paid for.
func _spent_at(seat: int) -> Vector3:
	var state: Dictionary = view.game.state.view
	var id: int = state.announcing.source if state.announcing != null else state.stack[-1].id if state.stack else -1
	var card := view.card_of(id)
	return card.goal.origin if is_instance_valid(card) else pools[seat].global_position + Vector3(0, 0.2, 0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("quick_tap"):
		get_viewport().set_input_as_handled()
		view.tap_quickly(true)
		var twice := Time.get_ticks_msec() - _last_press < TWICE
		_last_press = -TWICE if twice else Time.get_ticks_msec()
		if twice:
			float_all()


func _process(_delta: float) -> void:
	# Not by an event: that goes elsewhere if a window opens meanwhile.
	if view.quick and not Input.is_action_pressed("quick_tap"):
		view.tap_quickly(false)
	var now := view.pointed_at()
	if now != _over:
		view.glow_again(_over)
		_over = now
	if _over and view.gives_mana(_over):
		var card: Card3D = view.cards.get(_over)
		if card and card.glow == "none":
			card.shine("mana")


## Taps all that gives mana for nothing, except creatures. Then asks about every land that can give one kind or another.
func float_all() -> void:
	await view.game.float_all()
	if is_inside_tree() and not view.game.closed:
		_ask_about_next()


func _ask_about_next() -> void:
	if not view.game.my_turn_to_choose():
		return
	var ways := view.game.free_mana()
	for id: int in ways:
		_asked = id
		_had = pools[view.game.whose()].total()
		view.hud.open_menu(view.game, ways[id])
		return
