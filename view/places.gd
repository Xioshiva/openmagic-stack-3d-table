class_name Places
extends Node3D
## Shows on the cloth where everybody's cards belong: a sunken field in the player's colour, and a frame
## with a sign for each pile. Whoever's turn it is, their field is lit.

const SIGNS := {"library": 1.0, "graveyard": 2.0, "exile": 3.0, "command": 4.0}
const CODE := "
shader_type spatial;
render_mode depth_draw_never;
instance uniform vec2 size = vec2(0.1, 0.1);
instance uniform vec4 color : source_color = vec4(1.0);
instance uniform float lit = 0.0;
// 0: a field, otherwise which pile
instance uniform float sign_of = 0.0;
varying vec2 at;
void vertex() { at = VERTEX.xz; }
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
void fragment() {
	bool field = sign_of < 0.5;
	float far = box(at, size * 0.5, field ? 0.022 : 0.008);
	float soft = max(fwidth(far), 0.0001);
	float inside = smoothstep(soft, -soft, far);
	float wide = field ? 0.0021 : 0.0013;
	float line = smoothstep(soft, -soft, abs(far + 0.004) - wide);
	if (field) {
		// A thin second line, and a bronze diamond with a dent in each corner
		line = max(line, 0.55 * smoothstep(soft, -soft, abs(far + 0.0115) - 0.0006));
		vec2 to = abs(abs(at) - size * 0.5 + 0.0125);
		float diamond = to.x + to.y - 0.0135;
		line = max(line, smoothstep(soft, -soft, diamond)) * (1.0 - 0.6 * smoothstep(soft, -soft, abs(diamond + 0.005) - 0.0007));
	}
	// It lies a little deeper than the cloth, so its edge throws a shadow on it.
	float shade = exp((far + 0.004) / (field ? 0.013 : 0.006)) * step(far, -0.004);
	float high = smoothstep(size.y * 0.5, -size.y * 0.5, at.y);
	float dark = inside * (field ? 0.3 : 0.62) + shade * mix(0.35, 0.6, high) * (field ? 1.0 : 0.5);
	float mark = 0.0;
	if (!field) {
		float wide_sign = size.x * 0.3;
		float ink = drawn(at / wide_sign) * wide_sign;
		mark = smoothstep(soft, -soft, ink - 0.0016) * 0.6;
	}
	float breath = 0.8 + 0.2 * sin(TIME * 2.0);
	float aura = exp((far + 0.004) / 0.03) * step(far, 0.0) * lit * breath;
	vec3 metal = mix(vec3(0.62, 0.4, 0.18), color.rgb, 0.5);
	float ink = max(line * 0.9, mark);
	float over = dark * (1.0 - ink) * (1.0 - aura * 0.6);
	ALPHA = clamp(ink + over + aura * 0.35, 0.0, 1.0);
	ALBEDO = mix(vec3(0.0), metal, ink / max(ink + over, 0.0001));
	EMISSION = color.rgb * (line * lit * 1.6 * breath + aura * 0.5);
	METALLIC = line * 0.7;
	ROUGHNESS = mix(0.95, 0.4, line);
	SPECULAR = mix(0.05, 0.5, line);
}"

static var _paint: ShaderMaterial

var _fields: Array[MeshInstance3D] = []
var _drawn := []


## Draws them for this layout. `piles` are the names of the piles that this game has.
func show_for(layout: TableLayout, colors: Array[Color], piles: Array[String], active: int) -> void:
	var now := [layout.players, layout.facing, colors, piles]
	if now != _drawn:
		_drawn = now
		_lay(layout, colors, piles)
	for seat in _fields.size():
		var goal := 1.0 if seat == active else 0.0
		if _fields[seat].get_meta("lit") != goal:
			_fields[seat].set_meta("lit", goal)
			var field := _fields[seat]
			create_tween().tween_method(func(t: float) -> void: field.set_instance_shader_parameter("lit", t), 1 - goal, goal, 0.5)


func _lay(layout: TableLayout, colors: Array[Color], piles: Array[String]) -> void:
	for old in get_children():
		old.queue_free()
	_fields.clear()
	for seat in layout.players:
		var area := layout.area()
		var middle := layout.seat_space(seat) * Transform3D(Basis.IDENTITY, Vector3(area.get_center().x, Look.TABLE_HEIGHT, area.get_center().y))
		var field := _sheet(middle, area.size, colors[seat], 0.0)
		field.set_meta("lit", 0.0)
		_fields.append(field)
		for name in piles:
			var place := layout.pile(seat, name)
			var size := Vector2(Card3D.WIDTH, Card3D.HEIGHT) * place.basis.x.length() + Vector2.ONE * 0.014
			place.basis = place.basis.orthonormalized()
			_sheet(place, size, colors[seat], SIGNS[name])


func _sheet(place: Transform3D, size: Vector2, color: Color, sign_of: float) -> MeshInstance3D:
	if not _paint:
		_paint = Look._shader(CODE)
		# Below the shadows of cards
		_paint.render_priority = -2
	var out := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = size
	out.mesh = mesh
	out.material_override = _paint
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.layers = 2
	add_child(out)
	place.origin.y = Look.TABLE_HEIGHT + 0.0004
	out.global_transform = place
	out.set_instance_shader_parameter("size", size)
	out.set_instance_shader_parameter("color", color)
	out.set_instance_shader_parameter("sign_of", sign_of)
	return out
