class_name Dice
extends Node3D
## Some dice to play with. Grab one and throw it. They mean nothing to the rules.

const SIDE := 0.026

## A die knocked on something: where, and how hard, from 0 to 1.
signal knocked(at: Vector3, how: float)

var camera: Camera3D
var _held: RigidBody3D
var _dice: Array[RigidBody3D] = []
var _shape: TableShape
var _table: StaticBody3D
var _aim := Vector3.ZERO


func _ready() -> void:
	# The engine lets things sink into each other by a centimetre, which is a third of a die.
	PhysicsServer3D.space_set_param(get_world_3d().space, PhysicsServer3D.SPACE_PARAM_CONTACT_MAX_ALLOWED_PENETRATION, 0.0004)
	_draw_numbers()
	var colors: Array[Color] = [Color("c23a4b"), Color("3fae8c"), Color("4b7fd1"), Color("d9a13f")]
	for i in colors.size():
		_die(colors[i], Vector3.ZERO)
	put_away(TableShape.of(4))


## Lays the dice on a table of this shape, where they hide no cards. They do not fall off it.
func put_away(shape: TableShape) -> void:
	if shape != _shape:
		_shape = shape
		if _table:
			_table.queue_free()
		_table = StaticBody3D.new()
		_wall(Vector3(4, 0.1, 4), Transform3D(Basis.IDENTITY, Vector3(0, Look.TABLE_HEIGHT - 0.05, 0)))
		const WALLS := 48
		for i in WALLS:
			var from := Vector2.from_angle(TAU * i / WALLS) * shape.edge(TAU * i / WALLS)
			var to := Vector2.from_angle(TAU * (i + 1) / WALLS) * shape.edge(TAU * (i + 1) / WALLS)
			var along := (to - from).normalized()
			var middle := (from + to) / 2 + Vector2(along.y, -along.x) * 0.05
			_wall(Vector3(from.distance_to(to) + 0.03, 1.2, 0.1), Transform3D(Basis(Vector3.UP, -along.angle()), Vector3(middle.x, Look.TABLE_HEIGHT + 0.5, middle.y)))
		add_child(_table)
	for i in _dice.size():
		_dice[i].linear_velocity = Vector3.ZERO
		_dice[i].position = Vector3(shape.free[i].x, Look.TABLE_HEIGHT + 0.03, shape.free[i].y)


func _wall(size: Vector3, place: Transform3D) -> void:
	var wall := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	wall.shape = box
	wall.transform = place
	_table.add_child(wall)


## Draws the numbers from 1 to 20 on one picture, 5 in a row. 6 and 9 have a dot.
func _draw_numbers() -> void:
	const CELL := 128
	var view := SubViewport.new()
	view.size = Vector2i(CELL * 5, CELL * 4)
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i in 20:
		var label := Label.new()
		label.text = "%d%s" % [i + 1, "." if i + 1 in [6, 9] else ""]
		label.add_theme_font_override("font", Style.numbers())
		label.add_theme_font_size_override("font_size", 74)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.position = Vector2(i % 5, i / 5) * CELL
		label.size = Vector2.ONE * CELL
		view.add_child(label)
	add_child(view)
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	var image := view.get_texture().get_image()
	view.queue_free()
	if image:
		image.generate_mipmaps()
		for paint in _paints:
			paint.set_shader_parameter("numbers", ImageTexture.create_from_image(image))


## Coloured resin that light gets into, with golden numbers. The edges are worn a little.
const RESIN := "
shader_type spatial;
uniform vec4 color : source_color;
uniform vec4 ink : source_color = vec4(1.0, 0.86, 0.55, 1.0);
uniform sampler2D numbers : filter_linear_mipmap_anisotropic, hint_default_transparent;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	// UV: place on the side, 0 in the middle. UV2: the cell of its number. COLOR: how far from each edge
	float edge = min(min(COLOR.r, COLOR.g), COLOR.b);
	vec2 cell = UV * 0.78 + 0.5;
	float inside = step(0.0, cell.x) * step(cell.x, 1.0) * step(0.0, cell.y) * step(cell.y, 1.0);
	float number = texture(numbers, (UV2 + clamp(cell, 0.01, 0.99)) / vec2(5.0, 4.0)).a * inside;
	vec3 swirl = at * 260.0;
	float cloud = 0.5 + 0.5 * sin(swirl.x + 2.0 * sin(swirl.y * 0.8 + 1.7 * sin(swirl.z * 0.7)));
	float deep = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	vec3 resin = color.rgb * mix(0.55, 1.05, cloud) * mix(1.25, 0.8, deep);
	resin = mix(resin, color.rgb * 1.3 + 0.12, smoothstep(0.05, 0.0, edge));
	ALBEDO = mix(resin, ink.rgb, number);
	EMISSION = color.rgb * 0.06 * (1.0 - number);
	METALLIC = number * 0.6;
	ROUGHNESS = mix(0.16, 0.35, number);
	CLEARCOAT = 0.6;
	CLEARCOAT_ROUGHNESS = 0.08;
	RIM = 0.25;
}"

