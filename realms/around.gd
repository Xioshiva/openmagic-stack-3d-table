class_name Around
extends Node3D
## What fills the air around the island: a ring of cards and stardust that flies around it like the rings of a
## planet, a whale made of stars and an airship on the same way, a ring of light on the floor, northern lights
## with constellations along the walls, and two islets with a lighthouse and a castle. The origin is on the
## floor, in the middle. Everything keeps between 1.85 and 2.4 metres from there, behind the chairs.

const CARDS := 120
const DUST := 700
## How many seconds the whale and the airship take for one round.
const ROUND := 58.0

## Where the ring is at each angle, as GLSL.
const PLACE := "
uniform vec3 whale = vec3(0.0, -9.0, 0.0);
uniform vec3 ship = vec3(0.0, -9.0, 0.0);
uniform float size = 1.0;
float height_at(float a) { return 0.74 + 0.24 * sin(a) * sin(a) - 0.2 * max(cos(a), 0.0); }
vec3 on_ring(vec4 own, float time) {
	float far = 2.06 + own.y * 0.26;
	float a = own.x * 6.2831853 - time * 0.16 / (far * 0.5) * (0.85 + 0.3 * fract(own.w * 7.3));
	vec3 at = vec3(sin(a) * far, height_at(a) + own.z * 0.2 + 0.03 * sin(time * 0.7 + own.w * 40.0), cos(a) * far);
	// Makes room for whoever flies through it
	vec3 off = at - whale;
	at += normalize(off) * max(0.30 - length(off), 0.0);
	off = at - ship;
	at += normalize(off) * max(0.27 - length(off), 0.0);
	return at * size;
}
"

const CARD := "
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D back : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 flare : source_color = vec3(0.0);
varying float bright;
" + PLACE + "
void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	vec3 axis = normalize(vec3(fract(own.w * 13.1) - 0.5, fract(own.w * 5.7) + 0.2, fract(own.w * 31.7) - 0.5));
	float turn = TIME * (0.25 + 0.5 * fract(own.w * 3.3)) + own.w * 50.0;
	mat3 cross_ = mat3(vec3(0.0, axis.z, -axis.y), vec3(-axis.z, 0.0, axis.x), vec3(axis.y, -axis.x, 0.0));
	mat3 turned = mat3(1.0) + sin(turn) * cross_ + (1.0 - cos(turn)) * cross_ * cross_;
	VERTEX = turned * VERTEX * (0.75 + 0.5 * fract(own.w * 17.0)) + on_ring(own, TIME);
	NORMAL = turned * NORMAL;
	bright = pow(0.5 + 0.5 * sin(own.x * 12.566 - TIME * 3.0), 4.0);
}
void fragment() {
	vec2 p = abs(UV - 0.5) * vec2(0.1, 0.14);
	vec2 corner = max(p - vec2(0.045, 0.065), 0.0);
	if (length(corner) > 0.005) discard;
	vec3 color = texture(back, UV).rgb;
	ALBEDO = color;
	EMISSION = color * 0.10 + flare * (0.25 + 1.2 * bright);
	ROUGHNESS = 0.5;
}"

const SPECK := "
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;
uniform vec3 flare : source_color = vec3(0.0);
varying vec3 color;
" + PLACE + "
void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	vec3 at = on_ring(vec4(own.x, own.y * 1.25, own.z * 1.25, own.w), TIME);
	float twinkle = 0.45 + 0.55 * sin(TIME * (1.5 + 3.0 * fract(own.w * 9.0)) + own.w * 60.0);
	color = mix(vec3(0.35, 0.65, 1.0), vec3(1.0, 0.72, 0.38), step(0.55, fract(own.w * 21.0))) * max(twinkle, 0.06) + flare;
	vec4 middle = VIEW_MATRIX * MODEL_MATRIX * vec4(at, 1.0);
	POSITION = PROJECTION_MATRIX * (middle + vec4(VERTEX.xy * (0.5 + fract(own.w * 4.0)), 0.0, 0.0));
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float far = length(p);
	float star = exp(-far * far * 22.0) + 0.35 * exp(-abs(p.x) * 26.0 - far * 3.0) + 0.35 * exp(-abs(p.y) * 26.0 - far * 3.0);
	ALBEDO = color * star * 1.3 * smoothstep(1.0, 0.6, far);
}"

