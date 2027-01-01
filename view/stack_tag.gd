class_name StackTag
extends Node3D
## What stands on a card on the stack and below it: when its turn comes, whose it is and what becomes of it. It is in the
## card's own space, and a card that does nothing any more is dark and crossed out.

const WORDS := {
	Forecast.OPEN: ["", Color.WHITE], Forecast.RESOLVES: ["resolves", Color("a6f2ae")],
	Forecast.COUNTERED: ["countered", Color("ff8a78")], Forecast.NO_TARGET: ["no target", Color("d2c8d8")],
}
const SIZE := 42
const OUTLINE := 14
## How large a point of the letters is on the card, in metres. Words that are too long get less.
const POINT := 0.0004
## How much of the strip that a covered card shows stays free beside a name, so that neighbours do not run together.
## The numbers above them are short and far apart anyway.
const FREE := 0.18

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
static var _plate_paint: StandardMaterial3D

var _order: Label3D
var _who: Label3D
var _fate: Label3D
var _cover := MeshInstance3D.new()
## Behind the name and what becomes of the card, so that they can be read over whatever lies below, and so that the
## words of neighbours stay apart.
var _plate := MeshInstance3D.new()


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
	if not _plate_paint:
		_plate_paint = StandardMaterial3D.new()
		_plate_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_plate_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_plate_paint.albedo_color = Color(0.05, 0.035, 0.08, 0.9)
		_plate_paint.no_depth_test = true
		_plate_paint.render_priority = 3
	_plate.mesh = PlaneMesh.new()
	_plate.material_override = _plate_paint
	_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_plate)
	_order = _label()
	_who = _label()
	_fate = _label()


func _label() -> Label3D:
	var out := Label3D.new()
	out.rotation.x = -PI / 2
	out.pixel_size = POINT
	out.font = Card3D.number_font()
	out.font_size = SIZE
	out.outline_size = OUTLINE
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
	var deep := 0.034 if _fate.text else 0.02
	_plate.visible = who != ""
	(_plate.mesh as PlaneMesh).size = Vector2(half.x * 2 * seen - 0.0015, deep)
	_plate.position = Vector3(middle, above - 0.0003, half.y + 0.002 + deep / 2)
	for one: Label3D in [_order, _who, _fate]:
		one.pixel_size = POINT * minf(1.0, room(half.x * 2, seen, one != _order) / maxf(width(one.text), 0.001))


## How wide these words are at their full size, in metres, with some room for the outline.
static func width(text: String) -> float:
	return (Card3D.number_font().get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, SIZE).x + OUTLINE / 2.0) * POINT


## How wide something may be on a card of this width of which the next one leaves `seen` free. `words` are names and
## what becomes of the card, not its number.
static func room(card: float, seen: float, words: bool) -> float:
	return card * seen - maxf(0.004, card * seen * FREE * float(words and seen < 1.0))


static func ordinal(number: int) -> String:
	var ending := "th"
	if number % 100 not in [11, 12, 13]:
		ending = {1: "st", 2: "nd", 3: "rd"}.get(number % 10, "th")
	return "%d%s" % [number, ending]
