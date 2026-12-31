class_name Look
extends RefCounted
## Everything about the table that is taste: the room, the table, who sits there and the backs of
## the cards. This one needs no files. FolderLook reads a look from a folder; see looks/README.md.

const TABLE_HEIGHT := 0.5
## From the middle of the table to the edge of the cloth.
const HALF := 1.0
const FRAME := 0.075

var name := "Simple"
var credit := ""


## Who can sit at the table: {id, name, color}.
func characters() -> Array[Dictionary]:
	return [
		{"id": "ash", "name": "Ash", "color": Color("d9764a")},
		{"id": "fern", "name": "Fern", "color": Color("5f9e6e")},
		{"id": "sky", "name": "Sky", "color": Color("5b8fc9")},
		{"id": "plum", "name": "Plum", "color": Color("9a6bb5")},
	]


## Makes one of them, by its position in `characters`.
func character(index: int) -> TableCharacter:
	return TableCharacter.pawn(characters()[index].color)


## The world around the table, with its lights.
func room() -> Node3D:
	var out := Node3D.new()
	const WIDE := 3.7
	_shape(out, Shapes.turned([Vector2(WIDE, 0), Vector2(0, 0)], 64), _planks(Color("6a4429"), true))
	# A round rug under the table.
	_shape(out, Shapes.turned([Vector2(1.95, 0), Vector2(1.95, 0.008), Vector2(1.94, 0.012), Vector2(1.94, 0.012), Vector2(0, 0.012)], 64), _rug(1.95))
	# The wall, seen from inside: panels below, plaster above.
	_shape(out, Shapes.turned([Vector2(WIDE, 1.0), Vector2(WIDE, 0.12)], 64), _planks(Color("4d3122"), false))
	var trim := _wood(Color("5f3b25"), 4)
	for low: Array in [[1.0, 0.09, 0.05], [0.0, 0.13, 0.03]]:
		_shape(out, Shapes.turned([Vector2(WIDE, low[0] + low[1]), Vector2(WIDE - low[2], low[0] + low[1]), Vector2(WIDE - low[2], low[0] + low[1]),
			Vector2(WIDE - low[2], low[0] + 0.02), Vector2(WIDE - low[2] + 0.02, low[0]), Vector2(WIDE, low[0])], 64), trim)
	var plaster := StandardMaterial3D.new()
	plaster.albedo_color = Color("3d4a5c")
	plaster.roughness = 1.0
	_shape(out, Shapes.turned([Vector2(0, 3.5), Vector2(WIDE - 0.7, 3.4), Vector2(WIDE - 0.2, 3.1), Vector2(WIDE, 2.7), Vector2(WIDE, 1.0)], 64), plaster)
	# Lamps on the wall between the seats.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("ffe2b0")
	glass.emission_enabled = true
	glass.emission = Color("ffb765")
	glass.emission_energy_multiplier = 2.2
	for i in 4:
		var way := Vector3.BACK.rotated(Vector3.UP, PI / 4 + i * PI / 2)
		var at := way * (WIDE - 0.16) + Vector3(0, 1.72, 0)
		_shape(out, Shapes.turned([Vector2(0, -0.11), Vector2(0.05, -0.1), Vector2(0.085, -0.04), Vector2(0.085, 0.03), Vector2(0.06, 0.1), Vector2(0.035, 0.13)], 24), glass, at).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shape(out, Shapes.turned([Vector2(0, -0.17), Vector2(0.03, -0.15), Vector2(0.012, -0.13), Vector2(0.06, -0.11), Vector2(0.06, -0.1), Vector2(0, -0.09)], 24), _brass(), at)
		var lamp := _lamp(way * (WIDE - 0.55) + Vector3(0, 1.75, 0), Color("ffb878"), 0.9, 3.2)
		Quality.only(lamp, Quality.FROM_MEDIUM)
		out.add_child(lamp)
	out.add_child(_lamp(Vector3(0, 2.6, 0.1), Color("ffecd4"), 6.0, 4.6, true, 40))
	out.add_child(_lamp(Vector3(0, 2.6, 0.6), Color("ffd9b0"), 1.0, 5.5))
	var air := Effects.dust(Color("ffd9a8"))
	Quality.only(air, Quality.FROM_MEDIUM)
	out.add_child(air)
	out.add_child(_reflections(AABB(Vector3(-WIDE, 0, -WIDE), Vector3(WIDE * 2, 3.5, WIDE * 2))))
	out.add_child(_soft_edges())
	return out