## A magic circle on the floor. `open` is how far it has spread, and `strong` how bright it is.
const RING := "
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never, cull_disabled;
uniform float open = 1.0;
uniform float strong = 0.16;
float chance(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float line(float x, float at, float wide) { return smoothstep(wide, 0.0, abs(x - at)); }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float far = length(p) / max(open, 0.001);
	float turn = atan(p.y, p.x) / 6.2831853;
	float t = turn + TIME * 0.004;
	float light = line(far, 0.93, 0.014) + line(far, 0.80, 0.009) + 0.7 * line(far, 0.52, 0.010);
	float cell = floor(t * 36.0);
	vec2 q = vec2(fract(t * 36.0) - 0.5, (far - 0.865) * 12.0);
	light += step(abs(q.y), 0.42) * (step(abs(q.x + 0.12), 0.05) + step(abs(q.x * (chance(vec2(cell, 1.0)) < 0.5 ? 1.0 : -1.0) + q.y * 0.45 - 0.1), 0.05) * step(0.0, q.y * (chance(vec2(cell, 2.0)) - 0.5)));
	// A star with eight points between the rings
	float corner = abs(fract((turn - TIME * 0.006) * 8.0) - 0.5) * 2.0;
	light += line(far, mix(0.54, 0.79, pow(corner, 1.4)), 0.012);
	float swirl = pow(0.5 + 0.5 * sin(turn * 6.2831853 * 3.0 + far * 13.0 - TIME * mix(1.2, 5.0, strong)), 3.0);
	float inside = smoothstep(1.0, 0.2, far);
	// Gold while it is strong. At rest it is a faint blue, or its signs look like paper on the floor.
	vec3 outside = mix(vec3(0.16, 0.42, 1.0), vec3(1.0, 0.72, 0.30), smoothstep(0.3, 0.9, strong));
	vec3 color = mix(vec3(0.25, 0.85, 1.0), outside, smoothstep(0.35, 1.0, far));
	ALBEDO = color * (light * 1.8 + (swirl * inside * 0.8 + inside * 0.35) * strong) * strong;
	ALPHA = smoothstep(1.0, 0.97, far) * smoothstep(0.0, 0.15, open);
}"

const AURORA := "
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never, cull_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 flare : source_color = vec3(0.0);
void fragment() {
	// The side of a cylinder has the upper half of its picture.
	float up = 1.0 - UV.y * 2.0;
	float around = UV.x;
	float drift = TIME * 0.006;
	// Folded curtains: the fold says where each one hangs, the threads how the light falls in it.
	float fold = texture(noise, vec2(around * 2.0 + drift, 0.13)).r;
	float other = texture(noise, vec2(around * 3.0 - drift * 1.6, 0.62)).r;
	float threads = 0.55 + 0.45 * texture(noise, vec2(around * 24.0 + fold * 1.5, up * 0.05 + drift)).r;
	float low = 0.08 + 0.42 * other;
	float curtain = smoothstep(low - 0.06, low + 0.12, up) * exp(-max(up - low, 0.0) * 3.4);
	// Whoever looks in from outside does not look through it.
	curtain *= smoothstep(0.8, 1.8, length(VERTEX));
	float patches = smoothstep(0.42, 0.72, fold);
	vec3 color = mix(vec3(0.10, 0.95, 0.62), vec3(0.52, 0.28, 1.0), clamp((up - low) / 0.55, 0.0, 1.0));
	ALBEDO = (color * 0.42 + flare * 0.5) * curtain * patches * threads * smoothstep(1.0, 0.75, up);
}"

