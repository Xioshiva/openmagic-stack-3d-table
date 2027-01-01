class_name Dragon
extends Node3D
## A long dragon that lives in the land around the cloth. It circles over the world of whoever's turn it is, and
## dives through the ground to get to the next one. The body follows the way the head went.

## It comes out of the ground or goes into it here.
signal broke_through(at: Vector3)

const LONG := 1.45
const THICK := 0.029
const POINTS := 40
const RINGS := 200
const SIDES := 14
## How far from the middle of each world it circles, how high, and how much it goes up and down there. In the
## water it swims.
const CIRCLES := {Island.SKY: Vector3(0.27, 0.17, 0.05), Island.WATER: Vector3(0.165, 0.008, 0.032), Island.CRYSTAL: Vector3(0.29, 0.16, 0.05), Island.FIRE: Vector3(0.27, 0.25, 0.022), Island.GROVE: Vector3(0.29, 0.20, 0.05)}
## What shines between its scales in each world.
const GLOWS := {Island.FIRE: Color("ff5a14"), Island.WATER: Color("18c8c0"), Island.CRYSTAL: Color("a45cff"), Island.SKY: Color("5c8cff"), Island.GROVE: Color("7be04a")}

const BODY := "
shader_type spatial;
render_mode cull_disabled;
uniform vec3 spine[40];
uniform vec3 ups[40];
uniform vec3 back : source_color = vec3(0.03, 0.38, 0.36);
uniform vec3 side_ : source_color = vec3(0.12, 0.72, 0.56);
uniform vec3 belly : source_color = vec3(0.96, 0.78, 0.42);
uniform vec3 fin : source_color = vec3(0.92, 0.36, 0.16);
uniform vec3 glow : source_color = vec3(0.1, 0.8, 0.75);
uniform float thick = 0.029;
varying float is_fin;
vec3 through(vec3 a, vec3 b, vec3 c, vec3 d, float t) {
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t);
}
vec3 on_way(float u) {
	float at = clamp(u, 0.0, 1.0) * 39.0;
	int i = min(int(at), 38);
	return through(spine[max(i - 1, 0)], spine[i], spine[i + 1], spine[min(i + 2, 39)], at - float(i));
}
void vertex() {
	float u = VERTEX.z;
	float at = u * 39.0;
	int i = min(int(at), 38);
	vec3 here = on_way(u);
	vec3 along = normalize(on_way(u - 0.004) - on_way(u + 0.004));
	vec3 up = normalize(mix(ups[i], ups[i + 1], at - float(i)));
	vec3 right = normalize(cross(up, along));
	up = cross(along, right);
	// A slim neck, a strong chest and a long tail
	float wide = thick * mix(0.8, 1.0, smoothstep(0.0, 0.2, u)) * pow(max(1.0 - u, 0.0), 0.62) * 1.12;
	is_fin = COLOR.r;
	if (is_fin > 0.5) {
		VERTEX = here + up * (wide * 0.86 + VERTEX.y * wide * (1.5 - 0.6 * u)) - along * VERTEX.y * wide * 0.8;
		NORMAL = right;
	} else {
		VERTEX = here + (right * VERTEX.x + up * VERTEX.y * 1.08) * wide;
		NORMAL = normalize(right * NORMAL.x + up * NORMAL.y);
	}
}
void fragment() {
	if (is_fin > 0.5) {
		float ray = 0.75 + 0.25 * sin(UV.y * 2513.0);
		ALBEDO = mix(back, fin, smoothstep(0.0, 0.7, UV.x)) * ray;
		EMISSION = fin * 0.12 * UV.x + glow * 0.12 * (1.0 - UV.x);
		ROUGHNESS = 0.5;
	} else {
		float around = UV.x * 20.0;
		float rows = UV.y * 125.0;
		float row = floor(rows);
		float x = fract(around + 0.5 * mod(row, 2.0)) - 0.5;
		float y = fract(rows);
		float seen = smoothstep(0.9, 0.3, fwidth(rows));
		// Pointed scales that lie over each other
		float edge = y - (1.0 - 3.2 * x * x) * 0.92;
		float gap = smoothstep(0.16, 0.0, abs(edge)) * seen;
		float dome = mix(0.85, mix(0.62, 1.25, smoothstep(0.0, 1.0, y)) - 1.2 * x * x, seen);
		float top = 1.0 - abs(UV.x - 0.5) * 2.0;
		vec3 color = mix(side_, back, smoothstep(0.45, 0.95, top)) * dome;
		float low = smoothstep(0.30, 0.22, top);
		float plate = 0.72 + 0.28 * smoothstep(0.0, 0.25, fract(UV.y * 62.0));
		color = mix(color, belly * plate, low);
		float slope = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		// Changes colour towards its edges, as a beetle does
		color = mix(color, vec3(0.75, 0.45, 0.85), slope * 0.2);
		ALBEDO = color * (1.0 - 0.55 * gap * (1.0 - low));
		EMISSION = ALBEDO * 0.16 + glow * (gap * 0.22 * (1.0 - low) + slope * 0.05);
		METALLIC = 0.12 * (1.0 - low);
		ROUGHNESS = 0.3;
		SPECULAR = 0.6;
		CLEARCOAT = 0.4;
		CLEARCOAT_ROUGHNESS = 0.2;
	}
}"
const EYE := "
shader_type spatial;
varying vec3 at;
void vertex() { at = NORMAL; }
void fragment() {
	// Looks to its own +X. A slit in amber.
	float slit = smoothstep(0.20, 0.12, abs(at.z) + abs(at.y) * 0.12) * step(0.0, at.x);
	float ring = smoothstep(0.95, 0.5, length(at.yz));
	vec3 amber = mix(vec3(0.55, 0.12, 0.0), vec3(1.0, 0.68, 0.10), ring);
	ALBEDO = mix(amber, vec3(0.01), slit);
	EMISSION = amber * (1.0 - slit) * 0.9;
	ROUGHNESS = 0.08;
}"

