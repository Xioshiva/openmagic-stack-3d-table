class_name Fur
extends MeshInstance3D
## A soft coat on a model: its skin is drawn several times, each time a little further out, and of every layer
## only the hairs are left. A picture can say where the coat is long (white) or bare (black), and the second
## texture coordinates of the model where it is combed to: X along the tangent, Y along the binormal, and the
## middle of both for hair that stands up.

const CODE := "
shader_type spatial;
render_mode cull_back, diffuse_lambert, alpha_to_coverage;
uniform sampler2D coat : source_color, filter_linear_mipmap;
uniform sampler2D map : hint_default_white, filter_linear;
uniform vec4 paint : source_color = vec4(1.0);
uniform float layer = 0.5;
uniform float reach = 0.02;
uniform float strands = 560.0;
uniform bool combed = true;
varying float grown;
varying vec3 tint;
float chance(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 37.0);
}
void vertex() {
	grown = textureLod(map, UV, 0.0).r;
	vec2 comb = combed ? vec2(UV2.x, 1.0 - UV2.y) * 2.0 - 1.0 : vec2(0.0);
	// Hair rises from the skin and then lies down in the direction in which it is combed, and it is heavy.
	vec3 up = NORMAL * layer * (1.0 - 0.42 * layer);
	vec3 along = (TANGENT * comb.x + BINORMAL * comb.y) * 1.1 * pow(layer, 1.6);
	along.y -= 0.2 * layer * layer;
	along.x += 0.02 * sin(TIME * 2.1 + VERTEX.y * 26.0 + VERTEX.x * 9.0) * layer * layer;
	VERTEX += (up + along) * grown * reach;
	tint = COLOR.rgb;
	NORMAL = normalize(NORMAL + along * 0.5);
}
void fragment() {
	if (grown < 0.03) discard;
	vec2 at = UV * strands;
	at.x += 0.5 * mod(floor(at.y), 2.0);
	vec2 cell = floor(at);
	vec2 off = vec2(chance(cell + 7.1), chance(cell + 3.7)) - 0.5;
	float high = mix(0.45, 1.0, chance(cell));
	float wide = 0.62 * max(0.0, 1.0 - layer / high);
	// How many hairs a dot of the screen covers. If it is many, they become a haze instead of a flicker.
	float dot_size = max(length(dFdx(at)), length(dFdy(at)));
	float hair = clamp((wide - length(fract(at) - 0.5 - off * 0.7)) / max(dot_size, 0.02) + 0.5, 0.0, 1.0);
	float haze = clamp(1.55 * pow(max(0.0, 1.0 - layer * 1.02), 1.7), 0.0, 1.0);
	float full = mix(hair, haze, smoothstep(0.7, 2.2, dot_size));
	vec3 color = texture(coat, UV).rgb * paint.rgb * tint;
	// Dark between the hairs and light at their tips
	float single = mix(chance(cell + 1.3), 0.5, smoothstep(0.7, 2.2, dot_size));
	ALBEDO = color * mix(0.45, 1.3, pow(layer, 0.8)) * mix(0.84, 1.16, single);
	ROUGHNESS = 0.88;
	SPECULAR = 0.18;
	ALPHA = full;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.0;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(coat, 0));
}"
## How many layers are drawn at each step of the fur, see Quality.STEPS. Every layer paints the whole coat again, on every dot of the
## screen it covers, so these numbers are small on purpose.
const LAYERS: Array[int] = [0, 4, 8]
## From this many metres on, half of them are enough. It has to come this much closer again to get all of them,
## so that a camera that sways at the border does not change them all the time.
const FAR := 3.2
const AGAIN := 0.3

static var _shader: Shader

var _skin: BaseMaterial3D
var _map: Texture2D
var _reach := 0.02
var _combed := false
## The layers that are drawn now.
var _count := -1
var _far := false


## Lets hair grow on what has this material in a model. `reach` is how long it is, in metres.
static func grow(model: Node3D, material: String, reach: float, map: Texture2D = null) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if not paint or paint.resource_name != material:
				continue
			var out := Fur.new()
			var arrays := mesh.mesh.surface_get_arrays(i)
			out.mesh = ArrayMesh.new()
			out.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mesh.mesh.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			out.skin = mesh.skin
			out._skin = paint
			out._map = map
			out._reach = reach
			out._combed = arrays[Mesh.ARRAY_TEX_UV2] != null
			out.name = "Fur"
			# The skin below already throws the shadow.
			out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.get_parent().add_child(out)
			out.skeleton = out.get_path_to(mesh.get_node(mesh.skeleton)) if mesh.has_node(mesh.skeleton) else NodePath("..")


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		var away := camera.global_position.distance_to(global_transform * mesh.get_aabb().get_center())
		_far = away > (FAR - AGAIN if _far else FAR)
	var count := how_many(Quality.now.fur, _far)
	if count != _count:
		_draw_layers(count)


## After the skin got another picture.
func paint_again() -> void:
	_count = -1


## How many layers are drawn at this step, near or far.
static func how_many(step: int, far: bool) -> int:
	var most := LAYERS[step]
	@warning_ignore("integer_division")
	return most / 2 if far else most


func _draw_layers(count: int) -> void:
	_count = count
	visible = count > 0
	if not _shader:
		_shader = Shader.new()
		_shader.code = CODE
	var before: ShaderMaterial
	for i in range(1, count + 1):
		var paint := ShaderMaterial.new()
		paint.shader = _shader
		paint.set_shader_parameter("coat", _skin.albedo_texture)
		paint.set_shader_parameter("paint", _skin.albedo_color)
		paint.set_shader_parameter("layer", float(i) / count)
		paint.set_shader_parameter("reach", _reach)
		paint.set_shader_parameter("combed", _combed)
		if _map:
			paint.set_shader_parameter("map", _map)
		if before:
			before.next_pass = paint
		else:
			material_override = paint
		before = paint
