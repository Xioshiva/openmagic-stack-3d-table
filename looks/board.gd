class_name Board
extends Node3D
## The table itself: a carved frame around the cloth, legs, and something to play with at each corner.
## The corners reach outwards, so they take no room from the cards. Look says what all of it is made of.

## Something at a corner makes a sound: a name from SoundMaker, where, how loud and how high.
signal sounded(name: String, at: Vector3, louder: float, pitch: float)

## From the middle to the middle of a corner.
const CORNER := Look.HALF + 0.078
const REACH := 0.148
## Cards, dice and characters in front of a corner piece keep the click for themselves.
const BEFORE := 2 | 4 | 8

var pieces: Array[CornerPiece] = []


func _init(cloth: Material, wood: Material) -> void:
	var below := wood
	if wood is StandardMaterial3D:
		below = wood.duplicate()
		below.uv1_triplanar = true
	var bronze := Look.bronze()
	var top := Vector3(0, Look.TABLE_HEIGHT, 0)

	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * Look.HALF * 2
	Look._shape(self, sheet, cloth, top)
	# A lip at the cloth, a groove for the brass, a round band, and an edge for the rope to lie in.
	Look._shape(self, Shapes.frame(Look.HALF, [Vector2(0, -0.004), Vector2(0, 0.009), Vector2(0.002, 0.0135), Vector2(0.006, 0.015), Vector2(0.011, 0.015), Vector2(0.011, 0.015),
		Vector2(0.0125, 0.0125), Vector2(0.0125, 0.0125), Vector2(0.0185, 0.0125), Vector2(0.0185, 0.0125), Vector2(0.02, 0.0155), Vector2(0.02, 0.0155),
		Vector2(0.027, 0.0185), Vector2(0.036, 0.0195), Vector2(0.044, 0.018), Vector2(0.05, 0.0135), Vector2(0.05, 0.0135), Vector2(0.052, 0.006), Vector2(0.072, 0.002), Vector2(0.072, 0.002),
		Vector2(0.072, -0.012), Vector2(0.066, -0.02), Vector2(0.066, -0.02), Vector2(0.066, -0.075), Vector2(0.066, -0.075), Vector2(0.076, -0.083), Vector2(0.077, -0.09), Vector2(0.072, -0.097), Vector2(0.03, -0.1)], CORNER, REACH - 0.006), wood, top)
	Look._shape(self, Shapes.frame(Look.HALF, [Vector2(0.0125, 0.0125), Vector2(0.0135, 0.0148), Vector2(0.0155, 0.0155), Vector2(0.0175, 0.0148), Vector2(0.0185, 0.0125)], CORNER, REACH - 0.006), Look._brass(), top)
	Look._shape(self, Shapes.rope(Look.HALF, 0.0625, 0.0115, CORNER, REACH - 0.006), below, top + Vector3(0, 0.0095, 0))

	var outer := Look.HALF + Look.FRAME
	Look._box(self, below, Vector3(outer * 1.72, 0.075, outer * 1.72), top - Vector3(0, 0.07, 0))
	var leg := Shapes.turned([Vector2(0, 0), Vector2(0.03, 0), Vector2(0.036, 0.012), Vector2(0.03, 0.03), Vector2(0.024, 0.05), Vector2(0.034, 0.12), Vector2(0.05, 0.22), Vector2(0.052, 0.27),
		Vector2(0.036, 0.315), Vector2(0.036, 0.315), Vector2(0.056, 0.325), Vector2(0.056, 0.34), Vector2(0.056, 0.34), Vector2(0.042, 0.35), Vector2(0.042, 0.35), Vector2(0.05, 0.43)], 28)
	# A dish at each corner, carried by a turned knob.
	var dish := Shapes.turned([Vector2(0, -0.215), Vector2(0.012, -0.21), Vector2(0.018, -0.198), Vector2(0.012, -0.186), Vector2(0.012, -0.186), Vector2(0.03, -0.18), Vector2(0.034, -0.168), Vector2(0.034, -0.168),
		Vector2(0.05, -0.15), Vector2(0.09, -0.105), Vector2(0.128, -0.05), Vector2(0.136, -0.028), Vector2(0.136, -0.028), Vector2(0.144, -0.022), Vector2(0.144, 0.004), Vector2(0.14, 0.01)], 48)
	var ring := Shapes.turned([Vector2(0.146, -0.012), Vector2(REACH + 0.002, -0.006), Vector2(REACH + 0.002, 0.013), Vector2(0.146, 0.02), Vector2(0.139, 0.022), Vector2(0.134, 0.019), Vector2(0.132, 0.012), Vector2(0.132, 0.002)], 64)
	var stud := SphereMesh.new()
	stud.radius = 0.0042
	stud.height = 0.0064
	stud.radial_segments = 12
	stud.rings = 6
	var kinds: Array = [CornerPiece.Stones, CornerPiece.Planets, CornerPiece.Fire, CornerPiece.Pond]
	for i in 4:
		# From the far left corner around the table, as the clock goes.
		var way := Vector3(-1, 0, -1).rotated(Vector3.UP, -i * PI / 2)
		Look._shape(self, leg, below, way * outer * 0.8)
		var at := way * CORNER + top
		Look._shape(self, dish, below, at)
		Look._shape(self, ring, bronze, at)
		for k in 12:
			Look._shape(self, stud, bronze, at + Vector3(0.1405, 0.0215, 0).rotated(Vector3.UP, (k + 0.5) * TAU / 12)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var piece: CornerPiece = kinds[i].new()
		piece.position = at
		piece.sounded.connect(func(name: String, louder: float, pitch: float) -> void: sounded.emit(name, piece.global_position, louder, pitch))
		add_child(piece)
		pieces.append(piece)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var camera := get_viewport().get_camera_3d()
	var from := camera.project_ray_origin(event.position)
	var way := camera.project_ray_normal(event.position)
	var query := PhysicsRayQueryParameters3D.create(from, from + way * 10, CornerPiece.LAYER | BEFORE)
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit and hit.collider is CornerPiece:
		hit.collider.poke(from, way)
		get_viewport().set_input_as_handled()