var _land: Island
var _world := Island.FIRE
var _goal := Island.FIRE
var _road: Curve3D
var _along := 0.0
var _angle := PI
var _time := randf() * 10
var _speed := 0.2
var _head_at := Vector3.ZERO
var _trail := PackedVector3Array()
var _was_above := true
var _paint: ShaderMaterial
var _head := Node3D.new()
var _jaw := Node3D.new()
var _whiskers: Array[Node3D] = []
var _glow: Color = GLOWS[Island.FIRE]
var _roar := 0.0
var _spine := PackedVector3Array()
var _breath: GPUParticles3D


func _init(land: Island) -> void:
	_land = land
	_paint = Calm.shader(BODY, {"thick": THICK})
	var body := Look._shape(self, _body(), _paint)
	body.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 2, 4))
	body.layers = 2
	add_child(_head)
	_build_head()
	for part: MeshInstance3D in _head.find_children("*", "MeshInstance3D", true, false):
		part.layers = 2
	_breath = _fire()
	_head.add_child(_breath)
	settle(_world)


static func _fire() -> GPUParticles3D:
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3(0, 0.1, 1)
	how.spread = 9
	how.initial_velocity_min = 0.35
	how.initial_velocity_max = 0.75
	how.gravity = Vector3(0, 0.25, 0)
	how.damping_min = 0.4
	how.damping_max = 0.7
	how.scale_min = 0.5
	how.scale_curve = Effects._curve([Vector2(0, 0.25), Vector2(0.4, 1), Vector2(1, 0.2)])
	var colors := Gradient.new()
	colors.set_color(0, Color(1.0, 0.95, 0.7, 0.9))
	colors.set_color(1, Color(0.5, 0.03, 0.01, 0.0))
	colors.add_point(0.25, Color(1.0, 0.55, 0.12, 0.7))
	colors.add_point(0.6, Color(0.9, 0.16, 0.03, 0.4))
	how.color_ramp = GradientTexture1D.new()
	(how.color_ramp as GradientTexture1D).gradient = colors
	var out := Effects._particles(how, Effects._paint(Color.WHITE, 1.6, true), 120, 0.7, 0.075)
	out.one_shot = true
	out.explosiveness = 0.15
	out.emitting = false
	out.position = Vector3(0, -0.004, 0.058)
	out.visibility_aabb = AABB(Vector3.ONE * -0.8, Vector3.ONE * 1.6)
	return out


