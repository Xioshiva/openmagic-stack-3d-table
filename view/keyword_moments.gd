class_name KeywordMoments
extends Node3D
## What happens when a keyword matters: wings open and feathers fly, poison runs over a card, life streams to whoever
## gains it, and the ground tears open below a creature that tramples on. TableStory says when, from the engine's events.
## Each of these is one mesh that the graphics card moves; a script only counts its time.

## How many there may be at once. More would be too much to look at.
const MOST := 8
## How long the poison needs to cover a card, and life to arrive.
const POISONED := 0.5
const ARRIVES := 0.75
## How long the ground needs to tear as far as a player.
const TEARS := 0.3

const NOISE := "
float chance(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(chance(i), chance(i + vec2(1.0, 0.0)), f.x), mix(chance(i + vec2(0.0, 1.0)), chance(i + vec2(1.0, 1.0)), f.x), f.y);
}
"

## Runs over the card from where it was hit, in veins.
const POISON := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
instance uniform float t = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
" + NOISE + "
float smoke(vec2 p) { return cloud(p) * 0.6 + cloud(p * 2.1 + 3.7) * 0.28 + cloud(p * 4.3 + 9.2) * 0.12; }
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, 1.4);
	float n = smoke(p * 6.0 + seed);
	float edge = t * 1.45 - length(p - vec2(0.12, -0.16)) - n * 0.55;
	float covered = smoothstep(0.0, 0.03, edge);
	float rim = exp(-pow((edge - 0.01) / 0.035, 2.0)) * (1.0 - 0.7 * smoothstep(0.8, 1.0, t));
	float vein = pow(1.0 - abs(2.0 * smoke(p * 8.5 - seed) - 1.0), 9.0);
	float pulse = 0.7 + 0.3 * sin(TIME * 9.0 - length(p) * 14.0);
	vec3 color = mix(vec3(0.03, 0.055, 0.025), vec3(0.34, 0.95, 0.10) * 1.5 * pulse, vein);
	color = mix(color, vec3(0.75, 1.6, 0.30), clamp(rim, 0.0, 1.0));
	vec2 beyond = abs(p) - vec2(0.5, 0.7) + 0.05;
	float inside = smoothstep(0.012, -0.012, length(max(beyond, 0.0)) - 0.05);
	ALBEDO = color;
	ALPHA = clamp(covered * mix(0.66, 0.96, vein) + rim, 0.0, 1.0) * inside * fade;
}"

