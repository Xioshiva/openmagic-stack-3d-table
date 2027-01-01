class_name Lagoon
extends Realm
## A pond with fish, lilies and a tree in blossom. Its water falls off the island. A click makes rings on the
## water, and blue spells make all the fish jump.

const WIDE := 0.262
const WATER := "
shader_type spatial;
uniform sampler2D noise : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float wide = 0.262;
// Where drops fell, and how long ago: x, z, seconds
uniform vec3 drops[8];
varying vec2 at;
void vertex() { at = VERTEX.xz; }
void fragment() {
	vec2 tilt = (texture(noise, at * 2.6 + vec2(TIME * 0.02, TIME * 0.013)).rg + texture(noise, at * 4.4 - vec2(TIME * 0.017, -TIME * 0.02)).rg - 1.0) * 0.4;
	float foam = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 from = at - drops[i].xy;
		float far = length(from);
		float age = drops[i].z;
		float front = age * 0.11;
		float wave = sin((far - front) * 300.0) * exp(-pow((far - front) / 0.02, 2.0)) * exp(-age * 1.5);
		tilt += from / max(far, 0.001) * wave * 0.9;
		foam += max(wave, 0.0) * 0.3;
	}
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float deep = smoothstep(wide, wide * 0.45, length(at));
	// Light that the waves gather on the ground
	float net = pow(1.0 - abs(tilt.x + tilt.y), 14.0);
	ALBEDO = mix(vec3(0.05, 0.36, 0.33), vec3(0.006, 0.075, 0.115), deep) + foam;
	ALPHA = mix(mix(0.45, 0.82, deep), 0.95, edge);
	ROUGHNESS = 0.05;
	SPECULAR = 0.7;
	EMISSION = mix(vec3(0.01, 0.11, 0.10), vec3(0.0, 0.035, 0.055), deep) * (1.0 + net) + foam * 0.12;
}"
const FALLS := "
shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
void fragment() {
	float side = abs(UV.x - 0.5) * 2.0;
	float fall = smoothstep(0.0, 0.05, COLOR.r);
	float a = texture(noise, vec2(UV.x * 0.8, UV.y * mix(1.6, 0.5, fall) - TIME * mix(0.25, 0.55, fall))).r;
	float b = texture(noise, vec2(UV.x * 2.1 + 0.3, UV.y * mix(2.4, 0.7, fall) - TIME * mix(0.35, 0.8, fall))).r;
	float strands = smoothstep(0.36, 0.72, a * 0.5 + b * 0.5);
	float white = strands * mix(0.45, 1.0, fall) + smoothstep(0.1, 0.0, abs(COLOR.r - 0.02)) * 0.4;
	ALBEDO = mix(vec3(0.03, 0.27, 0.32), vec3(0.86, 0.97, 1.0), clamp(white, 0.0, 1.0));
	EMISSION = ALBEDO * 0.22;
	ROUGHNESS = 0.12;
	ALPHA = (0.5 + 0.45 * white) * smoothstep(1.0, 0.72, side + (a - 0.5) * 0.7) * (1.0 - smoothstep(0.45, 1.0, COLOR.r + (b - 0.5) * 0.5)) * smoothstep(0.0, 0.03, UV.y);
}"
const RAINBOW := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float far = length(p);
	float t = clamp((0.96 - far) / 0.17, 0.0, 1.0);
	vec3 color = clamp(abs(mod(t * 5.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	float band = smoothstep(0.0, 0.25, t) * smoothstep(1.0, 0.75, t);
	ALBEDO = color * band * (0.75 + 0.25 * sin(TIME * 0.7)) * smoothstep(0.0, 0.35, p.y) * 0.17;
}"

var _water: ShaderMaterial
var _drops: Array[Vector3] = []
var _next := 0
var _fish: Array[Node3D] = []
var _tails: Array[Node3D] = []
## From 0 to 1, how far a jump has gone.
var _jump: Array[float] = []
var _along: Array[float] = []
var _pads: Array[Node3D] = []
var _boat := Node3D.new()


func _build() -> void:
	for i in 8:
		_drops.append(Vector3(0, 0, 99))
	_water = Calm.shader(WATER, {"noise": _ripples(), "wide": WIDE})
	_glow(Shapes.turned([Vector2(WIDE, 0.0075), Vector2(0, 0.0075)], 64), _water)
	var falls := Calm.shader(FALLS, {"noise": smoke()})
	for one: Array in [[0.0, 0.13], [0.95, 0.075], [-0.95, 0.075]]:
		_glow(_stream(one[0], WIDE - 0.05, one[1], 0.62, 0.0085), falls)
		var mist := _mist()
		mist.position = Vector3(sin(one[0]), -0.6, cos(one[0])) * Vector3(0.46, 0.5, 0.46)
		Quality.only(mist, "scenery")
		add_child(mist)
	var bow := QuadMesh.new()
	bow.size = Vector2(0.62, 0.31)
	bow.center_offset.y = 0.155
	Quality.only(_glow(bow, Calm.shader(RAINBOW), Vector3(0, -0.03, 0.27)), "scenery")
	for i in 26:
		var angle := i * TAU / 26 + 0.1 * sin(i * 3.0)
		# Open where the water leaves
		if minf(absf(angle_difference(angle, 0)), minf(absf(angle_difference(angle, 0.95)), absf(angle_difference(angle, -0.95)))) < 0.2:
			continue
		var size := Vector3(0.028, 0.017, 0.022) * (0.7 + 0.5 * ((i * 7) % 5) / 4.0)
		var pebble := Look._shape(self, Shapes.stone(size, i + 50, 0.3), _matte(Color("8b8a86").darkened(0.36 * ((i * 3) % 4) / 3.0), 0.7), _on_land(sin(angle) * (WIDE + 0.006), cos(angle) * (WIDE + 0.006), -0.002))
		pebble.rotation.y = angle
	var leaf := _matte(Color("4f8a3c"), 0.45)
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	for one: Array in [[Vector2(-0.13, -0.07), 0.042], [Vector2(-0.085, -0.13), 0.03], [Vector2(0.16, 0.04), 0.038], [Vector2(0.115, 0.09), 0.026], [Vector2(-0.17, 0.03), 0.028], [Vector2(0.03, -0.18), 0.036], [Vector2(-0.05, 0.15), 0.03]]:
		var pad := _part(_pad(one[1]), leaf, Vector3(one[0].x, 0.01, one[0].y))
		pad.rotation.y = one[1] * 170
		_pads.append(pad)
	for i: int in [0, 2, 5]:
		_flower(_pads[i])
	for i in 5:
		_swimmer(Color(["f0803a", "f4e6d8", "ffc23a", "e2482e", "f7f2ea"][i]))
		_jump.append(1.0)
		_along.append(i * TAU / 5)
	_tree()
	_settle()
	_lamp(Color("8ff0ff"), Vector3(0, 0.2, 0.05), 0.7, 0.35)


static func _ripples() -> NoiseTexture2D:
	var out := NoiseTexture2D.new()
	out.width = 256
	out.height = 256
	out.seamless = true
	out.as_normal_map = true
	out.bump_strength = 5
	out.generate_mipmaps = true
	out.noise = FastNoiseLite.new()
	(out.noise as FastNoiseLite).frequency = 0.02
	return out


func _mist() -> GPUParticles3D:
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3.UP
	how.spread = 60
	how.initial_velocity_min = 0.03
	how.initial_velocity_max = 0.1
	how.gravity = Vector3(0, 0.02, 0)
	how.scale_min = 0.5
	how.alpha_curve = Effects._swell()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = Vector3(0.09, 0.02, 0.09)
	var out := Effects._particles(how, Effects._paint(Color(0.75, 0.92, 1.0, 0.11), 1.0, false), 16, 3.0, 0.26)
	out.preprocess = 3
	out.add_to_group(Calm.AIR)
	return out


## People live here: a village on the side of the table, and a boat on the pond.
func _settle() -> void:
	var places: Array[Transform3D] = []
	for one: Array in [[1, 0.80, 0.142, 0.2, 1.15], [1, 0.87, 0.20, 1.3, 1.0], [1, 0.735, 0.17, 1.7, 0.85], [1, 0.93, 0.15, -0.5, 1.2], [1, 0.79, 0.225, 2.6, 0.9], [-1, 0.86, 0.145, 0.6, 1.1], [-1, 0.93, 0.18, 1.9, 0.95], [-1, 0.77, 0.14, -0.4, 0.9], [-1, 0.70, 0.13, 1.2, 0.85]]:
		places.append(Transform3D(Basis(Vector3.UP, one[3]).scaled(Vector3.ONE * one[4] * 1.25), _beside(one[0], one[1], one[2])))
	add_child(Village.new(places, Transform3D(Basis(Vector3.UP, 0.1).scaled(Vector3.ONE * 1.6), _beside(1, 0.655, 0.145))))
	var wood := _matte(Color("7a4a2c"), 0.6)
	Look._shape(_boat, Shapes.loft([[-0.032, 0.006, 0.006, 0.007], [-0.018, 0.003, 0.0115, 0.009], [0.008, 0.003, 0.0115, 0.009], [0.028, 0.008, 0.004, 0.006], [0.036, 0.013, 0.0008, 0.002]]), wood)
	Look._shape(_boat, Shapes.turned([Vector2(0.0012, 0), Vector2(0.0008, 0.062)], 8), wood)
	var sail := SurfaceTool.new()
	sail.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in [Vector3(0, 0.016, 0.002), Vector3(0, 0.060, 0.002), Vector3(0.007, 0.018, 0.030), Vector3(0, 0.016, -0.002), Vector3(0.009, 0.018, -0.030), Vector3(0, 0.057, -0.002)]:
		sail.set_normal(Vector3.RIGHT)
		sail.add_vertex(p)
	var canvas := _matte(Color("f6e7c8"))
	canvas.cull_mode = BaseMaterial3D.CULL_DISABLED
	canvas.backlight_enabled = true
	canvas.backlight = Color("a08a60")
	Look._shape(_boat, sail.commit(), canvas)
	for part: MeshInstance3D in _boat.get_children():
		part.layers = 2
	add_child(_boat)


## A crooked tree with clouds of blossom, on the side of the table.
func _tree() -> void:
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color("5a3a2e")
	bark.roughness = 0.85
	bark.uv1_triplanar = true
	var root := Node3D.new()
	root.position = _on_land(-0.285, -0.12, 0.01)
	add_child(root)
	var trunk := [Vector3(0, 0, 0), Vector3(0.014, 0.05, 0.004), Vector3(-0.012, 0.105, 0.012), Vector3(0.018, 0.16, 0.0), Vector3(0.05, 0.215, 0.012)]
	Look._shape(root, Shapes.horn(trunk, 0.021, 12), bark)
	var ends: Array[Vector3] = [trunk[-1]]
	for one: Array in [[2, Vector3(-0.075, 0.165, 0.035), 0.010], [2, Vector3(-0.03, 0.18, -0.055), 0.009], [3, Vector3(0.10, 0.185, 0.045), 0.009], [3, Vector3(0.035, 0.225, -0.055), 0.008], [1, Vector3(0.075, 0.115, -0.03), 0.008]]:
		var from: Vector3 = trunk[one[0]]
		var end: Vector3 = one[1]
		Look._shape(root, Shapes.horn([from, from.lerp(end, 0.5) + Vector3(0, -0.012, 0), end], one[2], 8), bark)
		ends.append(end)
	for i in 5:
		var angle := i * TAU / 5
		Look._shape(root, Shapes.horn([Vector3(0, 0.022, 0), Vector3(sin(angle) * 0.022, 0.008, cos(angle) * 0.022), Vector3(sin(angle) * 0.045, -0.008, cos(angle) * 0.045)], 0.009, 8), bark)
	var chance := RandomNumberGenerator.new()
	chance.seed = 7
	var places: Array[Transform3D] = []
	var colors: Array[Color] = []
	for end in ends:
		for i in 95:
			var way := Vector3(chance.randfn(), chance.randfn(), chance.randfn()).normalized()
			var at := end + way * Vector3(0.056, 0.034, 0.056) * pow(chance.randf(), 0.3)
			var turned := Basis(Vector3.UP, chance.randf() * TAU) * Basis(Vector3.RIGHT, chance.randf_range(-0.9, 0.9))
			places.append(Transform3D(turned.scaled(Vector3.ONE * chance.randf_range(0.8, 1.35)), at))
			# Lighter where the light comes from
			colors.append(Color("d94f8a").lerp(Color("ffd9ea"), clampf(0.45 + way.y * 0.4 + chance.randf_range(-0.2, 0.2), 0, 1)))
	var petals := _matte(Color.WHITE, 0.75)
	petals.vertex_color_use_as_albedo = true
	petals.vertex_color_is_srgb = true
	petals.cull_mode = BaseMaterial3D.CULL_DISABLED
	petals.emission_enabled = true
	petals.emission = Color("ff7fb4")
	petals.emission_energy_multiplier = 0.09
	var blossom := _many(Shapes.star(5, 0.0042, 0.0098, 0.002), petals, places, colors)
	blossom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(blossom)
	# Petals that let go
	var how := ParticleProcessMaterial.new()
	how.gravity = Vector3(0, -0.035, 0)
	how.spread = 180
	how.initial_velocity_max = 0.02
	how.turbulence_enabled = true
	how.turbulence_noise_strength = 0.35
	how.turbulence_noise_scale = 1.5
	how.scale_min = 0.6
	how.alpha_curve = Effects._swell()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = Vector3(0.1, 0.03, 0.08)
	var falling := Effects._particles(how, Effects._paint(Color(1.0, 0.62, 0.8, 0.95), 0.9, false), 22, 5.0, 0.0095)
	falling.position.y = 0.17
	falling.preprocess = 5
	falling.add_to_group(Calm.AIR)
	Quality.only(falling, "scenery")
	root.add_child(falling)


## A round leaf with a cut.
static func _pad(radius: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 22:
		for c: Vector3 in [Vector3.ZERO, Vector3(radius, 0.0018, 0).rotated(Vector3.UP, 0.25 + (i + 1) * 0.262), Vector3(radius, 0.0018, 0).rotated(Vector3.UP, 0.25 + i * 0.262)]:
			tool.set_normal((Vector3.UP + c * 6).normalized())
			tool.add_vertex(c)
	return tool.commit()


func _flower(to: Node3D) -> void:
	var petal := Shapes.stone(Vector3(0.0058, 0.0155, 0.0029), 1, 0.0)
	for ring: Array in [[8, 0.0127, 1.05, "f3a9cf"], [6, 0.0076, 0.55, "ffd3e6"]]:
		var paint := _matte(Color(ring[3]), 0.6)
		for i: int in ring[0]:
			var turned := Basis(Vector3.UP, i * TAU / ring[0])
			var one := _part(petal, paint, turned * Vector3(0, 0.01, ring[1]), to)
			one.basis = turned * Basis(Vector3.RIGHT, ring[2])
	var heart := _matte(Color("ffd25a"))
	heart.emission_enabled = true
	heart.emission = Color("ffb52e")
	_part(_ball(0.0055), heart, Vector3(0, 0.01, 0), to)


func _swimmer(color: Color) -> void:
	var paint := _matte(color, 0.25)
	var fish := Node3D.new()
	# Looks along +Z
	var body := _part(Shapes.turned([Vector2(0, -0.017), Vector2(0.0018, -0.0135), Vector2(0.0044, -0.004), Vector2(0.0052, 0.004), Vector2(0.004, 0.011), Vector2(0.0016, 0.0155), Vector2(0, 0.0165)], 14), paint, Vector3.ZERO, fish)
	body.basis = Basis(Vector3.RIGHT, PI / 2)
	body.scale = Vector3(0.8, 1, 1.15)
	var tail := Node3D.new()
	tail.position.z = -0.0145
	var fin := PrismMesh.new()
	fin.size = Vector3(0.013, 0.013, 0.0009)
	var end := _part(fin, paint, Vector3(0, 0, -0.0045), tail)
	end.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.BACK, -PI / 2)
	fish.add_child(tail)
	var back := _part(fin, paint, Vector3(0, 0.0055, 0), fish)
	back.scale = Vector3(0.7, 0.5, 1)
	back.rotation.y = PI / 2
	for side: float in [-1, 1]:
		_part(_ball(0.0009), _matte(Color("0c0c10"), 0.2), Vector3(side * 0.0028, 0.0015, 0.011), fish)
	add_child(fish)
	_fish.append(fish)
	_tails.append(tail)


func _drop(at: Vector3) -> void:
	_drops[_next] = Vector3(at.x, at.z, 0)
	_next = (_next + 1) % _drops.size()


func poke(from: Vector3, way: Vector3) -> void:
	var hit: Variant = Plane(Vector3.UP, global_position.y + 0.0075).intersects_ray(from, way)
	if hit != null and to_local(hit).length() < WIDE + 0.02:
		_drop(to_local(hit).limit_length(WIDE * 0.95))
	sounded.emit("splash", 3.0, randf_range(0.9, 1.1))
	for i in _fish.size():
		if _jump[i] >= 1:
			_leap(i)
			break


func _stir(power: float) -> void:
	for i in _fish.size():
		if _jump[i] >= 1 and i < 1 + 5 * power:
			_leap(i, i * 0.13)


func _leap(i: int, later := 0.0) -> void:
	_jump[i] = -later
	_splash(_fish[i].position)


func _splash(at: Vector3) -> void:
	_drop(at)
	_sparks.sparks(Vector3(at.x, 0.012, at.z), Color("8fd8e8"), 12, 0.4, 0.009)


func _process(delta: float) -> void:
	awake = move_toward(awake, 0, delta * 0.35)
	delta *= Calm.pace
	_time += delta
	for i in _drops.size():
		_drops[i].z += delta
	_water.set_shader_parameter("drops", _drops)
	var sails := _time * 0.09
	_boat.position = Vector3(sin(sails) * 0.17, 0.008 + 0.0015 * sin(_time * 1.7), cos(sails) * 0.13 - 0.03)
	_boat.rotation = Vector3(0.05 * sin(_time * 1.3), sails + PI / 2, 0.07 * sin(_time * 0.9))
	for i in _pads.size():
		_pads[i].rotation.y += delta * 0.03 * (1 if i % 2 else -1)
	for i in _fish.size():
		var jumps := _jump[i] < 1
		_along[i] += delta * (1.5 if jumps else 0.3 + 0.12 * sin(_time * 0.7 + i * 2))
		var far := 0.15 + 0.06 * sin(_along[i] * 1.7 + i * 1.3)
		var at := Vector3(cos(_along[i]), 0, -sin(_along[i])) * far
		var up := 0.001
		var nose := 0.0
		if jumps:
			_jump[i] = minf(1, _jump[i] + delta / 0.75)
			var t := maxf(_jump[i], 0)
			up += sin(t * PI) * (0.13 + 0.02 * i)
			nose = -cos(t * PI) * 1.05
			if _jump[i] >= 1:
				_splash(at)
				sounded.emit("jump", 0.0, randf_range(0.9, 1.1))
		_fish[i].position = at + Vector3(0, up, 0)
		_fish[i].basis = (Basis(Vector3.UP, _along[i] + PI) * Basis(Vector3.RIGHT, nose) * Basis(Vector3.UP, 0.12 * sin(_time * 9 + i))).scaled(Vector3.ONE * 1.9)
		_tails[i].rotation.y = 0.5 * sin(_time * 9 + i - 1)
