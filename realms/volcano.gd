class_name Volcano
extends Realm
## A mountain of fire. Lava boils in its crater, runs down the slope and falls off the island. Red spells and
## clicks make it erupt.

## A flame for a sheet that stands on its lower edge. LifeToken uses it too.
const FLAME := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep = vec3(1.0, 0.13, 0.015);
uniform vec3 warm = vec3(1.0, 0.5, 0.08);
uniform vec3 hot = vec3(1.0, 0.86, 0.5);
instance uniform float own = 0.0;
instance uniform float high = 1.0;
void vertex() {
// Stands upright and turns to the camera.
vec3 middle = MODEL_MATRIX[3].xyz;
vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[3].xyz - middle));
float size = length(MODEL_MATRIX[0].xyz);
vec3 at = middle + side * VERTEX.x * size * mix(1.0, high, 0.4) + vec3(0.0, (VERTEX.y) * size * high, 0.0);
POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}
void fragment() {
float up = 1.0 - UV.y;
float t = TIME * (0.75 + own * 0.12);
float bend = (texture(noise, vec2(UV.x * 0.35 + own, up * 0.5 - t)).r - 0.5) * up * 0.75;
float across = abs(UV.x - 0.5 + bend) * 2.0;
float ragged = texture(noise, vec2(UV.x * 0.8 + own * 3.0, up * 0.8 - t * 1.4)).r;
float wide = 0.62 * pow(1.0 - up, 0.6) * smoothstep(-0.12, 0.2, up);
float body = smoothstep(0.0, 0.32, wide - across + (ragged - 0.55) * 0.5 * up);
float heat = clamp(body * (1.25 - up), 0.0, 1.0);
vec3 color = mix(deep, warm, smoothstep(0.1, 0.5, heat));
color = mix(color, hot, smoothstep(0.55, 1.0, heat));
ALBEDO = color * 1.5;
ALPHA = body * smoothstep(1.0, 0.65, up);
}"
const COALS := "
shader_type spatial;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep = vec3(0.9, 0.08, 0.01);
uniform vec3 warm = vec3(1.0, 0.5, 0.1);
uniform float hot = 1.0;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
float glow = texture(noise, at.xz * 14.0 + vec2(TIME * 0.02, 0.0)).r * 0.6 + texture(noise, at.xy * 23.0 - vec2(0.0, TIME * 0.05)).r * 0.4;
float crack = smoothstep(0.5, 0.75, glow);
ALBEDO = vec3(0.035, 0.028, 0.03);
EMISSION = mix(deep, warm, crack) * crack * 3.0 * hot;
ROUGHNESS = 1.0;
}"
const LAVA := "
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float hot = 1.0;
// A round pool boils, a stream runs along UV.y
uniform bool pool = false;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec2 p = pool ? at.xz * 5.0 : vec2(UV.x * 0.35, UV.y * 2.2 - TIME * 0.16);
	vec2 bend = vec2(texture(noise, p * 0.7 + vec2(TIME * 0.021, 0.0)).r, texture(noise, p * 0.7 + vec2(0.4, -TIME * 0.017)).r) - 0.5;
	float a = texture(noise, p + bend * 0.5).r;
	float b = texture(noise, p * 2.6 - bend * 0.7).r;
	float side = pool ? length(at.xz) / 0.08 : abs(UV.x - 0.5) * 2.0;
	float heat = a * 0.65 + b * 0.45 + 0.12 * hot - smoothstep(0.5, 1.1, side) * 0.45;
	float glow = smoothstep(0.38, 0.62, heat);
	vec3 color = mix(vec3(0.75, 0.03, 0.002), vec3(1.0, 0.33, 0.03), glow);
	color = mix(color, vec3(1.0, 0.82, 0.35), smoothstep(0.62, 0.86, heat));
	ALBEDO = vec3(0.02, 0.012, 0.012);
	EMISSION = color * mix(0.1, 2.1, glow) * (0.75 + 0.45 * hot);
	ROUGHNESS = 0.9;
	if (!pool) {
		ALPHA = smoothstep(1.0, 0.8, side + (b - 0.5) * 0.5) * (1.0 - smoothstep(0.6, 1.0, COLOR.r + (b - 0.5) * 0.4));
	}
}"

var _flames: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _paints: Array[ShaderMaterial] = []
var _fountain: GPUParticles3D
var _flare := 0.0
var _burning := 0.0


func _build() -> void:
	var lake := Calm.shader(LAVA, {"noise": smoke(), "pool": true})
	_paints.append(lake)
	_glow(Shapes.turned([Vector2(0.084, 0.209), Vector2(0, 0.209)], 48), lake)
	var river := Calm.shader(LAVA, {"noise": smoke()})
	_paints.append(river)
	for one: Array in [[0.15, 0.08], [-1.3, 0.06], [1.4, 0.055]]:
		_glow(_stream(one[0], 0.075, one[1], 0.55), river)
	_bones()
	var paint := Calm.shader(FLAME, {"noise": smoke()})
	var sheet := QuadMesh.new()
	sheet.size = Vector2(0.1, 0.13)
	sheet.center_offset = Vector3(0, 0.06, 0)
	for i in 5:
		var place := Vector3(0.045 * float(i > 0), 0, 0).rotated(Vector3.UP, i * TAU / 4 + 0.6)
		var flame := _glow(sheet, paint, place + Vector3(0, 0.203, 0))
		flame.scale = Vector3.ONE * (1.45 if i == 0 else 0.62 + 0.12 * (i % 3))
		flame.extra_cull_margin = 0.2
		flame.set_instance_shader_parameter("own", i * 0.37)
		_flames.append(flame)
	_light = _lamp(Color("ff7a30"), Vector3(0, 0.34, 0), 1.2, 0.9)
	var embers := Effects.embers()
	embers.position.y = 0.225
	embers.scale = Vector3.ONE * 0.55
	embers.amount = 40
	Quality.only(embers, "scenery")
	add_child(embers)
	var smoke_ := _plume()
	Quality.only(smoke_, "scenery")
	add_child(smoke_)
	_fountain = _bombs()
	add_child(_fountain)


