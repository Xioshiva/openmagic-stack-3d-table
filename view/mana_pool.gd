class_name ManaPool
extends Node3D
## A player's floating mana: glowing marbles in a bow over the place where this node is. They fly in from what gave
## them, fly to what they are spent on, and go up in the air when they are lost. With many of them there is one for
## each kind, with a number.
##
## It only needs `follow` after every change of the game, and does nothing at all while there is no mana.

## So much new mana floats here now.
signal floated(count: int)
## So much of it was lost, because a step ended.
signal lost(count: int)

const KINDS: Array[String] = ["W", "U", "B", "R", "G", "C"]
## The glass, and the sign in it.
const GLASS := {
	"W": Color("ffe9a8"), "U": Color("2f86ff"), "B": Color("6b3fa8"), "R": Color("ff4420"), "G": Color("22b04c"), "C": Color("a9b8c6"),
}
const SIGNS := {
	"W": Color("8a5a10"), "U": Color("eaf7ff"), "B": Color("f0dcff"), "R": Color("fff0c8"), "G": Color("efffdc"), "C": Color("2b3440"),
}

const MARBLE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform sampler2D sign : filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 glass : source_color;
uniform vec3 mark : source_color;
instance uniform float own = 0.0;
instance uniform float seen = 1.0;
instance uniform float flash = 0.0;
void vertex() {
	float big = length(MODEL_MATRIX[0].xyz);
	vec4 middle = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	POSITION = PROJECTION_MATRIX * (middle + vec4(VERTEX.xy * big, 0.0, 0.0));
}
void fragment() {
	// The marble is 1 wide from its middle, and its glow goes on to 1.7.
	vec2 p = (UV - 0.5) * vec2(3.4, -3.4);
	float far = length(p);
	float soft = fwidth(far);
	float ball = smoothstep(1.0 + soft, 1.0 - soft, far);
	vec3 n = vec3(p, sqrt(max(0.0, 1.0 - far * far)));
	// Smoke that turns inside, seen through round glass.
	vec2 bent = p * (0.16 + 0.1 * far) + own;
	float smoke = texture(noise, bent + vec2(TIME * 0.021, TIME * 0.034)).r * 0.6 + texture(noise, bent * 2.1 - vec2(TIME * 0.03, 0.0)).r * 0.4;
	float below = smoothstep(0.5, -0.9, p.y);
	vec3 inside = glass * (0.3 + 0.85 * smoke) + glass * below * 0.75;
	float rim = pow(1.0 - n.z, 2.2);
	inside += mix(glass, vec3(1.0), 0.45) * rim * 0.8;
	float shape = texture(sign, p * vec2(0.5, -0.5) / 0.74 + 0.5).r * step(max(abs(p.x), abs(p.y)), 0.74);
	inside = mix(inside, mark, shape * 0.94);
	float window = pow(max(0.0, dot(n, normalize(vec3(-0.45, 0.62, 0.64)))), 42.0);
	inside += vec3(window * 1.1 + flash * 0.8);
	float glow = pow(clamp(1.0 - (far - 0.9) / 0.8, 0.0, 1.0), 2.6) * (0.5 + 0.12 * sin(TIME * 2.3 + own * 40.0) + flash);
	ALBEDO = mix(glass * 1.15, inside, ball);
	ALPHA = max(ball * 0.97, glow * (1.0 - ball)) * seen;
}"

## From this many on, equal ones become one with a number.
const MANY := 8
## How large a marble is from its middle, and how far from the middle of the bow it floats.
const RADIUS := 0.02
const BOW := 0.135
## How many marbles at most fly by for something that was paid at once.
const PASSING := 8

## Whether mana that is paid at once is shown too, on its way from the lands to the spell.
var passing := true

var _marbles: Array[Marble] = []
var _going: Array[Marble] = []
var _mana: Array[int] = [0, 0, 0, 0, 0, 0]
## The turn and step of the last view, because mana goes away as they end.
var _when := []
var _time := randf() * 10
## Everything is larger if it is far away, like the number of the life.
var _size := 1.0
var _sparks := Effects.new()

static var _paints := {}


## One marble, and where it is on its way.
class Marble:
	var kind := 0
	var count := 1
	var body: MeshInstance3D
	var words: Label3D
	var at := Vector3.ZERO
	var from := Vector3.ZERO
	## Where it goes, for one that leaves. It rises if there is no such place.
	var to: Variant = null
	## How far it is on its way, from 0 to 1, after some seconds of waiting.
	var way := 0.0
	var wait := 0.0
	var own := randf()
	var flash := 0.0


func _ready() -> void:
	add_child(_sparks)
	set_process(false)


## How much mana floats here.
func total() -> int:
	return _mana.reduce(func(sum: int, n: int) -> int: return sum + n, 0)


