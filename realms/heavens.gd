class_name Heavens
extends Realm
## A piece of night sky: planets go around their sun over a whirl of clouds, in which lightning flickers. A click
## winds the planets up. White spells call the lightning.

## Clouds as many thin sheets on top of each other. Each shows what is higher than itself.
const CLOUDS := "
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float flash = 0.0;
uniform vec2 flash_at = vec2(0.0);
instance uniform float level = 0.0;
varying vec2 at;
void vertex() { at = VERTEX.xz; }
void fragment() {
	float far = length(at) / 0.36;
	float turn = atan(at.y, at.x) / 6.2831853;
	// Arms that wind towards the middle, faster inside
	float wind = TIME * 0.012 + 0.32 * log(far + 0.12);
	vec2 whirl = vec2((turn + wind) * 2.0, far * 0.55 - TIME * 0.008);
	mat2 r = mat2(vec2(cos(TIME * 0.05), sin(TIME * 0.05)), vec2(-sin(TIME * 0.05), cos(TIME * 0.05)));
	float big = texture(noise, whirl).r;
	float fine = texture(noise, r * at * 2.4).r * 0.65 + texture(noise, r * at * 5.2 + 0.4).r * 0.4;
	float high = big * 0.62 + fine * 0.5 - 0.10;
	high *= smoothstep(1.0, 0.72, far) * mix(0.35, 1.0, smoothstep(0.08, 0.42, far));
	float body = smoothstep(level * 0.62 + 0.06, level * 0.62 + 0.26, high);
	vec3 low = vec3(0.20, 0.24, 0.52);
	vec3 top = vec3(0.93, 0.93, 1.0);
	ALBEDO = mix(low, top, smoothstep(0.0, 0.85, level * 0.8 + (high - level * 0.62) * 0.4));
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float near = exp(-pow(length(at - flash_at) / 0.13, 2.0));
	EMISSION = vec3(0.10, 0.12, 0.30) * (1.0 - level) + vec3(0.65, 0.75, 1.0) * flash * near * 2.6 * (1.1 - level);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = body * 0.5;
}"
## A whirl to look into.
const GATE := "
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float wild = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float far = length(p);
	float turn = atan(p.y, p.x) / 6.2831853;
	float a = texture(noise, vec2(turn + 0.6 * log(far + 0.05) + TIME * 0.05, 0.35 * log(far + 0.05) + TIME * 0.11)).r;
	float b = texture(noise, vec2(turn * 2.0 - 0.4 * log(far + 0.05) - TIME * 0.04, 0.5 * log(far + 0.05) + TIME * 0.17)).r;
	float light = smoothstep(0.35, 0.85, a * 0.6 + b * 0.5);
	vec3 color = mix(vec3(0.03, 0.02, 0.16), vec3(0.18, 0.45, 1.0), light);
	color = mix(color, vec3(0.95, 0.85, 1.0), smoothstep(0.6, 1.0, light) * 0.8 + smoothstep(0.35, 0.0, far) * 0.7);
	ALBEDO = color * (1.1 + 1.2 * wild);
	ALPHA = smoothstep(0.98, 0.9, far);
}"
## A ring in the air where a planet goes.
const WAY := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform float far = 0.1;
uniform vec3 color : source_color = vec3(0.95, 0.75, 0.4);
varying vec2 at;
void vertex() { at = VERTEX.xz; }
void fragment() {
	float off = abs(length(at) - far);
	float soft = fwidth(off) * 1.2 + 0.0002;
	float dash = 0.5 + 0.5 * smoothstep(0.35, 0.45, abs(fract(atan(at.y, at.x) / 6.2831853 * 60.0) - 0.5));
	ALBEDO = color * smoothstep(soft + 0.0007, 0.0007, off) * 0.35 * dash;
}"
const BOLT := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform float bright = 0.0;
void fragment() {
	float across = clamp(1.0 - abs(UV.x - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = mix(vec3(0.25, 0.4, 1.0) * pow(across, 1.5), vec3(3.0), smoothstep(0.72, 0.9, across)) * bright;
}"
const USUAL := 0.35
const LAYERS := 12
const SUN := 0.225
## Distance, size, colour, speed, and how its way leans
const ALL: Array = [[0.075, 0.0125, "e8b27a", 2.4, 0.10], [0.118, 0.0175, "4fb3e6", 1.5, -0.12], [0.165, 0.0150, "e0563f", 1.0, 0.08], [0.225, 0.0255, "e3c48a", 0.55, -0.05], [0.282, 0.0165, "7fe0d4", 0.38, 0.11]]

var _ways: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _moon: Node3D
var _sun: ShaderMaterial
var _cloud: ShaderMaterial
var _bolt := MeshInstance3D.new()
var _bolt_paint: ShaderMaterial
var _way_out: ShaderMaterial
var _light: OmniLight3D
var _speed := USUAL
var _flash := 0.0
var _wait := 2.0


func _build() -> void:
	_cloud = Look._shader(CLOUDS, {"noise": smoke()})
	var sheet := Shapes.turned([Vector2(0.36, 0), Vector2(0, 0)], 48)
	for i in LAYERS:
		var level := float(i) / (LAYERS - 1)
		var one := _glow(sheet, _cloud, Vector3(0, 0.012 + 0.074 * level, 0))
		one.set_instance_shader_parameter("level", level)
		one.sorting_offset = level
		if i % 2:
			Quality.only(one, Quality.FROM_MEDIUM)
	_sun = Look._shader("
shader_type spatial;
render_mode unshaded;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 at;
void vertex() { at = NORMAL; }
void fragment() {
	float a = texture(noise, at.xy * 0.6 + TIME * 0.02).r * texture(noise, at.zy * 0.9 - TIME * 0.03).r * 4.0;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(3.0, 1.9, 0.7), vec3(2.6, 0.7, 0.1), clamp(a * 0.7 + edge * 0.6 - 0.3, 0.0, 1.0));
}", {"noise": smoke()})
	_glow(_ball(0.034), _sun, Vector3(0, SUN, 0))
	var halo := QuadMesh.new()
	halo.size = Vector2.ONE * 0.24
	var shine := Effects._paint(Color("ff9c3a"), 0.75, true)
	shine.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_glow(halo, shine, Vector3(0, SUN, 0))
	for i in ALL.size():
		var one: Array = ALL[i]
		var way := Node3D.new()
		way.position.y = SUN
		way.rotation = Vector3(one[4], 0, one[4] * 0.7)
		add_child(way)
		_ways.append(way)
		var disc := PlaneMesh.new()
		disc.size = Vector2.ONE * (one[0] * 2 + 0.02)
		_glow(disc, Look._shader(WAY, {"far": one[0]}), Vector3.ZERO, way)
		var arm := Node3D.new()
		arm.rotation.y = i * 2.3
		way.add_child(arm)
		_arms.append(arm)
		var ball := _part(_ball(one[1]), _planet(Color(one[2]), i), Vector3(one[0], 0, 0), arm)
		ball.rotation.z = 0.4
		if i == 3:
			var ring := _glow(Shapes.turned([Vector2(0.052, 0), Vector2(0.033, 0)], 64), _belt(), Vector3(one[0], 0, 0), arm)
			ring.rotation = Vector3(0.45, 0, 0.2)
		if i == 1:
			_moon = Node3D.new()
			_moon.position = Vector3(one[0], 0, 0)
			_part(_ball(0.005), _matte(Color("dcdce4")), Vector3(0.0275, 0.004, 0), _moon)
			arm.add_child(_moon)
	_raise_gate()
	_bolt_paint = Look._shader(BOLT)
	_bolt.material_override = _bolt_paint
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.layers = 2
	_bolt.hide()
	add_child(_bolt)
	_light = _lamp(Color("ffb45e"), Vector3(0, SUN, 0), 0.75, 0.4)
	var stars := Effects.dust(Color("cfe0ff"))
	var how: ParticleProcessMaterial = stars.process_material
	how.emission_box_extents = Vector3(0.3, 0.17, 0.3)
	stars.amount = 46
	stars.position = Vector3(0, 0.24, 0)
	Quality.only(stars, Quality.FROM_MEDIUM)
	add_child(stars)


## A ring of stone with a way to somewhere else in it, and broken pillars around it.
func _raise_gate() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("8d90b8")
	stone.roughness = 0.8
	stone.uv1_triplanar = true
	var gate := Node3D.new()
	gate.position = _beside(1, 0.80, 0.125)
	gate.basis = basis.inverse() * Basis(Vector3.UP, 0.12)
	add_child(gate)
	const HIGH := 0.088
	const BLOCKS := 15
	for i in BLOCKS:
		var angle := TAU * (i + 0.5) / BLOCKS
		var block := BoxMesh.new()
		block.size = Vector3(0.022, 0.0305, 0.026) * (1 + 0.12 * sin(i * 5.0))
		var part := Look._shape(gate, block, stone, Vector3(cos(angle), sin(angle), 0) * 0.082 + Vector3(0, HIGH, 0))
		part.rotation.z = angle
	for side: int in [-1, 1]:
		Look._shape(gate, Shapes.stone(Vector3(0.034, 0.016, 0.026), 60 + side, 0.3), stone, Vector3(side * 0.047, 0.006, 0))
	_way_out = Look._shader(GATE, {"noise": smoke()})
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * 0.15
	_glow(sheet, _way_out, Vector3(0, HIGH, 0), gate)
	var pillar := Shapes.turned([Vector2(0.0145, -0.01), Vector2(0.0145, 0.006), Vector2(0.0145, 0.006), Vector2(0.0105, 0.009), Vector2(0.0092, 0.05), Vector2(0.0092, 0.05), Vector2(0.0135, 0.053), Vector2(0.0135, 0.059), Vector2(0.0135, 0.059), Vector2(0, 0.059)], 14)
	for one: Array in [[1, 0.94, 0.13, 1.5], [1, 0.655, 0.125, 0.9], [-1, 0.70, 0.125, 1.1], [-1, 0.79, 0.135, 1.6], [-1, 0.89, 0.125, 1.35]]:
		var post := Look._shape(self, pillar, stone, _beside(one[0], one[1], one[2]))
		post.scale.y = one[3]
	var fallen := Look._shape(self, pillar, stone, _beside(-1, 0.84, 0.20) + Vector3(0, 0.012, 0))
	fallen.rotation = Vector3(PI / 2, 0.8, 0)


## Bands or spots, and a thin shine at its edge.
static func _planet(color: Color, number: int) -> ShaderMaterial:
	return Look._shader("
shader_type spatial;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color;
uniform float own;
varying vec3 at;
void vertex() { at = NORMAL; }
void fragment() {
	float spots = texture(noise, vec2(atan(at.z, at.x) / 6.2831853, at.y * 0.5) + own * 0.31).r;
	float bands = texture(noise, vec2(own * 0.7 + spots * 0.05, at.y * 0.9)).r;
	float seen = mix(spots, bands, step(2.5, own));
	ALBEDO = mix(color * 0.35, min(color * 1.25, vec3(1.0)), smoothstep(0.3, 0.7, seen));
	if (own == 1.0) ALBEDO = mix(vec3(0.02, 0.16, 0.42), vec3(0.20, 0.42, 0.10), smoothstep(0.52, 0.56, spots)) + smoothstep(0.75, 0.9, abs(at.y));
	EMISSION = color * (0.10 + 0.55 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0));
	ROUGHNESS = 0.6;
}", {"noise": smoke(), "color": color, "own": float(number)})


static func _belt() -> ShaderMaterial:
	return Look._shader("
shader_type spatial;
render_mode cull_disabled;
varying float far;
void vertex() { far = length(VERTEX.xz); }
void fragment() {
	float t = (far - 0.033) / 0.019;
	float bands = 0.6 + 0.4 * sin(t * 40.0) * sin(t * 17.0 + 1.0);
	ALBEDO = vec3(0.85, 0.68, 0.45) * bands;
	EMISSION = ALBEDO * 0.2;
	ALPHA = (0.45 + 0.5 * bands) * smoothstep(0.0, 0.08, t) * smoothstep(1.0, 0.92, t) * (1.0 - 0.8 * smoothstep(0.05, 0.03, abs(t - 0.62)));
}")


## A crooked line of light from the sun's height down into the clouds.
func _strike() -> void:
	var angle := randf() * TAU
	var from := Vector3(cos(angle) * 0.10, 0.30, sin(angle) * 0.10)
	var to := Vector3(cos(angle + 0.7) * 0.25, 0.03, sin(angle + 0.7) * 0.25)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := (global_basis.inverse() * get_viewport().get_camera_3d().global_basis.x) if get_viewport().get_camera_3d() else Vector3.RIGHT
	var points: Array[Vector3] = []
	for i in 12:
		var t := i / 11.0
		points.append(from.lerp(to, t) + Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)) * 0.026 * sin(t * PI))
	var lines: Array = [[points, 0.0085]]
	for k: int in [4, 7]:
		var branch: Array[Vector3] = [points[k]]
		for i in 4:
			branch.append(branch[-1] + Vector3(randf_range(-0.035, 0.035), -0.02, randf_range(-0.035, 0.035)))
		lines.append([branch, 0.004])
	for line: Array in lines:
		for i in line[0].size() - 1:
			var a: Vector3 = line[0][i]
			var b: Vector3 = line[0][i + 1]
			var wide: float = line[1]
			for p: Array in [[a, -1], [a, 1], [b, 1], [a, -1], [b, 1], [b, -1]]:
				tool.set_uv(Vector2(0.5 + 0.5 * p[1], 0))
				tool.add_vertex(p[0] + side * wide * p[1])
	_bolt.mesh = tool.commit()
	_bolt.show()
	_flash = 1.0
	_cloud.set_shader_parameter("flash_at", Vector2(to.x, to.z))
	_sparks.sparks(to + Vector3(0, 0.05, 0), Color("a9c4ff"), 10, 0.3, 0.007)


func poke(_from: Vector3, _way: Vector3) -> void:
	_speed = minf(_speed + 5.0, 16.0)
	sounded.emit("tap", 2.0, 1.5)
	sounded.emit("pluck", -4.0, pow(2, [12, 15, 19, 24][randi() % 4] / 12.0))
	_strike()


func _stir(power: float) -> void:
	_speed = minf(_speed + 6.0 * power, 16.0)
	_wait = 0.0


func _process(delta: float) -> void:
	_time += delta
	awake = move_toward(awake, 0, delta * 0.35)
	_speed = lerpf(_speed, USUAL, 1 - exp(-0.9 * delta))
	for i in _arms.size():
		_arms[i].rotation.y += delta * _speed * ALL[i][3]
	_moon.rotation.y += delta * _speed * 5
	_wait -= delta
	if _wait < 0:
		if awake > 0.1:
			_strike()
			_wait = randf_range(0.18, 0.4)
		else:
			# Only a glow deep in the clouds
			var angle := randf() * TAU
			_cloud.set_shader_parameter("flash_at", Vector2(cos(angle), sin(angle)) * randf_range(0.08, 0.27))
			_flash = randf_range(0.25, 0.5)
			_wait = randf_range(1.5, 4.5)
	_flash = move_toward(_flash, 0, delta * 2.6)
	_cloud.set_shader_parameter("flash", _flash * _flash)
	_bolt_paint.set_shader_parameter("bright", _flash)
	_way_out.set_shader_parameter("wild", awake)
	if _flash < 0.05:
		_bolt.hide()
	_light.light_energy = 0.4 + _flash * 1.0
