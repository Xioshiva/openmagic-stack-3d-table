class_name CornerPiece
extends Area3D
## A small thing at a corner of the table that moves by itself and answers when it is clicked. It means
## nothing to the game. The origin is in the middle of its dish, at the height of the cloth.
## For your own, extend this class, override `_build` and `poke`, and name it in Board.

signal sounded(name: String, louder: float, pitch: float)

const LAYER := 16
## How far a piece may reach from the middle of its dish.
const REACH := 0.13

var _time := randf() * 20
var _sparks := Effects.new()


func _init() -> void:
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false
	var shape := CollisionShape3D.new()
	var around := CylinderShape3D.new()
	around.radius = REACH + 0.015
	around.height = 0.12
	shape.shape = around
	shape.position.y = 0.05
	add_child(shape)
	add_child(_sparks)
	_build()


func _build() -> void:
	pass


## Somebody clicked it. The click comes from this point and goes this way, in the world.
func poke(_from: Vector3, _way: Vector3) -> void:
	pass


## Adds a part.
func _part(mesh: Mesh, paint: Material, at := Vector3.ZERO, to: Node3D = self) -> MeshInstance3D:
	var out := Look._shape(to, mesh, paint, at)
	# It moves, so it is not in what shiny things reflect. See Look._reflections.
	out.layers = 2
	return out


static func _ball(radius: float) -> SphereMesh:
	var out := SphereMesh.new()
	out.radius = radius
	out.height = radius * 2
	out.radial_segments = 24
	out.rings = 12
	return out


static func _matte(color: Color, roughness := 0.9) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = color
	out.roughness = roughness
	return out


## The ground of a dish: earth and moss, or stone.
static func _ground(low: Color, high: Color) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	noise.fractal_octaves = 5
	var paint := Gradient.new()
	paint.set_color(0, low)
	paint.set_color(1, high)
	var picture := NoiseTexture2D.new()
	picture.width = 256
	picture.height = 256
	picture.generate_mipmaps = true
	picture.noise = noise
	picture.color_ramp = paint
	var bumps := NoiseTexture2D.new()
	bumps.width = 256
	bumps.height = 256
	bumps.generate_mipmaps = true
	bumps.as_normal_map = true
	bumps.bump_strength = 6
	bumps.noise = noise
	var out := StandardMaterial3D.new()
	out.albedo_texture = picture
	out.normal_enabled = true
	out.normal_texture = bumps
	out.uv1_triplanar = true
	out.uv1_scale = Vector3.ONE * 6
	out.roughness = 0.95
	return out


## Crystals on a rock. Each has its own note, so they can be played.
class Stones extends CornerPiece:
	const CODE := "
