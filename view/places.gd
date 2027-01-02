class_name Places
extends Node3D
## Shows on the cloth where everybody's cards belong: velvet in the player's colour with a gilded rim, and a
## tray with a sign for each pile. Whoever's turn it is, their velvet glows and its rim shines.

const SIGNS := {"library": 1.0, "graveyard": 2.0, "exile": 3.0, "command": 4.0}
## Shapes that both kinds of places are made of. `sign_of` says which pile it is.
const DRAWN := "
float box(vec2 p, vec2 half_size, float round) {
	vec2 beyond = abs(p) - half_size + round;
	return length(max(beyond, 0.0)) + min(max(beyond.x, beyond.y), 0.0) - round;
}
float bar(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
// How far a point is from the lines of a sign. The sign reaches from -1 to 1.
float drawn(vec2 p) {
	vec2 q = vec2(abs(p.x), p.y);
	if (sign_of < 1.5) {
		// Three cards on top of each other
		float far = abs(box(p - vec2(-0.18, 0.22), vec2(0.5, 0.68), 0.12));
		float first = box(p - vec2(-0.18, 0.22), vec2(0.5, 0.68), 0.12);
		float second = box(p - vec2(0.04, 0.0), vec2(0.5, 0.68), 0.12);
		if (first > 0.0) far = min(far, abs(second));
		if (min(first, second) > 0.0) far = min(far, abs(box(p - vec2(0.26, -0.22), vec2(0.5, 0.68), 0.12)));
		return far;
	}
	if (sign_of < 2.5) {
		// An hourglass that has run out
		float far = min(bar(q, vec2(0.0, 0.9), vec2(0.62, 0.9)), bar(q, vec2(0.0, -0.9), vec2(0.62, -0.9)));
		far = min(far, min(bar(q, vec2(0.48, 0.9), vec2(0.06, 0.0)), bar(q, vec2(0.48, -0.9), vec2(0.06, 0.0))));
		return min(far, max(max(max(0.45 - p.y, p.y - 0.9), q.x - 0.06 - p.y * 0.467), 0.0));
	}
	if (sign_of < 3.5) {
		// A star that leaves through an open ring
		float turn = atan(p.y, p.x);
		float ring = abs(length(p) - 0.78);
		vec2 to = p - vec2(0.42, -0.42);
		if (turn < -0.35 && turn > -1.22) ring = min(length(p - 0.78 * vec2(cos(0.35), -sin(0.35))), length(p - 0.78 * vec2(cos(1.22), -sin(1.22))));
		float star = abs(to.x) + abs(to.y) + 1.6 * sqrt(abs(to.x * to.y)) - 0.36;
		return min(ring, max(star, 0.0));
	}
	// A crown
	float far = bar(q, vec2(0.0, 0.62), vec2(0.72, 0.62));
	far = min(far, bar(q, vec2(0.72, 0.62), vec2(0.86, -0.4)));
	far = min(far, bar(q, vec2(0.86, -0.4), vec2(0.42, 0.12)));
	far = min(far, bar(q, vec2(0.42, 0.12), vec2(0.0, -0.66)));
	return min(far, max(length(q - vec2(0.0, 0.36)) - 0.08, 0.0));
}
"
const CODE := "
shader_type spatial;
render_mode depth_draw_never;
" + Cloth.PATTERN + "
uniform vec3 gold : source_color = vec3(0.85, 0.62, 0.3);
instance uniform vec2 size = vec2(0.1, 0.1);
instance uniform vec4 color : source_color = vec4(1.0);
instance uniform float lit = 0.0;
// 0: a field, otherwise which pile
instance uniform float sign_of = 0.0;
varying vec2 at;
varying vec2 place;
void vertex() {
	at = VERTEX.xz;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
" + DRAWN + "
// How high the rim is at this distance from the edge: a round band, a groove and a thin line.
float rim(float far, float wide) {
	float band = clamp(1.0 - pow((far + wide * 0.5) / (wide * 0.5), 2.0), 0.0, 1.0);
	float thin = clamp(1.0 - pow((far + wide * 1.62) / (wide * 0.16), 2.0), 0.0, 1.0);
	return sqrt(band) * wide * 0.36 + sqrt(thin) * wide * 0.12;
}
void fragment() {
	bool field = sign_of < 0.5;
	float round = field ? 0.024 : 0.008;
	float wide = field ? 0.0066 : 0.0042;
	vec2 half_size = size * 0.5;
	float far = box(at, half_size, round);
	// Which way is out
	vec2 beyond = abs(at) - half_size + round;
	vec2 out_ = max(beyond.x, beyond.y) > 0.0 ? normalize(max(beyond, 0.0) + 0.00001) : (beyond.x > beyond.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
	out_ *= sign(at);
	float soft = max(length(fwidth(at)) * 0.6, 0.00005);
	float inside = inked(far, soft);
	float metal = max(inked(abs(far + wide * 0.5) - wide * 0.5, soft), inked(abs(far + wide * 1.62) - wide * 0.16, soft)) * inside;
	const float STEP = 0.00025;
	float slope = (rim(far + STEP, wide) - rim(far - STEP, wide)) / (2.0 * STEP);
	vec2 lean = -out_ * clamp(slope, -2.2, 2.2);
	if (field) {
		// A stud in the shape of a diamond at each corner
		vec2 to = at - sign(at) * (half_size - 0.0135);
		float diamond = abs(to.x) + abs(to.y) - 0.0125;
		float stud = inked(diamond, soft);
		float bed = smoothstep(0.004, 0.0, diamond);
		lean = mix(lean, sign(to) * 0.62, stud);
		metal = max(metal * (1.0 - bed), stud);
	}
	// Velvet, deeper than the cloth around it, so its rim throws a shadow on it
	float pattern = woven(place, soft);
	float shine = dot(color.rgb, vec3(0.3, 0.55, 0.15));
	vec3 velvet = mix(vec3(shine), color.rgb, 1.05) * (field ? 0.066 : 0.04);
	velvet = max(velvet, vec3(0.0)) * mix(0.86, 1.36, pattern * (field ? 1.0 : 0.0));
	float high = 0.65 - 0.35 * out_.y;
	velvet *= 1.0 - high * exp((far + wide) / (field ? 0.012 : 0.007));
	float mark = 0.0;
	if (!field) {
		float wide_sign = size.x * 0.27;
		mark = inked(drawn(at / wide_sign) * wide_sign - 0.0014, soft) * 0.85;
	}
	float breath = 0.8 + 0.2 * sin(TIME * 2.0);
	float aura = exp((far + wide) / 0.034) * step(far, -wide) * lit * breath;
	float gilded = max(metal, mark);
	vec3 up = normalize(vec3(lean.x, 1.0, lean.y));
	vec3 fibre = fibre_normal(place) * 2.0 - 1.0;
	up = normalize(mix(vec3(fibre.x * 0.55, 1.0, fibre.y * 0.55), up, metal));
	NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * up, 0.0)).xyz);
	ALBEDO = mix(velvet, mix(gold, color.rgb, 0.16) * mix(1.0, 0.8, mark), gilded);
	// The whole velvet glows, and more where its pattern is, so that one look over the table is enough.
	float glow = (1.0 - gilded) * lit * mix(0.28, 0.44, pattern);
	EMISSION = color.rgb * (metal * lit * 0.9 * breath + aura * 0.32 + glow);
	METALLIC = gilded * 0.9;
	ROUGHNESS = mix(mix(1.0, 0.72, pattern), 0.3, gilded);
	SPECULAR = mix(mix(0.08, 0.24, pattern), 0.5, gilded);
	ALPHA = inside;
}"