## Puts it over this world at once.
func settle(world: int) -> void:
	_world = world
	_goal = world
	_road = null
	_trail.clear()
	for i in 330:
		_trail.append(_circling(_angle + (330 - i) * 0.005 / _circle().x, 0.0))
	_head_at = _trail[-1]
	_follow(0.0)


## It goes there, the way turns go.
func visit(world: int) -> void:
	_goal = world


## The mouth opens for a moment, and breathes out what the world here is made of.
func roar() -> void:
	_roar = 1.0
	_breath.restart()


## The world it is in.
func at_home() -> int:
	return _world


func head() -> Vector3:
	return _head_at


## Whether this ray meets it.
func touched(from: Vector3, way: Vector3) -> bool:
	var a := to_local(from)
	for i in range(0, POINTS - 4, 2):
		if Geometry3D.get_closest_point_to_segment(_spine[i], a, a + way * 10).distance_to(_spine[i]) < THICK * 1.5:
			return true
	return false


func _circling(angle: float, time: float) -> Vector3:
	var middle := _land.corner(_world)
	var how := _circle()
	var far := how.x * (1 + 0.08 * sin(time * 0.31))
	return Vector3(middle.x + cos(angle) * far, how.y + how.z * sin(angle * 2 + time * 0.4 + _world), middle.y + sin(angle) * far)


func _circle() -> Vector3:
	return CIRCLES[_world]


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_time += delta * Calm.pace
	_roar = move_toward(_roar, 0, delta * 0.8)
	if _road:
		_speed = lerpf(_speed, 0.95, 1 - exp(-2.5 * delta))
		_along += _speed * delta
		_head_at = _road.sample_baked(_along, true)
		if _along >= _road.get_baked_length():
			_road = null
			_world = _next(_world)
			var from := Vector2(_head_at.x, _head_at.z) - _land.corner(_world)
			_angle = from.angle()
	else:
		_speed = lerpf(_speed, 0.6 if _goal != _world else 0.17 + 0.05 * sin(_time * 0.5), 1 - exp(-1.5 * delta))
		var before := _angle
		# It is never late for the next turn.
		_angle -= _speed / _circle().x * delta * (Calm.pace if _goal == _world else 1.0)
		_head_at = _head_at.lerp(_circling(_angle, _time), 1 - exp(-6 * delta))
		if _goal != _world:
			# Leaves where the way to the next world begins.
			var leave := (-_land.corner(_world)).angle() + PI / 4
			if absf(angle_difference(before, leave)) < 0.35 and angle_difference(_angle, leave) >= -0.05:
				_set_out()
	var here := Vector2(_head_at.x, _head_at.z)
	var above := _land.shape.beside(here) < 0 or _head_at.y > _land.height(here)
	if above != _was_above:
		_was_above = above
		broke_through.emit(_head_at)
	if _trail[-1].distance_to(_head_at) > 0.0035:
		_trail.append(_head_at)
		if _trail.size() > 900:
			_trail = _trail.slice(_trail.size() - 560)
	_glow = _glow.lerp(GLOWS[_world], 1 - exp(-1.2 * delta))
	_follow(delta)


## The world after this one, the way turns go.
func _next(world: int) -> int:
	var order := _land.shape.order
	return order[(order.find(world) + 1) % order.size()]