## Something large died here long ago.
func _bones() -> void:
	var bone := StandardMaterial3D.new()
	bone.albedo_color = Color("cdbb98")
	bone.roughness = 0.7
	for side: int in [1, -1]:
		var along := 0.62 if side > 0 else 0.70
		for i in 8:
			var at := _beside(side, along + i * 0.042, 0.115 + 0.018 * sin(i * 0.6))
			var next := _beside(side, along + i * 0.042 + 0.02, 0.115)
			var way := (next - at).normalized()
			var across := Vector3.UP.cross(way).normalized()
			var big := 1.15 * sin(PI * (i + 1.6) / 10.0)
			Look._shape(self, Shapes.stone(Vector3(0.011, 0.009, 0.011) * (0.5 + 0.5 * big), i, 0.4), bone, at + Vector3(0, 0.012, 0))
			for wing: int in [-1, 1]:
				Look._shape(self, Shapes.horn([at + Vector3(0, 0.014, 0), at + across * wing * 0.030 * big + Vector3(0, 0.052 * big, 0), at + across * wing * 0.040 * big + Vector3(0, 0.028 * big, 0) + way * 0.006, at + across * wing * 0.022 * big + Vector3(0, -0.004, 0) + way * 0.012], 0.0052 * big, 7), bone)


## Smoke that the fire lights from below.
func _plume() -> GPUParticles3D:
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3.UP
	how.spread = 9
	how.initial_velocity_min = 0.07
	how.initial_velocity_max = 0.12
	how.gravity = Vector3(0.012, 0.012, 0)
	how.turbulence_enabled = true
	how.turbulence_noise_strength = 0.25
	how.turbulence_noise_scale = 1.8
	how.scale_min = 0.5
	how.scale_curve = Effects._curve([Vector2(0, 0.25), Vector2(1, 1)])
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	how.emission_sphere_radius = 0.035
	var colors := Gradient.new()
	colors.set_color(0, Color(1.0, 0.32, 0.08, 0.0))
	colors.set_color(1, Color(0.24, 0.22, 0.30, 0.0))
	colors.add_point(0.1, Color(1.1, 0.34, 0.10, 0.6))
	colors.add_point(0.35, Color(0.34, 0.22, 0.24, 0.42))
	how.color_ramp = GradientTexture1D.new()
	(how.color_ramp as GradientTexture1D).gradient = colors
	var out := Effects._particles(how, Effects._paint(Color.WHITE, 1.0, false), 44, 5.0, 0.3)
	out.preprocess = 4.5
	out.position.y = 0.24
	out.visibility_aabb = AABB(Vector3(-0.5, -0.1, -0.5), Vector3(1, 1.4, 1))
	out.add_to_group(Calm.AIR)
	return out


## Glowing rocks that fly out of the crater while it erupts.
func _bombs() -> GPUParticles3D:
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3.UP
	how.spread = 24
	how.initial_velocity_min = 0.7
	how.initial_velocity_max = 1.6
	how.gravity = Vector3(0, -2.4, 0)
	how.scale_min = 0.3
	how.scale_curve = Effects._falling()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	how.emission_sphere_radius = 0.03
	var out := Effects._particles(how, Effects._streaks(Color("ff6a1c")), 130, 1.05, 0.021)
	out.draw_pass_1 = Effects._streak
	out.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	out.emitting = false
	out.position.y = 0.215
	out.visibility_aabb = AABB(Vector3(-0.7, -0.5, -0.7), Vector3(1.4, 1.3, 1.4))
	return out


func poke(_from: Vector3, _way: Vector3) -> void:
	sounded.emit("ember", 0.0, randf_range(0.9, 1.1))
	stir(0.8)


func _stir(power: float) -> void:
	_flare = minf(_flare + 1.4 * power, 2.0)
	_burning = 0.5 + 0.9 * power
	_fountain.emitting = true


func _process(delta: float) -> void:
	_time += delta * Calm.pace
	awake = move_toward(awake, 0, delta * 0.35)
	_flare = lerpf(_flare, 0, 1 - exp(-1.3 * delta))
	_burning -= delta
	if _burning < 0 and _fountain.emitting:
		_fountain.emitting = false
	for i in _flames.size():
		_flames[i].set_instance_shader_parameter("high", 1.0 + 0.1 * sin(_time * (3.1 + i) + i * 2) + _flare * 0.75)
	_light.light_energy = (0.9 * (1 + 0.16 * sin(_time * 9.1) + 0.12 * sin(_time * 14.7 + 1)) + _flare * 1.6) * Calm.light
	for one in _paints:
		one.set_shader_parameter("hot", 0.4 + _flare)
