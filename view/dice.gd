class_name Dice
extends Node3D
## Some dice to play with. Grab one and throw it. They mean nothing to the rules.

const SIDE := 0.026

## A die knocked on something: where, and how hard, from 0 to 1.
signal knocked(at: Vector3, how: float)

var camera: Camera3D
var _held: RigidBody3D
var _aim := Vector3.ZERO


func _ready() -> void:
	var table := StaticBody3D.new()
	_wall(table, Vector3(Look.HALF * 2, 0.1, Look.HALF * 2), Vector3(0, Look.TABLE_HEIGHT - 0.05, 0))
	for i in 4:
		var out := Vector3.BACK.rotated(Vector3.UP, i * PI / 2)
		var size := Vector3(Look.HALF * 2, 1.2, 0.1) if i % 2 == 0 else Vector3(0.1, 1.2, Look.HALF * 2)
		_wall(table, size, out * (Look.HALF + 0.05) + Vector3(0, Look.TABLE_HEIGHT + 0.5, 0))
	add_child(table)
	var colors: Array[Color] = [Color("c23a4b"), Color("3fae8c"), Color("4b7fd1"), Color("d9a13f")]
	for i in colors.size():
		_die(colors[i], Vector3(-0.09 + i * 0.06, Look.TABLE_HEIGHT + 0.05, 0.0))


func _wall(body: StaticBody3D, size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)


## A die with twenty sides.
func _die(color: Color, at: Vector3) -> void:
	var g := (1 + sqrt(5)) / 2
	var points := PackedVector3Array()
	for a: float in [-1.0, 1.0]:
		for b: float in [-g, g]:
			points.append_array([Vector3(0, a, b), Vector3(a, b, 0), Vector3(b, 0, a)])
	for i in points.size():
		points[i] *= SIDE / 2
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		for j in range(i + 1, 12):
			for k in range(j + 1, 12):
				var edge := SIDE * 1.01
				if points[i].distance_to(points[j]) > edge or points[j].distance_to(points[k]) > edge or points[i].distance_to(points[k]) > edge:
					continue
				var corners := [points[i], points[j], points[k]]
				var normal := (points[i] + points[j] + points[k]).normalized()
				if (points[j] - points[i]).cross(points[k] - points[i]).dot(normal) > 0:
					corners.reverse()
				for c: Vector3 in corners:
					tool.set_normal(normal)
					tool.add_vertex(c)
	var body := RigidBody3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = tool.commit()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.12
	paint.rim_enabled = true
	paint.rim = 0.4
	mesh.material_override = paint
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	shape.shape = hull
	body.add_child(shape)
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


func _physics_process(_delta: float) -> void:
	if _held:
		var there := _aim - _held.global_position
		_held.linear_velocity = (there * 14).limit_length(5)