## From one world to the next, along the cloth. Past a player it goes over the edge, below the ground, and out again.
func way_from(world: int) -> Array[Vector3]:
	const STEP := 0.14
	var out: Array[Vector3] = []
	var to := _next(world)
	var angle := _land.corner(world).angle()
	var end := angle + fposmod(_land.corner(to).angle() - angle, TAU)
	while angle < end:
		var way := Vector2.from_angle(angle)
		var high := 1.0
		for seat in _land.shape.seats:
			var own := seat.affine_inverse() * (Vector3(way.x, 0, way.y) * _land.rim(angle))
			if own.z > 0.3:
				high = minf(high, smoothstep(0.54, 1.0, absf(own.x)))
		var at := way * (_land.rim(angle) + lerpf(0.042, 0.06, high))
		out.append(Vector3(at.x, lerpf(-0.073, 0.155, high), at.y))
		angle += STEP / _land.rim(angle)
	# Into the circle that it flies there
	var turned := Vector2.from_angle((-_land.corner(to)).angle() - PI / 4)
	var last := _land.corner(to) + turned * (CIRCLES[to] as Vector3).x
	out.append(Vector3(last.x, maxf(CIRCLES[to].y, 0.1), last.y))
	return out


func _set_out() -> void:
	_road = Curve3D.new()
	_road.bake_interval = 0.01
	var points: Array[Vector3] = [_head_at]
	points.append_array(way_from(_world))
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6
		if i == 0:
			way = (_head_at - _trail[maxi(_trail.size() - 8, 0)]).normalized() * 0.06
		_road.add_point(points[i], -way, way)
	_along = 0.0


## Lays the body along the trail, and puts the head at its end.
func _follow(_delta: float) -> void:
	var spine := PackedVector3Array()
	var step := LONG / (POINTS - 1)
	spine.append(_head_at)
	var at := _head_at
	var i := _trail.size() - 1
	var left := step
	while spine.size() < POINTS and i >= 0:
		var far := at.distance_to(_trail[i])
		if far < left:
			left -= far
			at = _trail[i]
			i -= 1
		else:
			at = at.move_toward(_trail[i], left)
			left = step
			spine.append(at)
	while spine.size() < POINTS:
		spine.append(at)
	var ups := PackedVector3Array()
	var up := Vector3.UP
	var swung := PackedVector3Array()
	for k in POINTS:
		var way := (spine[maxi(k - 1, 0)] - spine[mini(k + 1, POINTS - 1)]).normalized()
		if not way:
			way = Vector3.FORWARD
		# Stays as it was, and slowly turns upright.
		up = (up - way * up.dot(way)).lerp(Vector3.UP - way * way.y, 0.25)
		up = up.normalized() if up.length() > 0.01 else Vector3.UP
		ups.append(up)
		var side := up.cross(way)
		var free := clampf(spine[k].y / 0.08, 0.0, 1.0) * smoothstep(0, 6, k)
		swung.append(spine[k] + side * sin(k * 0.62 + _time * 3.2) * 0.013 * free + up * sin(k * 0.45 + _time * 2.1) * 0.006 * free)
	_spine = swung
	_paint.set_shader_parameter("spine", swung)
	_paint.set_shader_parameter("ups", ups)
	_paint.set_shader_parameter("glow", _glow)
	var ahead := (swung[0] - swung[2]).normalized()
	# In the ground, horns and whiskers would come out at the side of the island.
	if ahead.length() > 0.5:
		var right := ups[0].cross(ahead).normalized()
		_head.transform = Transform3D(Basis(right, ahead.cross(right), ahead).scaled(Vector3.ONE * 1.85 * lerpf(0.3, 1.0, smoothstep(-0.075, -0.03, _head_at.y))), swung[0])
	_jaw.rotation.x = 0.13 + 0.06 * sin(_time * 1.3) + 0.5 * smoothstep(0, 0.4, _roar)
	for k in _whiskers.size():
		var way := -1.0 if k % 2 else 1.0
		_whiskers[k].rotation = Vector3(0.12 * sin(_time * 2.3 + k), way * (0.18 + 0.14 * sin(_time * 1.9 + k * 1.3)), 0)


