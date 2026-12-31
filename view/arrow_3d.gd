class_name Arrow3D
extends MeshInstance3D
## A bent arrow over the table, from what does something to what it is done to. Light runs along it.

const PARTS := 28
## Half of its width, with the soft edge, and the length and half width of its head.
const WIDTH := 0.0095
const HEAD := Vector2(0.055, 0.03)

const CODE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
void fragment() {
	// UV.x: across, from -1 to 1. UV.y: how far along, in metres. UV2.x: from 0 to 1. UV2.y: the head
	float across = abs(UV.x);
	float soft = max(fwidth(UV.x) * 1.2, 0.02);
	float body = smoothstep(1.0, 1.0 - soft, across);
	float core = smoothstep(0.74, 0.74 - max(soft, 0.12), across);
	float wave = fract(UV.y * 9.0 - TIME * 1.1);
	float flow = smoothstep(0.0, 0.75, wave) * smoothstep(1.0, 0.9, wave);
	float begin = smoothstep(0.0, 0.3, UV2.x);
	vec3 bright = COLOR.rgb * (0.85 + 0.75 * max(flow * (1.0 - UV2.y), UV2.y * 0.35));
	ALBEDO = mix(COLOR.rgb * 0.12, bright, core);
	ALPHA = body * mix(0.55, 0.95, core) * mix(0.12, 1.0, begin);
}"

var _lines: Array = []  # [from: Callable, to: Callable, color]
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
func add(from: Callable, to: Callable, color: Color) -> void:
	_lines.append([from, to, color])


func _process(_delta: float) -> void:
	_shape.clear_surfaces()
	for line: Array in _lines:
		var a: Vector3 = line[0].call()
		var b: Vector3 = line[1].call()
		if a.distance_to(b) > 0.03:
			_draw_one(a, b, line[2])


func _draw_one(a: Vector3, b: Vector3, color: Color) -> void:
	var top := (a + b) / 2 + Vector3(0, 0.05 + a.distance_to(b) * 0.22, 0)
	var side := (b - a).cross(Vector3.UP).normalized()
	if side == Vector3.ZERO:
		side = Vector3.RIGHT
	var points := PackedVector3Array()
	var ways := PackedFloat32Array()
	var far := 0.0
	for i in PARTS + 1:
		var t := float(i) / PARTS
		points.append(a.lerp(top, t).lerp(top.lerp(b, t), t))
		if i:
			far += points[i].distance_to(points[i - 1])
		ways.append(far)
	var head := minf(HEAD.x, far * 0.4)
	# Where the shaft ends and the head begins
	var neck := far - head
	_shape.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _paint)
	for i in PARTS + 1:
		if ways[i] < neck:
			_add(points[i], side, WIDTH * lerpf(0.55, 1, ways[i] / far), ways[i], far, 0, color)
			if i < PARTS and ways[i + 1] >= neck:
				var at := points[i].lerp(points[i + 1], (neck - ways[i]) / (ways[i + 1] - ways[i]))
				_add(at, side, WIDTH, neck, far, 0, color)
				_add(at, side, HEAD.y * head / HEAD.x, neck, far, 1, color)
		else:
			_add(points[i], side, maxf(HEAD.y * (far - ways[i]) / HEAD.x, 0.0002), ways[i], far, 1, color)
	_shape.surface_end()


func _add(at: Vector3, side: Vector3, half: float, way: float, far: float, is_head: float, color: Color) -> void:
	for across: float in [-1.0, 1.0]:
		_shape.surface_set_color(color)
		_shape.surface_set_uv(Vector2(across, way))
		_shape.surface_set_uv2(Vector2(way / far, is_head))
		_shape.surface_add_vertex(at + side * across * half)