shader_type spatial;
uniform vec3 color : source_color;
uniform vec3 deep : source_color;
instance uniform float lit = 0.0;
instance uniform float own = 0.0;
varying float up;
void vertex() { up = UV.x; }
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 body = mix(deep, color, clamp(up * 0.8 + edge * 0.6, 0.0, 1.0));
	float shimmer = 0.5 + 0.5 * sin(TIME * 0.9 + own * 5.0 + up * 3.0);
	ALBEDO = body * 0.55;
	EMISSION = body * (0.16 + 0.14 * shimmer * up + 0.3 * edge) + mix(color, vec3(1.0), 0.35) * lit * (0.5 + up) * 1.7;
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
	CLEARCOAT = 0.8;
	CLEARCOAT_ROUGHNESS = 0.05;
}"
	## Place, radius, height and how far it leans outwards, with the steps of its note above the lowest.
	const ALL: Array = [
		[Vector2(0.0, -0.012), 0.017, 0.135, 0.04, 0], [Vector2(0.034, 0.006), 0.0135, 0.1, 0.24, 3], [Vector2(-0.032, 0.004), 0.0145, 0.112, 0.2, 5],
		[Vector2(0.012, 0.04), 0.0115, 0.074, 0.34, 7], [Vector2(-0.018, 0.043), 0.01, 0.06, 0.42, 10], [Vector2(0.062, 0.03), 0.009, 0.05, 0.55, 12], [Vector2(-0.062, 0.028), 0.0095, 0.056, 0.5, 15],
	]
	const PAINTS: Array = [["7de8f0", "17508f"], ["b69cff", "3a2490"], ["ff9fdc", "7a1f72"]]

	var _stones: Array[MeshInstance3D] = []
	var _light := OmniLight3D.new()
	var _lit := 0.0

	func _build() -> void:
		var rock := Look._shape(self, Shapes.stone(Vector3(0.112, 0.034, 0.108), 4), _rock())
		rock.position.y = 0.002
		for i in 6:
			var way := Vector3(0.1, 0.004, 0).rotated(Vector3.UP, i * TAU / 6 + 0.4)
			Look._shape(self, Shapes.stone(Vector3(0.018, 0.012, 0.022) * (0.8 + 0.12 * (i % 4)), i + 10), _rock(), way)
		var paints: Array[ShaderMaterial] = []
		for two: Array in PAINTS:
			paints.append(Look._shader(CODE, {"color": Color(two[0]), "deep": Color(two[1])}))
		for i in ALL.size():
			var one: Array = ALL[i]
			var stone := _part(Shapes.crystal(one[1], one[2]), paints[i % 3], Vector3(one[0].x, 0.018, one[0].y))
			var away := Vector3(one[0].x, 0, one[0].y).normalized()
			stone.basis = Basis(Vector3.UP.cross(away).normalized(), one[3]) * Basis(Vector3.UP, i * 1.3)
			stone.set_instance_shader_parameter("own", float(i))
			_stones.append(stone)
		_light.position = Vector3(0, 0.12, 0.02)
		_light.light_color = Color("9fd0ff")
		_light.omni_range = 0.5
		_light.light_energy = 0.0
		add_child(_light)

	func _rock() -> StandardMaterial3D:
		return _ground(Color("23222c"), Color("6e6a76"))

	func poke(from: Vector3, way: Vector3) -> void:
		var best := 0
		var least := INF
		for i in _stones.size():
			var foot := _stones[i].global_position
			var tip := _stones[i].global_transform * Vector3(0, ALL[i][2], 0)
			var two := Geometry3D.get_closest_points_between_segments(from, from + way * 10, foot, tip)
			var far: float = two[0].distance_to(two[1]) - ALL[i][1]
			if far < least:
				least = far
				best = i
		ring(best)

	## Lets one of them sound.
	func ring(i: int) -> void:
		var stone := _stones[i]
		sounded.emit("pluck", 4.0, pow(2, ALL[i][4] / 12.0))
		var move := create_tween()
		move.tween_method(func(t: float) -> void: stone.set_instance_shader_parameter("lit", t), 1.0, 0.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_light.light_color = Color(PAINTS[i % 3][0])
		_lit = 1.0
		_sparks.sparks(stone.transform * Vector3(0, ALL[i][2], 0), Color(PAINTS[i % 3][0]), 9, 0.22, 0.007)

	func _process(delta: float) -> void:
		_lit = move_toward(_lit, 0, delta * 0.9)
		_light.light_energy = _lit * _lit * 0.7
		_light.visible = _lit > 0


## A small machine that shows how planets go around their sun. A click winds it up.
class Planets extends CornerPiece:
	const USUAL := 0.35
	## Distance, size, colour, speed and height
	const ALL: Array = [[0.038, 0.0068, "e8b27a", 2.4, 0.082], [0.06, 0.0092, "5fb0d8", 1.5, 0.09], [0.085, 0.0078, "d8614a", 1.0, 0.076], [0.11, 0.0125, "d9c08a", 0.55, 0.098]]

	var _arms: Array[Node3D] = []
	var _rings: Array[Node3D] = []
	var _sun: StandardMaterial3D
	var _speed := USUAL

	func _build() -> void:
		var bronze := Look.bronze()
		var gold := Look._brass()
		# Night sky with golden circles, where the planets go.
		Look._shape(self, Shapes.turned([Vector2(0.134, 0.004), Vector2(0, 0.004)], 48), _sky())
		_part(Shapes.turned([Vector2(0.034, 0.004), Vector2(0.034, 0.008), Vector2(0.026, 0.012), Vector2(0.012, 0.016), Vector2(0.007, 0.024), Vector2(0.0055, 0.04), Vector2(0.009, 0.046), Vector2(0.009, 0.05),
			Vector2(0.005, 0.054), Vector2(0.0035, 0.08), Vector2(0.0035, 0.1)], 24), bronze)
		_sun = _matte(Color("ffcf6a"), 0.4)
		_sun.emission_enabled = true
		_sun.emission = Color("ffa53a")
		_sun.emission_energy_multiplier = 1.4
		_part(_ball(0.0165), _sun, Vector3(0, 0.11, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in ALL.size():
			var one: Array = ALL[i]
			var arm := Node3D.new()
			arm.rotation.y = i * 2.3
			var bar := CylinderMesh.new()
			bar.top_radius = 0.0011
			bar.bottom_radius = 0.0011
			bar.height = one[0]
			bar.radial_segments = 8
			var low := 0.056 + i * 0.0035
			_part(bar, gold, Vector3(one[0] / 2, low, 0), arm).rotation.z = PI / 2
			var post := bar.duplicate()
			post.height = one[4] - low
			_part(post, gold, Vector3(one[0], (one[4] + low) / 2, 0), arm)
			var paint := _matte(Color(one[2]), 0.35)
			paint.clearcoat_enabled = true
			_part(_ball(one[1]), paint, Vector3(one[0], one[4], 0), arm)
			if i == 3:
				var belt := TorusMesh.new()
				belt.inner_radius = 0.0165
				belt.outer_radius = 0.0205
				belt.rings = 32
				belt.ring_segments = 6
				var ring := _part(belt, gold, Vector3(one[0], one[4], 0), arm)
				ring.scale.y = 0.25
				ring.rotation = Vector3(0.45, 0, 0.2)
			if i == 1:
				var moon := Node3D.new()
				moon.position = Vector3(one[0], one[4], 0)
				_part(_ball(0.0028), _matte(Color("dcdce4")), Vector3(0.0155, 0.003, 0), moon)
				arm.add_child(moon)
				_rings.append(moon)
			add_child(arm)
			_arms.append(arm)

	static func _sky() -> ShaderMaterial:
		return Look._shader("
shader_type spatial;
varying vec2 at;
void vertex() { at = VERTEX.xz; }
float chance(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float far = length(at);
	float soft = fwidth(far);
	float line = 0.0;
	line = max(line, smoothstep(soft, -soft, abs(far - 0.038) - 0.0006));
	line = max(line, smoothstep(soft, -soft, abs(far - 0.060) - 0.0006));
	line = max(line, smoothstep(soft, -soft, abs(far - 0.085) - 0.0006));
	line = max(line, smoothstep(soft, -soft, abs(far - 0.110) - 0.0006));
	float turn = atan(at.y, at.x) / 6.2831853;
	float tick = step(0.119, far) * step(far, 0.127) * step(abs(fract(turn * 36.0) - 0.5), 0.07);
	vec2 cell = floor(at * 130.0);
	vec2 inside = fract(at * 130.0) - 0.5 - (vec2(chance(cell), chance(cell + 7.0)) - 0.5) * 0.6;
	float star = step(0.82, chance(cell + 3.0)) * smoothstep(0.16, 0.0, length(inside));
	vec3 gold = vec3(0.75, 0.46, 0.16);
	float metal = max(line, tick);
	ALBEDO = mix(vec3(0.012, 0.025, 0.075) + star * vec3(0.5, 0.55, 0.7), gold, metal);
	EMISSION = star * vec3(0.3, 0.35, 0.5) * (0.6 + 0.4 * sin(TIME * 2.0 + chance(cell) * 40.0));
	METALLIC = metal;
	ROUGHNESS = mix(0.3, 0.35, metal);
	CLEARCOAT = 0.7;
}")

	func poke(_from: Vector3, _way: Vector3) -> void:
		_speed = minf(_speed + 5.0, 16.0)
		sounded.emit("tap", 2.0, 1.5)
		sounded.emit("pluck", -4.0, pow(2, [12, 15, 19, 24][randi() % 4] / 12.0))

	func _process(delta: float) -> void:
		_speed = lerpf(_speed, USUAL, 1 - exp(-0.9 * delta))
		for i in _arms.size():
			_arms[i].rotation.y += delta * _speed * ALL[i][3]
		for one in _rings:
			one.rotation.y += delta * _speed * 5
		_sun.emission_energy_multiplier = 1.4 + minf(_speed - USUAL, 8) * 0.25


## A bowl of fire. A click makes it flare up.
class Fire extends CornerPiece:
	## A flame for a sheet that stands on its lower edge. LifeToken uses it too.
	const FLAME := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep = vec3(1.0, 0.13, 0.015);
uniform vec3 warm = vec3(1.0, 0.5, 0.08);
uniform vec3 hot = vec3(1.0, 0.86, 0.5);
instance uniform float own = 0.0;
instance uniform float high = 1.0;
void vertex() {
	// Stands upright and turns to the camera.
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[3].xyz - middle));
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 at = middle + side * VERTEX.x * size * mix(1.0, high, 0.4) + vec3(0.0, (VERTEX.y) * size * high, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}
void fragment() {
	float up = 1.0 - UV.y;
	float t = TIME * (0.75 + own * 0.12);
	float bend = (texture(noise, vec2(UV.x * 0.35 + own, up * 0.5 - t)).r - 0.5) * up * 0.75;
	float across = abs(UV.x - 0.5 + bend) * 2.0;
	float ragged = texture(noise, vec2(UV.x * 0.8 + own * 3.0, up * 0.8 - t * 1.4)).r;
	float wide = 0.62 * pow(1.0 - up, 0.6) * smoothstep(-0.12, 0.2, up);
	float body = smoothstep(0.0, 0.32, wide - across + (ragged - 0.55) * 0.5 * up);
	float heat = clamp(body * (1.25 - up), 0.0, 1.0);
	vec3 color = mix(deep, warm, smoothstep(0.1, 0.5, heat));
	color = mix(color, hot, smoothstep(0.55, 1.0, heat));
	ALBEDO = color * 1.5;
	ALPHA = body * smoothstep(1.0, 0.65, up);
}"
	const COALS := "
shader_type spatial;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep = vec3(0.9, 0.08, 0.01);
uniform vec3 warm = vec3(1.0, 0.5, 0.1);
uniform float hot = 1.0;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float glow = texture(noise, at.xz * 14.0 + vec2(TIME * 0.02, 0.0)).r * 0.6 + texture(noise, at.xy * 23.0 - vec2(0.0, TIME * 0.05)).r * 0.4;
	float crack = smoothstep(0.5, 0.75, glow);
	ALBEDO = vec3(0.035, 0.028, 0.03);
	EMISSION = mix(deep, warm, crack) * crack * 3.0 * hot;
	ROUGHNESS = 1.0;
}"
	static var _noise: NoiseTexture2D

	var _flames: Array[MeshInstance3D] = []
	var _light := OmniLight3D.new()
	var _coals: ShaderMaterial
	var _flare := 0.0

	func _build() -> void:
		Look._shape(self, Shapes.turned([Vector2(0.134, 0.004), Vector2(0, 0.004)], 48), _ground(Color("1d1a1c"), Color("575052")))
		var bronze := Look.bronze()
		for i in 3:
			var foot := _part(Shapes.turned([Vector2(0, -0.004), Vector2(0.009, 0), Vector2(0.011, 0.006), Vector2(0.006, 0.014), Vector2(0.005, 0.026), Vector2(0, 0.03)], 14), bronze)
			foot.position = Vector3(0.05, 0.004, 0).rotated(Vector3.UP, i * TAU / 3)
		_part(Shapes.turned([Vector2(0, 0.018), Vector2(0.03, 0.019), Vector2(0.055, 0.026), Vector2(0.075, 0.041), Vector2(0.083, 0.056), Vector2(0.09, 0.06), Vector2(0.09, 0.064), Vector2(0.09, 0.064), Vector2(0.08, 0.064), Vector2(0.074, 0.056), Vector2(0.06, 0.044), Vector2(0, 0.04)], 40), bronze)
		_coals = Look._shader(COALS, {"noise": smoke()})
		for i in 11:
			var way := Vector3(0.0 if i == 0 else 0.028 if i < 5 else 0.052, 0.05, 0).rotated(Vector3.UP, i * 2.4)
			_part(Shapes.stone(Vector3(0.017, 0.013, 0.019), i + 30, 0.6), _coals, way).rotation.y = i * 1.7
		var paint := Look._shader(FLAME, {"noise": smoke()})
		var sheet := QuadMesh.new()
		sheet.size = Vector2(0.1, 0.13)
		sheet.center_offset = Vector3(0, 0.06, 0)
		for i in 5:
			var flame := _part(sheet, paint, Vector3([0.0, 0.026, -0.026, 0.008, -0.012][i], 0.048, [0.0, 0.012, 0.008, 0.03, -0.028][i]))
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flame.scale = Vector3.ONE * [1.0, 0.72, 0.68, 0.6, 0.78][i]
			flame.extra_cull_margin = 0.2
			flame.set_instance_shader_parameter("own", i * 0.37)
			_flames.append(flame)
		_light.position.y = 0.15
		_light.light_color = Color("ff8a3c")
		_light.omni_range = 0.9
		_light.light_energy = 0.45
		Quality.only(_light, Quality.FROM_MEDIUM)
		add_child(_light)
		var embers := Effects.embers()
		embers.position.y = 0.06
		embers.scale = Vector3.ONE * 0.4
		Quality.only(embers, Quality.FROM_MEDIUM)
		add_child(embers)

	## The noise that makes flames and coals move.
	static func smoke() -> NoiseTexture2D:
		if not _noise:
			_noise = NoiseTexture2D.new()
			_noise.width = 256
			_noise.height = 256
			_noise.seamless = true
			_noise.generate_mipmaps = true
			_noise.normalize = true
			_noise.noise = FastNoiseLite.new()
			(_noise.noise as FastNoiseLite).frequency = 0.02
		return _noise

	func poke(_from: Vector3, _way: Vector3) -> void:
		_flare = minf(_flare + 1.0, 1.6)
		sounded.emit("cast_R", -5.0, randf_range(1.05, 1.25))
		_sparks.sparks(Vector3(0, 0.09, 0), Color("ff9a3d"), 22, 0.5, 0.009)

	func _process(delta: float) -> void:
		_time += delta
		_flare = lerpf(_flare, 0, 1 - exp(-2.2 * delta))
		for i in _flames.size():
			_flames[i].set_instance_shader_parameter("high", 1.0 + 0.1 * sin(_time * (3.1 + i) + i * 2) + _flare * 0.75)
		_light.light_energy = 0.45 * (1 + 0.16 * sin(_time * 9.1) + 0.12 * sin(_time * 14.7 + 1)) + _flare * 1.1
		_coals.set_shader_parameter("hot", 1.0 + _flare)


## Water with two fish. A click makes rings on it, and one of them jumps.
class Pond extends CornerPiece:
	const WIDE := 0.108
	const WATER := "
shader_type spatial;
uniform sampler2D noise : hint_normal, filter_linear_mipmap, repeat_enable;
// Where drops fell, and how long ago: x, z, seconds
uniform vec3 drops[4];
varying vec2 at;
void vertex() { at = VERTEX.xz; }
void fragment() {
	vec2 tilt = (texture(noise, at * 4.0 + vec2(TIME * 0.02, TIME * 0.013)).rg + texture(noise, at * 6.0 - vec2(TIME * 0.017, -TIME * 0.02)).rg - 1.0) * 0.35;
	float foam = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 from = at - drops[i].xy;
		float far = length(from);
		float age = drops[i].z;
		float front = age * 0.085;
		float wave = sin((far - front) * 420.0) * exp(-pow((far - front) / 0.014, 2.0)) * exp(-age * 1.7);
		tilt += from / max(far, 0.001) * wave * 0.9;
		foam += max(wave, 0.0) * 0.35;
	}
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float shore = smoothstep(0.108, 0.06, length(at));
	ALBEDO = mix(vec3(0.05, 0.22, 0.22), vec3(0.008, 0.06, 0.085), shore) + foam;
	ALPHA = mix(0.6, 0.9, edge);
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
	EMISSION = vec3(0.0, 0.025, 0.03) + foam * 0.12;
}"
	var _water: ShaderMaterial
	var _drops: Array[Vector3] = [Vector3(0, 0, 99), Vector3(0, 0, 99), Vector3(0, 0, 99), Vector3(0, 0, 99)]
	var _next := 0
	var _fish: Array[Node3D] = []
	var _tails: Array[Node3D] = []
	## From 0 to 1, how far a jump has gone.
	var _jump: Array[float] = [1.0, 1.0]
	var _along: Array[float] = [0.0, PI]
	var _pads: Array[Node3D] = []

	func _build() -> void:
		Look._shape(self, Shapes.turned([Vector2(0.134, 0.006), Vector2(0.118, 0.012), Vector2(0.106, 0.005), Vector2(0.095, 0.0015), Vector2(0, 0.0015)], 48), _ground(Color("1f2a1c"), Color("5d6a3e")))
		for i in 17:
			var size := Vector3(0.0135, 0.009, 0.011) * (0.8 + 0.25 * ((i * 7) % 5) / 4.0)
			var pebble := Look._shape(self, Shapes.stone(size, i + 50, 0.3), _matte(Color("7d8088").darkened(0.32 * ((i * 3) % 4) / 3.0), 0.7), Vector3(0.117, 0.013, 0).rotated(Vector3.UP, i * TAU / 17))
			pebble.rotation.y = i * TAU / 17 + PI / 2
		_water = Look._shader(WATER)
		var noise := NoiseTexture2D.new()
		noise.width = 256
		noise.height = 256
		noise.seamless = true
		noise.as_normal_map = true
		noise.bump_strength = 5
		noise.generate_mipmaps = true
		noise.noise = FastNoiseLite.new()
		(noise.noise as FastNoiseLite).frequency = 0.02
		_water.set_shader_parameter("noise", noise)
		_part(Shapes.turned([Vector2(WIDE, 0.0095), Vector2(0, 0.0095)], 48), _water).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var leaf := _matte(Color("4f8a3c"), 0.45)
		leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
		for one: Array in [[Vector2(-0.055, 0.03), 0.026], [Vector2(-0.03, 0.062), 0.018], [Vector2(0.066, -0.03), 0.022]]:
			var pad := _part(_pad(one[1]), leaf, Vector3(one[0].x, 0.0115, one[0].y))
			pad.rotation.y = one[1] * 170
			_pads.append(pad)
		_flower(_pads[0])
		for color: String in ["f0803a", "f4e6d8"]:
			_swimmer(Color(color))

	## A round leaf with a cut.
	static func _pad(radius: float) -> ArrayMesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 22:
			for c: Vector3 in [Vector3.ZERO, Vector3(radius, 0.0012, 0).rotated(Vector3.UP, 0.25 + i * 0.262), Vector3(radius, 0.0012, 0).rotated(Vector3.UP, 0.25 + (i + 1) * 0.262)]:
				tool.set_normal((Vector3.UP + c * 6).normalized())
				tool.add_vertex(c)
		return tool.commit()

	func _flower(to: Node3D) -> void:
		var petal := Shapes.stone(Vector3(0.0032, 0.0085, 0.0016), 1, 0.0)
		for ring: Array in [[8, 0.007, 1.05, "f3a9cf"], [6, 0.0042, 0.55, "ffd3e6"]]:
			var paint := _matte(Color(ring[3]), 0.6)
			for i: int in ring[0]:
				var turned := Basis(Vector3.UP, i * TAU / ring[0])
				var one := _part(petal, paint, turned * Vector3(0, 0.0055, ring[1]), to)
				one.basis = turned * Basis(Vector3.RIGHT, ring[2])
		_part(_ball(0.003), _matte(Color("ffd25a")), Vector3(0, 0.0055, 0), to)

	func _swimmer(color: Color) -> void:
		var paint := _matte(color, 0.25)
		var fish := Node3D.new()
		# Looks along +Z
		var body := _part(Shapes.turned([Vector2(0, -0.017), Vector2(0.0018, -0.0135), Vector2(0.0044, -0.004), Vector2(0.0052, 0.004), Vector2(0.004, 0.011), Vector2(0.0016, 0.0155), Vector2(0, 0.0165)], 14), paint, Vector3.ZERO, fish)
		body.basis = Basis(Vector3.RIGHT, PI / 2)
		body.scale = Vector3(0.8, 1, 1.15)
		var tail := Node3D.new()
		tail.position.z = -0.0145
		var fin := PrismMesh.new()
		fin.size = Vector3(0.013, 0.013, 0.0009)
		var end := _part(fin, paint, Vector3(0, 0, -0.0045), tail)
		end.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.BACK, -PI / 2)
		fish.add_child(tail)
		var back := _part(fin, paint, Vector3(0, 0.0055, 0), fish)
		back.scale = Vector3(0.7, 0.5, 1)
		back.rotation.y = PI / 2
		for side: float in [-1, 1]:
			_part(_ball(0.0009), _matte(Color("0c0c10"), 0.2), Vector3(side * 0.0028, 0.0015, 0.011), fish)
		add_child(fish)
		_fish.append(fish)
		_tails.append(tail)

	func _drop(at: Vector3) -> void:
		_drops[_next] = Vector3(at.x, at.z, 0)
		_next = (_next + 1) % _drops.size()

	func poke(from: Vector3, way: Vector3) -> void:
		var hit: Variant = Plane(Vector3.UP, global_position.y + 0.0095).intersects_ray(from, way)
		if hit != null and to_local(hit).length() < WIDE + 0.02:
			_drop(to_local(hit).limit_length(WIDE * 0.95))
		sounded.emit("cast_U", -8.0, randf_range(1.3, 1.6))
		var i := 0 if _jump[0] >= 1 else 1
		if _jump[i] >= 1:
			_jump[i] = 0.0
			_splash(_fish[i].position)

	func _splash(at: Vector3) -> void:
		_drop(at)
		_sparks.sparks(Vector3(at.x, 0.012, at.z), Color("8fd8e8"), 10, 0.3, 0.006)

	func _process(delta: float) -> void:
		_time += delta
		for i in _drops.size():
			_drops[i].z += delta
		_water.set_shader_parameter("drops", _drops)
		for i in _pads.size():
			_pads[i].rotation.y += delta * 0.03 * (1 if i % 2 else -1)
		for i in _fish.size():
			var jumps := _jump[i] < 1
			_along[i] += delta * (1.9 if jumps else 0.42 + 0.14 * sin(_time * 0.7 + i * 2))
			var far := 0.062 + 0.02 * sin(_along[i] * 1.7 + i)
			var at := Vector3(cos(_along[i]), 0, -sin(_along[i])) * far
			var up := 0.0035
			var nose := 0.0
			if jumps:
				_jump[i] = minf(1, _jump[i] + delta / 0.62)
				up += sin(_jump[i] * PI) * 0.075
				nose = -cos(_jump[i] * PI) * 1.05
				if _jump[i] >= 1:
					_splash(at)
					sounded.emit("cast_U", -14.0, 1.9)
			_fish[i].position = at + Vector3(0, up, 0)
			_fish[i].basis = Basis(Vector3.UP, _along[i] + PI) * Basis(Vector3.RIGHT, nose) * Basis(Vector3.UP, 0.12 * sin(_time * 9 + i))
			_tails[i].rotation.y = 0.5 * sin(_time * 9 + i - 1)
