class_name SoundMaker
extends RefCounted
## Makes the sounds of the table out of noise and tones, so that no sound files are needed.
## A look can replace each of them with a file, see looks/README.md.

const RATE := 44100

## All sounds by name. Some have several takes, so that they do not repeat like a machine.
const NAMES: Array[String] = [
	"slide", "place", "tap", "shuffle", "cast", "hit", "big_hit", "heal", "destroy", "dice", "click", "turn", "win", "lose", "fire",
	"cast_W", "cast_U", "cast_B", "cast_R", "cast_G", "pluck", "pad",
]

var _chance := RandomNumberGenerator.new()


## The takes of one sound. This takes a moment, so do it on another thread.
func make(name: String) -> Array[AudioStreamWAV]:
	_chance.seed = name.hash()
	var takes: Array[AudioStreamWAV] = []
	for i in 4 if name in ["slide", "place", "tap"] else 3 if name in ["dice", "hit"] else 2 if name in ["shuffle", "big_hit", "destroy"] else 1:
		takes.append(call("_" + name))
	return takes


# ---- The sounds ----

## A card that slides over cloth.
func _slide() -> AudioStreamWAV:
	var out := _silence(0.2)
	_noise(out, 0.0, 0.19, 1.0, 900, 3600 + _chance.randf_range(-500, 500), 0.05, 1.8, 0.45)
	return _finish(out, 0.16)


## A card that is put down on cloth.
func _place() -> AudioStreamWAV:
	var out := _silence(0.16)
	_noise(out, 0.0, 0.045, 1.0, 500, 3200 + _chance.randf_range(-600, 600), 0.001, 3.0)
	_noise(out, 0.012, 0.07, 0.35, 1500, 6000, 0.004, 3.0)
	_tone(out, 0.0, 0.12, 0.9, 165 + _chance.randf_range(-15, 15), 85, 4.0)
	return _finish(out, 0.34)


## A card that is turned on its place.
func _tap() -> AudioStreamWAV:
	var out := _silence(0.12)
	_noise(out, 0.0, 0.03, 0.7, 1800, 7000, 0.002, 3.0)
	_noise(out, 0.045, 0.05, 1.0, 900, 4200 + _chance.randf_range(-700, 700), 0.002, 3.0)
	return _finish(out, 0.15)


## Two halves of a deck that run into each other.
func _shuffle() -> AudioStreamWAV:
	var out := _silence(1.0)
	var at := 0.0
	for i in 34:
		at += lerpf(0.022, 0.011, i / 34.0) * _chance.randf_range(0.7, 1.3)
		_noise(out, at, 0.016, _chance.randf_range(0.5, 1.0), 1400, 6500, 0.001, 3.0)
	_noise(out, at + 0.06, 0.26, 0.55, 700, 4200, 0.09, 1.6, 0.4)
	_tone(out, at + 0.31, 0.07, 0.7, 170, 95, 4.0)
	_noise(out, at + 0.31, 0.04, 0.8, 600, 4000, 0.001, 3.0)
	return _finish(out, 0.24)


## A spell: a breath of air with a few soft bells in it.
func _cast() -> AudioStreamWAV:
	var out := _silence(1.0)
	_noise(out, 0.0, 0.5, 0.5, 500, 1500, 0.16, 1.8, 2.6)
	var notes := [587.3, 740.0, 880.0, 1174.7]
	for i in notes.size():
		_bell(out, 0.03 + i * 0.05, notes[i], 0.34 - i * 0.05, 5.5)
	return _finish(out, 0.2)


## White: high and clear.
func _cast_W() -> AudioStreamWAV:
	var out := _silence(1.4)
	_noise(out, 0.0, 0.6, 0.25, 2500, 7000, 0.2, 1.8, 1.3)
	for i in 4:
		_bell(out, 0.02 + i * 0.07, [784.0, 987.8, 1174.7, 1568.0][i], 0.3 - i * 0.04, 4.0)
	return _finish(out, 0.17)


## Blue: drops that fall into water.
func _cast_U() -> AudioStreamWAV:
	var out := _silence(1.1)
	_noise(out, 0.0, 0.7, 0.4, 250, 900, 0.25, 1.6, 2.2)
	for i in 5:
		var hz: float = [520.0, 700.0, 620.0, 880.0, 780.0][i]
		_tone(out, 0.05 + i * 0.09, 0.16, 0.5 - i * 0.05, hz * 0.7, hz * 1.35, 2.6)
	return _finish(out, 0.2)


## Black: something low that breathes in.
func _cast_B() -> AudioStreamWAV:
	var out := _silence(1.4)
	_noise(out, 0.0, 1.1, 0.8, 80, 500, 0.6, 1.4, 2.0)
	_tone(out, 0.0, 1.2, 0.7, 98, 73, 1.6)
	_tone(out, 0.0, 1.2, 0.45, 103.8, 77.8, 1.6)
	_bell(out, 0.35, 233.1, 0.3, 3.4)
	return _finish(out, 0.3)


