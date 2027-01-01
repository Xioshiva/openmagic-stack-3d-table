class_name StackTag
extends Node3D
## What stands on a card on the stack and below it: when its turn comes, whose it is and what becomes of it. It is in the
## card's own space, and a card that does nothing any more is dark and crossed out.

const WORDS := {
	Forecast.OPEN: ["", Color.WHITE], Forecast.RESOLVES: ["resolves", Color("a6f2ae")],
	Forecast.COUNTERED: ["countered", Color("ff8a78")], Forecast.NO_TARGET: ["no target", Color("d2c8d8")],
}
const SIZE := 42

const COVER := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
varying vec2 at;
void vertex() { at = VERTEX.xz; }
void fragment() {
	// From corner to corner, in metres.
	float away = abs(at.x * 0.07 + at.y * 0.05) / length(vec2(0.07, 0.05));
	float soft = max(fwidth(away), 0.0001);
	float line = smoothstep(0.0032 + soft, 0.0032 - soft, away);
	float rim = smoothstep(0.0048 + soft, 0.0048 - soft, away);
	ALBEDO = mix(vec3(0.012, 0.006, 0.02), vec3(0.85, 0.07, 0.03), line);
	ALPHA = max(0.58, rim * 0.95);
}"

static var _cover_paint: ShaderMaterial

var _order: Label3D
var _who: Label3D
var _fate: Label3D
var _cover := MeshInstance3D.new()


func _init() -> void:
	if not _cover_paint:
		_cover_paint = ShaderMaterial.new()
		_cover_paint.shader = Shader.new()
		_cover_paint.shader.code = COVER
	var quad := PlaneMesh.new()
	quad.size = Vector2(Card3D.WIDTH, Card3D.HEIGHT)
	_cover.mesh = quad
	_cover.material_override = _cover_paint
	_cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cover.position.y = Card3D.THICKNESS + 0.0006
	add_child(_cover)
	_order = _label()
	_who = _label()
	_fate = _label()


func _label() -> Label3D:
	var out := Label3D.new()
	out.rotation.x = -PI / 2
	out.pixel_size = 0.0004
	out.font = Card3D.number_font()
	out.font_size = SIZE
	out.outline_size = 14
	out.outline_modulate = Color("15121a")
	out.render_priority = 5
	out.outline_render_priority = 4
	out.shaded = false
	out.double_sided = false
	# The lowest ones reach into the table.
	out.no_depth_test = true
	out.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	add_child(out)
	return out


## `order` is 1 for what resolves first, and 0 if there is nothing else. `seen` is how much of the card's width the next one leaves free.
func write(order: int, who: String, color: Color, fate: int, seen: float, wide: bool) -> void:
	var half := Vector2(Card3D.WIDTH, Card3D.HEIGHT) / 2
	rotation.y = PI / 2 * int(wide)
	if wide:
		half = Vector2(half.y, half.x)
	_cover.rotation.y = -rotation.y
	_cover.visible = fate in [Forecast.COUNTERED, Forecast.NO_TARGET]
	var middle := half.x * (seen - 1)
	var above := Card3D.THICKNESS + 0.0016
	_order.text = ordinal(order) if order else ""
	_order.modulate = Color("ffe9a8") if order == 1 else Color.WHITE
	_order.position = Vector3(middle, above, half.y - 0.014)
	_who.text = who
	_who.modulate = color
	_who.position = Vector3(middle, above, half.y + 0.011)
	_fate.text = WORDS[fate][0]
	_fate.modulate = WORDS[fate][1]
	_fate.position = Vector3(middle, above, half.y + 0.027)
	for one: Label3D in [_order, _who, _fate]:
		var long := one.font.get_string_size(one.text, HORIZONTAL_ALIGNMENT_CENTER, -1, SIZE).x * 0.0004
		one.pixel_size = 0.0004 * minf(1.0, (half.x * 2 * seen - 0.004) / maxf(long, 0.001))


static func ordinal(number: int) -> String:
	var ending := "th"
	if number % 100 not in [11, 12, 13]:
		ending = {1: "st", 2: "nd", 3: "rd"}.get(number % 10, "th")
	return "%d%s" % [number, ending]