## Sounds that replace those of SoundMaker: {name: AudioStream}.
func sounds() -> Dictionary:
	return {}


## Where a fire crackles.
func fires() -> Array[Vector3]:
	return []


## The light that is everywhere, and what the camera makes of it. Quality decides which of it is shown.
func environment(fine := true) -> Environment:
	var out := Environment.new()
	out.background_mode = Environment.BG_COLOR
	out.background_color = Color("14121c")
	out.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	out.ambient_light_color = Color("9aa3c0")
	out.ambient_light_energy = 0.3
	# Keeps the colours of what is very bright, such as lamps and fire, instead of turning it white.
	out.tonemap_mode = Environment.TONE_MAPPER_AGX
	out.tonemap_agx_white = 6.0
	out.adjustment_enabled = true
	out.adjustment_saturation = 1.12
	out.ssao_enabled = fine
	out.ssao_radius = 0.22
	out.ssao_intensity = 2.0
	out.ssao_power = 1.4
	out.glow_enabled = true
	out.glow_intensity = 0.45
	out.glow_bloom = 0.0
	out.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	out.glow_hdr_threshold = 1.1
	# Light that bounces off what is on the screen.
	out.ssil_enabled = fine
	out.ssil_radius = 1.2
	out.ssil_intensity = 0.8
	return out


## A square table. The cloth is at TABLE_HEIGHT and reaches from -HALF to HALF.
func table() -> Node3D:
	var out := Node3D.new()
	var wood := frame_material()
	var below := wood
	if wood is StandardMaterial3D:
		below = wood.duplicate()
		below.uv1_triplanar = true

	var cloth := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALF, HALF) * 2
	cloth.mesh = plane
	cloth.position.y = TABLE_HEIGHT
	cloth.material_override = cloth_material()
	out.add_child(cloth)

	var top := Vector3(0, TABLE_HEIGHT, 0)
	# The rim: a lip at the cloth, a groove for the brass, and a round outer edge.
	_shape(out, Shapes.frame(HALF, [Vector2(0, -0.004), Vector2(0, 0.007), Vector2(0.002, 0.0105), Vector2(0.006, 0.012), Vector2(0.013, 0.012), Vector2(0.013, 0.012),
		Vector2(0.0145, 0.0105), Vector2(0.0145, 0.0105), Vector2(0.0205, 0.0105), Vector2(0.0205, 0.0105), Vector2(0.022, 0.012), Vector2(0.022, 0.012),
		Vector2(0.052, 0.013), Vector2(0.064, 0.011), Vector2(0.0715, 0.005), Vector2(FRAME, -0.004), Vector2(FRAME, -0.022), Vector2(0.071, -0.031), Vector2(0.062, -0.036), Vector2(0.03, -0.037)]), wood, top)
	_shape(out, Shapes.frame(HALF, [Vector2(0.0145, 0.0105), Vector2(0.0155, 0.0122), Vector2(0.0175, 0.0127), Vector2(0.0195, 0.0122), Vector2(0.0205, 0.0105)]), _brass(), top)
	var outer := HALF + FRAME
	_box(out, below, Vector3(outer * 1.72, 0.075, outer * 1.72), Vector3(0, TABLE_HEIGHT - 0.07, 0))
	var leg := Shapes.turned([Vector2(0, 0), Vector2(0.03, 0), Vector2(0.036, 0.012), Vector2(0.03, 0.03), Vector2(0.024, 0.05), Vector2(0.034, 0.12), Vector2(0.05, 0.22), Vector2(0.052, 0.27),
		Vector2(0.036, 0.315), Vector2(0.036, 0.315), Vector2(0.056, 0.325), Vector2(0.056, 0.34), Vector2(0.056, 0.34), Vector2(0.042, 0.35), Vector2(0.042, 0.35), Vector2(0.05, 0.43)], 28)
	for i in 4:
		var way := Vector3(outer * 0.8, 0, outer * 0.8).rotated(Vector3.UP, i * PI / 2)
		_shape(out, leg, below, way)
	return out


