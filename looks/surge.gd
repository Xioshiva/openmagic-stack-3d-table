class_name Surge
extends Node3D
## What a large spell does to the cloth: while it waits, a circle of signs turns below it, and when it happens, a wave runs
## out from there to the edge of the table. Each colour has its own: fire tears the cloth open, water runs in rings,
## darkness covers it, light falls in rays, and vines grow over it. Several colours share the circle.
##
## All of it lies on the cloth, below every card and every life total, and is over after a moment. TableStory says when.

## How fast the wave runs, in metres per second, and how long it needs to fade after it has passed.
const SPEED := 1.5
const FADES := 0.55
## How far it runs: a little further than the cloth reaches.
const REACH := 1.45
const ALL := REACH / SPEED + FADES
## The wave and the circle lie above the velvet, and below the shadows of cards.
const HIGH := Look.TABLE_HEIGHT + 0.0009
## How large the circle is, for the largest spell.
const WIDE := 0.66
const KINDS := {"R": 1, "U": 2, "B": 3, "W": 4, "G": 5}
const PAINTS := {"R": Color("ff6a1f"), "U": Color("3aa8ff"), "B": Color("a04be0"), "W": Color("ffe7a3"), "G": Color("6fdc4a"), "": Color("cfd6e6")}

var _shape: TableShape
var _circle: MeshInstance3D
var _wave: MeshInstance3D
var _turn: Tween
var _run: Tween
## How much of the circle is there now.
var _shown := 0.0


func _init(shape: TableShape) -> void:
	_shape = shape


## How long the wave needs to get so far.
static func arrives(far: float) -> float:
	return clampf(far, 0, REACH) / SPEED


## The circle opens below a spell that waits. `power` goes from 0 to 1. `calm` is for the views in which the cards are to be
## read, so it is fainter there.
func gather(at: Vector3, colors: Array, power: float, calm := false) -> void:
	if not _circle:
		_circle = _sheet(PlaneMesh.new(), CIRCLE)
	(_circle.mesh as PlaneMesh).size = Vector2.ONE * WIDE * lerpf(0.72, 1.0, power)
	_circle.position = Vector3(at.x, HIGH, at.z)
	_paint(_circle, colors)
	_put("bright", 0.5 if calm else 1.0)
	_put("broken", 0.0)
	_circle.show()
	_turn_to(1.0, 0.6)


## The spell is gone, and nothing came of it: the circle breaks into pieces.
func scatter() -> void:
	if not _circle or _shown <= 0:
		return
	_turn_to(0.0, 0.7)
	create_tween().tween_method(func(t: float) -> void: _put("broken", t), 0.0, 1.0, 0.7)


## The circle closes, because its spell left in another way.
func leave() -> void:
	if _circle and _shown > 0:
		_turn_to(0.0, 0.25)


## The spell happens: the wave runs out from here.
func burst(at: Vector3, colors: Array, power: float, calm := false) -> void:
	leave()
	if not _wave:
		_wave = _sheet(_shape.sheet(0.0), WAVE)
		_wave.material_override.set_shader_parameter("speed", SPEED)
		_wave.material_override.set_shader_parameter("all", ALL)
		_wave.material_override.set_shader_parameter("fades", FADES)
	var paint := _paint(_wave, colors)
	paint.set_shader_parameter("middle", Vector2(at.x, at.z))
	paint.set_shader_parameter("bright", (0.55 if calm else 1.0) * lerpf(0.75, 1.0, power))
	_wave.show()
	if _run:
		_run.kill()
	_run = create_tween()
	_run.tween_method(func(t: float) -> void: paint.set_shader_parameter("t", t), 0.0, ALL, ALL)
	_run.tween_callback(_wave.hide)


## Nothing of it stays, for instance because somebody looks from elsewhere now.
func stop() -> void:
	for one in [_turn, _run]:
		if one:
			one.kill()
	_shown = 0.0
	for one in [_circle, _wave]:
		if one:
			one.hide()


func _turn_to(goal: float, seconds: float) -> void:
	if _turn:
		_turn.kill()
	_turn = create_tween()
	_turn.tween_method(func(t: float) -> void:
		_shown = t
		_put("t", t), _shown, goal, seconds)
	if goal == 0:
		_turn.tween_callback(_circle.hide)


func _put(what: String, value: Variant) -> void:
	(_circle.material_override as ShaderMaterial).set_shader_parameter(what, value)


func _paint(on: MeshInstance3D, colors: Array) -> ShaderMaterial:
	var paint: ShaderMaterial = on.material_override
	var kinds := PackedInt32Array()
	var tints := PackedColorArray()
	for one: String in colors if colors else [""]:
		kinds.append(KINDS.get(one, 0))
		tints.append(PAINTS.get(one, PAINTS[""]))
	paint.set_shader_parameter("many", kinds.size())
	kinds.resize(5)
	tints.resize(5)
	paint.set_shader_parameter("kinds", kinds)
	paint.set_shader_parameter("tints", tints)
	return paint


