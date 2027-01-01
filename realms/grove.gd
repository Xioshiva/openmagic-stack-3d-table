class_name Grove
extends Realm
## An old tree on a hill, with lanterns that grow on it, fireflies, and standing stones around it. Only there if five
## play. A click lets the lanterns ring from the lowest to the highest, and green spells wake all of it.

const LEAVES := "
shader_type spatial;
render_mode cull_disabled;
uniform float awake = 0.0;
varying vec3 tint;
varying float inner;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	VERTEX += vec3(sin(TIME * 1.3 + root.x * 23.0 + root.y * 11.0), sin(TIME * 1.9 + root.z * 31.0), cos(TIME * 1.1 + root.z * 17.0)) * 0.0011 * (1.0 + 2.0 * awake);
	VERTEX *= 1.0 + 0.12 * awake;
	tint = COLOR.rgb;
	inner = COLOR.a;
}
void fragment() {
	ALBEDO = tint;
	EMISSION = tint * (0.06 + 0.7 * inner * (0.6 + 0.4 * sin(TIME * 0.8 + inner * 9.0)) + 0.9 * awake);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = tint * 0.5;
}"
const LANTERN := "
shader_type spatial;
uniform vec3 color : source_color = vec3(1.0, 0.72, 0.28);
instance uniform float lit = 0.0;
instance uniform float own = 0.0;
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float breath = 0.75 + 0.25 * sin(TIME * 1.4 + own * 2.1);
	ALBEDO = color * 0.4;
	EMISSION = color * (0.25 + facing * facing) * (0.9 * breath + 2.6 * lit);
	ROUGHNESS = 0.3;
}"
## Where the branches end: across, up, towards the table's outside, and how thick they begin.
const BRANCHES: Array = [[Vector3(-0.19, 0.33, 0.05), 0.022], [Vector3(0.20, 0.35, 0.02), 0.022], [Vector3(-0.08, 0.42, -0.13), 0.018], [Vector3(0.09, 0.45, -0.08), 0.018], [Vector3(0.02, 0.40, 0.15), 0.018],
	[Vector3(-0.14, 0.43, 0.10), 0.015], [Vector3(0.15, 0.44, 0.11), 0.015], [Vector3(0.0, 0.50, 0.01), 0.02], [Vector3(-0.21, 0.27, -0.09), 0.014], [Vector3(0.21, 0.29, -0.10), 0.014]]
## Which of twelve steps of an octave each lantern sounds
const NOTES: Array[int] = [0, 4, 7, 12, 16, 19, 24]

var _leaves: ShaderMaterial
var _lanterns: Array[Node3D] = []
var _light: OmniLight3D
var _flies: GPUParticles3D
var _lit := 0.0


func _build() -> void:
	var foot := _on_land(0, 0, 0.02)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color("4a3626")
	bark.roughness = 0.9
	bark.uv1_triplanar = true
	var root := Node3D.new()
	root.position = foot
	add_child(root)
	# Three trunks that grew into one
	for i in 3:
		var a := i * TAU / 3 + 0.4
		var side := Vector3(sin(a), 0, cos(a))
		Look._shape(root, Shapes.horn([side * 0.045, side * 0.034 + Vector3(0, 0.07, 0), side.rotated(Vector3.UP, 0.9) * 0.026 + Vector3(0, 0.15, 0), side.rotated(Vector3.UP, 1.8) * 0.022 + Vector3(0, 0.24, 0), side.rotated(Vector3.UP, 2.5) * 0.02 + Vector3(0, 0.34, 0)], 0.043, 14), bark)
	for one: Array in BRANCHES:
		var end: Vector3 = one[0]
		var from := Vector3(end.x * 0.12, 0.17 + 0.13 * fposmod(end.y * 9, 1.0), end.z * 0.12)
		Look._shape(root, Shapes.horn([from, from.lerp(end, 0.45) + Vector3(0, -0.025, 0), from.lerp(end, 0.8) + Vector3(0, 0.012, 0), end], one[1], 9), bark)
	# Roots that run down the hill, some of them as arches
	for i in 9:
		var a := i * TAU / 9 + 0.2 * sin(i * 5.0)
		var way := Vector3(sin(a), 0, cos(a))
		var far := 0.17 + 0.07 * fposmod(i * 0.618, 1.0)
		var high := 0.075 if i % 3 == 0 else 0.022
		var at := func(t: float) -> Vector3: return _on_land(way.x * far * t, way.z * far * t) - foot
		Look._shape(root, Shapes.horn([way * 0.028 + Vector3(0, 0.07, 0), at.call(0.35) + Vector3(0, high, 0), at.call(0.68) + Vector3(0, high * 0.5, 0), at.call(1.0) - Vector3(0, 0.014, 0)], 0.019, 9), bark)
	_leaves = Calm.shader(LEAVES)
	root.add_child(_canopy())
	_grow_lanterns(root, bark)
	_raise_stones()
	_light = _lamp(Color("ffe08a"), Vector3(0, 0.26, 0.08), 0.8, 0.4)
	_flies = _fireflies()
	Quality.only(_flies, "scenery")
	add_child(_flies)


