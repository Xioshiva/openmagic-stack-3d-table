class_name LifeToken
extends Node3D
## A medal on the table with a player's life. It has rays while it is that player's turn.

const RAYS := "
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;
uniform vec4 color : source_color;
uniform float lit = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float far = length(p);
	float turn = atan(p.y, p.x) / 6.2831853 + TIME * 0.012;
	float ray = abs(fract(turn * 12.0) - 0.5) * 2.0;
	float small_ray = abs(fract(turn * 12.0 + 0.5) - 0.5) * 2.0;
	float reach = 0.58 + 0.36 * pow(ray, 2.5);
	float reach_small = 0.58 + 0.2 * pow(small_ray, 3.0);
	float soft = fwidth(far) * 1.5;
	float shape = max(smoothstep(reach + soft, reach - soft, far), smoothstep(reach_small + soft, reach_small - soft, far));
	float glow = pow(clamp(1.0 - (far - 0.55) / 0.45, 0.0, 1.0), 2.0);
	float breath = 0.85 + 0.15 * sin(TIME * 2.0);
	ALBEDO = color.rgb;
	ALPHA = clamp(shape * (1.1 - far * 0.75) + glow * 0.35, 0.0, 1.0) * lit * breath * step(far, 1.0);
}"

var color := Color.WHITE
## Whether it is this player's turn.
var active := false:
	set(on):
		if active == on:
			return
		active = on
		create_tween().tween_method(_light, 0.0 if on else 1.0, 1.0 if on else 0.0, 0.5)

var _enamel := StandardMaterial3D.new()
var _rays: ShaderMaterial

@onready var _words: Label3D = $Words


func _ready() -> void:
	Look._shape(self, Shapes.turned([Vector2(0.068, 0), Vector2(0.069, 0.004), Vector2(0.0675, 0.0085), Vector2(0.064, 0.0105), Vector2(0.061, 0.0095), Vector2(0.0595, 0.0075), Vector2(0.0595, 0.0075),
		Vector2(0.0585, 0.0085), Vector2(0.0525, 0.0085), Vector2(0.0515, 0.0075)], 56), Look.bronze())
	_enamel.albedo_color = color
	_enamel.roughness = 0.2
	_enamel.clearcoat_enabled = true
	_enamel.emission_enabled = true
	_enamel.emission = color
	Look._shape(self, Shapes.turned([Vector2(0.0588, 0.0085), Vector2(0.057, 0.0098), Vector2(0.054, 0.0098), Vector2(0.0522, 0.0085)], 56), _enamel)
	var dish := StandardMaterial3D.new()
	dish.albedo_color = Color("1b1722")
	dish.roughness = 0.35
	Look._shape(self, Shapes.turned([Vector2(0.0525, 0.0085), Vector2(0.048, 0.0065), Vector2(0, 0.006)], 48), dish)
	_rays = Look._shader(RAYS, {"color": color.lightened(0.15)})
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * 0.24
	Look._shape(self, sheet, _rays, Vector3(0, 0.0012, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part in get_children():
		if part is MeshInstance3D:
			part.layers = 2
	_words.modulate = color.lightened(0.6)
	_words.font = Card3D.number_font()
	_light(1.0 if active else 0.0)


func _light(how: float) -> void:
	_enamel.emission_energy_multiplier = 0.08 + how * 1.1
	_rays.set_shader_parameter("lit", how)


func write(text: String) -> void:
	if text == _words.text:
		return
	var first := _words.text == ""
	_words.text = text
	if not first:
		_words.scale = Vector3.ONE * 1.7
		create_tween().tween_property(_words, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
