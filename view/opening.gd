class_name Opening
extends Node3D
## How a game begins: the ring of light on the floor opens, the island rises out of it, its worlds grow, everybody
## is shown while their fire is lit, and the cards are dealt. A click or a key skips it.

signal done

## How far below its place the island starts, under a floor. See Look.deep.
const DEEP := 0.75
const RISE := 1.9
## When the worlds come out, one after the other, and how long each takes.
const WORLDS := 1.25
const APART := 0.2
const GROW := 0.75
## How long each player is shown, and how much of that the camera needs to get there.
const SHOWN := 1.2
const TURN := 0.42
const HOME := 1.35

var _view: TableView
var _rig: CameraRig
var _board: Board
var _light: Environment
var _sounds: Sounds
var deep := DEEP
var _bright := 1.0
var _seats: Array[int] = []  # in the order in which they are shown
var _time := 0.0
var _happened := {}
var _words := CanvasLayer.new()
var _dealt := false
var _over := false


## `short` leaves out the players, who know each other by then.
func _init(view: TableView, rig: CameraRig, board: Board, light: Environment, sounds: Sounds, short := false) -> void:
	_view = view
	_rig = rig
	_board = board
	_light = light
	_sounds = sounds
	if not short:
		_seats.assign(range(view.people.size()))
		# Whoever sits opposite comes last: from there the camera goes straight back to our seat. If there are many, it
		# goes once around the table.
		if _seats.size() > 4:
			_seats.sort_custom(func(a: int, b: int) -> bool: return view.place_of(a) < view.place_of(b))
		else:
			_seats.sort_custom(func(a: int, b: int) -> bool: return _angle(a) < _angle(b))
	if view.people.size() > 0:
		_seats.erase(view.game.seat)
		if not short:
			_seats.push_front(view.game.seat)


func _angle(seat: int) -> float:
	var turn := _view.turn_of(seat)
	return absf(turn) + (0.1 if turn > 0 else 0.0)


func _ready() -> void:
	_bright = _light.tonemap_exposure
	_view.visible = false
	_view.sleep(true)
	_view.hud.visible = false
	_rig.active = false
	_words.layer = 5
	add_child(_words)
	var hint := Style.label("Click to skip", 15, Color(Style.CREAM, 0.55))
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = -44
	_words.add_child(hint)
	_show(0)


## When the players are shown, and when the camera goes home.
func _shown_at(i: int) -> float:
	return RISE + 0.75 + i * SHOWN


func _home_at() -> float:
	return _shown_at(_seats.size())


func _process(delta: float) -> void:
	if _over:
		return
	# A slow picture must not swallow what happens in it.
	_time += minf(delta, 0.05)
	_show(_time)
	if _time > _home_at() + HOME:
		finish()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and _time > 0.3 and not event.is_echo():
		finish()


## Puts everything where it belongs, now.
func finish() -> void:
	if _over:
		return
	_over = true
	_board.position.y = 0
	_board.around.position.y = 0
	_board.around.spread(1)
	_board.around.ring.set_shader_parameter("open", 1.0)
	_board.around.ring.set_shader_parameter("strong", 0.16)
	for i in _board.realms.size():
		_board.grow(i, 1)
	_light.tonemap_exposure = _bright
	_view.filming = false
	_view.visible = true
	_view.sleep(false)
	_view.hud.visible = true
	if not _dealt:
		_view.deal()
	_rig.active = true
	_rig.go_usual(_time > _home_at() + HOME)
	done.emit()
	queue_free()


## Everything as it is after so many seconds.
func _show(t: float) -> void:
	_light.tonemap_exposure = _bright * lerpf(0.42, 1.0, smoothstep(0.6, RISE + 0.6, t))
	_board.around.ring.set_shader_parameter("open", smoothstep(0.0, 0.75, t))
	_board.around.ring.set_shader_parameter("strong", lerpf(1.0, 0.16, smoothstep(RISE, RISE + 0.8, t)))
	var up := clampf((t - 0.45) / (RISE - 0.45), 0, 1)
	_board.position.y = -deep * (1 - _ease_over(up))
	# What flies around it does not come out of the floor.
	_board.around.position.y = -_board.position.y
	_board.around.spread(smoothstep(0, 1, (t - 0.9) / 1.5))
	for i in _board.realms.size():
		_board.grow(i, _ease_over(clampf((t - WORLDS - i * APART) / GROW, 0, 1)))
	# This one is loudest when the island is up.
	_at(0.05, "ring", func() -> void: _sounds.play("rise"))
	_at(0.45, "rise", func() -> void: _rig.shake(0.7))
	for i in _board.realms.size():
		_at(WORLDS + i * APART + 0.25, "world%d" % i, func() -> void: _wake(i))
	_at(RISE - 0.05, "up", func() -> void:
		_sounds.play("arrive")
		_rig.shake(0.45)
		_view.visible = true)
	for i in _seats.size():
		_at(_shown_at(i) + (0.1 if i == 0 else TURN * 0.6), "seat%d" % i, func() -> void: _present(_seats[i]))
	_at(_home_at(), "home", func() -> void:
		_board.dragon.roar()
		_sounds.play("roar", _board.dragon.to_global(_board.dragon.head())))
	_at(_home_at() + HOME * 0.55, "deal", func() -> void:
		_view.sleep(false)
		_dealt = true
		_view.deal())
	_view.filming = t >= _shown_at(0) and t < _home_at()
	_film(t)