var _paints: Array[ShaderMaterial] = []


## The corners of a body with twenty sides.
static func _corners() -> PackedVector3Array:
	var g := (1 + sqrt(5)) / 2
	var points := PackedVector3Array()
	for a: float in [-1.0, 1.0]:
		for b: float in [-g, g]:
			points.append_array([Vector3(0, a, b), Vector3(a, b, 0), Vector3(b, 0, a)])
	for i in points.size():
		points[i] *= SIDE / 2
	return points


## Its sides with their numbers. Two opposite sides make 21 together.
static func _sides(points: PackedVector3Array) -> ArrayMesh:
	var sides: Array[Array] = []
	for i in 12:
		for j in range(i + 1, 12):
			for k in range(j + 1, 12):
				var edge := SIDE * 1.01
				if points[i].distance_to(points[j]) <= edge and points[j].distance_to(points[k]) <= edge and points[i].distance_to(points[k]) <= edge:
					sides.append([points[i], points[j], points[k]])
	var numbers := {}
	# Seven steps further each time, so that neighbours differ much.
	var next := 0
	for i in sides.size():
		if numbers.has(i):
			continue
		var middle: Vector3 = (sides[i][0] + sides[i][1] + sides[i][2]) / 3
		for j in sides.size():
			if (sides[j][0] + sides[j][1] + sides[j][2] as Vector3).is_equal_approx(-middle * 3):
				var number := next * 7 % 10 + 1
				if next % 2:
					number = 21 - number
				numbers[i] = number
				numbers[j] = 21 - number
		next += 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sides.size():
		var corners: Array = sides[i]
		var middle: Vector3 = (corners[0] + corners[1] + corners[2]) / 3
		var normal := middle.normalized()
		if (corners[1] - corners[0] as Vector3).cross(corners[2] - corners[0]).dot(normal) > 0:
			corners.reverse()
		# The number stands towards the first corner.
		var up: Vector3 = (corners[0] - middle).normalized()
		var right := up.cross(normal)
		var number: int = numbers[i] - 1
		for c in 3:
			var from_middle: Vector3 = (corners[c] - middle) / (SIDE * 0.42)
			tool.set_normal(normal)
			tool.set_color([Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1)][c])
			tool.set_uv(Vector2(from_middle.dot(right), -from_middle.dot(up)))
			tool.set_uv2(Vector2(number % 5, number / 5))
			tool.add_vertex(corners[c])
	return tool.commit()


## A die with twenty sides.
func _die(color: Color, at: Vector3) -> void:
	var points := _corners()
	var body := RigidBody3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = _sides(points)
	# Not in what shiny things reflect, because it moves. See Look._reflections.
	mesh.layers = 2
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = RESIN
	paint.set_shader_parameter("color", color)
	_paints.append(paint)
	mesh.material_override = paint
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	shape.shape = hull
	body.add_child(shape)
	_dice.append(body)
	body.mass = 0.02
	body.collision_layer = 4
	body.collision_mask = 1 | 4
	body.continuous_cd = true
	body.position = at
	body.rotation = Vector3(randf(), randf(), randf()) * TAU
	body.contact_monitor = true
	body.max_contacts_reported = 2
	body.body_entered.connect(func(_other: Node) -> void:
		if body.linear_velocity.length() > 0.25:
			knocked.emit(body.global_position, minf(body.linear_velocity.length() / 3, 1)))
	add_child(body)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var from := camera.project_ray_origin(event.position)
		var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(event.position) * 10, 4 | 2)
		query.collide_with_areas = true
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit and hit.collider is RigidBody3D:
			_held = hit.collider
			_held.gravity_scale = 0
			_aim = _held.global_position
			get_viewport().set_input_as_handled()


## A held die follows the mouse everywhere, also over buttons.
func _input(event: InputEvent) -> void:
	if not _held:
		return
	if event is InputEventMouseMotion:
		var above := Plane(Vector3.UP, Look.TABLE_HEIGHT + 0.14)
		var hit: Variant = above.intersects_ray(camera.project_ray_origin(event.position), camera.project_ray_normal(event.position))
		if hit != null:
			_aim = hit
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_held.gravity_scale = 1
		_held.angular_velocity = Vector3(randf_range(-30, 30), randf_range(-30, 30), randf_range(-30, 30))
		_held = null
		get_viewport().set_input_as_handled()


## Where the die is that the mouse holds, or null.
func held_at() -> Variant:
	return _held.global_position if _held else null


func _physics_process(_delta: float) -> void:
	if _held:
		var there := _aim - _held.global_position
		_held.linear_velocity = (there * 14).limit_length(5)