## The part of a player who is out, in the views from above.
const OUT := Color("50535c")

## A part of a table that is as wide as the screen: velvet that is easy to tell apart from the others, with a thread of gold
## around it. Whoever's turn it is has the brightest.
const WIDE := "
shader_type spatial;
render_mode depth_draw_never;
" + Cloth.PATTERN + "
instance uniform vec2 size = vec2(0.1, 0.1);
instance uniform vec4 color : source_color = vec4(1.0);
instance uniform float lit = 0.0;
instance uniform float sign_of = 0.0;
// Whether it has the outline of the table, see `_cut`. Then every point knows how far inside it is.
instance uniform float cut = 0.0;
varying vec2 at;
varying vec2 place;
varying float inside;
void vertex() {
	at = VERTEX.xz;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	inside = UV2.x;
}
" + DRAWN + "
void fragment() {
	float soft = max(length(fwidth(at)) * 0.6, 0.00005);
	float edge = cut > 0.5 ? inside : -box(at, size * 0.5, 0.03);
	// Dark and strong, so that the cards are the brightest.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 own = color.rgb * 1.2;
	const float DIM = 0.23;
#else
	vec3 own = pow(color.rgb, vec3(1.35));
	const float DIM = 0.15;
#endif
	vec3 velvet = own * mix(DIM, 0.3, lit);
	velvet *= mix(0.92, 1.22, woven(place, soft));
	velvet *= mix(0.55, 1.0, smoothstep(0.0, 0.05, edge));
	float thread = inked(abs(edge - 0.016) - 0.0011, soft);
	ALBEDO = mix(velvet, vec3(0.72, 0.46, 0.17), thread * 0.8);
	EMISSION = color.rgb * lit * (exp(-edge / 0.05) * 0.55 + thread * 0.5);
	NORMAL_MAP = fibre_normal(place);
	NORMAL_MAP_DEPTH = 0.45;
	METALLIC = 0.5 * thread;
	ROUGHNESS = mix(0.95, 0.45, thread);
	SPECULAR = 0.15;
	ALPHA = smoothstep(-soft, soft, edge);
	// Inside, one sees the cloth of the real table, until it is that player's turn.
	if (cut > 0.5) ALPHA *= mix(1.0, mix(0.1, 0.92, lit), smoothstep(0.022, 0.048, edge));
}"

