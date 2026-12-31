class_name TableCharacter
extends Node3D
## Somebody who sits at the table, with their seat. The origin is on the floor and the
## character looks along +Z, to the table. This one is a simple pawn; SkeletonCharacter
## brings a 3D model to life. For your own kind of character, extend this class.

## The mouse finds characters in this layer.
const LAYER := 8
const FEELINGS: Array[String] = ["happy", "sad", "angry", "surprised", "relaxed"]

## The point that the character looks at, in the world.
var looking_at := Vector3.ZERO
var feeling := ""
## From 0 to 1, how much of the feeling shows.
var strength := 0.0

var _time := randf() * 10.0
var _feel_until := 0.0
var _gesture := 0.0
var _head: Node3D
var _arm: Node3D


## Shows a feeling for a while: one of FEELINGS.
func feel(what: String, seconds := 2.5) -> void:
	feeling = what
	_feel_until = _time + seconds


## Moves the free hand, as if to play a card.
func reach() -> void:
	_gesture = 1.0


## Where the name belongs, in the world.
func top() -> Vector3:
	return global_transform * Vector3(0, 1.3, 0)


## Where the hand of cards is held, in the world. +Z is the side that others see, the backs of the cards.
func held_cards() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.72, 0.24))


func _ready() -> void:
	var body := Area3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	body.monitoring = false
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = maxf(0.6, top().y - global_position.y - 0.25)
	shape.shape = capsule
	shape.position.y = 0.2 + capsule.height / 2
	body.add_child(shape)
	add_child(body)


func _process(delta: float) -> void:
	_time += delta
	strength = move_toward(strength, 1.0 if _time < _feel_until else 0.0, delta * 4)
	_gesture = move_toward(_gesture, 0.0, delta * 1.6)
	animate(delta)


## Moves the body. Called for every frame.
func animate(delta: float) -> void:
	if not _head:
		return
	var there := _head.get_parent_node_3d().to_local(looking_at) - _head.position
	var turn := Vector3(clampf(-atan2(there.y, Vector2(there.x, there.z).length()), -0.4, 0.6), clampf(atan2(there.x, there.z), -1.0, 1.0), 0)
	_head.rotation = _head.rotation.lerp(turn, 1 - exp(-6 * delta))
	var jump := absf(sin(_time * 9)) * 0.03 if feeling in ["happy", "surprised"] else -0.03 if feeling == "sad" else 0.0
	_head.position.y = 0.95 + sin(_time * 1.8) * 0.004 + jump * strength
	_arm.position = Vector3(-0.2, 0.62 + 0.1 * sin(_gesture * PI), 0.2 + 0.22 * sin(_gesture * PI))


## A pawn in this colour on a stool.
static func pawn(color: Color) -> TableCharacter:
	var out := TableCharacter.new()
	var skin := _paint(color, 0.55)
	var dark := _paint(color.darkened(0.5), 0.7)
	var wood := _paint(Color("5a3a22"), 0.8)
	out._part(_cylinder(0.2, 0.2, 0.05), wood, Vector3(0, 0.28, 0))
	out._part(_cylinder(0.05, 0.14, 0.26), wood, Vector3(0, 0.13, 0))
	out._part(_cylinder(0.11, 0.2, 0.5), skin, Vector3(0, 0.55, 0))
	out._part(_cylinder(0.125, 0.135, 0.05), dark, Vector3(0, 0.79, 0))
	out._head = Node3D.new()
	out._head.position.y = 0.95
	out.add_child(out._head)
	out._part(_ball(0.16), skin, Vector3.ZERO, out._head)
	for side: float in [-1.0, 1.0]:
		out._part(_ball(0.035), _paint(Color.WHITE, 0.2), Vector3(side * 0.06, 0.03, 0.135), out._head)
		out._part(_ball(0.018), _paint(Color("16161c"), 0.1), Vector3(side * 0.06, 0.03, 0.163), out._head)
	out._arm = out._part(_ball(0.045), dark, Vector3(-0.2, 0.62, 0.2))
	out._part(_ball(0.045), dark, Vector3(0.06, 0.66, 0.22))
	return out


func _part(mesh: Mesh, paint: Material, at: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint
	part.position = at
	parent.add_child(part)
	return part


static func _cylinder(top_radius: float, bottom_radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	return mesh


static func _ball(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2
	return mesh


static func _paint(color: Color, roughness: float) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = roughness
	return paint
