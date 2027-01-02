class_name Veil
extends MeshInstance3D
## Darkness over everything that cannot be chosen, while the player has to choose something on the table. It is one dark
## sheet over the whole picture. What stays bright marks its own shape, in the stencil buffer, and the sheet has holes there.
## Arrows, rings and words in the air are drawn after it.

## Everything is as light as before again.
signal gone

## How much of the light is taken, as the eye sees it. In a fight the others matter for the choice, so it is less.
const DARK := 0.58
const FIGHT := 0.36
## In seconds, from nothing to all of it.
const FADES := 0.18
## Everything that is drawn later than this keeps its light.
const PRIORITY := 3

const SHEET := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;
uniform float dark = 0.0;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment() {
	ALBEDO = vec3(0.004, 0.003, 0.008);
	// Only the plain renderer for old graphics cards mixes colors as the eye sees them.
	ALPHA = OUTPUT_IS_SRGB ? dark : 1.0 - pow(1.0 - dark, 2.2);
}"
## Nothing that can be seen, only the mark. Where something else is in front, there is none.
const MARK := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
stencil_mode write, 1;
void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}"

static var _mark: ShaderMaterial

## How dark it gets, or 0.
var goal := 0.0
## How dark it is now.
var dark := 0.0
var _paint := ShaderMaterial.new()


func _init() -> void:
	_paint.shader = Shader.new()
	_paint.shader.code = SHEET
	_paint.render_priority = PRIORITY
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * 2
	mesh = sheet
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -50, Vector3.ONE * 100)
	# Before all others that are as late.
	sorting_offset = -1000
	hide()


func _process(delta: float) -> void:
	if dark == goal:
		return
	dark = move_toward(dark, goal, delta * DARK / FADES)
	visible = dark > 0
	_paint.set_shader_parameter("dark", dark)
	if not visible:
		gone.emit()


## Keeps all of this bright, or no longer.
static func spare(what: Node, yes: bool) -> void:
	if not _mark:
		_mark = ShaderMaterial.new()
		_mark.shader = Shader.new()
		_mark.shader.code = MARK
	for part: Node in [what] + what.find_children("*", "MeshInstance3D", true, false):
		if part is MeshInstance3D:
			part.material_overlay = _mark if yes else null


## The same for what has no clear shape, such as light or letters: it is drawn after the darkness. `usual` is when it is
## drawn otherwise.
static func late(usual: int, yes: bool) -> int:
	return usual + PRIORITY if yes else usual