const LINES := "
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never, cull_disabled;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float star = exp(-dot(p, p) * 9.0) + 0.5 * exp(-abs(p.x) * 16.0 - abs(p.y) * 2.6) + 0.5 * exp(-abs(p.y) * 16.0 - abs(p.x) * 2.6);
	float shape = mix(0.22 * smoothstep(1.0, 0.0, abs(p.y)), star * (0.75 + 0.25 * sin(TIME * 1.7 + COLOR.g * 50.0)), COLOR.r);
	ALBEDO = mix(vec3(0.45, 0.68, 1.0), vec3(1.0, 0.92, 0.78), COLOR.r) * shape;
}"
## Points and the lines between them: a fish, a bird, a crown, a sword, a hare and a serpent.
const FIGURES: Array = [
	[[[0.0, 0.5], [0.2, 0.72], [0.52, 0.68], [0.75, 0.5], [0.52, 0.32], [0.2, 0.28], [1.0, 0.72], [1.0, 0.28], [0.16, 0.55]], [0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 0, 3, 6, 6, 7, 7, 3]],
	[[[0.0, 0.8], [0.25, 0.62], [0.45, 0.45], [0.62, 0.66], [0.9, 0.95], [0.5, 0.25], [0.38, 0.05], [0.6, 0.02], [0.66, 0.5], [0.8, 0.52]], [0, 1, 1, 2, 2, 3, 3, 4, 2, 5, 5, 6, 5, 7, 6, 7, 2, 8, 8, 9]],
	[[[0.1, 0.2], [0.0, 0.75], [0.28, 0.48], [0.5, 0.92], [0.72, 0.48], [1.0, 0.75], [0.9, 0.2]], [0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 0]],
	[[[0.5, 0.0], [0.5, 0.16], [0.28, 0.24], [0.72, 0.24], [0.42, 0.28], [0.58, 0.28], [0.44, 0.82], [0.56, 0.82], [0.5, 1.0]], [0, 1, 2, 3, 4, 6, 5, 7, 6, 8, 7, 8, 1, 8]],
	[[[0.18, 0.1], [0.3, 0.38], [0.62, 0.45], [0.86, 0.3], [0.9, 0.06], [0.24, 0.58], [0.05, 0.52], [0.3, 0.98], [0.42, 0.94], [0.98, 0.42]], [0, 1, 1, 2, 2, 3, 3, 4, 1, 5, 5, 6, 6, 1, 5, 7, 5, 8, 3, 9]],
	[[[0.0, 0.3], [0.16, 0.62], [0.34, 0.66], [0.46, 0.36], [0.62, 0.26], [0.76, 0.5], [0.86, 0.82], [1.0, 0.86], [0.96, 0.7]], [0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 6]],
]

var ring: ShaderMaterial
var _land: Island
var _whale := Whale.new()
var _ship := Airship.new()
var _islets: Array[Islet] = [Islet.lighthouse(), Islet.castle()]
var _belt: Array[ShaderMaterial] = []
var _curtain: ShaderMaterial
var _cards: MultiMeshInstance3D
var _flare := Color.BLACK
var _time := 0.0
var _size := 1.0


func _init(land: Island) -> void:
	_land = land
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * 4.3
	ring = Calm.shader(RING)
	_shine(sheet, ring, Vector3(0, 0.016, 0))
	_belt.assign([Calm.shader(CARD), Calm.shader(SPECK)])
	var card := QuadMesh.new()
	card.size = Vector2(0.1, 0.14) * 0.62
	_cards = _fly(card, _belt[0], CARDS, 3)
	var speck := QuadMesh.new()
	speck.size = Vector2.ONE * 0.034
	_fly(speck, _belt[1], DUST, 4)
	var wall := CylinderMesh.new()
	wall.top_radius = 2.28
	wall.bottom_radius = 2.28
	wall.height = 1.25
	wall.cap_top = false
	wall.cap_bottom = false
	wall.radial_segments = 64
	wall.rings = 1
	_curtain = Calm.shader(AURORA, {"noise": Realm.smoke()})
	_shine(wall, _curtain, Vector3(0, 1.72, 0))
	_shine(_constellations(), Calm.shader(LINES), Vector3.ZERO)
	for part: Node3D in [_whale, _ship]:
		add_child(part)
	for one in _islets:
		add_child(one)


## Something that only shines, and is left out of what shiny things reflect.
func _shine(mesh: Mesh, paint: Material, at: Vector3) -> void:
	var out := Look._shape(self, mesh, paint, at)
	out.layers = 2
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Quality.only(out, "scenery")


## Many of one thing in the ring. The shader moves them, each by its own four numbers.
func _fly(mesh: Mesh, paint: ShaderMaterial, many: int, number: int) -> MultiMeshInstance3D:
	var chance := RandomNumberGenerator.new()
	chance.seed = number
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_custom_data = true
	all.mesh = mesh
	all.instance_count = many
	for i in many:
		all.set_instance_transform(i, Transform3D.IDENTITY)
		all.set_instance_custom_data(i, Color((i + chance.randf() * 0.8) / many, chance.randf_range(-1, 1) * chance.randf_range(0.3, 1), chance.randfn(0, 0.5), chance.randf()))
	var out := MultiMeshInstance3D.new()
	out.multimesh = all
	out.material_override = paint
	out.custom_aabb = AABB(Vector3(-2.6, 0, -2.6), Vector3(5.2, 1.6, 5.2))
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.layers = 2
	add_child(out)
	return out