func _sheet(mesh: Mesh, code: String) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.material_override = Look._shader(code, {"noise": Realm.smoke(), "cracks": Island.cracks()})
	(out.material_override as ShaderMaterial).render_priority = -2
	out.sorting_offset = 20
	out.position.y = HIGH
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.layers = 2
	add_child(out)
	return out


## Which of the colours has this place: they wind around the middle.
const SHARED := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D cracks : filter_linear_mipmap, repeat_enable;
uniform int kinds[5];
uniform vec4 tints[5] : source_color;
uniform int many = 1;
uniform float bright = 1.0;
uniform float t = 0.0;
varying vec2 at;
float chance(float n) { return fract(sin(n * 78.233 + 3.7) * 43758.5453); }
int mine(vec2 p, float far, float wind, out float border) {
	border = 1.0;
	if (many < 2) return 0;
	float parts = float(many < 3 ? many * 2 : many);
	float turn = (atan(p.y, p.x) / 6.2831853 + 0.5 + far * wind) * parts;
	float in_part = fract(turn);
	border = smoothstep(0.0, 0.08, in_part) * smoothstep(1.0, 0.92, in_part);
	return int(mod(floor(turn), float(many)));
}
"

const WAVE := SHARED + "
uniform vec2 middle;
uniform float speed;
uniform float all;
uniform float fades;
void vertex() { at = VERTEX.xz; }

