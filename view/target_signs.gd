class_name TargetSigns
extends Node3D
## Shows who can be clicked: a ring in front of every character that can be attacked or chosen now. It grows
## under the mouse, and turns red there if a click means an attack.

const CODE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_test_disabled, depth_draw_never;
instance uniform vec4 color : source_color = vec4(1.0);
instance uniform float lit = 0.0;
instance uniform float shown = 0.0;
instance uniform float turn = 0.0;
void vertex() {
	float size = length(MODEL_MATRIX[0].xyz) * shown * (1.0 + 0.22 * lit);
	vec4 middle = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	POSITION = PROJECTION_MATRIX * (middle + vec4(VERTEX.xy * size, 0.0, 0.0));
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	float far = length(p);
	// Four points that reach inwards from the ring.
	vec2 q = abs(p.x) > abs(p.y) ? vec2(abs(p.x), abs(p.y)) : vec2(abs(p.y), abs(p.x));
	float point = max(q.y - (q.x - 0.3) * 0.2, q.x - 0.72);
	float shape = min(min(abs(far - 0.7) - 0.055, point), far - 0.085);
	float soft = max(fwidth(far), 0.002);
	float inside = smoothstep(soft, -soft, shape);
	float edge = smoothstep(0.075 + soft, 0.075 - soft, shape);
	float light = exp(-pow((far - 0.7) / 0.17, 2.0)) * (0.25 + 0.5 * lit) * step(far, 1.0);
	ALBEDO = mix(mix(color.rgb, vec3(0.03, 0.02, 0.05), edge * 0.92), color.rgb * (1.15 + 0.5 * lit), inside);
	ALPHA = max(max(inside, edge * 0.8), light) * clamp(shown, 0.0, 1.0);
}"
const SIZE := 0.17
const CAN := Color("ffd76b")
const ATTACKED := Color("ff5b3d")

var view: TableView
var input: TableInput

var _signs: Array[MeshInstance3D] = []
var _shown: Array[float] = []
var _lit: Array[float] = []
var _turn: Array[float] = []
var _hand := false


func _init(for_view: TableView, with_input: TableInput) -> void:
	view = for_view
	input = with_input


func _ready() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = CODE
	paint.render_priority = 3
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * SIZE
	for seat in view.people.size():
		var one := MeshInstance3D.new()
		one.mesh = sheet
		one.material_override = paint
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.layers = 2
		one.extra_cull_margin = 0.1
		one.hide()
		add_child(one)
		_signs.append(one)
		_shown.append(0.0)
		_lit.append(0.0)
		_turn.append(0.0)


func _exit_tree() -> void:
	_point(false)


## The player under the mouse, on a character, a life total or a name, or -1.
func under_mouse() -> int:
	var seat := view.hud.seat_at(input.at)
	if seat >= 0 or input.hovered and not input.aiming or get_viewport().gui_get_hovered_control():
		return seat
	return input.seat_at(input.at)


func _process(delta: float) -> void:
	var under := under_mouse() if view.can_pick_somebody() else -1
	for seat in _signs.size():
		var can := view.can_pick(seat)
		_shown[seat] = move_toward(_shown[seat], 1.0 if can else 0.0, delta * 5)
		var one := _signs[seat]
		one.visible = _shown[seat] > 0
		if not one.visible:
			continue
		_lit[seat] = move_toward(_lit[seat], 1.0 if seat == under and can else 0.0, delta * 7)
		_turn[seat] = fposmod(_turn[seat] + delta * (0.25 + 1.6 * _lit[seat]), TAU)
		# On the chest. One's own character is not there to be seen, so its sign is over the life total.
		var here := view.people[seat].is_visible_in_tree()
		one.global_position = view.people[seat].top() - Vector3(0, 0.78, 0) if here else view.life_point(seat) + Vector3(0, 0.075, 0)
		one.scale = Vector3.ONE * (1.0 if here else 0.6)
		one.set_instance_shader_parameter("shown", smoothstep(0, 1, _shown[seat]))
		one.set_instance_shader_parameter("lit", _lit[seat])
		one.set_instance_shader_parameter("turn", _turn[seat])
		one.set_instance_shader_parameter("color", ATTACKED if can and seat == under and view.game.fight.attacks() else CAN)
	_point(under >= 0 and view.can_pick(under))


## The mouse shows a hand over what can be clicked.
func _point(on: bool) -> void:
	if _hand != on:
		_hand = on
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if on else Input.CURSOR_ARROW)