## Drops that leave one place after the other and come together at another one. They are red at first, and gold when
## they arrive.
const LIFE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled, blend_add, skip_vertex_transform;
instance uniform vec3 from;
instance uniform vec3 over;
instance uniform vec3 to;
instance uniform float t = 0.0;
instance uniform float many = 1.0;
varying float s;
float chance(float n) { return fract(sin(n * 91.17) * 43758.5453); }
vec3 way(float x, float n) {
	vec3 a = mix(from, over, x);
	vec3 b = mix(over, to, x);
	float turn = n * 2.39996 + x * 7.0;
	float wide = 0.045 * sin(min(x, 1.0) * 3.14159) * (0.3 + 0.7 * chance(n + 4.0));
	return mix(a, b, x) + vec3(cos(turn), 0.5 * sin(turn * 1.3), sin(turn)) * wide;
}
void vertex() {
	float n = UV2.x;
	// Each needs over half of the time, and the last ones leave when the first ones arrive.
	s = clamp((t - 0.42 * n / 32.0) / 0.58, 0.0, 1.0);
	float x = s * s * (2.4 - 1.4 * s);
	vec3 here = (VIEW_MATRIX * vec4(way(x, n), 1.0)).xyz;
	vec3 there = (VIEW_MATRIX * vec4(way(x + 0.03, n), 1.0)).xyz;
	vec2 along = normalize(there.xy - here.xy + vec2(0.00001, 0.0));
	vec2 across = vec2(-along.y, along.x);
	float size = (0.015 + 0.011 * chance(n)) * smoothstep(0.0, 0.12, s) * smoothstep(1.0, 0.94, s);
	// It swells before it leaves.
	size *= 1.0 + 0.7 * exp(-pow((s - 0.13) / 0.07, 2.0));
	size *= step(n, many - 0.5);
	float tall = 1.0 + 2.6 * sin(s * 3.14159);
	vec2 corner = UV * 2.0 - 1.0;
	VERTEX = here + vec3((across * corner.x + along * corner.y * tall) * size, 0.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// A drop with its head where it goes
	float wide = mix(0.12, 0.75, smoothstep(-1.0, 0.7, p.y));
	float light = clamp(1.0 - abs(p.x) / wide, 0.0, 1.0) * smoothstep(-1.0, 0.4, p.y) * smoothstep(1.0, 0.72, p.y);
	vec3 color = mix(vec3(1.0, 0.07, 0.12), vec3(1.0, 0.62, 0.22), smoothstep(0.7, 1.0, s));
	// Bright inside and dark at the edge, so that it is seen over white cards as well as over the dark cloth.
	vec3 inside = mix(color * 1.9, vec3(2.2, 1.5, 1.2), pow(light, 3.0) * 0.55);
	ALBEDO = mix(vec3(0.16, 0.0, 0.02), inside, smoothstep(0.16, 0.42, light));
	ALPHA = smoothstep(0.03, 0.22, light);
}"
const DROPS := 32

## A crack that runs over the cloth, with smaller ones beside it, and heat deep inside.
const CRACK := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
instance uniform vec2 size = vec2(1.0, 0.16);
instance uniform float t = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
" + NOISE + "
float bend(float x) { return (cloud(vec2(x * 24.0, seed)) - 0.5) * 0.055 + (cloud(vec2(x * 90.0, seed + 5.0)) - 0.5) * 0.016; }
void fragment() {
	float x = UV.x * size.x;
	float y = (UV.y - 0.5) * size.y;
	float gone = t * size.x - x;
	float off = abs(y - bend(x));
	float wide = 0.014 * smoothstep(0.0, 0.05, x) * smoothstep(0.0, 0.07, gone) * (0.65 + 0.35 * cloud(vec2(x * 60.0, 3.0)));
	float deep = off / max(wide, 0.0001);
	// Side cracks, that leave it to the left and to the right
	for (int i = 0; i < 3; i++) {
		float cell = floor(x / 0.05) - float(i) + 1.0;
		float begin = (cell + 0.2 + 0.6 * chance(vec2(cell, seed))) * 0.05;
		float side = chance(vec2(cell, seed + 2.0)) < 0.5 ? -1.0 : 1.0;
		float along = (y - bend(begin)) * side;
		float reach = (0.022 + 0.035 * chance(vec2(cell, seed + 8.0))) * smoothstep(0.02, 0.12, t * size.x - begin);
		float left = clamp(1.0 - along / max(reach, 0.0001), 0.0, 1.0) * step(0.0, along) * step(0.0, begin);
		float line = abs(x - begin - along * 0.75 - (cloud(vec2(along * 120.0, cell)) - 0.5) * 0.012);
		deep = min(deep, left > 0.02 ? line / (0.0048 * left) : 9.0);
	}
	float heat = exp(-max(gone, 0.0) * 1.6) * (0.75 + 0.25 * sin(TIME * 11.0 + x * 40.0));
	float core = smoothstep(0.75, 0.1, deep);
	float glow = exp(-deep * 0.55) * 0.55 * step(0.0, gone);
	vec3 color = mix(vec3(0.03, 0.012, 0.01), vec3(2.2, 0.85, 0.20), core * (0.35 + 0.65 * heat) * fade);
	float black = smoothstep(1.35, 0.95, deep);
	ALBEDO = mix(vec3(1.5, 0.45, 0.10), color, black);
	ALPHA = max(black, glow * heat) * smoothstep(0.0, 0.35, fade) * step(0.0, gone);
}"

static var _paints := {}
static var _drops: ArrayMesh
static var _sheet: PlaneMesh
static var _feather: ImageTexture

## Has the sparks, and knows whether anything of this is wanted.
var effects: Effects


func _init(with_effects: Effects) -> void:
	effects = with_effects


func may() -> bool:
	return effects.strong and get_child_count() < MOST


## It takes off to attack: the wings open, and feathers sail down.
func take_wing(card: Card3D, wait := 0.0) -> void:
	if not effects.strong or not card.signs:
		return
	card.signs.open_wings(wait)
	_later(card, wait, func() -> void:
		card.bump(0.07)
		effects.feathers(card.global_position, _feather_picture()))


## Poison covers this card after `wait`, and stays on it wherever it goes.
func poison(card: Card3D, wait := 0.0) -> void:
	if not may():
		return
	var out := _mesh("poison", POISON, _card_sheet(), card)
	out.position = Vector3(0, Card3D.THICKNESS + 0.0012, 0)
	out.scale = Vector3(Card3D.WIDTH, 1, Card3D.HEIGHT)
	var move := out.create_tween()
	move.tween_method(_put(out, "t"), 0.0, 1.0, POISONED).set_delay(wait).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	move.tween_method(_put(out, "fade"), 1.0, 0.0, 0.5).set_delay(0.45)
	move.tween_callback(out.queue_free)
	_later(card, wait, func() -> void: effects.fumes(card.global_position))


## Life leaves `from` after `wait` and reaches `to` so many seconds later: ARRIVES.
func give_life(from: Vector3, to: Vector3, amount: int, wait := 0.0) -> void:
	if not may():
		return
	var out := _mesh("life", LIFE, _drop_sheets(), self)
	var far := from.distance_to(to)
	out.set_instance_shader_parameter("from", from)
	out.set_instance_shader_parameter("over", from.lerp(to, 0.5) + Vector3(0, 0.08 + far * 0.22, 0))
	out.set_instance_shader_parameter("to", to)
	out.set_instance_shader_parameter("many", float(clampi(8 + amount * 4, 12, DROPS)))
	out.custom_aabb = AABB(from, Vector3.ZERO).expand(to).expand(from.lerp(to, 0.5) + Vector3(0, 0.08 + far * 0.22, 0)).grow(0.1)
	var move := out.create_tween()
	# The last drops come a little later.
	move.tween_method(_put(out, "t"), 0.0, 1.0, ARRIVES + 0.3).set_delay(wait)
	move.tween_callback(out.queue_free)


## The ground tears open from one place to another, and what lies beside it jumps. It is there `seconds` after `wait`.
func tear(from: Vector3, to: Vector3, wait: float, cards: Array, seconds := TEARS) -> void:
	if not may():
		return
	var along := Vector3(to.x - from.x, 0, to.z - from.z)
	var far := along.length()
	if far < 0.05:
		return
	var out := _mesh("crack", CRACK, _card_sheet(), self)
	# Below the cards
	out.position = Vector3(from.x, Look.TABLE_HEIGHT + 0.0011, from.z) + along / 2
	out.basis = Basis(Vector3.UP, atan2(-along.z, along.x)).scaled_local(Vector3(far, 1, 0.2))
	out.set_instance_shader_parameter("size", Vector2(far, 0.2))
	var move := out.create_tween()
	move.tween_method(_put(out, "t"), 0.0, 1.0, seconds).set_delay(wait)
	move.tween_method(_put(out, "fade"), 1.0, 0.0, 1.1).set_delay(0.35)
	move.tween_callback(out.queue_free)
	for i in 2:
		var at := out.position + along * (i * 0.5 - 0.3)
		_later(self, wait + seconds * (0.2 + i * 0.5), func() -> void: effects.rubble(at))
	for card: Card3D in cards:
		if not card.lies():
			continue
		var there := Vector3(card.goal.origin.x - from.x, 0, card.goal.origin.z - from.z)
		var part := clampf(there.dot(along) / (far * far), 0, 1)
		var beside := there.distance_to(along * part)
		if beside < 0.16:
			_later(card, wait + seconds * part, card.bump.bind(0.03 * (1 - beside / 0.2)))


## Does it so many seconds later, if this node is still there.
func _later(node: Node, seconds: float, what: Callable) -> void:
	node.create_tween().tween_callback(what).set_delay(maxf(seconds, 0.001))


static func _put(mesh: MeshInstance3D, what: String) -> Callable:
	return func(much: float) -> void: mesh.set_instance_shader_parameter(what, much)


func _mesh(name_: String, code: String, sheet: Mesh, on: Node3D) -> MeshInstance3D:
	if not _paints.has(name_):
		var paint := ShaderMaterial.new()
		paint.shader = Shader.new()
		paint.shader.code = code
		paint.render_priority = 2
		_paints[name_] = paint
	var out := MeshInstance3D.new()
	out.mesh = sheet
	out.material_override = _paints[name_]
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.layers = 2
	if code != LIFE:
		out.set_instance_shader_parameter("seed", randf() * 40)
	on.add_child(out)
	return out


static func _card_sheet() -> PlaneMesh:
	if not _sheet:
		_sheet = PlaneMesh.new()
		_sheet.size = Vector2.ONE
	return _sheet


static func _drop_sheets() -> ArrayMesh:
	if not _drops:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in DROPS:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				tool.set_uv(corner)
				tool.set_uv2(Vector2(i, 0))
				tool.add_vertex(Vector3(corner.x, corner.y, 0) * 0.01)
		_drops = tool.commit()
	return _drops


## A white feather with a bent quill.
static func _feather_picture() -> ImageTexture:
	if not _feather:
		const SIZE := Vector2i(32, 64)
		var image := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
		for y in SIZE.y:
			for x in SIZE.x:
				var t := (y + 0.5) / SIZE.y
				var off := (x + 0.5) / SIZE.x - 0.5 - 0.12 * sin(t * PI)
				var wide := 0.3 * pow(sin(clampf(t * 1.12, 0, 1) * PI), 0.6) if t < 0.89 else 0.0
				var barbs := 0.82 + 0.18 * sin((t * 34 - absf(off) * 26))
				var vane := smoothstep(wide, wide - 0.07, absf(off)) if wide > 0 else 0.0
				var quill := smoothstep(0.045, 0.015, absf(off)) * smoothstep(1.0, 0.95, t)
				image.set_pixel(x, y, Color(barbs, barbs, barbs).lerp(Color.WHITE, quill) * Color(1, 1, 1, maxf(vane * 0.9, quill)))
		image.generate_mipmaps()
		_feather = ImageTexture.create_from_image(image)
	return _feather
