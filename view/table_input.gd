class_name TableInput
extends Node
## The mouse and the keyboard over the table: which card is under the mouse, what is clicked, and
## what is dragged where. It asks the TableView what can be used, and knows no rules either.

## How far the mouse moves before a click becomes a drag.
const DRAG := 10.0
## After how many seconds without a view of a life total it is written elsewhere. Somebody who leans over it for a
## moment does not count.
const UNSEEN := 0.7

var view: TableView
## The card under the mouse, or chosen with the keyboard.
var hovered: Card3D
## A card from the hand that follows the mouse.
var dragged: Card3D
## A creature from which an arrow reaches to the mouse.
var aiming: Card3D:
	set(card):
		aiming = card
		view.darken()
## Where the mouse is, also while it is over a button.
var at := Vector2(-1, -1)

var _pressed: Card3D
var _press_at := Vector2.ZERO
var _by_keys := false
## A button that the keyboard went to, instead of a card.
var _button: Button
var _shown: Variant = null
## The card that was under the mouse a moment ago.
var _over := 0
## For how long nobody could see the life total of each seat.
var _unseen: Array[float] = []
## What a spell was dropped on: it becomes its target, if that is allowed.
var _dropped_on := {}


func _init(for_view: TableView) -> void:
	view = for_view


func _ready() -> void:
	view.game.changed.connect(func(_events: Array) -> void: _aim_again.call_deferred())


# ---- What is under the mouse ----

func _process(delta: float) -> void:
	if dragged and not _is_there(dragged):
		dragged = null
	if aiming and not _is_there(aiming):
		aiming = null
	if _by_keys:
		if not _is_there(hovered):
			hovered = null
			_by_keys = _is_there(_button)
	elif dragged:
		hovered = dragged
	else:
		# Cards move under a mouse that rests, and buttons lie over cards.
		hovered = card_at(at) if can_point() else null
	_show_hovered()
	_unseen.resize(view.people.size())
	for seat in _unseen.size():
		_unseen[seat] = 0.0 if life_is_seen(seat) else _unseen[seat] + delta
	var seats: Array[int] = []
	seats.assign(range(_unseen.size()))
	view.hud.tell_about(seat_pointed_at(), _by_keys or view.plain, seats.filter(func(i: int) -> bool: return _unseen[i] > UNSEEN), seats.filter(view.can_pick))


## Whether the mouse is over the table or the hand, and not over a button or busy with the view.
func can_point() -> bool:
	var turning := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)
	return not turning and get_viewport().gui_get_hovered_control() == null and Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).has_point(at)


## Whether the life total in front of this player is on the screen, with nobody and no window before it.
func life_is_seen(seat: int) -> bool:
	var there := view.life_point(seat)
	var camera := view.rig.camera
	if camera.is_position_behind(there):
		return false
	var point := camera.unproject_position(there)
	if not get_viewport().get_visible_rect().grow(-12).has_point(point) or view.hud.covers(point):
		return false
	var hit := _hit(point, TableCharacter.LAYER, null)
	if not hit:
		return true
	var before := hit.get_parent()
	return view.seat_of_life(before) == seat if before is LifeToken else not (before as Node3D).visible


## The player whose name, character, life total or library is under the mouse, or -1.
func seat_pointed_at() -> int:
	if _by_keys or dragged or aiming:
		return -1
	var seat := view.hud.seat_at(at)
	if seat >= 0 or get_viewport().gui_get_hovered_control():
		return seat
	return view.seat_of_library(hovered) if hovered else seat_at(at)


## The card from the hand that the mouse button is down on, whether it follows the mouse yet or not, or null.
func held_card() -> Card3D:
	if _is_there(dragged):
		return dragged
	return _pressed if _is_there(_pressed) and _pressed.has_meta("hand") else null


static func _is_there(card: Variant) -> bool:
	return is_instance_valid(card) and not card.is_queued_for_deletion()


## The big picture beside the table. Lists of cards show their own there.
func _show_hovered() -> void:
	var over := hovered.get_instance_id() if hovered else 0
	if over != _over:
		_over = over
		if hovered and hovered.has_meta("hand") and not _by_keys and not dragged:
			view.sounds.play("hover")
	var now: Variant = hovered.data if hovered and hovered.data else null
	if is_same(now, _shown):
		return
	if now != null:
		var where := view.rig.camera.unproject_position(hovered.global_position).x / get_viewport().get_visible_rect().size.x
		# In the hand, the card itself is large enough to be read.
		view.hud.preview(now, where < 0.4 and not hovered.has_meta("hand"), view.hand.fan().pointed if hovered.has_meta("hand") and view.hand.is_up else 0.0)
	elif view.hud.previews(_shown):
		view.hud.preview({})
	_shown = now


## The hand lies before everything else.
func card_at(point: Vector2, but: Card3D = null) -> Card3D:
	var held := view.hand.card_at(point)
	return held if held and held != but else _hit(point, 2, but) as Card3D


## The seat of the character or the life total at this point of the screen, or -1.
func seat_at(point: Vector2) -> int:
	var hit := _hit(point, TableCharacter.LAYER, null)
	if not hit:
		return -1
	var whose := hit.get_parent()
	if whose is LifeToken:
		return view.seat_of_life(whose)
	# One's own character sits where the camera is. It cannot be seen, so nobody means to click it.
	return view.people.find(whose) if (whose as Node3D).visible else -1


