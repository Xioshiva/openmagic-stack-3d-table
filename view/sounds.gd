class_name Sounds
extends Node
## Plays the sounds of the table: where something happens, or for the player alone.

## Name of the volume in the settings: the bus that it sets.
const BUSES := {"sound": &"Table", "room": &"Room", "music": &"Music"}
## The same sound is not played again within this time, in milliseconds.
const APART := 45

var _streams := {}
var _places: Array[AudioStreamPlayer3D] = []
var _plain: Array[AudioStreamPlayer] = []
var _fires: Array[AudioStreamPlayer3D] = []
var _next := 0
var _last := {}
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
	for i in 14:
		var one := AudioStreamPlayer3D.new()
		one.bus = BUSES.sound
		one.unit_size = 3.0
		one.panning_strength = 0.7
		one.attenuation_filter_cutoff_hz = 20500
		_places.append(one)
		add_child(one)
	for i in 4:
		var one := AudioStreamPlayer.new()
		one.bus = BUSES.sound
		_plain.append(one)
		add_child(one)


func _ready() -> void:
	var maker := SoundMaker.new()
	# Each has its own thread's time; the table is usable meanwhile.
	_work = WorkerThreadPool.add_task(func() -> void:
		for name in SoundMaker.NAMES:
			_ready_with.call_deferred(name, maker.make(name)))
	get_tree().node_added.connect(func(node: Node) -> void:
		if node is BaseButton:
			node.pressed.connect(play.bind("click")))


func _exit_tree() -> void:
	if _work >= 0:
		WorkerThreadPool.wait_for_task_completion(_work)
	for one: Node in _places + _plain + _fires:
		one.stream = null


func _ready_with(name: String, takes: Array[AudioStreamWAV]) -> void:
	if not _streams.has(name):
		_streams[name] = _mixed(takes)
	if name in ["pluck", "pad"]:
		_music.sounds[name] = _streams[name]
	if name == "fire":
		_light_fires()


static func _mixed(takes: Array) -> AudioStream:
	if takes.size() == 1:
		return takes[0]
	var out := AudioStreamRandomizer.new()
	for take: AudioStream in takes:
		out.add_stream(-1, take)
	out.random_pitch_semitones = 1.0
	out.random_volume_offset_db = 1.5
	return out


## Takes the sounds that a look brings: {name: AudioStream}.
func use(own: Dictionary) -> void:
	_streams.merge(own, true)
	if own.has("cast"):
		for color: String in ["W", "U", "B", "R", "G"]:
			_streams["cast_" + color] = own.get("cast_" + color, own.cast)


## Somebody casts a spell of these colours.
func cast(colors: Array, at: Variant) -> void:
	play("cast_" + colors[0] if colors.size() == 1 else "cast", at)


## Plays a sound, at a place in the world if there is one.
func play(name: String, at: Variant = null, louder := 0.0, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if not _streams.has(name) or now - _last.get(name, -1000) < APART:
		return
	_last[name] = now
	_next += 1
	if at == null:
		var one := _plain[_next % _plain.size()]
		one.stream = _streams[name]
		one.volume_db = louder
		one.pitch_scale = pitch
		one.play()
	else:
		var one := _places[_next % _places.size()]
		one.position = at
		one.stream = _streams[name]
		one.volume_db = louder
		one.pitch_scale = pitch
		one.play()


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
		if _streams.has("fire") and not one.playing:
			one.stream = _streams.fire
			one.play()


## Sets the volumes from the settings, from 0 to 1.
func set_volumes(settings: Dictionary) -> void:
	for key: String in BUSES:
		var bus := AudioServer.get_bus_index(BUSES[key])
		var volume: float = settings.get(key, 0.7)
		AudioServer.set_bus_mute(bus, volume <= 0)
		# Squared, because ears do not hear in straight lines.
		AudioServer.set_bus_volume_linear(bus, volume * volume)