## Shows what this player has now. `events` are the engine's events since the last time. `place_of` tells for the number of
## an object where it lies, or null, and `spent_at` is where mana goes that is spent.
func follow(view: Dictionary, seat: int, events: Array, place_of: Callable, spent_at: Vector3) -> void:
	var now: Array[int] = [0, 0, 0, 0, 0, 0]
	var pool: Array = view.players[seat].mana
	for i in mini(pool.size(), KINDS.size()):
		now[i] = int(pool[i])
	var when := [view.turn, view.step]
	var first := _when.is_empty()
	var ended := not first and when != _when
	_when = when
	# Where new mana of each kind comes from, the latest last.
	var sources: Array = KINDS.map(func(_kind: String) -> Array: return [])
	for e: Dictionary in events:
		if e.event.type == "mana_added" and e.event.player == seat:
			var place: Variant = place_of.call(e.event.source)
			for i in mini(e.event.mana.size(), KINDS.size()):
				for n in mini(int(e.event.mana[i]), PASSING):
					sources[i].append(place)
	var after := 0
	for i in KINDS.size():
		var more := now[i] - _mana[i]
		var came: Array = sources[i].slice(-more) if more > 0 else []
		if passing:
			for place: Variant in sources[i].slice(0, sources[i].size() - came.size()):
				if place != null and after < PASSING:
					_pass_by(i, place, spent_at, after * 0.05)
					after += 1
		sources[i] = came
	if now != _mana:
		var more := 0
		var fewer := 0
		for i in KINDS.size():
			more += maxi(0, now[i] - _mana[i])
			fewer += maxi(0, _mana[i] - now[i])
		if more and not first:
			floated.emit(more)
		if fewer and ended:
			lost.emit(fewer)
		_mana = now
		_arrange(sources, null if ended else spent_at)
	set_process(not _marbles.is_empty() or not _going.is_empty())


## Everything goes away at once, without being seen.
func clear() -> void:
	for one: Marble in _marbles + _going:
		one.body.queue_free()
	_marbles.clear()
	_going.clear()
	_mana.fill(0)
	_when = []
	set_process(false)


## The marbles that there should be: [kind, count] for each.
static func groups(mana: Array[int]) -> Array:
	var out := []
	var all: int = mana.reduce(func(sum: int, n: int) -> int: return sum + n, 0)
	for i in mana.size():
		if all >= MANY and mana[i] > 0:
			out.append([i, mana[i]])
		else:
			for n in mana[i]:
				out.append([i, 1])
	return out


func _arrange(sources: Array, spent_at: Variant) -> void:
	var before: Array = KINDS.map(func(_kind: String) -> Array: return [])
	var had: Array[int] = [0, 0, 0, 0, 0, 0]
	for one in _marbles:
		before[one.kind].append(one)
		had[one.kind] += one.count
	_marbles.clear()
	for group: Array in groups(_mana):
		var kind: int = group[0]
		var one: Marble
		if before[kind]:
			one = before[kind].pop_front()
		else:
			var place: Variant = sources[kind].pop_front()
			one = _new(kind, to_local(place) if place != null else _middle())
			one.wait = _marbles.filter(func(other: Marble) -> bool: return other.way == 0).size() * 0.05
		if one.count != group[1]:
			# What comes to a number is seen on its way there.
			if group[1] > one.count:
				for place: Variant in sources[kind].slice(0, PASSING):
					if place != null:
						_go(_new(kind, to_local(place)), one.at if one.way >= 1 else _middle(), 0)
			_write(one, group[1])
		_marbles.append(one)
	for kind in KINDS.size():
		var fewer := _mana[kind] < had[kind]
		for one: Marble in before[kind]:
			# Marbles of which there are now too many only because of a number go into it.
			if fewer:
				_go(one, to_local(spent_at) if spent_at != null else null, _going.size() * 0.04)
			else:
				_go(one, _marbles[_marbles.find_custom(func(other: Marble) -> bool: return other.kind == kind)].at, 0)
		if fewer and before[kind].is_empty():
			for n in mini(had[kind] - _mana[kind], PASSING):
				var from := _marbles.find_custom(func(other: Marble) -> bool: return other.kind == kind)
				_go(_new(kind, _marbles[from].at if from >= 0 else _middle()), to_local(spent_at) if spent_at != null else null, n * 0.04)


func _pass_by(kind: int, from: Vector3, to: Vector3, wait: float) -> void:
	_go(_new(kind, to_local(from)), to_local(to), wait)


func _go(one: Marble, to: Variant, wait: float) -> void:
	one.from = one.at
	one.to = to
	one.way = 0
	one.wait = wait
	one.words.hide()
	_going.append(one)


func _new(kind: int, at: Vector3) -> Marble:
	var out := Marble.new()
	out.kind = kind
	out.at = at
	out.from = at
	out.body = MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * RADIUS * 3.4
	out.body.mesh = sheet
	out.body.material_override = _paint(kind)
	out.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.body.set_instance_shader_parameter("own", out.own)
	out.body.position = at
	out.body.scale = Vector3.ONE * 0.01
	out.words = Label3D.new()
	out.words.font = Card3D.number_font()
	out.words.font_size = 96
	out.words.outline_size = 34
	out.words.pixel_size = 0.00028
	out.words.outline_modulate = Color(0.04, 0.02, 0.05, 0.95)
	out.words.modulate = Color(1, 0.96, 0.89)
	out.words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	out.words.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	out.words.render_priority = 4
	out.words.outline_render_priority = 3
	out.words.offset = Vector2(46, -46)
	out.words.hide()
	out.body.add_child(out.words)
	add_child(out.body)
	return out


