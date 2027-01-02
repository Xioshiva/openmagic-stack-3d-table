class_name Zzz
extends MeshInstance3D
## Three letters that rise from a creature with summoning sickness, one after the other. The graphics card moves
## and draws them by itself, without a picture and without a script that runs, so many of them cost next to nothing.

const CODE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform vec4 color : source_color = vec4(0.8, 0.88, 1.0, 1.0);
uniform float shown = 1.0;
instance uniform float own = 0.0;
varying float fade;
void vertex() {
	// UV2 says which letter this is, from 0 to 1.
	float t = fract(TIME * 0.27 + own + UV2.x);
	float card = length(MODEL_MATRIX[0].xyz);
	// Up, and away from us, so that they also rise for a camera that looks down. They begin at the upper right corner, beside
	// the words on the card, and do not reach over the next one.
	vec3 way = vec3(0.023 + 0.006 * t + 0.004 * sin(t * 8.0 + own * 6.0), 0.012 + 0.06 * t, -0.022 - 0.035 * t);
	vec4 middle = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + way * card, 1.0);
	float turn = 0.22 * sin(t * 7.0 + own * 9.0) - 0.1;
	vec2 p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
	POSITION = PROJECTION_MATRIX * (middle + vec4(p * mix(0.45, 1.0, t) * card * shown, 0.0, 0.0));
	fade = smoothstep(0.0, 0.15, t) * smoothstep(1.0, 0.7, t);
}
float stroke(vec2 p, vec2 a, vec2 b) {
	return length(p - a - (b - a) * clamp(dot(p - a, b - a) / dot(b - a, b - a), 0.0, 1.0));
}
void fragment() {
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0;
	vec2 corner = vec2(0.5, 0.58);
	float far = min(min(stroke(p, vec2(-corner.x, corner.y), corner), stroke(p, corner, -corner)), stroke(p, -corner, vec2(corner.x, -corner.y)));
	float soft = max(fwidth(far), 0.001);
	ALBEDO = mix(vec3(0.02, 0.015, 0.05), color.rgb, smoothstep(0.17 + soft, 0.17 - soft, far));
	ALPHA = smoothstep(0.36 + soft, 0.36 - soft, far) * fade;
}"
const LETTERS := 3
## Half of the largest letter, on a card of size 1.
const HALF := 0.017

## Whether they can be seen. Without them, words on the card say the same.
static var are_shown := true
static var _sheets: ArrayMesh
static var _paint: ShaderMaterial


func _init() -> void:
	mesh = _letters()
	material_override = _material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Not in what shiny things reflect, because it moves. See Look._reflections.
	layers = 2
	# The letters are drawn somewhere else than where the mesh is.
	custom_aabb = AABB(Vector3(-0.1, -0.1, -0.1), Vector3.ONE * 0.2)
	# Not all of them in step
	set_instance_shader_parameter("own", randf())


static func show_all(on: bool) -> void:
	are_shown = on
	_material().set_shader_parameter("shown", 1.0 if on else 0.0)


static func _material() -> ShaderMaterial:
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = Shader.new()
		_paint.shader.code = CODE
		# Over the words on the card.
		_paint.render_priority = 3
	return _paint


static func _letters() -> ArrayMesh:
	if not _sheets:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in LETTERS:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				tool.set_uv(corner)
				tool.set_uv2(Vector2(float(i) / LETTERS, 0))
				tool.add_vertex(Vector3(corner.x * 2 - 1, 1 - corner.y * 2, 0) * HALF)
		_sheets = tool.commit()
	return _sheets
