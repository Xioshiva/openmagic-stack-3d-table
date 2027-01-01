class_name Sounds
extends Node
## Plays the sounds of the table: where something happens, or for the player alone.
##
## Every sound is a file in `sounds`, or several, such as `draw_01.wav` and `draw_02.wav`, of which it takes
## another one each time. The README there tells where they come from.

const FOLDER := "res://sounds"
## Name of the volume in the settings: the bus that it sets.
const BUSES := {"sound": &"Table", "room": &"Room", "music": &"Music"}
## The same sound is not played again within this time, in milliseconds.
const APART := 45
## But these come one after another, so that ten cards that untap together sound like many cards: how long after
## the one before, in milliseconds.
const IN_LINE := {"tap": 60, "untap": 45, "place": 60, "block": 90, "counters": 90, "draw": 95, "discard": 110,
		"token": 110, "ability": 130, "trigger": 130, "mana": 70, "mana_gone": 120}
## How many of them there are at most. More would still sound when it is long over.
const LONGEST := 7
## What has a tune stays in tune with the music. Everything else is a little higher or lower each time.
const TUNED := ["cast", "cast_w", "cast_u", "cast_b", "cast_g", "ability", "trigger", "counter", "heal", "loss", "exile",
		"turn", "turn_other", "win", "lose", "stone", "rise", "arrive", "flip", "token", "counters", "mana", "mana_gone", "pluck", "pad"]
## For these the music steps back, for so many seconds.
const HUSHED := {"turn": 1.0, "big_hit": 1.2, "roar": 1.8, "arrive": 2.0, "win": 4.0, "lose": 4.5}
## If a look brings the first of these, it stands for the others too, unless the look has them as well.
const ALSO := {
	"cast": ["cast_w", "cast_u", "cast_b", "cast_r", "cast_g"], "tap": ["untap"], "slide": ["draw", "discard"],
	"hit": ["burn"], "click": ["on", "off"], "turn": ["turn_other"],
}

## A sound begins.
signal began(name: String)

var _ours := {}
var _from_look := {}
var _places: Array[AudioStreamPlayer3D] = []
var _plain: Array[AudioStreamPlayer] = []
var _fires: Array[AudioStreamPlayer3D] = []
## When each sound may be played again.
var _free := {}
var _work := -1
var _music: Music


func _init() -> void:
	for bus: StringName in BUSES.values():
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	# Many sounds at once must not crackle.
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	var hall := AudioServer.get_bus_index(BUSES.music)
	if AudioServer.get_bus_effect_count(hall) == 0:
		var echo := AudioEffectReverb.new()
		echo.room_size = 0.75
		echo.damping = 0.6
		echo.wet = 0.35
		AudioServer.add_bus_effect(hall, echo)
	_music = Music.new(BUSES.music)
	add_child(_music)
	for i in 32:
		var one := AudioStreamPlayer3D.new()
		one.bus = BUSES.sound
		one.unit_size = 3.0
		one.panning_strength = 0.7
		one.attenuation_filter_cutoff_hz = 20500
		_places.append(one)
		add_child(one)
	for i in 8:
		var one := AudioStreamPlayer.new()
		one.bus = BUSES.sound
		_plain.append(one)
		add_child(one)


func _ready() -> void:
	# The table can be used while they are read.
	_work = WorkerThreadPool.add_task(func() -> void:
		var all := files()
		for name: String in all:
			_ready_with.call_deferred(name, _mixed(name, all[name].map(func(path: String) -> AudioStream: return load(path)))))
	get_tree().node_added.connect(_listen)


func _exit_tree() -> void:
	if _work >= 0:
		WorkerThreadPool.wait_for_task_completion(_work)
	for one: Node in _places + _plain + _fires:
		one.stream = null


## The files of every sound: {name: [path]}.
static func files() -> Dictionary:
	var out := {}
	for file in ResourceLoader.list_directory(FOLDER):
		if file.get_extension() in ["wav", "ogg", "mp3"]:
			var name := file.get_basename().rstrip("0123456789").trim_suffix("_")
			out.get_or_add(name, []).append(FOLDER.path_join(file))
	return out


func _ready_with(name: String, stream: AudioStream) -> void:
	_ours[name] = stream
	_give_music()
	if name == "fire":
		_light_fires()