func _write(one: Marble, count: int) -> void:
	one.count = count
	one.words.visible = count > 1
	one.words.text = str(count)
	one.flash = 1.0


## Draws all signs for the marbles, once.
static func prepare() -> void:
	for kind in KINDS.size():
		_paint(kind)


static func _paint(kind: int) -> ShaderMaterial:
	if not _paints.has(kind):
		var sign: String = KINDS[kind]
		_paints[kind] = Look._shader(MARBLE, {"noise": Realm.smoke(), "sign": _sign(sign), "glass": GLASS[sign], "mark": SIGNS[sign]})
		_paints[kind].render_priority = 2
	return _paints[kind]


## Only the shape of a sign, white on black.
static func _sign(sign: String) -> ImageTexture:
	const WIDE := 128
	var out := Image.create_empty(WIDE, WIDE, false, Image.FORMAT_L8)
	for y in WIDE:
		for x in WIDE:
			var at := Vector2(x + 0.5, WIDE - y - 0.5) / WIDE * 2 - Vector2.ONE
			out.set_pixel(x, y, Color.BLACK.lerp(Color.WHITE, clampf(Signs._shape(sign, at * 1.04), 0, 1)))
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)


func _middle() -> Vector3:
	return Vector3(0, 0.05, 0)


## Where the marble with this number floats: in a bow over the middle, as the camera sees it.
func _slot(index: int, count: int) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var right := Vector3.RIGHT
	var up := Vector3.UP
	if camera:
		right = global_basis.inverse() * camera.global_basis.x
		up = global_basis.inverse() * camera.global_basis.y
	# A number needs room beside its marble.
	var apart := minf(RADIUS * (3.5 if total() > count else 2.35) / BOW, 2.9 / maxf(count, 1))
	var turn := (index - (count - 1) / 2.0) * apart
	var float_by := sin(_time * 1.7 + index * 1.3) * 0.0035
	return _middle() + (right * sin(turn) + up * cos(turn)) * (BOW + float_by) * _size


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_3d()
	if camera:
		_size = clampf(camera.global_position.distance_to(global_position) / 1.5, 1.0, 1.7)
	for i in _marbles.size():
		var one := _marbles[i]
		var slot := _slot(i, _marbles.size())
		if one.way < 1:
			one.wait -= delta
			if one.wait <= 0:
				one.way = minf(1, one.way + delta / 0.5)
				one.at = _flight(one.from, slot, one.way)
				if one.way >= 1:
					one.flash = 1.0
		else:
			one.at = one.at.lerp(slot, 1 - exp(-9 * delta))
		one.flash = move_toward(one.flash, 0, delta * 2.5)
		_show(one, smoothstep(0.0, 0.25, one.way) * (1 + 0.25 * one.flash), 1.0)
	for one: Marble in _going.duplicate():
		one.wait -= delta
		if one.wait > 0:
			_show(one, maxf(one.body.scale.x / _size, 0.01), 1.0)
			continue
		one.way = minf(1, one.way + delta / (0.42 if one.to != null else 0.9))
		if one.to != null:
			one.at = _flight(one.from, one.to, one.way)
			_show(one, smoothstep(0.0, 0.15, one.way) * (1 - 0.45 * one.way), 1 - smoothstep(0.85, 1.0, one.way))
		else:
			var sway := sin(_time * 5 + one.own * 20) * 0.008 * one.way
			one.at = one.from + Vector3(sway, 0.11 * ease(one.way, 0.6), 0)
			_show(one, 1 - 0.5 * one.way, 1 - smoothstep(0.25, 1.0, one.way))
		if one.way >= 1:
			if one.to != null:
				_sparks.sparks(one.at, GLASS[KINDS[one.kind]], 7, 0.3, 0.006, 0.0)
			one.body.queue_free()
			_going.erase(one)
	if _marbles.is_empty() and _going.is_empty():
		set_process(false)


## From one place to another in a high bow, quickly at first.
func _flight(from: Vector3, to: Vector3, way: float) -> Vector3:
	var t := 1 - pow(1 - way, 2.2)
	return from.lerp(to, t) + Vector3.UP * sin(t * PI) * clampf(from.distance_to(to) * 0.28, 0.03, 0.22)


func _show(one: Marble, large: float, seen: float) -> void:
	one.body.position = one.at
	one.body.scale = Vector3.ONE * maxf(large * _size, 0.01)
	one.body.set_instance_shader_parameter("seen", seen)
	one.body.set_instance_shader_parameter("flash", one.flash)