static var _paint: ShaderMaterial
static var _wide_paint: ShaderMaterial

var _fields: Array[MeshInstance3D] = []
var _marks: Array[MeshInstance3D] = []
var _drawn := []
var _marked := []
## What the parts of the players are painted with, and the places of the piles.
var _area_paint: ShaderMaterial


## Draws them for this layout. `piles` are the names of the piles that this game has.
func show_for(layout: TableLayout, colors: Array[Color], piles: Array[String], active: int) -> void:
	var now := [layout.shape, colors]
	var around := range(layout.players).map(func(place: int) -> Color: return colors[(layout.me + place) % layout.players])
	get_tree().call_group("board", "show_players", around, layout.place_of(active) if active >= 0 else -1)
	if now != _drawn:
		_drawn = now
		_choose_paint(layout.is_flat())
		_lay_fields(layout, colors)
	now = [layout.shape.piles.hash(), layout.size, layout.facing, colors, piles]
	if now != _marked:
		_marked = now
		_mark(layout, colors, piles)
	for seat in _fields.size():
		var goal := 1.0 if seat == active else 0.0
		if _fields[seat].get_meta("lit") != goal:
			_fields[seat].set_meta("lit", goal)
			var field := _fields[seat]
			field.create_tween().tween_method(func(t: float) -> void: field.set_instance_shader_parameter("lit", t), 1 - goal, goal, 0.5)


