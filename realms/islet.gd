class_name Islet
extends Node3D
## A small island beside the large one, with something on it, and a way of floating stones that leads there.

const BEAM := "
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never, cull_disabled;
void fragment() {
	// Between the corners UV can go a little past 1, and pow() of less than 0 is no number.
	float along = clamp(1.0 - UV.x, 0.0, 1.0);
	float across = clamp(1.0 - abs(UV.y - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = vec3(1.0, 0.86, 0.55) * along * along * across * sqrt(across) * 0.42;
}"
const FLAG := "
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
instance uniform vec3 color : source_color = vec3(0.8, 0.2, 0.2);
void vertex() { VERTEX.z += sin(UV.x * 7.0 - TIME * 6.0) * 0.004 * UV.x; }
void fragment() {
	if (abs(UV.y - 0.5) > 0.5 - 0.42 * UV.x) discard;
	ALBEDO = color;
	EMISSION = color * 0.15;
}"

## How large it is. Around makes everything grow from nothing to this.
var size := 1.0
var _high := 0.0
var _own := randf() * 9
var _time := 0.0
var _beams: Node3D
var _steps: Array[MeshInstance3D] = []


## `wide` is how far it reaches, and `ground` what grows on it.
func _init(at: Vector3, wide: float, ground: Color) -> void:
	position = at
	_high = at.y
	var rock := Realm._matte(Color("57504c"), 0.95)
	var outline: Array = [Vector2(0, -1.35), Vector2(0.10, -1.15), Vector2(0.26, -0.85), Vector2(0.44, -0.58), Vector2(0.72, -0.30), Vector2(0.95, -0.09), Vector2(1.0, -0.02), Vector2(0.95, 0.02)]
	_add(Shapes.turned(PackedVector2Array(outline.map(func(p: Vector2) -> Vector2: return p * wide)), 11), rock)
	for i in 5:
		var a := i * 1.31
		_add(Shapes.stone(Vector3(0.36, 0.5, 0.34) * wide, i + 120, 0.6), rock, Vector3(sin(a) * 0.62, -0.32 - 0.1 * (i % 3), cos(a) * 0.62) * wide)
	_add(Shapes.stone(Vector3(1.02, 0.12, 1.02) * wide, 131, 0.3), Realm._matte(ground), Vector3(0, 0.005, 0))


static func lighthouse() -> Islet:
	var out := Islet.new(Vector3(-0.64, 0.50, -1.60), 0.135, Color("56812f"))
	var red := Realm._matte(Color("b32a22"), 0.5)
	var white := Realm._matte(Color("efe9dc"), 0.5)
	var at := Vector3(-0.02, 0.012, -0.03)
	const PARTS := 6
	for i in PARTS:
		var low := lerpf(0.042, 0.026, float(i) / PARTS)
		var high := lerpf(0.042, 0.026, float(i + 1) / PARTS)
		out._add(Shapes.turned([Vector2(low, i * 0.036), Vector2(high, (i + 1) * 0.036)], 28), white if i % 2 else red, at)
	var top := at + Vector3(0, PARTS * 0.036, 0)
	out._add(Shapes.turned([Vector2(0.024, -0.008), Vector2(0.038, 0.0), Vector2(0.038, 0.005), Vector2(0.0, 0.005)], 28), Look._brass(), top)
	out._add(Shapes.turned([Vector2(0.017, 0.005), Vector2(0.017, 0.036)], 20), Whale._light(Color("ffe8b0")), top)
	out._add(Shapes.turned([Vector2(0.026, 0.035), Vector2(0.022, 0.044), Vector2(0.010, 0.056), Vector2(0.003, 0.060), Vector2(0.002, 0.075), Vector2(0, 0.076)], 28), red, top)
	for i in 8:
		var bar := out._box(Vector3(0.002, 0.032, 0.002), Look._brass())
		bar.position = top + Vector3(sin(i * TAU / 8) * 0.020, 0.020, cos(i * TAU / 8) * 0.020)
	out._windows([Transform3D(Basis.IDENTITY, at + Vector3(0, 0.05, 0.0395)), Transform3D(Basis.IDENTITY, at + Vector3(0, 0.125, 0.0335)), Transform3D(Basis(Vector3.UP, 1.9), at + Basis(Vector3.UP, 1.9) * Vector3(0, 0.09, 0.0365))])
	# Two beams that go around
	out._beams = Node3D.new()
	out._beams.position = top + Vector3(0, 0.02, 0)
	out.add_child(out._beams)
	for side: int in [0, 1]:
		var beam := out._add(_beam(0.55, 0.075), Calm.shader(BEAM), Vector3.ZERO, out._beams)
		beam.rotation.y = side * PI
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = Color("ffd890")
	light.omni_range = 0.7
	light.light_energy = 0.5
	light.position = top + Vector3(0, 0.05, 0.05)
	Quality.only(light, "light")
	Calm.lamp(light)
	out.add_child(light)
	out.add_child(Village.new([Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3.ONE * 1.35), Vector3(0.075, 0.018, 0.045)), Transform3D(Basis(Vector3.UP, -0.5).scaled(Vector3.ONE * 1.1), Vector3(-0.085, 0.016, 0.075))]))
	out.size = 0.86
	out.scale = Vector3.ONE * out.size
	out._path(Vector3(-0.72, 0.50, -1.30))
	return out


