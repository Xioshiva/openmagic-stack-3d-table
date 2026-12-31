class_name SkeletonCharacter
extends TableCharacter
## A character from a glTF file (.glb or .vrm) that sits in its resting pose. It looks around,
## blinks, breathes and shows feelings, as far as the model has what that needs:
## - bones called head, neck, chest, upper_arm_R, and tail_1, tail_2...
## - face shapes called blink, happy, sad, angry, surprised and relaxed
## - a mesh with CardFan in its name, whose place the real hand of cards takes

var skeleton: Skeleton3D

var _faces: Array[Array] = []  # [mesh, {shape name: number}]
var _rest := {}  # bone name: its resting place in the skeleton
var _forward := Vector3.BACK
var _look := Vector2.ZERO
var _next_blink := 2.0
var _blink := 0.0
var _held := Transform3D(Basis.IDENTITY, Vector3(0, 0.7, 0.3))
var _top := 1.35


static func from_model(model: Node3D) -> SkeletonCharacter:
	var out := SkeletonCharacter.new()
	out.add_child(model)
	out._read(model)
	return out


func _read(model: Node3D) -> void:
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	skeleton = found[0]
	for i in skeleton.get_bone_count():
		_rest[skeleton.get_bone_name(i)] = skeleton.get_bone_global_rest(i)
	var fan: MeshInstance3D
	var body: MeshInstance3D
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if "CardFan" in mesh.name:
			fan = mesh
		elif mesh.skin:
			body = mesh
		var shapes := {}
		for i in mesh.get_blend_shape_count():
			shapes[String(mesh.mesh.get_blend_shape_name(i))] = i
		if shapes:
			_faces.append([mesh, shapes])
		# Skinned meshes move away from where the engine expects them.
		mesh.extra_cull_margin = 1.0
	if body and _rest.has("head"):
		_forward = (_moved(body.skin, "head").basis * Vector3.BACK).normalized()
	if _rest.has("head"):
		_top = (_from_skeleton() * (_rest.head as Transform3D)).origin.y + 0.5
	if fan and fan.skin and _rest.has("hand_L"):
		_held = _place_of(fan)
		fan.hide()


## From the skeleton's space to this node's.
func _from_skeleton() -> Transform3D:
	var out := Transform3D.IDENTITY
	var node: Node3D = skeleton
	while node != self:
		out = node.transform * out
		node = node.get_parent_node_3d()
	return out


## How the resting pose moves what hangs on this bone, compared to how it was modelled.
func _moved(skin: Skin, bone: String) -> Transform3D:
	var number := skeleton.find_bone(bone)
	for i in skin.get_bind_count():
		if skin.get_bind_bone(i) == number or skin.get_bind_name(i) == bone:
			return _rest[bone] * skin.get_bind_pose(i)
	return Transform3D.IDENTITY


## Finds out how the modelled fan of cards is held, from its shape.
func _place_of(fan: MeshInstance3D) -> Transform3D:
	var box := fan.mesh.get_aabb()
	var move := _from_skeleton() * _moved(fan.skin, "hand_L")
	var axes: Array[Vector3] = []
	for i in 3:
		axes.append((move.basis * Vector3.ZERO.move_toward(_axis(i), 1)).normalized())
	var thin := box.size.min_axis_index()
	var outside := axes[thin] if axes[thin].z > 0 else -axes[thin]
	var up := Vector3.DOWN
	for i in 3:
		if i != thin:
			for candidate: Vector3 in [axes[i], -axes[i]]:
				if candidate.y > up.y:
					up = candidate
	return Transform3D(Basis(up.cross(outside), up, outside).orthonormalized(), move * box.get_center())


static func _axis(i: int) -> Vector3:
	return [Vector3.RIGHT, Vector3.UP, Vector3.BACK][i]


func top() -> Vector3:
	return global_transform * Vector3(0, _top, 0)


func held_cards() -> Transform3D:
	return global_transform * _held