## Red: a flame that flares up.
func _cast_R() -> AudioStreamWAV:
	var out := _silence(0.9)
	_noise(out, 0.0, 0.75, 1.0, 180, 900, 0.07, 1.9, 3.4)
	for i in 14:
		_noise(out, _chance.randf_range(0.05, 0.6), 0.012, _chance.randf_range(0.3, 0.9), 1200, 6500, 0.0005, 2.4)
	_tone(out, 0.0, 0.4, 0.5, 90, 150, 2.0)
	return _finish(out, 0.28)


## Green: wood, one piece after the other.
func _cast_G() -> AudioStreamWAV:
	var out := _silence(0.9)
	_noise(out, 0.0, 0.55, 0.2, 1200, 4200, 0.2, 1.6)
	for i in 4:
		var hz: float = [293.7, 370.0, 440.0, 587.3][i]
		_tone(out, 0.03 + i * 0.075, 0.3, 0.8, hz, hz * 0.995, 4.5)
		_tone(out, 0.03 + i * 0.075, 0.09, 0.3, hz * 3.9, hz * 3.9, 4.0)
	return _finish(out, 0.24)


## A string at middle C, for the music.
func _pluck() -> AudioStreamWAV:
	var out := _silence(2.6)
	for part: Array in [[1.0, 1.0, 1.7], [2.0, 0.42, 2.6], [3.0, 0.16, 4.0], [4.0, 0.06, 6.0]]:
		var step: float = TAU * 261.63 * part[0] / RATE
		var fade := exp(-part[2] / RATE)
		var strength: float = part[1]
		for i in out.size():
			out[i] += sin(step * i) * strength * minf(1.0, i / 90.0)
			strength *= fade
	_noise(out, 0.0, 0.02, 0.12, 900, 3500, 0.001, 3.0)
	return _finish(out, 0.4)


## A soft chord tone at middle C that swells and goes, also for the music.
func _pad() -> AudioStreamWAV:
	const LENGTH := 8.0
	var out := _silence(LENGTH)
	for part: Array in [[1.0, 1.0], [1.004, 0.8], [2.003, 0.25], [2.996, 0.09]]:
		var step: float = TAU * 261.63 * part[0] / RATE
		for i in out.size():
			out[i] += sin(step * i) * part[1]
	for i in out.size():
		var t := float(i) / out.size()
		out[i] *= smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.45, 1.0, t))
	return _finish(out, 0.3)


## Something is struck.
func _hit() -> AudioStreamWAV:
	var out := _silence(0.34)
	_tone(out, 0.0, 0.26, 1.2, 190 + _chance.randf_range(-20, 20), 52, 3.4)
	_noise(out, 0.0, 0.09, 1.0, 200, 2600 + _chance.randf_range(-400, 400), 0.001, 3.0)
	_press(out, 1.6)
	return _finish(out, 0.5)


func _big_hit() -> AudioStreamWAV:
	var out := _silence(0.8)
	_tone(out, 0.0, 0.62, 1.4, 150, 34, 2.8)
	_noise(out, 0.0, 0.16, 1.0, 120, 2200, 0.001, 2.6)
	_noise(out, 0.05, 0.6, 0.3, 60, 700, 0.02, 2.2)
	_press(out, 2.0)
	return _finish(out, 0.68)


## Life comes back.
func _heal() -> AudioStreamWAV:
	var out := _silence(1.3)
	for i in 3:
		_bell(out, i * 0.09, [523.3, 659.3, 784.0][i], 0.4, 3.6)
	return _finish(out, 0.2)


## A card is torn and crumbles.
func _destroy() -> AudioStreamWAV:
	var out := _silence(0.6)
	var at := 0.0
	while at < 0.34:
		_noise(out, at, 0.02, _chance.randf_range(0.2, 1.0) * (1.0 - at * 1.8), 900, 5200, 0.001, 2.0)
		at += _chance.randf_range(0.004, 0.016)
	_noise(out, 0.0, 0.5, 0.5, 150, 1300, 0.01, 2.2, 0.4)
	_tone(out, 0.0, 0.3, 0.6, 110, 45, 3.0)
	return _finish(out, 0.3)


## A die knocks on the table.
func _dice() -> AudioStreamWAV:
	var out := _silence(0.09)
	for hz: float in [1750.0, 2900.0, 4300.0]:
		_tone(out, 0.0, 0.05, 0.6, hz * _chance.randf_range(0.93, 1.07), hz * 0.97, 5.0)
	_tone(out, 0.0, 0.06, 0.8, 240, 140, 4.0)
	_noise(out, 0.0, 0.008, 0.7, 1000, 7000, 0.0005, 2.0)
	return _finish(out, 0.3)


func _click() -> AudioStreamWAV:
	var out := _silence(0.05)
	_tone(out, 0.0, 0.03, 0.8, 880, 620, 4.0)
	_noise(out, 0.0, 0.008, 0.5, 1500, 6000, 0.0005, 2.0)
	return _finish(out, 0.12)


## The player's own turn begins.
func _turn() -> AudioStreamWAV:
	var out := _silence(1.5)
	_bell(out, 0.0, 440.0, 0.5, 3.2)
	_bell(out, 0.13, 659.3, 0.5, 3.0)
	return _finish(out, 0.22)