func _canopy() -> MultiMeshInstance3D:
	var chance := RandomNumberGenerator.new()
	chance.seed = 21
	var places: Array[Transform3D] = []
	var colors: Array[Color] = []
	for one: Array in BRANCHES:
		for i in 170:
			var way := Vector3(chance.randfn(), chance.randfn(), chance.randfn()).normalized()
			var far := pow(chance.randf(), 0.3)
			var at: Vector3 = one[0] + way * Vector3(0.088, 0.046, 0.088) * far
			var turned := Basis(Vector3.UP, chance.randf() * TAU) * Basis(Vector3.RIGHT, chance.randf_range(-0.9, 0.9))
			places.append(Transform3D(turned.scaled(Vector3.ONE * chance.randf_range(0.8, 1.5)), at))
			# Lighter on top, and some glow from inside
			var color := Color("0f4630").lerp(Color("8fc93a"), clampf(0.30 + way.y * 0.45 + chance.randf_range(-0.2, 0.2), 0, 1)).srgb_to_linear()
			color.a = 1.0 if chance.randf() < 0.14 else 0.0
			colors.append(color)
	var out := _many(Shapes.star(3, 0.0055, 0.0142, 0.002), _leaves, places, colors)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	out.layers = 2
	return out


## Fruits that shine, on threads below the branches.
func _grow_lanterns(root: Node3D, thread: Material) -> void:
	var paint := Calm.shader(LANTERN)
	var fruit := Shapes.turned([Vector2(0, -0.026), Vector2(0.009, -0.022), Vector2(0.0158, -0.009), Vector2(0.0147, 0.0045), Vector2(0.0075, 0.0143), Vector2(0.0027, 0.0188), Vector2(0, 0.0195)], 14)
	var line := Shapes.turned([Vector2(0.0006, 0), Vector2(0.0006, 1)], 5)
	for i in NOTES.size():
		var end: Vector3 = BRANCHES[[8, 0, 9, 1, 4, 5, 6][i]][0]
		var long := 0.085 + 0.035 * fposmod(i * 0.618, 1.0)
		var hanging := Node3D.new()
		hanging.position = end + Vector3(0, -0.012, 0)
		root.add_child(hanging)
		_part(line, thread, Vector3(0, -long, 0), hanging).scale = Vector3(1, long, 1)
		_glow(fruit, paint, Vector3(0, -long, 0), hanging).set_instance_shader_parameter("own", float(i))
		_lanterns.append(hanging)


func _raise_stones() -> void:
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color("6f7a68")
	grey.roughness = 0.9
	grey.uv1_triplanar = true
	var sign_ := _matte(Color("0e1c0c"))
	sign_.emission_enabled = true
	sign_.emission = Color("8dff6a")
	sign_.emission_energy_multiplier = 1.6
	for one: Array in [[1, 0.90, 0.135, 0.085], [1, 0.78, 0.15, 0.065], [-1, 0.88, 0.14, 0.075], [-1, 0.76, 0.155, 0.09], [1, 0.99, 0.12, 0.05]]:
		var high: float = one[3]
		var at := _beside(one[0], one[1], one[2])
		# Their signs look at the table.
		var turned := Basis(Vector3.UP, atan2(-at.x * 0.4, -at.z))
		var stone := Look._shape(self, Shapes.stone(Vector3(0.019, high * 0.62, 0.011), int(high * 1000), 0.25), grey, at + Vector3(0, high * 0.45, 0))
		stone.basis = turned * Basis(Vector3.BACK, 0.1 * sin(high * 200))
		for i in 3:
			_glow(_ball(0.0028), sign_, Vector3(0.0055 * (i - 1), high * (0.28 - 0.12 * absf(i - 1)), -0.0112), stone)


func _fireflies() -> GPUParticles3D:
	var how := ParticleProcessMaterial.new()
	how.gravity = Vector3.ZERO
	how.spread = 180
	how.initial_velocity_max = 0.03
	how.turbulence_enabled = true
	how.turbulence_noise_strength = 0.3
	how.turbulence_noise_scale = 1.6
	how.scale_min = 0.5
	how.alpha_curve = Effects._swell()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = Vector3(0.26, 0.16, 0.24)
	var out := Effects._particles(how, Effects._paint(Color("d4ff6a"), 1.5, true), 46, 4.0, 0.013)
	out.position.y = 0.24
	out.preprocess = 4
	out.add_to_group(Calm.AIR)
	return out


func poke(_from: Vector3, _way: Vector3) -> void:
	_ring_all(4.0)


func _stir(power: float) -> void:
	_ring_all(lerpf(-8.0, 0.0, power))


## One lantern after the other.
func _ring_all(loud: float) -> void:
	for i in _lanterns.size():
		create_tween().tween_callback(_ring.bind(i, loud if i == 0 else loud - 8)).set_delay(i * 0.09)


func _ring(i: int, loud: float) -> void:
	var fruit: MeshInstance3D = _lanterns[i].get_child(1)
	sounded.emit("stone", loud, pow(2, NOTES[i] / 12.0) * 0.5)
	create_tween().tween_method(func(t: float) -> void: fruit.set_instance_shader_parameter("lit", t), 1.0, 0.0, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lit = 1.0
	_sparks.sparks(to_local(fruit.global_position), Color("ffc860"), 8, 0.22, 0.008)


func _process(delta: float) -> void:
	_time += delta * Calm.pace
	awake = move_toward(awake, 0, delta * 0.35)
	_lit = move_toward(_lit, 0, delta * 0.8)
	_light.light_energy = (0.38 + 0.05 * sin(_time * 1.2) + 0.8 * _lit * _lit) * Calm.light
	_leaves.set_shader_parameter("awake", awake)
	for i in _lanterns.size():
		_lanterns[i].rotation = Vector3(0.09 * sin(_time * 1.1 + i * 1.7), 0, 0.09 * sin(_time * 0.9 + i * 2.3))
