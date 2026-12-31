class_name Music
extends Node
## Quiet music that never repeats: single notes over a slow chord, made up while it plays.

## How long one step of the rhythm takes, in seconds.
const STEP := 0.4
const STEPS := 16
## Chords as distances from middle C in half tones: the bass, and what is plucked above it.
const CHORDS := [
	{"bass": -15, "notes": [-3, 0, 4, 7, 9, 12]},  # A minor
	{"bass": -19, "notes": [-7, -3, 0, 4, 9, 12]},  # F
	{"bass": -12, "notes": [-5, 0, 4, 7, 12, 14]},  # C
	{"bass": -17, "notes": [-5, -1, 2, 7, 11, 14]},  # G
	{"bass": -10, "notes": [-7, -3, 2, 5, 9, 14]},  # D minor
	{"bass": -8, "notes": [-5, -1, 4, 7, 11, 16]},  # E minor
]
## Which chord can follow which.
const NEXT := [[1, 2, 4], [2, 3, 0], [3, 5, 0], [0, 1, 2], [3, 0, 1], [1, 0, 4]]

## {pluck, pad}, both at middle C. Silent until they are there.
var sounds := {}

var _player := AudioStreamPlayer.new()
var _wait := 1.0
var _step := 0
var _chord := 0
var _at := 2
## Some rounds have only the chord, so that it can breathe.
var _busy := 0.6
var _hushed: Tween


func _init(bus: StringName) -> void:
	var many := AudioStreamPolyphonic.new()
	many.polyphony = 24
	_player.stream = many
	_player.bus = bus
	add_child(_player)


func _exit_tree() -> void:
	_player.stop()


## Steps back for so many seconds, because something else is to be heard.
func hush(seconds: float) -> void:
	if _hushed:
		_hushed.kill()
	_hushed = create_tween()
	_hushed.tween_property(_player, "volume_db", -10.0, 0.12)
	_hushed.tween_interval(seconds)
	_hushed.tween_property(_player, "volume_db", 0.0, 1.5)


func _process(delta: float) -> void:
	if not sounds.has("pluck") or not sounds.has("pad") or AudioServer.is_bus_mute(AudioServer.get_bus_index(_player.bus)):
		return
	if not _player.playing:
		_player.play()
	_wait -= delta
	if _wait > 0:
		return
	_wait = maxf(0.05, _wait + STEP)
	if _step == 0:
		_chord = NEXT[_chord].pick_random()
		_busy = [0.25, 0.5, 0.65, 0.75].pick_random()
		_sound("pad", CHORDS[_chord].bass, -9)
		_sound("pad", CHORDS[_chord].bass + 7, -13)
	var notes: Array = CHORDS[_chord].notes
	# Every fourth step is likelier than what is between.
	var chance: float = _busy * (1.2 if _step % 4 == 0 else 0.85 if _step % 2 == 0 else 0.4)
	if randf() < chance:
		# The tune walks up and down instead of jumping.
		_at = clampi(_at + [-2, -1, -1, 1, 1, 2].pick_random(), 0, notes.size() - 1)
		_sound("pluck", notes[_at], randf_range(-13, -8) + (1.5 if _step % 4 == 0 else 0.0))
	_step = (_step + 1) % STEPS


func _sound(name: String, half_tones: int, volume: float) -> void:
	var playback: AudioStreamPlaybackPolyphonic = _player.get_stream_playback()
	if playback:
		playback.play_stream(sounds[name], 0, volume, pow(2, half_tones / 12.0))
