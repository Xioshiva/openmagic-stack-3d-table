class_name Arrow3D
extends MeshInstance3D
## A bent arrow over the table, from what does something to what it is done to. Light runs along it.
## It always turns its flat side to the camera, and nothing hides it. A ring marks where it ends, which
## also shows when the tip points away from us. A link between two things that belong together has neither.

const PARTS := 28
const RING := 0.034
## Half of its width, with the soft edge, and the length and half width of its head.
const WIDTH := 0.0125
const HEAD := Vector2(0.065, 0.034)

const CODE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, depth_test_disabled;
void fragment() {
	if (UV2.y > 1.5) {
		float far = length(UV);
		float thick = 0.16 + 0.05 * sin(TIME * 5.0);
		float edge = max(fwidth(far), 0.02);
		float ring = smoothstep(thick + edge, thick - edge, abs(far - 0.72));
		float rim = smoothstep(thick + 0.1 + edge, thick + 0.1 - edge, abs(far - 0.72));
		ALBEDO = mix(vec3(0.0), pow(max(COLOR.rgb, 0.0), vec3(2.2)) * 1.4, ring);
		ALPHA = max(rim * 0.8, ring) * COLOR.a;
	} else {
		// UV.x: across, from -1 to 1. UV.y: how far along, in metres. UV2.x: from 0 to 1. UV2.y: the head
		float across = abs(UV.x);
		float soft = max(fwidth(UV.x) * 1.2, 0.02);
		float body = smoothstep(1.0, 1.0 - soft, across);
		float core = smoothstep(0.72, 0.72 - max(soft, 0.1), across);
		float wave = fract(UV.y * 9.0 - TIME * 1.1);
		float flow = smoothstep(0.0, 0.75, wave) * smoothstep(1.0, 0.9, wave);
		float begin = smoothstep(0.0, 0.3, UV2.x);
		// Colours of corners are not converted by themselves.
		vec3 paint = pow(max(COLOR.rgb, 0.0), vec3(2.2));
		vec3 bright = paint * (0.85 + 0.75 * max(flow * (1.0 - UV2.y), UV2.y * 0.35));
		ALBEDO = mix(paint * 0.1, bright, core);
		ALPHA = body * mix(0.8, 1.0, core) * mix(0.12, 1.0, begin) * COLOR.a;
	}
}"

enum {ARROW, LINK, HOP}

var _lines: Array = []  # [from: Callable, to: Callable, color, one of the above]
var _shape := ImmediateMesh.new()
var _paint := ShaderMaterial.new()


func _init() -> void:
	mesh = _shape
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shader = Shader.new()
	_paint.shader.code = CODE
	_paint.render_priority = 3
	custom_aabb = AABB(Vector3(-3, 0, -3), Vector3(6, 3, 6))


func clear() -> void:
	_lines.clear()


## The ends are functions that return a point, because cards move.
## `strong` is less than 1 for an arrow that shall only just be seen.
func add(from: Callable, to: Callable, color: Color, strong := 1.0) -> void:
	_lines.append([from, to, Color(color, strong), ARROW])


## From one card on the stack to another, over the upper edges of those between them.
func hop(from: Callable, to: Callable, color: Color, strong := 1.0) -> void:
	_lines.append([from, to, Color(color, strong), HOP])


func link(one: Callable, other: Callable, color: Color) -> void:
	_lines.append([one, other, color, LINK])


func _process(_delta: float) -> void:
	_shape.clear_surfaces()
	for line: Array in _lines:
		var a: Vector3 = line[0].call()
		var b: Vector3 = line[1].call()
		if a.distance_to(b) > 0.03:
			if line[3] == LINK:
				_draw_link(a, b, line[2])
			else:
				_draw_one(a, b, line[2], line[3] == HOP)


## Points of a bow from one place to another.
static func _bow(a: Vector3, b: Vector3, high: float, up := Vector3.UP) -> PackedVector3Array:
	var top := (a + b) / 2 + up * high
	var out := PackedVector3Array()
	for i in PARTS + 1:
		var t := float(i) / PARTS
		out.append(a.lerp(top, t).lerp(top.lerp(b, t), t))
	return out


## From the inner half of one card to that of the other, so that most of both stays free.
func _draw_link(a: Vector3, b: Vector3, color: Color) -> void:
	var points := _bow(a.lerp(b, 0.24), b.lerp(a, 0.24), 0.03 + a.distance_to(b) * 0.1)
	var eye := get_viewport().get_camera_3d().global_position
	var size := clampf(eye.distance_to(b) / 1.5, 1, 2)
	_shape.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _paint)
	for i in PARTS + 1:
		var side := (points[mini(i + 1, PARTS)] - points[maxi(i - 1, 0)]).cross(eye - points[i]).normalized()
		_add(points[i], side, size * WIDTH * 0.62, points[0].distance_to(points[i]), 0, color, 0.12 + 0.5 * sin(PI * i / PARTS))
	_shape.surface_end()


func _draw_one(a: Vector3, b: Vector3, color: Color, hops := false) -> void:
	var points := _bow(a, b, 0.07 + a.distance_to(b) * 0.3, get_viewport().get_camera_3d().global_basis.y) if hops else _bow(a, b, 0.05 + a.distance_to(b) * 0.22)
	var ways := PackedFloat32Array()
	var far := 0.0
	for i in PARTS + 1:
		if i:
			far += points[i].distance_to(points[i - 1])
		ways.append(far)
	var eye := get_viewport().get_camera_3d().global_position
	# Far away it is bigger, so that it looks the same everywhere.
	var size := clampf(eye.distance_to(b) / 1.5, 1, 2)
	var head := minf(HEAD.x * size, far * 0.4)
	var sides := PackedVector3Array()
	for i in PARTS + 1:
		var along := points[mini(i + 1, PARTS)] - points[maxi(i - 1, 0)]
		sides.append(along.cross(eye - points[i]).normalized())
	# Where the shaft ends and the head begins
	var neck := far - head
	_shape.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _paint)
	for i in PARTS + 1:
		var side := sides[i]
		if ways[i] < neck:
			_add(points[i], side, size * WIDTH * lerpf(0.55, 1, ways[i] / far), ways[i], 0, color, ways[i] / far)
			if i < PARTS and ways[i + 1] >= neck:
				var at := points[i].lerp(points[i + 1], (neck - ways[i]) / (ways[i + 1] - ways[i]))
				_add(at, side, size * WIDTH, neck, 0, color)
				_add(at, side, HEAD.y * head / HEAD.x, neck, 1, color)
		else:
			_add(points[i], side, maxf(HEAD.y * (far - ways[i]) / HEAD.x, 0.0002), ways[i], 1, color)
	_shape.surface_end()
	if hops:
		return
	var facing := get_viewport().get_camera_3d().global_basis
	_shape.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _paint)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_shape.surface_set_color(color)
		_shape.surface_set_uv(corner)
		_shape.surface_set_uv2(Vector2(0, 2))
		_shape.surface_add_vertex(b + (facing.x * corner.x + facing.y * corner.y) * RING * size)
	_shape.surface_end()


## `there` is how much of it shows: it fades in up to 0.3.
func _add(at: Vector3, side: Vector3, half: float, way: float, is_head: float, color: Color, there := 1.0) -> void:
	for across: float in [-1.0, 1.0]:
		_shape.surface_set_color(color)
		_shape.surface_set_uv(Vector2(across, way))
		_shape.surface_set_uv2(Vector2(there, is_head))
		_shape.surface_add_vertex(at + side * across * half)