## A tube of rings around the way, and a jagged fin on its back. The shader puts it in place: X and Y are
## around the way, and Z is how far along it, from 0 at the head to 1.
static func _body() -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in RINGS + 1:
		var u := float(i) / RINGS
		for k in SIDES + 1:
			var turn := TAU * k / SIDES - PI / 2
			points.append(Vector3(cos(turn), sin(turn), u))
			normals.append(Vector3(cos(turn), sin(turn), 0))
			uvs.append(Vector2(float(k) / SIDES, u))
			colors.append(Color.BLACK)
	for i in RINGS:
		for k in SIDES:
			var a := i * (SIDES + 1) + k
			var b := a + SIDES + 1
			indices.append_array([a, b, a + 1, a + 1, b, b + 1])
	const SPIKE := 5
	for i in RINGS + 1:
		var u := float(i) / RINGS
		var first := points.size()
		var high := 0.35 + 0.75 * float(SPIKE - i % SPIKE) / SPIKE
		for top: int in 2:
			points.append(Vector3(0, high * top * smoothstep(0.0, 0.05, u), u))
			normals.append(Vector3.RIGHT)
			uvs.append(Vector2(top, u))
			colors.append(Color.RED)
		if i < RINGS:
			indices.append_array([first, first + 1, first + 2, first + 2, first + 1, first + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## The head looks along +Z, and its neck is at 0.
func _build_head() -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("2b9c80")
	skin.metallic = 0.12
	skin.roughness = 0.34
	skin.clearcoat_enabled = true
	skin.clearcoat = 0.4
	skin.rim_enabled = true
	skin.rim = 0.35
	var pale := Realm._matte(Color("f0c878"), 0.45)
	var horn := Realm._matte(Color("f7e2b0"), 0.3)
	var fire := Realm._matte(Color("e2582a"), 0.5)
	fire.cull_mode = BaseMaterial3D.CULL_DISABLED
	fire.emission_enabled = true
	fire.emission = Color("ff5a20")
	fire.emission_energy_multiplier = 0.18
	var red := Realm._matte(Color("7a1420"), 0.5)
	# From the neck to the nose: along, up, half the width and half the height
	Look._shape(_head, Shapes.loft([[-0.014, 0.0, 0.0125, 0.0135], [-0.004, 0.0015, 0.0165, 0.0155], [0.006, 0.0035, 0.0185, 0.0150], [0.015, 0.0035, 0.0170, 0.0125], [0.024, 0.0015, 0.0125, 0.0090],
		[0.034, 0.0, 0.0098, 0.0070], [0.044, 0.0002, 0.0098, 0.0066], [0.051, 0.0008, 0.0100, 0.0068], [0.057, 0.0, 0.0070, 0.0048], [0.0595, -0.0005, 0.0030, 0.0022]]), skin)
	_head.add_child(_jaw)
	_jaw.position = Vector3(0, -0.0065, 0.004)
	Look._shape(_jaw, Shapes.loft([[-0.008, 0.0, 0.0110, 0.0050], [0.004, -0.0020, 0.0125, 0.0050], [0.018, -0.0028, 0.0100, 0.0036], [0.034, -0.0024, 0.0078, 0.0030], [0.046, -0.0010, 0.0072, 0.0032], [0.0515, 0.0, 0.0035, 0.0018]]), pale)
	Look._shape(_jaw, Shapes.loft([[0.0, 0.0008, 0.0078, 0.0022], [0.02, 0.0004, 0.0062, 0.0020], [0.040, 0.0016, 0.0046, 0.0014], [0.046, 0.0030, 0.0015, 0.0006]]), red)
	# Teeth, above and below
	for side: int in [-1, 1]:
		for i in 6:
			var at := 0.020 + i * 0.0062
			Look._shape(_head, Shapes.horn([Vector3(side * (0.0112 - i * 0.0004), -0.0042, at), Vector3(side * (0.0115 - i * 0.0004), -0.0095 - 0.002 * float(i == 4), at + 0.0008)], 0.0013), horn)
			if i < 5:
				Look._shape(_jaw, Shapes.horn([Vector3(side * (0.0088 - i * 0.0005), 0.0005, at - 0.001), Vector3(side * (0.0090 - i * 0.0005), 0.0052, at)], 0.0011), horn)
		# Eyes under a heavy brow
		var eye := Look._shape(_head, Realm._ball(0.0052), Calm.shader(EYE), Vector3(side * 0.0140, 0.0085, 0.0130))
		eye.basis = Basis(Vector3.UP, 0.0 if side > 0 else PI) * Basis(Vector3.UP, -0.45) * Basis(Vector3.BACK, 0.2)
		Look._shape(_head, Shapes.horn([Vector3(side * 0.0095, 0.0120, 0.0225), Vector3(side * 0.0155, 0.0155, 0.0130), Vector3(side * 0.0185, 0.0185, -0.0010), Vector3(side * 0.0205, 0.0235, -0.0120)], 0.0036), skin)
		Look._shape(_head, Realm._ball(0.0016), red, Vector3(side * 0.0048, 0.0062, 0.0525))
		# Two long horns, two short ones, and spikes along the cheek
		Look._shape(_head, Shapes.horn([Vector3(side * 0.0085, 0.0140, -0.0010), Vector3(side * 0.0150, 0.0275, -0.0120), Vector3(side * 0.0190, 0.0360, -0.0300), Vector3(side * 0.0165, 0.0420, -0.0500), Vector3(side * 0.0105, 0.0520, -0.0640)], 0.0043), horn)
		Look._shape(_head, Shapes.horn([Vector3(side * 0.0145, 0.0065, -0.0040), Vector3(side * 0.0255, 0.0110, -0.0170), Vector3(side * 0.0285, 0.0170, -0.0320)], 0.0032), horn)
		for i in 3:
			Look._shape(_head, Shapes.horn([Vector3(side * 0.0140, -0.0030 - i * 0.0030, 0.0 - i * 0.001), Vector3(side * (0.0235 - i * 0.002), -0.0055 - i * 0.0045, -0.0120 - i * 0.001)], 0.0024), pale)
		# A frill of three rays with skin between them
		Look._shape(_head, _frill(side), fire)
		var whisker := Node3D.new()
		whisker.position = Vector3(side * 0.0085, 0.0010, 0.0500)
		_head.add_child(whisker)
		Look._shape(whisker, Shapes.horn([Vector3.ZERO, Vector3(side * 0.014, 0.004, 0.006), Vector3(side * 0.030, 0.001, -0.010), Vector3(side * 0.038, 0.007, -0.040), Vector3(side * 0.034, 0.002, -0.075), Vector3(side * 0.041, 0.008, -0.105)], 0.0014, 6), pale)
		_whiskers.append(whisker)
	# A beard, and a crest between the horns
	for i in 3:
		Look._shape(_jaw, Shapes.horn([Vector3((i - 1) * 0.0045, -0.0040, 0.032 - absf(i - 1) * 0.004), Vector3((i - 1) * 0.0060, -0.0120, 0.026), Vector3((i - 1) * 0.0060, -0.0190, 0.014)], 0.0017), fire)
		Look._shape(_head, Shapes.horn([Vector3(0, 0.0140 - i * 0.0020, 0.0060 + i * 0.0100), Vector3(0, 0.0235 - i * 0.0040, -0.0020 + i * 0.0100)], 0.0026 - i * 0.0004), fire)


static func _frill(side: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var root := Vector3(side * 0.0140, 0.0, -0.0060)
	var tips: Array[Vector3] = [Vector3(side * 0.0310, 0.0230, -0.0230), Vector3(side * 0.0270, 0.0130, -0.0190), Vector3(side * 0.0390, 0.0070, -0.0270), Vector3(side * 0.0300, 0.0, -0.0215), Vector3(side * 0.0350, -0.0110, -0.0260)]
	for i in tips.size() - 1:
		var normal := (tips[i] - root).cross(tips[i + 1] - root).normalized()
		for p: Vector3 in [root, tips[i], tips[i + 1]]:
			tool.set_normal(normal)
			tool.add_vertex(p)
	return tool.commit()