func animate(delta: float) -> void:
	if not skeleton:
		return
	_animate_head(delta)
	_animate_body()
	_animate_face(delta)


func _animate_head(delta: float) -> void:
	if not _rest.has("head"):
		return
	var head: Transform3D = _rest.head
	var there := skeleton.global_transform.affine_inverse() * looking_at - head.origin
	var goal := _angles(there)
	goal = Vector2(clampf(goal.x, -1.05, 1.05), clampf(goal.y, -0.45, 0.45))
	goal += Vector2(sin(_time * 0.7), sin(_time * 1.1)) * 0.03
	if feeling == "sad":
		goal.y -= 0.3 * strength
	elif feeling == "happy":
		goal.y += 0.12 * sin(_time * 8) * strength
	_look = _look.lerp(goal, 1 - exp(-4 * delta))
	var from := _angles(_forward)
	if _rest.has("neck"):
		_turn("neck", from, from.lerp(_look, 0.35))
	_turn("head", from, _look)


## Left and right, up and down.
func _angles(direction: Vector3) -> Vector2:
	return Vector2(atan2(direction.x, direction.z), atan2(direction.y, Vector2(direction.x, direction.z).length()))


## Turns a bone from looking in one direction to another, both in the skeleton's space.
func _turn(bone: String, from: Vector2, to: Vector2) -> void:
	var rest: Transform3D = _rest[bone]
	var look := func(a: Vector2) -> Basis: return Basis(Vector3.UP, a.x) * Basis(Vector3.RIGHT, -a.y)
	var turned: Basis = look.call(to) * (look.call(from) as Basis).inverse() * rest.basis
	var number := skeleton.find_bone(bone)
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(number)).basis
	skeleton.set_bone_pose_rotation(number, (parent.orthonormalized().inverse() * turned.orthonormalized()).get_rotation_quaternion())


func _animate_body() -> void:
	_swing("chest", Vector3.RIGHT, sin(_time * 1.6) * 0.012)
	for i in range(1, 6):
		_swing("tail_%d" % i, Vector3.UP, sin(_time * 1.3 - i * 0.7) * 0.1)
	for side: String in ["ear_L", "ear_R"]:
		_swing(side, Vector3.RIGHT, 0.2 * pow(maxf(0, sin(_time * 0.9 + (1 if side == "ear_L" else 0))), 24))
	_swing("upper_arm_R", Vector3.RIGHT, -0.75 * sin(_gesture * PI))
	if strength > 0 and feeling in ["happy", "angry"]:
		_swing("upper_arm_R", Vector3.RIGHT, -0.35 * strength * absf(sin(_time * 7)))


## Turns a bone away from its resting place, around an axis of the whole skeleton.
func _swing(bone: String, axis: Vector3, angle: float) -> void:
	if not _rest.has(bone):
		return
	var number := skeleton.find_bone(bone)
	var up := (_rest[skeleton.get_bone_name(skeleton.get_bone_parent(number))] as Transform3D).basis.orthonormalized()
	var local := (up.inverse() * axis).normalized()
	skeleton.set_bone_pose_rotation(number, Quaternion(local, angle) * skeleton.get_bone_rest(number).basis.get_rotation_quaternion())


func _animate_face(delta: float) -> void:
	_next_blink -= delta
	if _next_blink < 0:
		_next_blink = randf_range(1.8, 5.5)
		_blink = 1.0
	_blink = move_toward(_blink, 0, delta * 6)
	for face in _faces:
		var mesh: MeshInstance3D = face[0]
		var shapes: Dictionary = face[1]
		for what in FEELINGS:
			if shapes.has(what):
				mesh.set_blend_shape_value(shapes[what], strength if what == feeling else 0.0)
		if shapes.has("blink"):
			var closed := feeling in ["happy", "relaxed"] and strength > 0.5
			mesh.set_blend_shape_value(shapes.blink, 0.0 if closed else sin(_blink * PI))