static func _constellations() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const FAR := 2.26
	var on_wall := func(figure: int, p: Array) -> Vector3:
		var a: float = TAU * (figure + 0.5) / FIGURES.size() + (p[0] - 0.5) * 0.44
		return Vector3(sin(a) * FAR, 1.42 + 0.12 * (figure % 2) + 0.62 * p[1], cos(a) * FAR)
	for i in FIGURES.size():
		var points: Array = FIGURES[i][0].map(func(p: Array) -> Vector3: return on_wall.call(i, p))
		for k in points.size():
			var side := Vector3(points[k].z, 0, -points[k].x).normalized()
			_sheet(tool, points[k], side * 0.035, Vector3.UP * 0.035, Color(1, fmod(k * 0.37 + i * 0.21, 1.0), 0))
		var lines: Array = FIGURES[i][1]
		for k in range(0, lines.size(), 2):
			var a: Vector3 = points[lines[k]]
			var b: Vector3 = points[lines[k + 1]]
			var way := (b - a).normalized()
			_sheet(tool, (a + b) / 2, (b - a) / 2 - way * 0.02, way.cross(Vector3(a.x, 0, a.z).normalized()) * 0.0035, Color(0, 0, 0))
	return tool.commit()


static func _sheet(tool: SurfaceTool, at: Vector3, x: Vector3, y: Vector3, color: Color) -> void:
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		tool.set_color(color)
		tool.set_uv(c * 0.5 + Vector2(0.5, 0.5))
		tool.add_vertex(at + x * c.x + y * c.y)


## The picture on the back of the cards that fly.
func show_back(picture: Texture2D) -> void:
	_belt[0].set_shader_parameter("back", picture)


## Whether cards fly in the ring. They do while nobody plays: in a game, only cards that count are to be seen.
func show_cards(on: bool) -> void:
	_cards.visible = on


## How far everything has come out from the middle, from 0 to 1. Opening uses it.
func spread(how_far: float) -> void:
	_size = how_far
	for paint in _belt:
		paint.set_shader_parameter("size", how_far)
	for one: Node3D in [_whale, _ship] + _islets:
		one.visible = how_far > 0.05
		one.scale = Vector3.ONE * maxf(how_far, 0.05) * (one.size if one is Islet else 1.0)


## Light in this colour runs around the ring and up the walls.
func stir(color: Color, power: float) -> void:
	_flare = color.srgb_to_linear() * power


## A place on the way of the whale and the airship, `a` from our side. They come close where nobody sits, keep away
## from those who sit far out, and pass low behind the player across from us, or they would leave the picture.
func way(a: float) -> Vector3:
	var corner := 0.0
	for i in range(-3, 4):
		corner += _land.wild(Vector2.from_angle(PI / 2 - a + i * 0.11)) / 7
	var along := pow(cos(a), 2)
	var far := 1.93 - 0.25 * corner + (0.17 * along if cos(a) < 0 else 0.1 * along)
	for place in _land.shape.seats.size():
		var chair := _land.shape.chair(place).origin
		far += maxf(chair.length() - 1.5, 0) * smoothstep(0.7, 0.15, absf(angle_difference(a, atan2(chair.x, chair.z))))
	# Not over the points of the cloth
	far = maxf(far, _land.rim(PI / 2 - a) + 0.28)
	return Vector3(sin(a) * far, 0.97 + 0.13 * corner - (0.27 if cos(a) < 0 else 0.37) * along, cos(a) * far)


func _process(delta: float) -> void:
	_time += delta * Calm.pace
	_flare = _flare.lerp(Color.BLACK, 1 - exp(-1.1 * delta))
	var a := -TAU * _time / ROUND + 2.6
	_send(_whale, a, 0.05 * sin(_time * 0.6))
	_send(_ship, a + PI, 0.025 * sin(_time * 0.9))
	for paint: ShaderMaterial in _belt + ([_curtain] as Array[ShaderMaterial]):
		paint.set_shader_parameter("flare", Vector3(_flare.r, _flare.g, _flare.b))
		paint.set_shader_parameter("whale", _whale.position)
		paint.set_shader_parameter("ship", _ship.position)


func _send(who: Node3D, a: float, up: float) -> void:
	var here := way(a) + Vector3(0, up, 0)
	var ahead := way(a - 0.06) + Vector3(0, up, 0)
	who.position = here * _size
	who.basis = Basis.looking_at(here - ahead, Vector3.UP).scaled(Vector3.ONE * maxf(_size, 0.05))
