class_name Village
extends Node3D
## Small houses with light in their windows, and a mill that turns. All walls and roofs are one mesh.

const CODE := "
shader_type spatial;
render_mode cull_disabled;
varying vec3 paint;
varying float shines;
void vertex() {
	paint = COLOR.rgb;
	shines = COLOR.a;
}
void fragment() {
	ALBEDO = paint;
	// Windows flicker a little, each in its own time.
	EMISSION = paint * (1.0 - shines) * (1.7 + 0.3 * sin(TIME * 2.3 + UV.x * 40.0));
	ROUGHNESS = 0.85;
}"
const WALLS := ["efe2c8", "e6cfa6", "d9c9b4", "f2ead8"]
const ROOFS := ["b5432e", "2f6f7a", "c9762c", "7a3f63"]
const LIGHT := Color(1.0, 0.72, 0.3, 0.0)

var _tool := SurfaceTool.new()
var _sails := Node3D.new()


## `places` are where houses stand, each turned and as large as its basis says. There can be a mill too.
func _init(places: Array[Transform3D], mill: Variant = null) -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in places.size():
		_house(places[i], Color(WALLS[i % 4]), Color(ROOFS[(i * 3 + i / 4) % 4]), 1.0 + 0.5 * (i % 3), float(i))
	if mill != null:
		_mill(mill)
	Look._shape(self, _tool.commit(), Calm.shader(CODE)).layers = 2
	if mill == null:
		return
	var wings := SurfaceTool.new()
	wings.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var turned := Basis(Vector3.BACK, i * PI / 2)
		_block(wings, Transform3D(turned, turned * Vector3(0, 0.030, 0)), Vector3(0.0016, 0.060, 0.0016), Color("5a3a26"))
		_block(wings, Transform3D(turned * Basis(Vector3.UP, 0.25), turned * Vector3(0.0065, 0.035, 0)), Vector3(0.012, 0.044, 0.0008), Color("f4ecd9"))
	var blades := Look._shape(_sails, wings.commit(), Calm.shader(CODE))
	blades.layers = 2
	_sails.transform = mill * Transform3D(Basis.IDENTITY, Vector3(0, 0.077, 0.025))
	add_child(_sails)


func _process(delta: float) -> void:
	if _sails.is_inside_tree():
		_sails.rotate_object_local(Vector3.BACK, delta * 0.7 * Calm.pace)


func _house(at: Transform3D, wall: Color, roof: Color, long: float, own: float) -> void:
	var size := Vector3(0.026, 0.022, 0.026 * long)
	_block(_tool, at * Transform3D(Basis.IDENTITY, Vector3(0, size.y / 2 - 0.004, 0)), size + Vector3(0, 0.008, 0), wall)
	# A steep roof that reaches over the walls
	var ridge := Vector3(0, size.y + 0.021, size.z / 2 + 0.003)
	var eave := Vector3(size.x / 2 + 0.005, size.y - 0.002, size.z / 2 + 0.003)
	for side: int in [-1, 1]:
		var a := Vector3(eave.x * side, eave.y, -eave.z)
		var b := Vector3(eave.x * side, eave.y, eave.z)
		_quad(_tool, at, [a, b, Vector3(0, ridge.y, ridge.z), Vector3(0, ridge.y, -ridge.z)], roof)
		# The end of the house under the roof
		_quad(_tool, at, [Vector3(-size.x / 2, size.y - 0.001, side * size.z / 2), Vector3(size.x / 2, size.y - 0.001, side * size.z / 2), Vector3(0, ridge.y - 0.003, side * size.z / 2), Vector3(0, ridge.y - 0.003, side * size.z / 2)], wall)
		var out := side * (size.z / 2 + 0.0006)
		_pane(at, Vector3(0, 0.0235, out), Vector3(0.0028, 0.0034, 0), own)
		_pane(at, Vector3(-0.0065, 0.0125, out), Vector3(0.0026, 0.0034, 0), own + 1)
		_quad(_tool, at, [Vector3(0.0025, 0, out), Vector3(0.0085, 0, out), Vector3(0.0085, 0.012, out), Vector3(0.0025, 0.012, out)], Color("5a3420"))
		for k in ceili(long * 2):
			_pane(at, Vector3(side * (size.x / 2 + 0.0006), 0.012, (k + 0.5) / ceili(long * 2) * size.z - size.z / 2), Vector3(0, 0.0036, 0.0028), own + 2 + k)
	_block(_tool, at * Transform3D(Basis.IDENTITY, Vector3(0.007, size.y + 0.014, -size.z * 0.25)), Vector3(0.0055, 0.018, 0.0055), Color("7d6a62"))


func _mill(at: Transform3D) -> void:
	const SIDES := 10
	var outline: Array = [[0.025, -0.005, "d9cdb8"], [0.021, 0.028, "efe6d4"], [0.016, 0.068, "efe6d4"], [0.021, 0.069, "8a3a2a"], [0.012, 0.087, "8a3a2a"], [0.0, 0.095, "8a3a2a"]]
	for i in SIDES:
		var a := Vector3(sin(TAU * i / SIDES), 0, cos(TAU * i / SIDES))
		var b := Vector3(sin(TAU * (i + 1) / SIDES), 0, cos(TAU * (i + 1) / SIDES))
		for k in outline.size() - 1:
			var low: Array = outline[k]
			var high: Array = outline[k + 1]
			_quad(_tool, at, [a * low[0] + Vector3(0, low[1], 0), b * low[0] + Vector3(0, low[1], 0), b * high[0] + Vector3(0, high[1], 0), a * high[0] + Vector3(0, high[1], 0)], Color(high[2]))
	_pane(at, Vector3(0, 0.040, 0.0205), Vector3(0.003, 0.004, 0), 30)
	_pane(at, Vector3(0, 0.017, 0.0235), Vector3(0.0035, 0.005, 0), 31)


func _pane(at: Transform3D, middle: Vector3, half: Vector3, own: float) -> void:
	var side := Vector3(half.x, 0, half.z)
	var up := Vector3(0, half.y, 0)
	_quad(_tool, at, [middle - side - up, middle + side - up, middle + side + up, middle - side + up], LIGHT, own)


static func _quad(tool: SurfaceTool, at: Transform3D, corners: Array, color: Color, own := 0.0) -> void:
	color = Color(color.srgb_to_linear(), color.a)
	var normal := ((corners[1] - corners[0]) as Vector3).cross(corners[2] - corners[0]).normalized()
	if normal.dot((corners[0] + corners[2]) * Vector3(1, 0, 1) + Vector3(0, 0.001, 0)) < 0:
		normal = -normal
		corners = [corners[1], corners[0], corners[3], corners[2]]
	for i: int in [0, 2, 1, 0, 3, 2]:
		tool.set_normal((at.basis * normal).normalized())
		tool.set_color(color)
		tool.set_uv(Vector2(own, 0))
		tool.add_vertex(at * corners[i])


static func _block(tool: SurfaceTool, at: Transform3D, size: Vector3, color: Color) -> void:
	color = color.srgb_to_linear()
	for axis in 3:
		for side: int in [-1, 1]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 0.5 * side
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = 0.5
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				tool.set_normal((at.basis * normal).normalized())
				tool.set_color(color)
				tool.set_uv(Vector2.ZERO)
				tool.add_vertex(at * ((normal * 0.5 + u * c.x + v * c.y) * size))