func _lay_fields(layout: TableLayout, colors: Array[Color]) -> void:
	for old in _fields:
		old.queue_free()
	_fields.clear()
	for seat in layout.players:
		var area := layout.ground(seat)
		var middle := layout.seat_space(seat) * Transform3D(Basis.IDENTITY, Vector3(area.get_center().x, Look.TABLE_HEIGHT, area.get_center().y))
		var field := _sheet(middle, area.size, colors[seat], 0.0)
		if layout.shape is FromAbove:
			# The cloth has another outline than four straight sides.
			field.mesh = _cut((layout.shape as FromAbove).cloth_of(layout.place_of(seat)))
			field.set_instance_shader_parameter("cut", 1.0)
			field.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, Look.TABLE_HEIGHT + 0.0004, 0))
		field.set_meta("lit", 0.0)
		_fields.append(field)


## A sheet with this outline. Every point knows how far inside it is, as UV2.x, until the edge does not matter any more.
static func _cut(outline: PackedVector2Array) -> ArrayMesh:
	const RINGS: Array[float] = [0.0, 0.0145, 0.0175, 0.05]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_tangent(Plane(1, 0, 0, 1))
	if Geometry2D.is_polygon_clockwise(outline):
		outline.reverse()
	var inner := outline
	var many := outline.size()
	for far in RINGS:
		inner = PackedVector2Array()
		for i in many:
			var before := (outline[i] - outline[i - 1]).normalized().orthogonal()
			var after := (outline[(i + 1) % many] - outline[i]).normalized().orthogonal()
			var way := (before + after).normalized()
			inner.append(outline[i] - way * far / maxf(way.dot(after), 0.5))
		for p in inner:
			tool.set_uv2(Vector2(far, 0))
			tool.add_vertex(Vector3(p.x, 0, p.y))
	for ring in RINGS.size() - 1:
		for i in many:
			var a := ring * many + i
			var b := ring * many + (i + 1) % many
			for k: int in [a, b, a + many, b, b + many, a + many]:
				tool.add_index(k)
	# The last ring crosses itself where a corner is tight, so the rest is cut out anew.
	var at := RINGS.size() * many
	for rest in Geometry2D.offset_polygon(outline, -RINGS[-1]):
		for p in rest:
			tool.set_uv2(Vector2(RINGS[-1], 0))
			tool.add_vertex(Vector3(p.x, 0, p.y))
		for k in Geometry2D.triangulate_polygon(rest):
			tool.add_index(at + k)
		at += rest.size()
	return tool.commit()


## Marks where the piles belong.
func _mark(layout: TableLayout, colors: Array[Color], piles: Array[String]) -> void:
	for old in _marks:
		old.queue_free()
	_marks.clear()
	for seat in layout.players:
		for name in piles:
			var place := layout.pile(seat, name)
			var size := Vector2(Card3D.WIDTH, Card3D.HEIGHT) * place.basis.x.length() + Vector2.ONE * 0.014
			place.basis = place.basis.orthonormalized()
			_marks.append(_sheet(place, size, colors[seat], SIGNS[name]))
			# Above the part that it lies on, and not in the order of how far away they are
			_marks[-1].sorting_offset = 10


func _choose_paint(wide: bool) -> void:
	if not _paint:
		_paint = Look._shader(CODE, {"fibres": Cloth.fibres()})
		_wide_paint = Look._shader(WIDE, {"fibres": Cloth.fibres()})
		for one: ShaderMaterial in [_paint, _wide_paint]:
			# Below the shadows of cards
			one.render_priority = -2
	_area_paint = _wide_paint if wide else _paint


func _sheet(place: Transform3D, size: Vector2, color: Color, sign_of: float) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = size
	out.mesh = mesh
	out.material_override = _paint if sign_of else _area_paint
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.layers = 2
	add_child(out)
	place.origin.y = Look.TABLE_HEIGHT + 0.0004
	out.global_transform = place
	out.set_instance_shader_parameter("size", size)
	out.set_instance_shader_parameter("color", color)
	out.set_instance_shader_parameter("sign_of", sign_of)
	return out