func cloth_material() -> Material:
	return _cloth(null, Color("1d5650"), Color("7fae8a"))


func frame_material() -> Material:
	var out := _wood(Color("7a4a2a"), 6)
	out.uv1_triplanar = false
	out.uv1_scale = Vector3(1.0, 9.0, 1.0)
	out.clearcoat_enabled = true
	out.clearcoat = 0.35
	out.clearcoat_roughness = 0.3
	return out


## The picture on the back of every card.
func card_back() -> Texture2D:
	var fade := GradientTexture2D.new()
	fade.width = 256
	fade.height = 358
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 1.0)
	var colors := Gradient.new()
	colors.set_color(0, Color("d9a85f"))
	colors.set_color(1, Color("20305c"))
	colors.add_point(0.18, Color("d9a85f"))
	colors.add_point(0.2, Color("2b3f78"))
	fade.gradient = colors
	return fade


static func _shape(parent: Node3D, mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.material_override = material
	out.position = at
	parent.add_child(out)
	return out


static func _box(parent: Node3D, material: Material, size: Vector3, at: Vector3) -> void:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	box.mesh = mesh
	box.material_override = material
	box.position = at
	parent.add_child(box)


## What shines shows the room around it. `room` is the space inside the walls.
static func _reflections(room: AABB) -> ReflectionProbe:
	var out := ReflectionProbe.new()
	out.size = room.size
	out.position = room.get_center()
	out.origin_offset = Vector3(0, TABLE_HEIGHT + 0.7, 0) - out.position
	out.box_projection = true
	out.interior = true
	out.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	# Drawn once. People and cards move, so they are not in it.
	out.update_mode = ReflectionProbe.UPDATE_ONCE
	out.cull_mask = 1
	out.max_distance = 12
	Quality.only(out, Quality.FROM_MEDIUM)
	return out


## The corners of the picture get a little darker, below all buttons and words.
static func _soft_edges() -> CanvasLayer:
	const CODE := "
shader_type canvas_item;
void fragment() {
	vec2 from = (UV - 0.5) * vec2(1.0, 0.92);
	COLOR = vec4(0.03, 0.015, 0.04, smoothstep(0.36, 0.86, length(from)) * 0.55);
}"
	var out := CanvasLayer.new()
	out.layer = -1
	var sheet := ColorRect.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.material = _shader(CODE)
	out.add_child(sheet)
	return out


## A lamp that shines everywhere, or only down, in a cone of so many degrees.
static func _lamp(at: Vector3, color: Color, energy: float, reach: float, shadow := false, cone := 0.0) -> Light3D:
	var lamp: Light3D
	if cone > 0:
		var spot := SpotLight3D.new()
		spot.rotation.x = -PI / 2
		spot.spot_range = reach
		spot.spot_angle = cone
		spot.spot_angle_attenuation = 0.8
		lamp = spot
	else:
		var omni := OmniLight3D.new()
		omni.omni_range = reach
		lamp = omni
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.shadow_enabled = shadow
	lamp.shadow_blur = 1.5
	lamp.light_size = 0.06 if shadow else 0.0
	return lamp


static func _shader(code: String, values := {}) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var out := ShaderMaterial.new()
	out.shader = shader
	for name: String in values:
		out.set_shader_parameter(name, values[name])
	return out


## Cloth with fibres, and a soft shadow along the rim. It shows a picture, or this colour with
## thin lines for the edge and the middle.
static func _cloth(picture: Texture2D, color: Color, lines := Color.TRANSPARENT) -> ShaderMaterial:
	const CODE := "
shader_type spatial;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_white;
uniform sampler2D fibres : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 paint : source_color;
uniform vec4 lines : source_color;
uniform float half_size;
varying vec2 place;
float line(float far, float wide) {
	float soft = fwidth(far);
	return 1.0 - smoothstep(wide - soft, wide + soft, abs(far));
}
void vertex() {
	place = VERTEX.xz;
}
// Close up, lines stay round instead of showing the squares of the picture.
vec3 smooth_picture(vec2 uv) {
	vec2 size = vec2(textureSize(picture, 0));
	vec2 near = fwidth(uv) * size;
	if (max(near.x, near.y) > 0.9) return texture(picture, uv).rgb;
	vec2 at = uv * size - 0.5;
	vec2 f = fract(at);
	at = floor(at);
	vec2 a = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 b = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
	vec2 d = f * f * f / 6.0;
	vec2 c = 1.0 - a - b - d;
	vec2 low = (at - 0.5 + b / (a + b)) / size;
	vec2 high = (at + 1.5 + d / (c + d)) / size;
	vec2 share = a + b;
	return mix(
		mix(textureLod(picture, high, 0.0).rgb, textureLod(picture, vec2(low.x, high.y), 0.0).rgb, share.x),
		mix(textureLod(picture, vec2(high.x, low.y), 0.0).rgb, textureLod(picture, low, 0.0).rgb, share.x), share.y);
}
void fragment() {
	vec3 color = smooth_picture(UV) * paint;
	float edge = half_size - max(abs(place.x), abs(place.y));
	if (lines.a > 0.0) {
		vec2 corner = abs(place) - (half_size - 0.12);
		float border = length(max(corner, 0.0)) + min(max(corner.x, corner.y), 0.0) - 0.06;
		float drawn = max(line(border, 0.0022), 0.6 * line(border + 0.016, 0.001));
		float far = length(place);
		drawn = max(drawn, max(0.7 * line(far - 0.42, 0.0012), 0.5 * line(far - 0.3, 0.001)));
		// A star of eight points in the middle
		float turn = abs(fract(atan(place.y, place.x) / 6.2831853 * 8.0) - 0.5) * 2.0;
		drawn = max(drawn, 0.55 * line(far - mix(0.12, 0.26, pow(turn, 3.0)), 0.0012));
		color = mix(color, lines.rgb, drawn * lines.a * 0.8);
	}
	NORMAL_MAP = texture(fibres, place * 7.0).rgb;
	NORMAL_MAP_DEPTH = 0.55;
	ALBEDO = color * mix(0.5, 1.0, smoothstep(-0.005, 0.075, edge));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	RIM = 0.18;
	RIM_TINT = 0.9;
}"
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	noise.frequency = 0.11
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 14
	noise.fractal_octaves = 3
	var fibres := NoiseTexture2D.new()
	fibres.width = 512
	fibres.height = 512
	fibres.seamless = true
	fibres.as_normal_map = true
	fibres.bump_strength = 2.5
	fibres.generate_mipmaps = true
	fibres.noise = noise
	return _shader(CODE, {"picture": picture, "fibres": fibres, "paint": Color.WHITE if picture else color, "lines": lines, "half_size": HALF})


static func _brass() -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = Color("d9a15a")
	out.metallic = 1.0
	out.roughness = 0.38
	return out


## Boards with gaps between them: on the floor, or upright on a wall.
static func _planks(color: Color, flat: bool) -> ShaderMaterial:
	const CODE := "
shader_type spatial;
uniform vec3 paint : source_color;
uniform bool lies;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 place;
float number(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
void vertex() {
	place = lies ? VERTEX.xz : UV.yx + vec2(3.0, 0.0);
}
void fragment() {
	vec2 size = lies ? vec2(1.25, 0.145) : vec2(4.0, 0.21);
	float row = floor(place.y / size.y);
	vec2 at = vec2(place.x / size.x + number(vec2(row, 1.0)), place.y / size.y);
	vec2 board = floor(at);
	vec2 inside = (0.5 - abs(fract(at) - 0.5)) * size;
	float own = number(board);
	float wood = texture(grain, vec2(place.x * 0.35 + own * 7.0, place.y * 3.0 + own * 3.0)).r;
	float near = min(inside.x, inside.y);
	float soft = fwidth(near) + 0.0015;
	float gap = 1.0 - smoothstep(0.0012, 0.0012 + soft, near);
	vec3 color = paint * mix(0.72, 1.22, own) * mix(0.55, 1.3, wood);
	ALBEDO = mix(color, paint * 0.12, gap);
	ROUGHNESS = mix(0.42, 0.62, wood);
	SPECULAR = 0.4 * (1.0 - gap);
}"
	return _shader(CODE, {"paint": color, "lies": flat, "grain": _grain()})


static func _rug(reach: float) -> ShaderMaterial:
	const CODE := "
shader_type spatial;
uniform float reach;
varying vec2 place;
const vec3 WINE = vec3(0.17, 0.035, 0.05);
const vec3 NIGHT = vec3(0.03, 0.055, 0.10);
const vec3 SAND = vec3(0.55, 0.36, 0.17);
void vertex() {
	place = VERTEX.xz;
}
float ring(float far, float at, float wide) {
	return 1.0 - smoothstep(wide - fwidth(far), wide + fwidth(far), abs(far - at));
}
void fragment() {
	float far = length(place) / reach;
	float turn = atan(place.y, place.x) / 6.2831853;
	vec3 color = mix(WINE, NIGHT, smoothstep(0.74, 0.745, far) * (1.0 - smoothstep(0.92, 0.925, far)));
	color = mix(color, SAND, max(ring(far, 0.735, 0.006), ring(far, 0.93, 0.006)));
	// Diamonds in the dark band
	vec2 cell = vec2(abs(fract(turn * 48.0) - 0.5) * 2.0, abs(far - 0.833) / 0.062);
	float diamond = cell.x + cell.y;
	color = mix(color, SAND * 0.8, 1.0 - smoothstep(0.72, 0.72 + fwidth(cell.y) * 2.0, diamond));
	color = mix(color, WINE * 1.4, 1.0 - smoothstep(0.36, 0.36 + fwidth(cell.y) * 2.0, diamond));
	float thread = 0.9 + 0.1 * sin(far * 900.0) * (1.0 - smoothstep(0.0, 0.006, fwidth(far)));
	ALBEDO = color * thread;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
	RIM = 0.25;
	RIM_TINT = 0.8;
}"
	return _shader(CODE, {"reach": reach})


static func _grain() -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var out := NoiseTexture2D.new()
	out.width = 512
	out.height = 512
	out.seamless = true
	out.generate_mipmaps = true
	out.noise = noise
	return out


## Something like wood, without a picture.
static func _wood(color: Color, detail: float) -> StandardMaterial3D:
	var grain := _grain()
	var colors := Gradient.new()
	colors.set_color(0, color.darkened(0.45))
	colors.set_color(1, color.lightened(0.12))
	grain.color_ramp = colors
	var out := StandardMaterial3D.new()
	out.albedo_texture = grain
	out.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	out.uv1_triplanar = true
	out.uv1_scale = Vector3(0.25, 2.0, 2.0) * detail / 6
	out.roughness = 0.5
	return out