static func castle() -> Islet:
	var out := Islet.new(Vector3(1.74, 0.42, 0.60), 0.18, Color("5a6f9a"))
	var stone := Realm._matte(Color("b9b3c4"), 0.8)
	var roof := Realm._matte(Color("33408f"), 0.45)
	var panes: Array[Transform3D] = []
	var flags := Calm.shader(FLAG)
	# Each tower: where, how wide and how high.
	var towers: Array = [[Vector2(0, -0.045), 0.036, 0.23], [Vector2(-0.085, 0.030), 0.024, 0.135], [Vector2(0.085, 0.030), 0.024, 0.15], [Vector2(-0.065, -0.095), 0.021, 0.17], [Vector2(0.068, -0.090), 0.020, 0.125], [Vector2(0.026, -0.025), 0.014, 0.275]]
	for i in towers.size():
		var at := Vector3(towers[i][0].x, 0.008, towers[i][0].y)
		var wide: float = towers[i][1]
		var high: float = towers[i][2]
		out._add(Shapes.turned([Vector2(wide * 1.12, 0), Vector2(wide, 0.02), Vector2(wide * 0.92, high - 0.02), Vector2(wide * 1.2, high - 0.006), Vector2(wide * 1.2, high + 0.006), Vector2(0, high + 0.006)], 20), stone, at)
		out._add(Shapes.turned([Vector2(wide * 1.32, high + 0.004), Vector2(wide * 0.95, high + wide * 0.8), Vector2(wide * 0.35, high + wide * 2.1), Vector2(0, high + wide * 3.0)], 20), roof, at)
		for k in 3 + i % 2:
			var turned := Basis(Vector3.UP, k * 1.9 + i)
			panes.append(Transform3D(turned, at + turned * Vector3(0, high * (0.35 + 0.17 * k), wide * 0.965)))
		var pole := at + Vector3(0, high + wide * 3.0, 0)
		out._box(Vector3(0.0015, 0.034, 0.0015), Look._brass()).position = pole + Vector3(0, 0.012, 0)
		var cloth := PlaneMesh.new()
		cloth.orientation = PlaneMesh.FACE_Z
		cloth.size = Vector2(0.032, 0.015)
		cloth.subdivide_width = 8
		cloth.center_offset = Vector3(0.016, 0, 0)
		out._add(cloth, flags, pole + Vector3(0, 0.021, 0)).set_instance_shader_parameter("color", Vector3(0.95, 0.72, 0.2) if i % 2 else Vector3(0.85, 0.16, 0.28))
	# Walls with battlements between the towers in front and behind, and a gate
	for wall: Array in [[1, 2, 0.075], [1, 3, 0.07], [2, 4, 0.07], [3, 4, 0.07]]:
		var a: Vector2 = towers[wall[0]][0]
		var b: Vector2 = towers[wall[1]][0]
		var middle := (a + b) / 2
		var turn := -(b - a).angle()
		var part := out._box(Vector3(a.distance_to(b), wall[2], 0.014), stone)
		part.position = Vector3(middle.x, 0.008 + wall[2] / 2, middle.y)
		part.rotation.y = turn
		for k in 7:
			var tooth := out._box(Vector3(0.010, 0.010, 0.016), stone)
			var there := a.lerp(b, (k + 1) / 8.0)
			tooth.position = Vector3(there.x, 0.012 + wall[2], there.y)
			tooth.rotation.y = turn
	var gate := out._box(Vector3(0.032, 0.046, 0.017), Realm._matte(Color("4a2c18")))
	gate.position = Vector3(0, 0.030, 0.030)
	out._windows(panes)
	out._path(Vector3(1.34, 0.50, 0.94))
	return out


func _add(mesh: Mesh, paint: Material, at := Vector3.ZERO, to: Node3D = self) -> MeshInstance3D:
	var out := Look._shape(to, mesh, paint, at)
	out.layers = 2
	return out


func _box(size: Vector3, paint: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(mesh, paint)


func _windows(places: Array[Transform3D]) -> void:
	var pane := BoxMesh.new()
	pane.size = Vector3(0.007, 0.013, 0.003)
	var out := Realm._many(pane, Whale._light(Color("ffc45e")), places)
	out.layers = 2
	add_child(out)


## Stones that float in a row to this point at the edge of the large island.
func _path(to: Vector3) -> void:
	var end := (to - position) / size
	var start := (end * Vector3(1, 0, 1)).normalized() * 0.19
	var paint := Realm._matte(Color("6d6872"), 0.95)
	for i in 4:
		var t := (i + 0.6) / 4.2
		var at := start.lerp(end, t) - Vector3(0, 0.02 + 0.05 * sin(t * PI), 0)
		var stone := _add(Shapes.stone(Vector3(0.030, 0.012, 0.030) * (1.0 + 0.25 * (i % 2)), i + 140, 0.4), paint, at)
		stone.rotation.y = i * 1.3
		stone.set_meta("high", at.y)
		_steps.append(stone)


## Two crossed sheets of light, from the middle along +X.
static func _beam(long: float, wide: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for up: Vector3 in [Vector3.UP, Vector3.BACK]:
		var corners: Array = [[Vector2(0, 0), -up * 0.008], [Vector2(1, 0), Vector3(long, 0, 0) - up * wide], [Vector2(1, 1), Vector3(long, 0, 0) + up * wide], [Vector2(0, 1), up * 0.008]]
		for i: int in [0, 1, 2, 0, 2, 3]:
			tool.set_uv(corners[i][0])
			tool.add_vertex(corners[i][1])
	return tool.commit()


func _process(delta: float) -> void:
	_time += delta * Calm.pace
	position.y = _high + 0.012 * sin(_time * 0.6 + _own)
	if _beams:
		_beams.rotation.y = _time * 0.8
	for i in _steps.size():
		_steps[i].position.y = _steps[i].get_meta("high") + 0.005 * sin(_time * 1.1 + i * 1.4)