func _win() -> AudioStreamWAV:
	var out := _silence(3.0)
	var notes := [392.0, 493.9, 587.3, 784.0, 987.8]
	for i in notes.size():
		_bell(out, i * 0.13, notes[i], 0.45, 1.9)
	_bell(out, 0.68, 392.0, 0.4, 1.6)
	return _finish(out, 0.32)


func _lose() -> AudioStreamWAV:
	var out := _silence(3.0)
	var notes := [440.0, 349.2, 293.7, 220.0]
	for i in notes.size():
		_bell(out, i * 0.24, notes[i], 0.45, 1.8)
	return _finish(out, 0.28)


## A fire that burns on and on.
func _fire() -> AudioStreamWAV:
	const LENGTH := 7.0
	const SEAM := 0.5
	var out := _silence(LENGTH + SEAM)
	var low := 0.0
	var lower := 0.0
	var breath := FastNoiseLite.new()
	breath.frequency = 1.0
	for i in out.size():
		low += 0.05 * (_chance.randf_range(-1, 1) - low)
		lower += 0.006 * (low - lower)
		if i % 256 == 0:
			breath.offset.x = i / float(RATE) * 1.7
		out[i] = (low - lower) * 0.9
	for i in range(0, out.size() - 256, 256):
		var strength := 0.75 + 0.5 * breath.get_noise_1d(i / float(RATE) * 1.7)
		for k in 256:
			out[i + k] *= strength
	var at := 0.1
	while at < LENGTH + SEAM - 0.1:
		var loud := pow(_chance.randf(), 3.0)
		_noise(out, at, 0.004 + 0.02 * loud, 0.15 + 1.1 * loud, 900, 5000 + 3000 * _chance.randf(), 0.0004, 2.6)
		at += _chance.randf_range(0.01, 0.22)
	# The end runs into the beginning.
	var seam := int(SEAM * RATE)
	var length := int(LENGTH * RATE)
	for i in seam:
		var t := float(i) / seam
		out[i] = out[i] * sqrt(t) + out[length + i] * sqrt(1.0 - t)
	out.resize(length)
	var stream := _finish(out, 0.4, false)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = length
	return stream


# ---- What they are made of ----

func _silence(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out


## Adds noise between two pitches. It swells for `rise` seconds and then falls, steeper with a bigger
## `fall`. The upper pitch moves to `bend` times itself.
func _noise(out: PackedFloat32Array, start: float, length: float, volume: float, low: float, high: float, rise: float, fall: float, bend := 1.0) -> void:
	var first := int(start * RATE)
	var count := mini(int(length * RATE), out.size() - first)
	var smooth := 0.0
	var slow := 0.0
	var low_weight := 1 - exp(-TAU * low / RATE)
	var high_weight := 0.0
	for i in count:
		var t := float(i) / count
		if i % 32 == 0:
			high_weight = 1 - exp(-TAU * high * lerpf(1.0, bend, t) / RATE)
		smooth += high_weight * (_chance.randf_range(-1, 1) - smooth)
		slow += low_weight * (smooth - slow)
		var swell := minf(1.0, i / (rise * RATE))
		out[first + i] += (smooth - slow) * volume * swell * pow(1 - t, fall)


## Adds a tone that glides from one pitch to another while it fades.
func _tone(out: PackedFloat32Array, start: float, length: float, volume: float, from: float, to: float, fall: float) -> void:
	var first := int(start * RATE)
	var count := mini(int(length * RATE), out.size() - first)
	var turn := 0.0
	for i in count:
		var t := float(i) / count
		turn += TAU * lerpf(from, to, sqrt(t)) / RATE
		out[first + i] += sin(turn) * volume * minf(1.0, i / 40.0) * pow(1 - t, fall)


## Adds a soft bell, which fades for the rest of the sound.
func _bell(out: PackedFloat32Array, start: float, hz: float, volume: float, fall: float) -> void:
	for part: Array in [[1.0, 1.0, 1.0], [2.0, 0.28, 1.6], [2.76, 0.16, 2.4], [5.4, 0.06, 4.0]]:
		var first := int(start * RATE)
		var step: float = TAU * hz * part[0] / RATE
		var fade := exp(-fall * part[2] / RATE)
		var strength: float = volume * part[1]
		for i in out.size() - first:
			out[first + i] += sin(step * i) * strength * minf(1.0, i / 180.0)
			strength *= fade


## Makes it denser, as if it were too loud for a drum.
func _press(out: PackedFloat32Array, how: float) -> void:
	for i in out.size():
		out[i] = tanh(out[i] * how)


## Brings the loudest moment to `peak` and packs it for Godot.
func _finish(out: PackedFloat32Array, peak: float, fades := true) -> AudioStreamWAV:
	var loudest := 0.0001
	for value in out:
		loudest = maxf(loudest, absf(value))
	var by := peak / loudest * 32767
	var bytes := PackedByteArray()
	bytes.resize(out.size() * 2)
	for i in out.size():
		var end := minf(1.0, (out.size() - i) / 200.0) if fades else 1.0
		bytes.encode_s16(i * 2, int(out[i] * by * end))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream
