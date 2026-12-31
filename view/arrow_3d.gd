class_name Arrow3D
extends MeshInstance3D
## A bent arrow over the table, from what does something to what it is done to.

var _lines: Array = []  # [from: Callable, to: Callable, color]
var _shape := ImmediateMesh.new()
var _paint := StandardMaterial3D.new()


func _init() -> void:
	mesh = _shape
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.vertex_color_use_as_albedo = true
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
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
	const PARTS := 22
	_shape.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _paint)
	for i in PARTS + 1:
		var t := float(i) / PARTS
		var at := a.lerp(top, t).lerp(top.lerp(b, t), t)
		var width := 0.007 if t < 0.88 else 0.022 * (1 - t) / 0.12
		_shape.surface_set_color(Color(color, 0.15 + 0.75 * t))
		_shape.surface_add_vertex(at - side * width)
		_shape.surface_set_color(Color(color, 0.15 + 0.75 * t))
		_shape.surface_add_vertex(at + side * width)
	_shape.surface_end()