static func _mixed(name: String, takes: Array) -> AudioStream:
	if takes.size() == 1:
		return takes[0]
	var out := AudioStreamRandomizer.new()
	for take: AudioStream in takes:
		out.add_stream(-1, take)
	out.random_pitch_semitones = 0.0 if name in TUNED else 0.5
	out.random_volume_offset_db = 1.0
	return out


func _stream(name: String) -> AudioStream:
	return _from_look.get(name, _ours.get(name))


func _give_music() -> void:
	for name: String in ["pluck", "pad"]:
		if _stream(name):
			_music.sounds[name] = _stream(name)


## Takes the sounds that a look brings: {name: AudioStream}. Those of the look before are gone.
func use(own: Dictionary) -> void:
	_from_look.clear()
	for name: String in own:
		_from_look[name.to_lower()] = own[name]
	for name: String in ALSO:
		if _from_look.has(name):
			for other: String in ALSO[name]:
				_from_look.get_or_add(other, _from_look[name])
	_give_music()


## Somebody casts a spell of these colours.
func cast(colors: Array, at: Variant) -> void:
	play("cast_" + colors[0] if colors.size() == 1 else "cast", at)


## Plays a sound, at a place in the world if there is one.
func play(name: String, at: Variant = null, louder := 0.0, pitch := 1.0) -> void:
	name = name.to_lower()
	if not _stream(name):
		return
	var now := Time.get_ticks_msec()
	var apart: int = IN_LINE.get(name, APART)
	var start := maxi(now, _free.get(name, 0))
	var before := ceili(float(start - now) / apart)
	if before >= (LONGEST if IN_LINE.has(name) else 1):
		return
	_free[name] = start + apart
	if before == 0:
		_begin(name, at, louder, pitch)
	else:
		get_tree().create_timer((start - now) / 1000.0).timeout.connect(_begin.bind(name, at, louder - 1.5 * before, pitch))


func _begin(name: String, at: Variant, louder: float, pitch: float) -> void:
	var one: Node = _next_of(_plain if at == null else _places)
	if at != null:
		one.position = at
	one.stream = _stream(name)
	one.volume_db = louder
	one.pitch_scale = pitch
	one.play()
	if HUSHED.has(name):
		_music.hush(HUSHED[name])
	began.emit(name)


## A player that has nothing to do, or else the one that began first.
static func _next_of(players: Array) -> Node:
	var idle := players.find_custom(func(one: Node) -> bool: return not one.playing)
	var one: Node = players.pop_at(maxi(idle, 0))
	players.append(one)
	return one


## Lets fires crackle at these places.
func burn(places: Array[Vector3]) -> void:
	for old in _fires:
		old.queue_free()
	_fires.clear()
	for at in places:
		var one := AudioStreamPlayer3D.new()
		one.bus = BUSES.room
		one.unit_size = 2.0
		one.position = at
		_fires.append(one)
		add_child(one)
	_light_fires()


func _light_fires() -> void:
	for one in _fires:
		if _stream("fire") and not one.playing:
			one.stream = _stream("fire")
			# Two that burn in step would sound like one.
			one.play(randf() * one.stream.get_length())


## Gives buttons, menus and sliders their sounds as they appear.
func _listen(node: Node) -> void:
	if node is BaseButton:
		node.pressed.connect(_on_pressed.bind(node))
		node.mouse_entered.connect(_on_pointed_at.bind(node))
	elif node is PopupMenu:
		node.id_pressed.connect(func(_id: int) -> void: play("click"))
	elif node is Slider:
		node.value_changed.connect(func(_value: float) -> void: play("hover", null, 6))


func _on_pressed(button: BaseButton) -> void:
	if button.toggle_mode and not button.button_group:
		play("on" if button.button_pressed else "off")
	else:
		play("click")


func _on_pointed_at(button: BaseButton) -> void:
	if not button.disabled:
		play("hover")


## Sets the volumes from the settings, from 0 to 1.
func set_volumes(settings: Dictionary, away := false) -> void:
	for key: String in ["master"] + BUSES.keys():
		var bus := AudioServer.get_bus_index(BUSES.get(key, &"Master"))
		var volume: float = settings.get(key, 0.7)
		AudioServer.set_bus_mute(bus, volume <= 0 or away and key == "master" and not settings.get("background", true))
		# Squared, because ears do not hear in straight lines.
		AudioServer.set_bus_volume_linear(bus, volume * volume)
