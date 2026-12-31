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
## In the middle of the cloth, or null.
var centre: Centre
## A stone in the frame for every side of the table, from ours on, as the clock goes.
var _stones: Array[MeshInstance3D] = []


func _init(cloth: Material, wood: Material, middle: Centre = null) -> void:
	add_to_group("board")
	centre = middle
	var below := wood
	if wood is StandardMaterial3D:
		below = wood.duplicate()
		below.uv1_triplanar = true
	var bronze := Look.bronze()
	var top := Vector3(0, Look.TABLE_HEIGHT, 0)

	Look._shape(self, Shapes.sheet(Look.HALF, Centre.RADIUS + 0.004 if centre else 0.0), cloth, top)
	if centre:
		centre.position = top
		add_child(centre)
	# A gilded lip at the cloth, a groove for the beads, a round band, and an edge for the rope to lie in.
	var brass := Look._brass()
	Look._shape(self, Shapes.frame(Look.HALF, [Vector2(-0.0005, -0.004), Vector2(-0.0005, 0.0085), Vector2(0.0015, 0.0135), Vector2(0.0045, 0.0155), Vector2(0.0075, 0.0145), Vector2(0.009, 0.011)], CORNER, REACH - 0.006), brass, top)
	Look._shape(self, Shapes.frame(Look.HALF, [Vector2(0.0085, 0.0095), Vector2(0.0205, 0.0095), Vector2(0.0205, 0.0095), Vector2(0.0215, 0.0155), Vector2(0.0215, 0.0155),
		Vector2(0.027, 0.0185), Vector2(0.036, 0.0195), Vector2(0.044, 0.018), Vector2(0.05, 0.0135), Vector2(0.05, 0.0135), Vector2(0.052, 0.006), Vector2(0.072, 0.002), Vector2(0.072, 0.002),
		Vector2(0.072, -0.012), Vector2(0.066, -0.02), Vector2(0.066, -0.02), Vector2(0.066, -0.075), Vector2(0.066, -0.075), Vector2(0.076, -0.083), Vector2(0.077, -0.09), Vector2(0.072, -0.097), Vector2(0.03, -0.1)], CORNER, REACH - 0.006), wood, top)
	Look._shape(self, Shapes.rope(Look.HALF, 0.0625, 0.0115, CORNER, REACH - 0.006), bronze, top + Vector3(0, 0.0095, 0))
	var bead := SphereMesh.new()
	bead.radius = 0.005
	bead.height = 0.01
	bead.radial_segments = 10
	bead.rings = 5
	_along(bead, brass, 0.0148, 0.0102, 0.0118, 0.0)
	# Stars let into the band, with a small stud between them
	_along(Centre.star(4, 0.0052, 0.0125, 0.0032), brass, 0.0365, 0.0192, 0.1, 0.055)
	var small := bead.duplicate()
	small.radius = 0.0034
	small.height = 0.0048
	_along(small, brass, 0.0365, 0.0194, 0.1, 0.055, 0.5)
	_set_stones(brass, bronze, top)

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


## Puts copies of this shape along all four sides, `out` from the cloth, about every `pitch` metres. They
## leave `free` metres to each side of the stones, and begin `late` steps from the middle.
func _along(mesh: Mesh, material: Material, out: float, high: float, pitch: float, free: float, late := 0.0) -> void:
	var reach := CORNER - Shapes._chord(CORNER - Look.HALF - out, REACH - 0.006) - 0.004
	var count := int(reach / pitch)
	pitch = reach / (count + 0.5)
	var places: Array[Transform3D] = []
	for side in 4:
		var turned := Basis(Vector3.UP, side * PI / 2)
		for i in range(-count, count + 1):
			var at := (i + late) * pitch
			if absf(at) >= free and absf(at) < reach:
				places.append(Transform3D(turned, turned * Vector3(at, Look.TABLE_HEIGHT + high, Look.HALF + out)))
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = mesh
	all.instance_count = places.size()
	for i in places.size():
		all.set_instance_transform(i, places[i])
	var row := MultiMeshInstance3D.new()
	row.multimesh = all
	row.material_override = material
	row.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(row)


## An oval stone in the middle of each side, which shines in a player's colour.
func _set_stones(brass: Material, bronze: Material, top: Vector3) -> void:
	var mount := Shapes.turned([Vector2(0.0205, 0), Vector2(0.0195, 0.0035), Vector2(0.0165, 0.0055), Vector2(0.0145, 0.0045), Vector2(0.0135, 0.0035), Vector2(0.0135, 0.0035), Vector2(0, 0.0035)], 40)
	var stone := Shapes.turned([Vector2(0.0128, 0.002), Vector2(0.0125, 0.0052), Vector2(0.0108, 0.0082), Vector2(0.0075, 0.0105), Vector2(0.0038, 0.0117), Vector2(0, 0.012)], 40)
	var paint := Look._shader(STONE)
	for side in 4:
		var turned := Basis(Vector3.UP, TableLayout.TURNS[4][side])
		var place := Transform3D(turned * Basis.from_scale(Vector3(1.75, 1, 1)), top + turned * Vector3(0, 0.0165, Look.HALF + 0.0365))
		Look._shape(self, mount, brass, Vector3.ZERO).transform = place
		var gem := Look._shape(self, stone, paint)
		gem.transform = place
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stones.append(gem)
		for way: int in [-1, 1]:
			var wing := Look._shape(self, Centre.star(4, 0.0045, 0.019, 0.0045), bronze)
			wing.transform = Transform3D(turned * Basis.from_scale(Vector3(1.1, 1, 0.6)), top + turned * Vector3(way * 0.043, 0.0188, Look.HALF + 0.0365))


## Shows who sits where: a colour for each side with a player, by its turn around the table. The stone of
## the `active` side shines, and the hand in the middle points at it. The other stones are dark.
func show_players(colors: Dictionary, active: float) -> void:
	for side in 4:
		var turn: float = TableLayout.TURNS[4][side]
		var color := Color("3a4048")
		for at: float in colors:
			if absf(angle_difference(at, turn)) < 0.1:
				color = colors[at]
		_stones[side].set_instance_shader_parameter("color", color)
		var lit := 1.0 if absf(angle_difference(active, turn)) < 0.1 else 0.0
		var stone := _stones[side]
		if stone.get_meta("lit", 0.0) != lit:
			create_tween().tween_method(func(t: float) -> void: stone.set_instance_shader_parameter("lit", t), 1 - lit, lit, 0.6)
			stone.set_meta("lit", lit)
	if centre:
		centre.point_at(active)


const STONE := "
shader_type spatial;
instance uniform vec4 color : source_color = vec4(0.05, 0.06, 0.08, 1.0);
instance uniform float lit = 0.0;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Light gathers opposite of where it comes in.
	float inside = smoothstep(-0.012, 0.012, at.z) * smoothstep(0.013, 0.004, length(at.xz));
	float breath = 0.85 + 0.15 * sin(TIME * 2.0);
	ALBEDO = color.rgb * mix(0.35, 0.9, inside);
	EMISSION = color.rgb * (inside * 0.35 + lit * breath * (0.5 + 1.6 * inside) + 0.25 * pow(1.0 - facing, 2.0));
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.04;
}"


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
