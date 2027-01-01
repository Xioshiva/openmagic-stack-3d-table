class_name Whale
extends Node3D
## A whale made of night sky and stars, with a calf beside it. It looks along +Z.

const BODY := "
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, shadows_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 at;
float chance(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void vertex() {
	at = VERTEX;
	// The tail beats up and down, and the head hardly moves.
	float back = smoothstep(0.15, -0.45, VERTEX.z);
	float beat = sin(TIME * 1.5 + VERTEX.z * 5.0);
	VERTEX.y += beat * 0.055 * back * back;
	NORMAL = normalize(NORMAL + vec3(0.0, 0.0, -cos(TIME * 1.5 + VERTEX.z * 5.0) * 0.25 * back));
}
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - facing, 3.0);
	float cloud = texture(noise, at.zy * 1.7 + vec2(TIME * 0.01, at.x)).r;
	float cloud2 = texture(noise, at.zy * 3.9 + vec2(-TIME * 0.013, 0.4 + at.x)).r;
	vec3 deep = mix(vec3(0.010, 0.022, 0.085), vec3(0.09, 0.035, 0.19), cloud);
	deep += vec3(0.02, 0.22, 0.32) * pow(cloud2, 3.0) + vec3(0.32, 0.07, 0.26) * pow(cloud * cloud2 * 1.6, 3.0);
	float stars = 0.0;
	for (int i = 0; i < 2; i++) {
		vec3 grid = at * (52.0 + 46.0 * float(i));
		vec3 cell = floor(grid);
		float far = length(fract(grid) - 0.5 - (vec3(chance(cell), chance(cell + 5.0), chance(cell + 11.0)) - 0.5) * 0.5);
		stars += step(0.80, chance(cell + 2.0)) * smoothstep(0.24, 0.0, far) * (0.6 + 0.4 * sin(TIME * 2.4 + chance(cell) * 50.0));
	}
	// The light belly has furrows from the chin to the middle.
	float belly = smoothstep(-0.010, -0.050, at.y) * smoothstep(-0.20, 0.02, at.z);
	float furrow = 0.55 + 0.45 * smoothstep(0.15, 0.4, abs(fract(at.x * 75.0) - 0.5));
	vec3 light = deep + vec3(0.16, 0.36, 0.54) * belly * furrow * 0.4;
	light += vec3(1.0, 0.94, 0.82) * stars * 1.9 * (1.0 - 0.6 * belly);
	light += vec3(0.22, 0.70, 1.0) * edge * 0.9;
	ALBEDO = vec3(0.0);
	SPECULAR = 0.2;
	ROUGHNESS = 0.4;
	EMISSION = light;
	ALPHA = 0.94;
}"

var _fins: Array[Node3D] = []
var _calf := Node3D.new()
var _time := randf() * 9


func _init(with_calf := true) -> void:
	var paint := Calm.shader(BODY, {"noise": Realm.smoke()})
	# From the tail to the chin: [z, y, half its width, half its height]
	_add(Shapes.loft([[-0.42, 0.006, 0.006, 0.006], [-0.38, 0.005, 0.014, 0.017], [-0.28, 0.003, 0.028, 0.034], [-0.15, 0.002, 0.058, 0.062], [0.0, 0.0, 0.084, 0.084], [0.13, -0.002, 0.090, 0.088], [0.25, -0.006, 0.078, 0.076], [0.33, -0.012, 0.055, 0.053], [0.375, -0.016, 0.026, 0.026], [0.385, -0.017, 0.004, 0.004]], 32), paint, self)
	# The flukes, a small fin on the back and two long ones at the sides
	for side: int in [-1, 1]:
		_add(_blade([Vector3(0, 0.006, -0.385), Vector3(side * 0.055, 0.010, -0.425), Vector3(side * 0.125, 0.020, -0.475), Vector3(side * 0.150, 0.026, -0.515)], 0.034, 0.006), paint, self)
		var fin := Node3D.new()
		fin.position = Vector3(side * 0.070, -0.035, 0.135)
		add_child(fin)
		_add(_blade([Vector3.ZERO, Vector3(side * 0.07, -0.012, -0.03), Vector3(side * 0.15, -0.016, -0.085), Vector3(side * 0.20, -0.012, -0.145)], 0.030, 0.007), paint, fin)
		_fins.append(fin)
		var eye := _add(Realm._ball(0.0062), _light(Color("ffe9b0")), self)
		eye.position = Vector3(side * 0.063, -0.018, 0.275)
	_add(_blade([Vector3(0, 0.06, -0.13), Vector3(0, 0.088, -0.165), Vector3(0, 0.098, -0.195)], 0.022, 0.004, true), paint, self)
	if with_calf:
		_calf = Whale.new(false)
		_calf.scale = Vector3.ONE * 0.42
		add_child(_calf)


func _add(mesh: Mesh, paint: Material, to: Node3D) -> MeshInstance3D:
	var out := Look._shape(to, mesh, paint)
	out.layers = 2
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.extra_cull_margin = 0.1
	return out


static func _light(color: Color) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	out.albedo_color = color
	return out


## A fin along these points, `wide` where it begins, and pointed at its end.
static func _blade(points: Array, wide: float, thick: float, upright := false) -> ArrayMesh:
	const PARTS := 12
	const AROUND := 12
	var curve := Curve3D.new()
	for i in points.size():
		var way: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6
		curve.add_point(points[i], -way, way)
	var rings: Array[PackedVector3Array] = []
	for i in PARTS + 1:
		var t := float(i) / PARTS
		var middle := curve.sample_baked(t * curve.get_baked_length(), true)
		var along := (curve.sample_baked(minf(t + 0.03, 1) * curve.get_baked_length(), true) - curve.sample_baked(maxf(t - 0.03, 0) * curve.get_baked_length(), true)).normalized()
		var flat := (Vector3.BACK - along * along.z).normalized()
		var up := along.cross(flat)
		if up.dot(Vector3.RIGHT if upright else Vector3.UP) < 0:
			up = -up
		var size := pow(1 - t, 0.7) * (1 + 0.5 * sin(t * PI)) + 0.02
		var one := PackedVector3Array()
		for k in AROUND:
			var a := TAU * k / AROUND
			# Outwards from the end of the fin, whichever side it is on
			a *= signf(flat.cross(up).dot(along))
			one.append(middle + flat * cos(a) * wide * size + up * sin(a) * thick * size)
		rings.append(one)
	return Shapes.skin(rings)


func _process(delta: float) -> void:
	_time += delta * Calm.pace
	for i in _fins.size():
		_fins[i].rotation.z = (1 - 2 * i) * (0.18 + 0.3 * sin(_time * 1.1))
	if _calf.get_parent():
		_calf.position = Vector3(0.16 + 0.03 * sin(_time * 0.4), 0.10 + 0.035 * sin(_time * 0.7), -0.10 + 0.09 * sin(_time * 0.33))