func _at(when: float, what: String, how: Callable) -> void:
	if _time >= when and not _happened.has(what):
		_happened[what] = true
		how.call()


## Goes a little too far and comes back.
static func _ease_over(t: float) -> float:
	var s := t - 1
	return 1 + 2.2 * s * s * s + 1.2 * s * s


func _wake(i: int) -> void:
	var realm := _board.realms[i]
	realm.stir(1.0)
	_sounds.play({Island.FIRE: "cast_R", Island.WATER: "cast_U", Island.CRYSTAL: "cast", Island.SKY: "cast_W", Island.GROVE: "cast_G"}[realm.world], realm.global_position, -3)
	if i == _board.realms.size() - 1:
		_board.garden.bloom(1)


## A player comes into view: their fire is lit, they look up, and their name appears.
func _present(seat: int) -> void:
	var who := _view.people[seat]
	who.feel("surprised", 0.35)
	who.create_tween().tween_callback(who.feel.bind("happy" if randf() < 0.5 else "angry", 0.75)).set_delay(0.45)
	_view.wake_life(seat)
	# They still look up for a moment when this is gone.
	var camera := _rig.camera
	_view.attention.turn_to(seat, func() -> Variant: return camera.global_position, 0.09, SHOWN)
	_sounds.play("ignite", _view.life_point(seat))
	var color := _view.color_of(seat)
	var name := Style.label(_view.game.state.names[seat], 74, Style.CREAM, true)
	name.add_theme_constant_override("outline_size", 18)
	name.add_theme_color_override("font_outline_color", Color(color.darkened(0.72), 0.95))
	_words.add_child(name)
	name.reset_size()
	var window := get_viewport().get_visible_rect().size
	var place := Vector2((window.x - name.size.x) / 2, window.y * 0.78)
	var line := ColorRect.new()
	line.color = color.lightened(0.2)
	line.size = Vector2(name.size.x + 90, 3)
	line.pivot_offset = line.size / 2
	line.position = Vector2(-45, name.size.y + 2)
	line.scale.x = 0
	name.add_child(line)
	name.position = place + Vector2(70, 0)
	name.modulate.a = 0
	var move := name.create_tween().set_parallel()
	move.tween_property(name, "modulate:a", 1.0, 0.16)
	move.tween_property(name, "position", place, 0.4).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	move.tween_property(line, "scale:x", 1.0, 0.45).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	move.tween_property(name, "position", place - Vector2(60, 0), 0.25).set_delay(SHOWN * 0.8).set_ease(Tween.EASE_IN)
	move.tween_property(name, "modulate:a", 0.0, 0.2).set_delay(SHOWN * 0.8)
	move.chain().tween_callback(name.queue_free)


# ---- The camera ----

func _film(t: float) -> void:
	var from := {"target": Vector3(0, 0.42, 0), "turn": 0.62 - 0.2 * t, "height": 0.3 + 0.07 * t, "distance": 2.85 - 0.1 * t, "fov": 52.0}
	var home := _rig.usual_place()
	if _seats.is_empty() or t < _shown_at(0):
		if _seats.is_empty():
			from = _between(from, home, smoothstep(0, 1, (t - _home_at()) / HOME))
	elif t < _home_at():
		var i := mini(int((t - _shown_at(0)) / SHOWN), _seats.size() - 1)
		var here := t - _shown_at(i)
		from = _portrait(_seats[i], here)
		if i > 0:
			var last := _portrait(_seats[i - 1], SHOWN + here)
			var k := smoothstep(0, 1, here / TURN)
			# Half a turn goes over the middle of the table, not through whoever sits between the two.
			var wide := absf(angle_difference(last.turn, from.turn)) / PI
			from = _between(last, from, k)
			from.distance *= 1 - 0.6 * wide * sin(k * PI)
	else:
		var here := t - _home_at()
		var k := clampf(here / HOME, 0, 1)
		from = _between(_portrait(_seats[-1], SHOWN + here), home, k * k * k * (k * (k * 6 - 15) + 10))
	_rig.go(from.target, from.turn, from.height, from.distance, true, from.fov)


## From over the table, a little below the eyes, slowly closer.
func _portrait(seat: int, t: float) -> Dictionary:
	var turn := _view.turn_of(seat)
	var out := Basis(Vector3.UP, turn).z
	var face := _view.people[seat].top() - Vector3(0, 0.45, 0)
	return {"target": Vector3(face.x, face.y, face.z) + out * 0.02, "turn": turn + PI + 0.34 - 0.24 * t, "height": 0.06, "distance": 1.42 - 0.08 * t, "fov": 42.0}


static func _between(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	return {"target": a.target.lerp(b.target, t), "turn": lerp_angle(a.turn, b.turn, t), "height": lerpf(a.height, b.height, t), "distance": lerpf(a.distance, b.distance, t), "fov": lerpf(a.fov, b.fov, t)}