func _hit(point: Vector2, layer: int, but: Card3D) -> Node:
	var camera := view.rig.camera
	var from := camera.project_ray_origin(point)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(point) * 10, layer)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	# The HandView knows better which of its cards is where.
	query.exclude = (view.hand.cards + ([but] if but else [])).filter(_is_there).map(func(card: Card3D) -> RID: return card.get_rid())
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.collider if hit else null


## What something dropped here is aimed at: {"object": id}, {"player": seat} or nothing.
func target_at(point: Vector2, but: Card3D) -> Dictionary:
	var seat := view.hud.seat_at(point)
	if seat < 0:
		var card := card_at(point, but)
		if card and card.id >= 0 and not card.has_meta("hand"):
			return {"object": card.id}
		seat = seat_at(point)
	return {"player": seat} if seat >= 0 else {}


## What a click would mean now, in the same words. Cards in the own hand count too.
func target_now() -> Dictionary:
	if _by_keys or hovered:
		return {"object": hovered.id} if _is_there(hovered) else {}
	return target_at(at, null)


## The same for a creature that fights: a player's part of the table stands for that player.
func foe_at(point: Vector2, but: Card3D) -> Dictionary:
	var target := target_at(point, but)
	if target:
		return target
	var seat := view.seat_of_place(point)
	return {"player": seat} if seat >= 0 else {}


# ---- Events ----

## Sees every movement, also over buttons.
func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		at = event.position
	if event is InputEventMouseMotion:
		_leave_button()
		_by_keys = false
		view.hud.by_keys = false
	elif event is InputEventKey or event is InputEventJoypadButton:
		view.hud.by_keys = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		at = Vector2(-1, -1)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _is_there(_pressed) and not dragged and not aiming and at.distance_to(_press_at) > DRAG and view.can_use(_pressed.id):
			if _pressed.has_meta("hand"):
				dragged = _pressed
				dragged.quick = true
			elif view.aims(_pressed.id):
				aiming = _pressed
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			view.hud.close_menu()
			_pressed = card_at(at)
			_press_at = at
			if not _pressed and seat_at(at) >= 0:
				view.pick_player(seat_at(at))
			elif not _pressed and view.game.fight.picked:
				view.fight_against(foe_at(at, null))
			elif not _pressed:
				view.game.hurry()
		else:
			_release()
	elif event.is_action_pressed("table_main"):
		if view.game.running:
			view.game.hurry()
		else:
			view.hud.press_main()
	elif event.is_action_pressed("table_back"):
		view.hud.back()
	elif event.is_action_pressed("table_next"):
		_step(1)
	elif event.is_action_pressed("table_previous"):
		_step(-1)
	elif event.is_action_pressed("table_use"):
		if _by_keys and _is_there(_button):
			_button.pressed.emit()
		elif _by_keys and _is_there(hovered):
			_click(hovered)
		else:
			view.hud.press_main()
	elif event.is_action_pressed("view_home"):
		view.look_from(CameraRig.HOME)
	elif event.is_action_pressed("view_above"):
		view.look_from(CameraRig.ABOVE)
	elif event.is_action_pressed("view_essential"):
		view.look_from(CameraRig.ESSENTIAL)
	else:
		for i in range(1, view.people.size()):
			if event.is_action_pressed("view_seat_%d" % i):
				view.look_from(str(posmod(view.game.seat + i, view.people.size())))


## A letting go of the mouse is a click, a card that is played, or an arrow that found its target.
func _release() -> void:
	var card := _pressed
	var played := dragged
	var aimed := aiming
	_pressed = null
	dragged = null
	aiming = null
	if not _is_there(card):
		return
	if aimed:
		view.aim(aimed.id, foe_at(at, aimed) if view.game.fight.can(aimed.id) else target_at(at, aimed))
	elif not played:
		_click(card)
	elif view.hand.lets_go(at):
		_dropped_on = target_at(at, played)
		view.pick(card.id)


func _click(card: Card3D) -> void:
	if view.can_use(card.id):
		view.pick(card.id)
	else:
		view.look_at_card(card.id)


## After a spell was dropped on something: chooses that as the target, once the engine asks.
func _aim_again() -> void:
	if _dropped_on.is_empty() or not view.game.my_turn_to_choose():
		return
	var kind := TableGame.kind_of(view.game.state.decision)
	if kind == "choose_target":
		var target := _dropped_on
		_dropped_on = {}
		for o: Dictionary in view.game.state.decision.options:
			if TableGame.aim_of(o) == target:
				view.game.choose(o)
				return
		if target.has("object"):
			view.show_why_not(target.object)
	elif kind == "priority":
		_dropped_on = {}


## Goes on to the next card or button that can be used, for playing without a mouse.
func _step(by: int) -> void:
	var all := view.usable_cards() + view.hud.buttons()
	if all.is_empty():
		return
	var now := all.find(_button if _is_there(_button) else hovered) if _by_keys else -1 if by > 0 else 0
	var next: Node = all[posmod(now + by, all.size())]
	_leave_button()
	_by_keys = true
	hovered = next as Card3D
	_button = next as Button
	if _button:
		_button.modulate = Color(1.5, 1.35, 1.0)


## Whether the keyboard or a gamepad has gone to a card or a button.
func chosen_by_keys() -> bool:
	return _by_keys and (_is_there(_button) or _is_there(hovered))


func _leave_button() -> void:
	if _is_there(_button):
		_button.modulate = Color.WHITE
	_button = null
