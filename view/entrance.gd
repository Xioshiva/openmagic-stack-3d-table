class_name Entrance
extends Node3D
## How a commander comes to the table: its tray lights up when it is called, it drops from higher than any other creature,
## crowns turn on the cloth around it, sparks rise, and its name stands beside it for a moment, see Herald. All of the light
## lies on the cloth, below the cards. Spectacle says when.

## How long the crowns are there, in seconds, and how long its tray shines.
const SHINES := 1.9
const CALLS := 1.1
## How large the crown of light is, for a card of size 1. In the views in which the cards are to be read, it is smaller.
const WIDE := 0.44
const WIDE_CALM := 0.34

static var _paint: ShaderMaterial


## Its owner calls it: the place where it waited lights up.
func call_up(tray: Transform3D, color: Color, calm := false) -> void:
	_shine(tray.origin, tray.basis.x.length() * (WIDE_CALM if calm else WIDE) * 0.85, color, CALLS, 0.0, 0.6 if calm else 0.9)


## It has come. The crowns open where it lands, after `wait`.
func arrive(at: Transform3D, color: Color, wait: float, calm := false) -> void:
	_shine(at.origin, at.basis.x.length() * (WIDE_CALM if calm else WIDE), color, SHINES, wait, 0.65 if calm else 1.0)


func _shine(at: Vector3, wide: float, color: Color, seconds: float, wait: float, bright: float) -> void:
	if not _paint:
		_paint = Look._shader(CODE)
		# Above the velvet and below the shadows of cards, like Surge.
		_paint.render_priority = -2
	var out := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * wide
	out.mesh = sheet
	out.material_override = _paint
	out.sorting_offset = 30
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.layers = 2
	out.position = Vector3(at.x, Look.TABLE_HEIGHT + 0.001, at.z)
	add_child(out)
	out.set_instance_shader_parameter("color", color)
	out.set_instance_shader_parameter("bright", bright)
	out.set_instance_shader_parameter("t", 0.0)
	var move := out.create_tween()
	move.tween_method(func(t: float) -> void: out.set_instance_shader_parameter("t", t), 0.0, 1.0, seconds).set_delay(wait)
	move.tween_callback(out.queue_free)


## Nothing of it stays.
func stop() -> void:
	for one in get_children():
		one.queue_free()


## Rays from the middle, and a ring of small crowns that turns around it.
const CODE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
instance uniform vec4 color : source_color = vec4(1.0);
instance uniform float t = 0.0;
instance uniform float bright = 1.0;
float bar(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
// The sign of the command zone, which reaches from -1 to 1.
float crown(vec2 p) {
	vec2 q = vec2(abs(p.x), p.y);
	float far = bar(q, vec2(0.0, 0.62), vec2(0.72, 0.62));
	far = min(far, bar(q, vec2(0.72, 0.62), vec2(0.86, -0.4)));
	far = min(far, bar(q, vec2(0.86, -0.4), vec2(0.42, 0.12)));
	far = min(far, bar(q, vec2(0.42, 0.12), vec2(0.0, -0.66)));
	return far;
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float far = length(p);
	float turn = atan(p.y, p.x);
	float opens = 1.0 - pow(1.0 - clamp(t / 0.28, 0.0, 1.0), 3.0);
	float fade = smoothstep(1.0, 0.62, t);
	float soft = max(fwidth(far), 0.002);
	float size = 0.80 * mix(0.45, 1.0, opens);
	// Crowns on a ring, with the points to the outside
	const float MANY = 10.0;
	float slow = t * 1.1;
	float cell = (turn + slow) / 6.2831853 * MANY;
	float around = (fract(cell) - 0.5) / MANY * 6.2831853;
	vec2 own = vec2(sin(around) * far, -(cos(around) * far - size)) / 0.115;
	float sign_ = smoothstep(0.17 + soft * 8.0, 0.10, crown(own));
	float rings = smoothstep(0.008 + soft, 0.008 - soft, abs(far - size * 0.82)) + smoothstep(0.014 + soft, 0.014 - soft, abs(far - size * 1.19));
	// Rays of two lengths
	float ray = pow(0.5 + 0.5 * cos((turn - slow * 0.6) * 20.0), 3.0) * 0.55 + pow(0.5 + 0.5 * cos((turn - slow * 0.6) * 10.0), 9.0);
	float beams = ray * smoothstep(size * 0.82, size * 0.3, far) * 0.75;
	// A flash that runs out when it lands
	float flash = exp(-pow((far - 0.95 * clamp(t / 0.22, 0.0, 1.0)) / 0.07, 2.0)) * smoothstep(0.30, 0.12, t);
	float drawn = clamp(sign_ + rings, 0.0, 1.0);
	vec3 gold = mix(vec3(1.0, 0.60, 0.16), color.rgb, 0.28);
	vec3 light = mix(gold * 1.15, vec3(1.9, 1.55, 0.95), clamp(drawn * 0.55 + flash, 0.0, 1.0));
	// Dusk below it, so that the gold is seen on every cloth
	float dusk = 0.50 * smoothstep(size * 1.25, size * 0.9, far);
	float covers = clamp(max(max(drawn, beams), flash * 0.9), 0.0, 1.0);
	ALBEDO = mix(vec3(0.05, 0.022, 0.012), light, covers);
	ALPHA = max(covers, dusk) * fade * smoothstep(0.0, 0.05, t) * bright * smoothstep(1.0, 0.96, far);
}"
