class_name Crystals
extends Realm
## A forest of glowing crystals with splinters that float around it. Each crystal has its own note, so they can
## be played. Black spells make all of them ring.

const CODE := "
shader_type spatial;
uniform vec3 color : source_color;
uniform vec3 deep : source_color;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
instance uniform float lit = 0.0;
instance uniform float own = 0.0;
varying float up;
varying vec3 at;
void vertex() {
	up = UV.x;
	at = VERTEX;
}
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	// Clouds and cracks inside, seen a little shifted
	vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 p = at * 9.0 - view * 0.22 + own;
	float cloud = texture(noise, p.xy).r * 0.5 + texture(noise, p.zy * 1.7).r * 0.5;
	float crack = smoothstep(0.03, 0.0, abs(texture(noise, p.zy * 0.9 + 0.3).r - 0.5));
	vec3 body = mix(deep, color, clamp(up * 0.75 + edge * 0.5 + (cloud - 0.5) * 0.9, 0.0, 1.0));
	float shimmer = 0.5 + 0.5 * sin(TIME * 0.9 + own * 5.0 + up * 3.0);
	ALBEDO = body * 0.5;
	EMISSION = body * (0.22 + 0.25 * shimmer * up + 0.35 * edge + 0.5 * crack) + mix(color, vec3(1.0), 0.3) * lit * (0.4 + up) * 1.7;
	ROUGHNESS = 0.1;
	SPECULAR = 0.7;
	CLEARCOAT = 0.8;
	CLEARCOAT_ROUGHNESS = 0.05;
}"
const BEAM := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(0.45, 0.35, 1.0);
uniform float strong = 1.0;
void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[3].xyz - middle));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(middle + side * VERTEX.x * (1.0 + UV.y * -0.4) + vec3(0.0, VERTEX.y, 0.0), 1.0);
}
void fragment() {
	float up = clamp(1.0 - UV.y, 0.0, 1.0);
	float side = 1.0 - abs(UV.x - 0.5) * 2.0;
	float ray = texture(noise, vec2(UV.x * 1.3 + TIME * 0.012, 0.2)).r * texture(noise, vec2(UV.x * 0.8 - TIME * 0.017, 0.7)).r;
	ALBEDO = color * smoothstep(0.12, 0.55, ray) * smoothstep(0.0, 0.6, side) * pow(1.0 - up, 1.6) * smoothstep(0.0, 0.12, up) * 0.42 * strong;
}"
const CAP := "
shader_type spatial;
render_mode cull_disabled;
uniform vec3 color : source_color;
uniform float wide;
varying vec3 at;
void vertex() { at = VERTEX / wide; }
void fragment() {
	float far = length(at.xz);
	float turn = atan(at.z, at.x);
	float gills = 0.6 + 0.4 * sin(turn * 44.0);
	bool below = at.y < 0.03 && far < 0.96 && dot((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, vec3(0.0, 1.0, 0.0)) < 0.0;
	// Pale spots in two rings
	vec2 cell = vec2(fract(turn / 6.2831853 * 7.0 + step(0.6, far) * 0.5) - 0.5, (fract(far * 2.4 + 0.1) - 0.5) * 0.8);
	float spot = smoothstep(0.24, 0.17, length(cell)) * step(0.15, far);
	float breath = 0.8 + 0.2 * sin(TIME * 1.2 + wide * 300.0);
	ALBEDO = below ? color * 0.4 : mix(color * 0.45, vec3(0.9), spot);
	EMISSION = color * breath * (below ? 0.9 * gills : mix(0.10 + 0.55 * smoothstep(0.6, 1.0, far), 0.75, spot));
	ROUGHNESS = 0.35;
}"
const PAINTS: Array = [["7de8f0", "17508f"], ["b69cff", "3a2490"], ["ff9fdc", "7a1f72"]]
const COUNT := 34
## The steps of its note above the lowest, for a sound that fits every other one.
const NOTES: Array[int] = [-3, 0, 2, 4, 7, 9, 12, 14, 16, 19, 21]

var _stones: Array[MeshInstance3D] = []
var _high: PackedFloat32Array = []
var _thick: PackedFloat32Array = []
var _splinters: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _beam: ShaderMaterial
var _lit := 0.0
var _playing := 0.0
var _next := 0


func _build() -> void:
	var paints: Array[ShaderMaterial] = []
	for two: Array in PAINTS:
		paints.append(Calm.shader(CODE, {"color": Color(two[0]), "deep": Color(two[1]), "noise": smoke()}))
	for i in COUNT:
		# Big ones in the middle, small ones around them, as seeds lie in a sunflower
		var far := 0.049 * sqrt(i)
		var angle := i * 2.39996
		var high := lerpf(0.37, 0.06, pow(float(i) / COUNT, 0.7)) * (0.78 + 0.44 * fposmod(i * 0.618, 1.0))
		var thick := high * lerpf(0.125, 0.19, float(i) / COUNT)
		var out := Vector3(sin(angle), 0, cos(angle))
		var stone := _part(Shapes.crystal(thick, high), paints[(i * 7 / 3) % 3], _on_land(out.x * far, out.z * far, 0.015))
		stone.basis = Basis(Vector3.UP.cross(out).normalized(), 0.12 + far * 1.7 + 0.12 * sin(i * 2.7)) * Basis(Vector3.UP, i * 1.3)
		stone.set_instance_shader_parameter("own", float(i))
		_stones.append(stone)
		_high.append(high)
		_thick.append(thick)
	for i in 11:
		var one := _glow(_splinter(0.007 + 0.006 * (i % 3), 0.034 + 0.02 * (i % 4)), paints[i % 3])
		one.set_instance_shader_parameter("own", i + 50.0)
		_splinters.append(one)
		if i > 3:
			Quality.only(one, "scenery")
	_mushrooms()
	_light = _lamp(Color("a78bff"), Vector3(0, 0.22, 0), 0.85, 0.7)
	_beam = Calm.shader(BEAM, {"noise": smoke()})
	var sheet := QuadMesh.new()
	sheet.size = Vector2(0.62, 0.85)
	sheet.center_offset.y = 0.425
	var beam := _glow(sheet, _beam)
	beam.extra_cull_margin = 0.5
	Quality.only(beam, "scenery")


## Mushrooms as large as trees, which light up what is below them.
func _mushrooms() -> void:
	var stem := _matte(Color("b9b4d8"), 0.7)
	stem.emission_enabled = true
	stem.emission = Color("4a6fd0")
	stem.emission_energy_multiplier = 0.25
	for one: Array in [[1, 0.72, 0.15, 0.085, 0], [1, 0.81, 0.18, 0.14, 1], [1, 0.89, 0.145, 0.07, 2], [1, 0.64, 0.13, 0.05, 1], [-1, 0.74, 0.17, 0.125, 2], [-1, 0.84, 0.155, 0.09, 0], [-1, 0.66, 0.135, 0.06, 1], [-1, 0.91, 0.19, 0.155, 0], [1, 0.97, 0.17, 0.11, 0]]:
		var at := _beside(one[0], one[1], one[2], 0.004)
		var high: float = one[3]
		var lean := Vector3(sin(high * 90), 0, cos(high * 70)) * high * 0.12
		_part(Shapes.horn([at, at + Vector3(0, high * 0.5, 0) - lean * 0.5, at + Vector3(0, high * 1.12, 0) + lean], high * 0.13, 10), stem)
		var wide := high * 0.52
		var cap := _part(Shapes.turned([Vector2(0.0, 0.02), Vector2(0.55, -0.02), Vector2(0.97, -0.16), Vector2(1.0, -0.10), Vector2(0.93, 0.10), Vector2(0.72, 0.36), Vector2(0.40, 0.54), Vector2(0, 0.6)].map(func(p: Vector2) -> Vector2: return p * wide), 28), Calm.shader(CAP, {"color": Color(["35d6ff", "b36bff", "ff6fd0"][one[4]]), "wide": wide}), at + Vector3(0, high * 0.93, 0) + lean * 0.8)
		cap.rotation = Vector3(lean.z, 0, -lean.x) * 2


## Pointed at both ends.
static func _splinter(thick: float, long: float) -> ArrayMesh:
	var corners := PackedVector3Array()
	for i in 5:
		var a := Vector3(thick, 0, 0).rotated(Vector3.UP, i * TAU / 5)
		var b := Vector3(thick, 0, 0).rotated(Vector3.UP, (i + 1) * TAU / 5)
		corners.append_array([Vector3(0, long * 0.6, 0), b, a, Vector3(0, -long * 0.4, 0), a, b])
	return Shapes.faceted(corners)


func poke(from: Vector3, way: Vector3) -> void:
	var best := 0
	var least := INF
	for i in _stones.size():
		var foot := _stones[i].global_position
		var tip := _stones[i].global_transform * Vector3(0, _high[i], 0)
		var two := Geometry3D.get_closest_points_between_segments(from, from + way * 10, foot, tip)
		var far: float = two[0].distance_to(two[1]) - _thick[i]
		if far < least:
			least = far
			best = i
	ring(best)


## Lets one of them sound. Small ones sound higher.
func ring(i: int, loud := 4.0) -> void:
	var stone := _stones[i]
	sounded.emit("stone", loud, pow(2, NOTES[i * NOTES.size() / COUNT] / 12.0))
	var move := create_tween()
	move.tween_method(func(t: float) -> void: stone.set_instance_shader_parameter("lit", t), 1.0, 0.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_light.light_color = Color(PAINTS[(i * 7 / 3) % 3][0])
	_lit = 1.0
	_sparks.sparks(stone.transform * Vector3(0, _high[i], 0), Color(PAINTS[(i * 7 / 3) % 3][0]), 12, 0.3, 0.008)


func _stir(power: float) -> void:
	_playing = maxf(_playing, 0.7 + power)


func _process(delta: float) -> void:
	_time += delta * Calm.pace
	awake = move_toward(awake, 0, delta * 0.35)
	_lit = move_toward(_lit, 0, delta * 0.9)
	_light.light_energy = (0.7 + 0.12 * sin(_time * 1.1) + _lit * _lit * 1.1) * Calm.light
	_beam.set_shader_parameter("strong", 1.0 + 2.2 * awake + _lit * 0.4)
	if _playing > 0:
		var before := ceilf(_playing / 0.075)
		_playing -= delta
		if ceilf(_playing / 0.075) < before:
			_next = (_next + 7) % COUNT
			ring(_next, -13.0)
	for i in _splinters.size():
		var turn := _time * (0.10 + 0.02 * (i % 4)) * (1 + 2 * awake) + i * 2.39996
		var far := 0.13 + 0.10 * fposmod(i * 0.618, 1.0)
		_splinters[i].position = Vector3(cos(turn) * far, 0.31 + 0.12 * fposmod(i * 0.37, 1.0) + 0.016 * sin(_time * 0.9 + i), sin(turn) * far)
		_splinters[i].rotation = Vector3(0.3 * sin(i * 3.0), _time * (0.5 + 0.1 * i), 0.3 * cos(i * 5.0))