// What each colour looks like at this place: its light, and how much it covers. `gone` is how long the front has been gone,
// in metres.
vec4 fire(vec2 p, float gone) {
	float line = 1.0 - smoothstep(0.0, 0.16, texture(cracks, at * 1.7).r);
	float fine = 1.0 - smoothstep(0.0, 0.10, texture(cracks, at * 4.3 + 0.4).r);
	float heat = exp(-gone * 3.2);
	float flame = texture(noise, vec2(atan(p.y, p.x) * 0.9, length(p) * 2.2 - TIME * 1.1)).r;
	float front = exp(-gone * 13.0) * smoothstep(0.25, 0.75, flame + 0.25);
	float glow = max(line, fine * 0.55) * heat;
	vec3 color = mix(vec3(0.95, 0.10, 0.01), vec3(1.9, 0.85, 0.16), clamp(glow * 1.1 + front * 0.6, 0.0, 1.0));
	float black = 0.55 * heat;
	float covers = max(max(glow, front * 0.9), black);
	return vec4(mix(vec3(0.05, 0.012, 0.008), color, clamp(glow + front, 0.0, 1.0)), covers);
}
vec4 water(vec2 p, float gone) {
	float wobble = (texture(noise, at * 2.1 + TIME * 0.05).r - 0.5) * 0.05;
	float ring = 0.5 + 0.5 * sin((gone + wobble) * 95.0);
	float calm = exp(-gone * 2.9);
	float net = 1.0 - smoothstep(0.02, 0.30, texture(cracks, at * 2.6 + vec2(wobble * 3.0, TIME * 0.07)).r);
	float foam = exp(-pow((gone - 0.018) / 0.016, 2.0)) * (0.6 + 0.4 * texture(noise, at * 14.0).r);
	vec3 color = mix(vec3(0.01, 0.11, 0.34), vec3(0.10, 0.55, 1.10), pow(ring, 3.0) * 0.8);
	color = mix(color, vec3(0.75, 1.35, 1.60), clamp(net * 0.7 * ring + foam, 0.0, 1.0));
	return vec4(color, max(calm * mix(0.52, 0.80, max(pow(ring, 3.0), net)), foam));
}
vec4 shadow(vec2 p, float gone) {
	float a = texture(noise, at * 1.9 + vec2(TIME * 0.09, -TIME * 0.05)).r;
	float b = texture(noise, at * 5.2 - vec2(TIME * 0.12, 0.0)).r;
	float cloud = a * 0.65 + b * 0.35;
	float deep = exp(-gone * 2.3);
	float vein = pow(1.0 - abs(2.0 * cloud - 1.0), 12.0);
	float rim = exp(-pow((gone - 0.02) / 0.028, 2.0));
	vec3 color = mix(vec3(0.012, 0.004, 0.022), vec3(0.50, 0.12, 0.95), clamp(vein * deep * 0.9 + rim, 0.0, 1.0));
	return vec4(color, max(smoothstep(0.02, 0.55, deep * (0.55 + cloud * 0.9)) * 0.93, rim * 0.9));
}
vec4 rays(vec2 p, float gone) {
	float turn = atan(p.y, p.x);
	float far = length(p);
	float beams = pow(0.5 + 0.5 * cos(turn * 16.0 + sin(turn * 3.0)), 5.0) + 0.55 * pow(0.5 + 0.5 * cos(turn * 40.0 + 1.0), 9.0);
	float thin = exp(-pow((fract(far * 5.5) - 0.5) / 0.045, 2.0));
	float petals = exp(-pow((fract(far * 5.5 - 0.17 * abs(cos(turn * 12.0))) - 0.12) / 0.05, 2.0));
	float soft = exp(-gone * 3.0);
	float front = exp(-pow((gone - 0.012) / 0.014, 2.0));
	float drawn = clamp(thin * 0.75 + petals * 0.7, 0.0, 1.0);
	vec3 color = mix(vec3(1.0, 0.66, 0.26), vec3(1.9, 1.65, 1.15), clamp(drawn + front, 0.0, 1.0));
	return vec4(color, clamp(max(soft * max(beams * 0.5, drawn * 0.9), front), 0.0, 1.0));
}
vec4 vines(vec2 p, float gone) {
	float far = length(p);
	float turn = atan(p.y, p.x);
	// Each arm splits in two further out, so that they are never far apart.
	float arms = far < 0.34 ? 8.0 : far < 0.76 ? 16.0 : 32.0;
	float cell = turn / 6.2831853 * arms;
	float n = floor(cell);
	float wide = far * 6.2831853 / arms;
	float wind = 0.24 * sin(far * 19.0 + chance(n) * 6.28) + 0.06 * sin(far * 47.0 + n);
	float off = (fract(cell) - 0.5 - wind) * wide;
	float stem = smoothstep(0.0085, 0.0055, abs(off));
	// A leaf every few centimetres, to one side and then to the other
	float along = far / 0.062 + chance(n + 7.0);
	float side = mod(floor(along), 2.0) * 2.0 - 1.0;
	float grown = smoothstep(0.0, 0.16, gone);
	vec2 q = vec2((fract(along) - 0.5) * 0.062 - 0.004, off * side - 0.021 * grown);
	q = mat2(vec2(0.82, 0.57), vec2(-0.57, 0.82)) * q;
	// Pointed at its end
	q.y *= 1.0 + 0.9 * smoothstep(-0.01, 0.028, q.x);
	float leaf = length(q / (vec2(0.0270, 0.0125) * max(grown, 0.01)));
	float blade = smoothstep(1.06, 0.94, leaf);
	float vein = smoothstep(0.0020, 0.0006, abs(q.y)) * blade;
	float stays = exp(-max(gone - 0.35, 0.0) * 3.4);
	float front = exp(-pow((gone - 0.02) / 0.022, 2.0));
	vec3 color = mix(vec3(0.10, 0.30, 0.04), vec3(0.34, 0.86, 0.13) * (0.65 + 0.35 * chance(n + floor(along))), blade);
	color = mix(color, vec3(0.90, 1.30, 0.38), clamp(vein * 0.6 + front * 0.8, 0.0, 1.0));
	float covers = max(stem, blade) * stays;
	float ground = 0.62 * exp(-gone * 2.2);
	return vec4(mix(vec3(0.012, 0.045, 0.010), color, clamp(covers + front * 0.6, 0.0, 1.0)), clamp(max(max(covers, ground), front * 0.7), 0.0, 1.0));
}
vec4 lines(vec2 p, float gone) {
	const vec2 STEP = vec2(1.0, 1.7320508);
	vec2 q = at / 0.085;
	vec2 a = mod(q, STEP) - STEP * 0.5;
	vec2 b = mod(q - STEP * 0.5, STEP) - STEP * 0.5;
	vec2 c = dot(a, a) < dot(b, b) ? a : b;
	float edge = 0.5 - max(abs(c.x) * 0.5 + abs(c.y) * 0.8660254, abs(c.x));
	vec2 id = q - c;
	float n = chance(id.x * 3.1 + id.y * 7.7);
	float drawn = smoothstep(0.05, 0.02, edge) + 0.6 * smoothstep(0.02, 0.0, abs(edge - 0.16)) * step(0.5, n);
	float soft = exp(-gone * 3.2);
	float front = exp(-pow((gone - 0.012) / 0.014, 2.0));
	float plate = 0.3 * soft * n;
	vec3 color = mix(vec3(0.32, 0.38, 0.50), vec3(1.25, 1.40, 1.65), clamp(drawn * soft + front, 0.0, 1.0));
	return vec4(color, clamp(max(max(drawn * soft, front), plate), 0.0, 1.0));
}
void fragment() {
	vec2 p = at - middle;
	float far = length(p);
	float border;
	int kind = kinds[mine(p, far, 0.35, border)];
	// The front of what is alive is not quite round.
	vec2 way = p / max(far, 0.001);
	float rough = kind == 0 || kind == 4 ? 0.0 : (texture(noise, way * 0.35 + 0.5).r - 0.5) * 0.16 * smoothstep(0.05, 0.5, far);
	float gone = t * speed - far - rough;
	if (gone < -0.03) discard;
	float since = max(gone, 0.0);
	vec4 out_ = kind == 1 ? fire(p, since) : kind == 2 ? water(p, since) : kind == 3 ? shadow(p, since) : kind == 4 ? rays(p, since) : kind == 5 ? vines(p, since) : lines(p, since);
	ALBEDO = out_.rgb;
	float ends = smoothstep(all, all - fades, t);
	ALPHA = clamp(out_.a, 0.0, 1.0) * smoothstep(-0.012, 0.0, gone) * border * ends * bright * smoothstep(0.0, 0.10, far);
}"

## Two rings with signs between them, and a star inside that turns the other way.
const CIRCLE := SHARED + "
uniform float broken = 0.0;
void vertex() { at = (UV - 0.5) * 2.0; }
float bar(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
float ring(float far, float wide, float soft) { return smoothstep(wide + soft, wide - soft, abs(far)); }
vec2 turned(vec2 p, float a) { return vec2(cos(a) * p.x - sin(a) * p.y, sin(a) * p.x + cos(a) * p.y); }
void fragment() {
	vec2 p = at;
	float whole = length(p);
	// Broken, its pieces drift apart and turn.
	if (broken > 0.0) {
		float piece = floor((atan(p.y, p.x) / 6.2831853 + 0.5) * 9.0);
		float way = (piece + 0.5) / 9.0 * 6.2831853 - 3.14159265;
		p -= vec2(cos(way), sin(way)) * broken * (0.10 + 0.12 * chance(piece));
		p = turned(p, broken * (chance(piece + 3.0) - 0.5) * 0.5);
	}
	float far = length(p);
	float soft = max(fwidth(whole), 0.002);
	float border;
	vec3 color = tints[mine(p, far, 0.12, border)].rgb;
	float size = 0.86 * (0.75 + 0.25 * t);
	float drawn = ring(far - size, 0.010, soft) + ring(far - size * 0.80, 0.006, soft) + 0.7 * ring(far - size * 0.42, 0.005, soft);
	// Signs, made of two or three strokes like those around the table
	vec2 q = turned(p, TIME * 0.22);
	float cells = 18.0;
	float cell = (atan(q.y, q.x) / 6.2831853 + 0.5) * cells;
	float n = floor(cell);
	vec2 s = vec2((fract(cell) - 0.5) * 6.2831853 / cells * far, far - size * 0.90);
	float h = size * 0.058;
	float strokes = bar(s, vec2(0.0, -h), vec2(0.0, h));
	for (int i = 0; i < 2; i++) {
		float from = (floor(chance(n * 3.1 + float(i) * 17.0) * 3.0) - 1.0) * h;
		float to = (floor(chance(n * 3.1 + float(i) * 17.0 + 1.0) * 3.0) - 1.0) * h;
		float way = chance(n + float(i) * 5.0) < 0.5 ? -1.0 : 1.0;
		strokes = min(strokes, bar(s, vec2(0.0, from), vec2(way * 0.036, to)));
	}
	drawn += smoothstep(0.007 + soft, 0.007 - soft, strokes) * step(whole, 2.0);
	// A star of two triangles for one colour, and of squares for more
	float corners = many > 1 ? 4.0 : 3.0;
	vec2 r = turned(p, -TIME * 0.16);
	for (int i = 0; i < 2; i++) {
		float a = atan(r.y, r.x) + float(i) * 3.14159265 / corners;
		float part = 6.2831853 / corners;
		float side = cos(floor(0.5 + a / part) * part - a) * length(r);
		drawn += 0.8 * ring(side - size * 0.80 * cos(3.14159265 / corners), 0.005, soft) * smoothstep(size * 0.81, size * 0.79, far);
	}
	drawn = clamp(drawn, 0.0, 1.0);
	float breath = 0.82 + 0.18 * sin(TIME * 3.0);
	float haze = exp(-pow((far - size * 0.86) / 0.13, 2.0)) * 0.32 + 0.12 * smoothstep(size, 0.0, far);
	// It draws itself, once around.
	float there = smoothstep(0.0, 0.06, t * 1.06 - fract(atan(p.y, p.x) / 6.2831853 + 0.75));
	ALBEDO = mix(color * 0.6, color * 1.35 + 0.25, drawn) * breath;
	ALPHA = clamp(max(drawn, haze * 1.4), 0.0, 1.0) * there * smoothstep(0.0, 0.3, t) * mix(1.0, border, 0.6) * bright * smoothstep(1.0, 0.97, whole) * (1.0 - broken);
}"
