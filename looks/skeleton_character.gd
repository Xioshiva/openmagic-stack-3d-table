class_name SkeletonCharacter
extends TableCharacter
## A character from a glTF file (.glb or .vrm) that sits in its resting pose. It looks around,
## blinks, breathes, leans, reaches for the table and shows feelings, as far as the model has what
## that needs:
## - bones called head, neck, chest, spine, and tail_1, tail_2..., or as Godot calls the bones of a human,
##   such as Head and LeftLowerArm
## - an arm of shoulder_R, upper_arm_R, lower_arm_R and hand_R, which reaches for the table
## - the same with _L, which holds the cards, with fingers of three bones each: thumb1_L, index1_L...
## - loose parts that swing after the head: ear_L, ear_R, hat_1, hat_2, hood, flower, scarf_1,
##   frill_L, frill_R, sleeve_L, sleeve_R, sash_1
## - face shapes called blink, happy, sad, angry, surprised and relaxed, lookLeft, lookRight, lookUp
##   and lookDown for the eyes, and aa, oh and ee for the mouth
## - a bone called jaw, which opens the mouth if there are no shapes for it, and lip_corner_L and lip_corner_R
## - a mesh with CardFan in its name, whose place the real hand of cards takes

## What Godot calls the bones of a human, without Left and Right, and what they are called here.
const HUMAN := {
	"Hips": "hips", "Spine": "spine", "Chest": "chest", "Neck": "neck", "Head": "head", "Jaw": "jaw",
	"Shoulder": "shoulder", "UpperArm": "upper_arm", "LowerArm": "lower_arm", "Hand": "hand",
	"UpperLeg": "upper_leg", "LowerLeg": "lower_leg", "Foot": "foot", "Toes": "toes",
	"ThumbMetacarpal": "thumb1", "ThumbProximal": "thumb2", "ThumbDistal": "thumb3",
	"IndexProximal": "index1", "IndexIntermediate": "index2", "IndexDistal": "index3",
	"MiddleProximal": "middle1", "MiddleIntermediate": "middle2", "MiddleDistal": "middle3",
	"RingProximal": "ring1", "RingIntermediate": "ring2", "RingDistal": "ring3",
	"LittleProximal": "little1", "LittleIntermediate": "little2", "LittleDistal": "little3",
}
## Other names of face shapes.
const SHAPES := {"look_L": "lookLeft", "look_R": "lookRight", "look_up": "lookUp", "look_down": "lookDown"}
## How far the jaw opens, in radians.
const JAW := 0.38

## Bones whose skin hands can lie on.
const BODY: Array[String] = ["hips", "spine", "chest", "neck", "leg", "robe", "tunic", "cloak", "mantle", "sash", "scarf"]
## Loose parts, and how far they swing.
const LOOSE := {
	"ear_L": 0.7, "ear_R": 0.7, "hat_1": 0.45, "hat_2": 0.8, "hood": 0.3, "flower": 0.6, "scarf_1": 0.35,
	"frill_L": 0.3, "frill_R": 0.3, "sleeve_L": 0.4, "sleeve_R": 0.4, "sash_1": 0.3,
}

var skeleton: Skeleton3D
## Bones that are always turned, by so many degrees: forward if the bone points up, back if it hangs. For
## clothes that would go through the table.
var tucked := {}

## How this one holds the cards, on top of what the bones say: `at` moves the hand, `turn` turns it by so many
## degrees, and `cards` moves the cards in it. All three are lists of three numbers.
var hold := {}

var _left: Arm
var _right: Arm
var _free: Idle.Hand  # the right hand on its way
var _busy_at := -10.0  # when it did something else than `idle` says
var _hold := Transform3D.IDENTITY  # where the left hand is while it holds cards, in this node's space
var _hold_at := Vector3.INF  # where it is now, or INF while there are no cards
var _fan := Transform3D.IDENTITY  # the cards in the space of that hand
var _faces: Array[Array] = []  # [mesh, {shape name: number}]
var _rest := {}  # bone name: its resting place in the skeleton
var _turned := {}  # bone name: from the skeleton's directions to those of the bone it hangs on
var _bends := {}  # bone name: how it turns in this picture, on top of its resting place
var _forward := Vector3.BACK
var _outward := Transform3D.IDENTITY  # from the skeleton's space to this node's
var _held := Transform3D(Basis.IDENTITY, Vector3(0, 0.7, 0.3))
var _top := 1.35

var _eyes: Eyes
var _to_head := Transform3D.IDENTITY  # from the space of the face to that of the head's bone
var _talk := 0.0
var _speaks := false  # there are shapes for the mouth
var _open := 0.0
var _smile := 0.0
var _measured := false
var _lean := 0.0
# How the loose parts swing: to the side and forward.
var _swing := Vector2.ZERO
var _swing_speed := Vector2.ZERO


## `back` is how much further from the table this one sits, for a big belly or a wide robe. `pose` is how it sits, if
## the model does not: for the name of a bone its turn and its place, as the seven numbers x, y, z, w, x, y and z.
static func from_model(model: Node3D, back := 0.0, holds := {}, pose := {}) -> SkeletonCharacter:
	var out := SkeletonCharacter.new()
	out.hold = holds
	out.add_child(model)
	model.position.z -= back
	out._sit(model, pose)
	out._read(model)
	return out


## Takes this pose for the resting one, and calls bones and shapes what the rest of this script calls them.
func _sit(model: Node3D, pose: Dictionary) -> void:
	for body: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
		for bone: String in pose:
			var number := body.find_bone(bone)
			var v: Array = pose[bone]
			if number >= 0:
				var turn := Quaternion(v[0], v[1], v[2], v[3]).normalized()
				body.set_bone_rest(number, Transform3D(Basis(turn), Vector3(v[4], v[5], v[6])))
				body.reset_bone_pose(number)
		for i in body.get_bone_count():
			body.set_bone_name(i, _short_name(body.get_bone_name(i)))
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.skin.get_bind_count() if mesh.skin else 0:
			if mesh.skin.get_bind_name(i):
				mesh.skin.set_bind_name(i, _short_name(mesh.skin.get_bind_name(i)))
		for i in mesh.get_blend_shape_count():
			var called := String(mesh.mesh.get_blend_shape_name(i))
			if called in SHAPES and mesh.mesh is ArrayMesh:
				(mesh.mesh as ArrayMesh).set_blend_shape_name(i, SHAPES[called])


## "LeftHand" is hand_L here.
static func _short_name(bone: String) -> String:
	for side: String in ["Left", "Right"]:
		if bone.begins_with(side) and HUMAN.has(bone.trim_prefix(side)):
			return "%s_%s" % [HUMAN[bone.trim_prefix(side)], side[0]]
	return HUMAN.get(bone, bone)


func _read(model: Node3D) -> void:
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	skeleton = found[0]
	for i in skeleton.get_bone_count():
		_rest[skeleton.get_bone_name(i)] = skeleton.get_bone_global_rest(i)
	_outward = _from_skeleton()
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
		# Moving parts leave the space that the engine expects. More than needed would make it seem
		# closer to the camera than it is, and draw it finer.
		mesh.extra_cull_margin = 0.1
		# Not in what shiny things reflect, because it moves. See Look._reflections.
		mesh.layers = 2
	_speaks = _faces.any(func(face: Array) -> bool: return face[1].has("aa"))
	for face in _faces:
		if face[0].skin and _rest.has("head") and not _eyes:
			_to_head = (_rest.head as Transform3D).affine_inverse() * _moved(face[0].skin, "head")
			_eyes = Eyes.find(face[0], skeleton, _to_head)
			if _eyes:
				gaze.reach = _eyes.reach
	if body and _rest.has("head"):
		_forward = (_moved(body.skin, "head").basis * Vector3.BACK).normalized()
	if _rest.has("head"):
		_top = (_outward * (_rest.head as Transform3D)).origin.y + 0.5
	if fan and fan.skin and _rest.has("hand_L"):
		_held = _place_of(fan)
		fan.hide()
	_left = Arm.find(skeleton, "_L")
	_right = Arm.find(skeleton, "_R")
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for arm: Arm in [_left, _right]:
			if arm and mesh.skin and mesh != fan:
				arm.read_skin(mesh.skin)
	if _left:
		_read_hold()


## Works out how the left hand holds cards so that the eyes can read them and the table sees their backs.
func _read_hold() -> void:
	var three := func(key: String) -> Vector3:
		var a: Array = hold.get(key, [0, 0, 0])
		return Vector3(a[0], a[1], a[2])
	var shoulder := _outward * (skeleton.get_bone_global_rest(_left.bones[1])).origin
	var size := _outward.basis.get_scale().x
	var wrist: Vector3 = shoulder + Vector3(-0.05, -0.02, 1).normalized() * _left.length * size * 0.9 + three.call("at")
	var eyes := (_outward * (_rest.head as Transform3D)).origin + Vector3(0, 0.1, 0.1) if _rest.has("head") else Vector3(0, 1, 0.1)
	# The fronts lean back a little, and look to the eyes.
	var there := eyes - wrist
	var front := Vector3(there.x * 1.2, 0.09, -0.24).normalized()
	var up := (Vector3.UP - front * front.y).normalized()
	var cards := Basis(up.cross(-front), up, -front)
	# The fingers go behind the cards, to the other side and a little up.
	var along := Vector3(-0.75, 0.42, 0.3)
	along = (along - front * along.dot(front)).normalized()
	var hand := Basis(along, front.cross(along), front)
	var extra: Vector3 = three.call("turn")
	hand = Basis.from_euler(extra * PI / 180) * hand
	_hold = Transform3D(hand * _left.palm.inverse(), wrist)
	var middle := up * Card3D.HEIGHT * TableLayout.HELD * 0.44 + cards * (three.call("cards") as Vector3)
	_fan = _hold.affine_inverse() * Transform3D(cards, wrist + _hold.basis * _left.grip * size + middle)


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
	var move := _outward * _moved(fan.skin, "hand_L")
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


func face() -> Vector3:
	if not _rest.has("head"):
		return super()
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("head")).origin + Vector3(0, 0.1, 0) + global_basis.z * 0.1


## The cards move with the hand that holds them.
func held_cards() -> Transform3D:
	if not _left:
		return global_transform * _held
	var hand := _outward * skeleton.get_bone_global_pose(_left.bones[3])
	hand.basis = hand.basis.orthonormalized()
	return global_transform * hand * _fan


## Below the eyes, if they can be found, and otherwise about where they are.
func below_eyes() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if not _rest.has("head"):
		return out
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("head"))
	if _eyes:
		for at in _eyes.below():
			out.append(head * _to_head * at)
	else:
		for side: float in [-0.05, 0.05]:
			out.append(face() + global_basis.x * side)
	return out


## Playing a card also takes a word or two.
func reach() -> void:
	super()
	_talk = 0.9


func animate(delta: float) -> void:
	if not skeleton:
		return
	_bends.clear()
	for bone: String in tucked:
		_bend(bone, Vector3.RIGHT, deg_to_rad(tucked[bone]))
	if not _measured:
		_measure()
	_animate_body(delta)
	_apply_bends()
	_animate_head(delta)
	_hold_cards(delta)
	_animate_arm(delta)
	_animate_face(delta)


# ---- Body ----

## Finds out where belly, legs, chin and cheeks are, for hands that lie on them. A few points are enough.
func _measure() -> void:
	_measured = true
	_apply_bends()
	if _left and _right:
		idle.shoulder = (_outward * skeleton.get_bone_global_pose(_left.bones[1])).origin
	var heads := PackedVector3Array()
	var hands: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if not mesh.skin or "CardFan" in mesh.name:
			continue
		var moves: Array[Transform3D] = []
		var part: Array[int] = []  # 0 for the body, 1 for the head, 2 and 3 for the hands, 4 for what has nothing to do with it
		for i in mesh.skin.get_bind_count():
			var bone := mesh.skin.get_bind_bone(i)
			if bone < 0:
				bone = skeleton.find_bone(mesh.skin.get_bind_name(i))
			var named := skeleton.get_bone_name(bone)
			moves.append(_outward * skeleton.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(i))
			part.append(1 if named in ["head", "jaw"] else 2 if named == "hand_L" else 3 if named == "hand_R" else 0 if BODY.any(func(b: String) -> bool: return b in named) else 4)
		for surface in mesh.mesh.get_surface_count():
			var all := mesh.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
			var bones: Variant = all[Mesh.ARRAY_BONES]
			var weights: Variant = all[Mesh.ARRAY_WEIGHTS]
			if not bones or not weights:
				continue
			@warning_ignore("integer_division")
			var each: int = bones.size() / points.size()
			for i in range(0, points.size(), 3):
				var most := 0
				for j in range(1, each):
					if weights[i * each + j] > weights[i * each + most]:
						most = j
				var bind: int = bones[i * each + most]
				if part[bind] == 0:
					idle.add(moves[bind] * points[i])
				elif part[bind] == 1:
					heads.append(moves[bind] * points[i])
				elif part[bind] < 4:
					hands[part[bind] - 2].append(mesh.skin.get_bind_pose(bind) * points[i])
	idle.measure_head(heads)
	for i in 2:
		var arm: Arm = [_left, _right][i]
		if arm:
			arm.read_shape(hands[i])
			if arm.reach > 0:
				idle.hand_length = arm.reach * _outward.basis.get_scale().x


func _animate_body(delta: float) -> void:
	var time: float = _time * temper.pace
	var lively: float = temper.lively * (1 - 0.8 * slump)
	# Breathing, and slowly shifting the weight
	var breath := sin(time * 1.6)
	_bend("chest", Vector3.RIGHT, breath * -0.012)
	for side: String in ["shoulder_L", "shoulder_R"]:
		# They hang, and jump up in a fright and with every sob.
		_bend(side, Vector3.BACK, (breath * 0.012 - 0.2 * slump + 0.16 * fright + 0.05 * sob) * (1 if side == "shoulder_L" else -1))
	_bend("spine", Vector3.BACK, 0.018 * lively * (sin(time * 0.37) + 0.5 * sin(time * 0.83 + 2)))
	_bend("spine", Vector3.UP, 0.025 * lively * sin(time * 0.29 + 1))

	# Forward to the table when a card is played, and back again. Feelings change how one sits.
	var lean := 0.36 * sin(_gesture * PI)
	match feeling:
		"sad":
			lean += 0.15 * strength + 0.15 * slump - 0.2 * fright + 0.025 * sob
		"surprised":
			lean -= 0.12 * strength
		"angry":
			lean += (0.07 + 0.02 * sin(time * 14)) * strength
		"happy":
			lean += 0.03 * sin(time * 7) * strength
		"relaxed":
			lean -= 0.04 * strength
	lean += idle.lean * (1 - strength) * (1 - sin(_gesture * PI))
	_lean = lerpf(_lean, lean, 1 - exp(-13 * delta))
	_bend("chest", Vector3.UP, idle.shake)
	_bend("spine", Vector3.RIGHT, _lean * 0.6)
	_bend("chest", Vector3.RIGHT, _lean * 0.6)
	# Whoever leans over the table turns less.
	var turned := gaze.body * (1 - smoothstep(0.02, 0.2, _lean))
	_bend("spine", Vector3.UP, turned * 0.08)
	_bend("chest", Vector3.UP, turned * 0.14)

	for i in range(1, 6):
		var wag := 0.1 + (0.12 if feeling in ["happy", "angry"] else 0.0) * strength
		_bend("tail_%d" % i, Vector3.UP, sin(time * 1.3 - i * 0.7) * wag * lively)
	for bone: String in LOOSE:
		_bend(bone, Vector3.BACK, _swing.x * LOOSE[bone])
		_bend(bone, Vector3.RIGHT, _swing.y * LOOSE[bone])
	if not _speaks:
		_animate_mouth(delta)
	# Now and then an ear moves by itself. Of somebody sad they hang down to the sides.
	for side: String in ["ear_L", "ear_R"]:
		_bend(side, Vector3.BACK, 0.55 * slump * (-1 if side == "ear_L" else 1))
		_bend(side, Vector3.RIGHT, 0.2 * pow(maxf(0, sin(time * 0.9 + (1.0 if side == "ear_L" else 0.0))), 24))


## A mouth of bones: it talks, yawns, laughs and gasps.
func _animate_mouth(delta: float) -> void:
	var open := maxf(idle.mouth * (1 - strength), smoothstep(0, 0.2, _talk) * (0.35 + 0.3 * sin(_time * 19) + 0.2 * sin(_time * 7.3)))
	open = maxf(open, spoken.x + 0.7 * spoken.y + 0.5 * spoken.z)
	var smile := idle.smile * (1 - strength)
	match feeling:
		"happy":
			open = maxf(open, (0.42 + 0.14 * sin(_time * 13)) * strength)
			smile = strength
		"surprised":
			open = maxf(open, 0.6 * strength)
		"angry":
			open = maxf(open, (0.16 + 0.1 * sin(_time * 21)) * strength)
			smile = -0.7 * strength
		"sad":
			smile = -strength
			open = maxf(open, 0.5 * fright + (0.12 + 0.12 * sob) * weeps)
	_open = lerpf(_open, maxf(open, 0), 1 - exp(-22 * delta))
	_smile = lerpf(_smile, smile, 1 - exp(-9 * delta))
	_bend("jaw", Vector3.RIGHT, _open * JAW)
	for i in range(1, 4):
		_bend("tongue_%d" % i, Vector3.RIGHT, -_open * JAW * 0.22)
	for side: String in ["L", "R"]:
		_shift("lip_corner_" + side, Vector3(0.004 if side == "L" else -0.004, 0.009, -0.003) * _smile)
	# Noses are never quite still.
	var sniff := pow(maxf(0, sin(_time * temper.pace * 0.7)), 12) * sin(_time * 24)
	_shift("nose", Vector3(0, 0.0022 * sniff * temper.lively, 0))


## Moves a bone away from its resting place, in the direction of the whole skeleton.
func _shift(bone: String, by: Vector3) -> void:
	if not _rest.has(bone):
		return
	var number := skeleton.find_bone(bone)
	var up := (_rest[skeleton.get_bone_name(skeleton.get_bone_parent(number))] as Transform3D).basis
	skeleton.set_bone_pose_position(number, skeleton.get_bone_rest(number).origin + up.inverse() * by)


## Turns a bone away from its resting place, around an axis of the whole skeleton.
func _bend(bone: String, axis: Vector3, angle: float) -> void:
	if not _rest.has(bone):
		return
	if not _turned.has(bone):
		_turned[bone] = (_rest[skeleton.get_bone_name(skeleton.get_bone_parent(skeleton.find_bone(bone)))] as Transform3D).basis.orthonormalized().inverse()
	var turn := Quaternion(((_turned[bone] as Basis) * axis).normalized(), angle)
	_bends[bone] = turn * (_bends[bone] as Quaternion) if _bends.has(bone) else turn


func _apply_bends() -> void:
	for bone: String in _bends:
		var number := skeleton.find_bone(bone)
		skeleton.set_bone_pose_rotation(number, _bends[bone] * skeleton.get_bone_rest(number).basis.get_rotation_quaternion())


# ---- Head ----

func _animate_head(delta: float) -> void:
	if not _rest.has("head"):
		return
	var time: float = _time * temper.pace
	var head := skeleton.get_bone_global_pose(skeleton.find_bone("head"))
	var there := skeleton.global_transform.affine_inverse() * looking_at - head.origin
	gaze.follow(_angles(there), atan2(wide / 2, there.length()), temper, delta)
	_animate_loose(gaze.speed, delta)
	# Feelings move the head, while the eyes stay on what they look at.
	var look: Vector2 = gaze.head + Vector2(sin(time * 0.7), sin(time * 1.1)) * 0.012 * temper.lively
	look += Vector2(-idle.shake * 1.5, -idle.nod)
	var tilt := gaze.tilt + idle.tilt
	match feeling:
		"sad":
			look.y += -0.3 * strength * (1 - 0.9 * slump) + 0.45 * fright + 0.04 * sob
			tilt += 0.1 * slump
		"happy":
			look.y += 0.12 * sin(time * 8) * strength
			tilt += 0.1 * sin(time * 5) * strength
		"angry":
			look.x += 0.05 * sin(time * 17) * strength
	var from := _angles(_forward)
	if _rest.has("neck"):
		_turn("neck", from, from.lerp(look, 0.35), tilt * 0.3)
	_turn("head", from, look, tilt)
	if _eyes:
		head = skeleton.get_bone_global_pose(skeleton.find_bone("head"))
		var point := head.origin + _looking(gaze.line) * Vector3(0, 0, there.length())
		_eyes.look_at((head * _to_head).affine_inverse() * point)


## A spring: what hangs on the head stays behind and swings back.
func _animate_loose(speed: Vector2, delta: float) -> void:
	var step := minf(delta, 0.03)
	var pull := Vector2(-speed.x, speed.y).limit_length(4) * 0.16
	_swing_speed += ((pull - _swing) * 90 - _swing_speed * 7) * step
	_swing = (_swing + _swing_speed * step).limit_length(0.6)


## Left and right, up and down.
func _angles(direction: Vector3) -> Vector2:
	return Vector2(atan2(direction.x, direction.z), atan2(direction.y, Vector2(direction.x, direction.z).length()))


## Turns a bone from looking in one direction to another, both in the skeleton's space, and tilts it.
func _turn(bone: String, from: Vector2, to: Vector2, tilt := 0.0) -> void:
	var rest: Transform3D = _rest[bone]
	var turned := _looking(to) * Basis(Vector3.BACK, tilt) * _looking(from).inverse() * rest.basis
	var number := skeleton.find_bone(bone)
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(number)).basis
	skeleton.set_bone_pose_rotation(number, (parent.orthonormalized().inverse() * turned.orthonormalized()).get_rotation_quaternion())


static func _looking(a: Vector2) -> Basis:
	return Basis(Vector3.UP, a.x) * Basis(Vector3.RIGHT, -a.y)


# ---- Hands ----

## A hand that has nothing to do goes where Idle wants it.
func _rest_hand(arm: Arm, hand: Idle.Hand) -> void:
	arm.rest()
	var at := hand.at + hand.by
	at = at.lerp(_moved_by("chest") * at, hand.chest * (1 - hand.head)).lerp(_moved_by("head") * at, hand.head)
	var inward := _outward.affine_inverse()
	arm.bring(inward * at, 1, (inward.basis.orthonormalized() * arm.turned_to(hand.along, hand.out)).orthonormalized(), inward.basis * hand.elbow)


## How far a bone has moved from its resting place, in this node's space.
func _moved_by(bone: String) -> Transform3D:
	if not _rest.has(bone):
		return Transform3D.IDENTITY
	return _outward * skeleton.get_bone_global_pose(skeleton.find_bone(bone)) * (_rest[bone] as Transform3D).affine_inverse() * _outward.affine_inverse()


## The left hand holds the cards up to the eyes, with the fingers behind them and the thumb in front.
func _hold_cards(delta: float) -> void:
	if not _left:
		return
	_rest_hand(_left, idle.left)
	_grip = move_toward(_grip, 1.0 if holding > 0 else 0.0, delta * 1.6)
	var weight := smoothstep(0, 1, _grip)
	if weight <= 0:
		_hold_at = Vector3.INF
		_left.close(0, idle.left.curl, idle.left.drum, _time)
		return
	var time: float = _time * temper.pace
	# With the chest, but not as far: whoever leans over the table lifts the cards.
	var at := _hold.origin.lerp(_moved_by("chest") * _hold.origin, 0.6)
	at.y = maxf(at.y, _hold.origin.y - 0.015) + 0.004 * sin(time * 0.9) + 0.012 * lifted
	at.x += 0.003 * sin(time * 0.53)
	# Softly, so that the cards do not shake when somebody jumps or laughs.
	_hold_at = _hold_at.lerp(at, 1 - exp(-9 * delta)) if _hold_at != Vector3.INF else at
	# The elbow stays bent, also when the body jumps back.
	var shoulder := (_outward * skeleton.get_bone_global_pose(_left.bones[1])).origin
	at = shoulder + (_hold_at - shoulder).limit_length(_left.length * _outward.basis.get_scale().x * 0.93)
	var turned := Basis.from_euler(Vector3(0.03 * sin(time * 0.7) - 0.1 * lifted, 0.04 * sin(time * 0.41), 0.03 * sin(time * 0.6))) * _hold.basis
	var inward := _outward.affine_inverse()
	_left.bring(inward * at, weight, (inward.basis.orthonormalized() * turned).orthonormalized(), inward.basis * Vector3(0.7, -0.75, -0.1))
	_left.close(weight, idle.left.curl)


## The free hand does what `idle` says, or takes a card, plays it, or shows a feeling. It goes from one to the next
## without a jump.
func _animate_arm(delta: float) -> void:
	if not _right:
		return
	var time: float = _time * temper.pace
	var to := Idle.Hand.new()
	to.copy(idle.right)
	var quick := 22.0
	# The gesture runs from 1 to 0: to the cards, forward to the table and back.
	var played := 1 - _gesture if _gesture > 0 else 1.0
	if played < 0.7:
		quick = 12.0
		if holding > 0 and played < 0.22:
			_take_card(to)
		else:
			_aim(to, Vector3(-0.08, Look.TABLE_HEIGHT + 0.075, 0.45), Vector3(0.15, -0.25, 1), Vector3(0, -1, -0.25), 0.2)
	elif lifted > 0 and holding > 0 and _time < _lift_until:
		quick = 9.0
		_take_card(to)
	elif strength > 0 and temper.lively > 0.5 and feeling == "angry":
		quick = 10.0
		_aim(to, Vector3(-0.17, Look.TABLE_HEIGHT + 0.07, 0.3), Vector3(0.2, -0.15, 1), Vector3(0.3, -1, 0), 0.95)
		to.by = Vector3(0, 0.09 * absf(sin(time * 6.5)) * strength * minf(1, temper.lively), 0)
	elif strength > 0 and temper.lively > 0.5 and feeling == "happy":
		quick = 9.0
		_aim(to, idle.shoulder * Vector3(-1, 1, 1) + Vector3(-0.12, 0.06, 0.13), Vector3(-0.1, 1, 0.1), Vector3(0.5, 0, 1), 0.9)
		to.by = Vector3(0, 0.03 * sin(time * 8) * strength * minf(1, temper.lively), 0)
	elif _time - _busy_at > 0.6:
		quick = 40.0
	if quick < 20:
		_busy_at = _time
	elif _time - _busy_at <= 0.6:
		quick = 9.0
	if _free:
		_free.follow(to, quick * lerpf(1.0, temper.pace, 0.4), minf(delta, 0.04))
	else:
		_free = Idle.Hand.new()
		_free.jump(to)
	_free.keep(idle.outside(_free, -1), 1 - exp(-25 * delta))
	_rest_hand(_right, _free)
	_right.close(0, _free.curl, _free.drum, _time)


static func _aim(hand: Idle.Hand, at: Vector3, along: Vector3, out: Vector3, curl: float) -> void:
	hand.at = at
	hand.along = along.normalized()
	hand.out = out.normalized()
	hand.elbow = Vector3(-1, -0.8, -0.1)
	hand.curl = curl
	hand.by = Vector3.ZERO
	hand.drum = 0
	hand.chest = 0
	hand.head = 0


## Next to the held cards, with the fingers at the outermost one.
func _take_card(hand: Idle.Hand) -> void:
	var fan := global_transform.affine_inverse() * held_cards()
	_aim(hand, fan * Vector3(-0.095, -0.005, -0.03), Vector3(0.75, 0.55, 0.3), Vector3(0.3, -0.1, -1), 0.35)


# ---- Face ----

func _animate_face(delta: float) -> void:
	_talk = move_toward(_talk, 0, delta)
	var speaks := smoothstep(0, 0.2, _talk) * (0.5 + 0.5 * sin(_time * 19)) * 0.7
	var yawns := idle.mouth * (1 - strength)
	var turn := Vector2.ZERO if _eyes else gaze.eyes / gaze.reach
	var values := {
		"lookLeft": maxf(0, turn.x), "lookRight": maxf(0, -turn.x), "lookUp": maxf(0, turn.y), "lookDown": maxf(0, -turn.y),
		"aa": maxf(yawns, speaks * maxf(0, sin(_time * 5.3))), "oh": speaks * maxf(0, -sin(_time * 5.3)), "ee": speaks * 0.4 * maxf(0, sin(_time * 8.1)),
	}
	values.merge({"aa": maxf(values.aa, spoken.x), "oh": maxf(values.oh, spoken.y), "ee": maxf(values.ee, spoken.z)}, true)
	for what in FEELINGS:
		values[what] = (lerpf(0.3, 1.0, laugh()) if what == "happy" else 1.0) * strength if what == feeling else idle.smile * (1 - strength) if what == "happy" else 0.0
	# Lids go down with the eyes.
	var low := 0.24 * clampf(-gaze.eyes.y / gaze.reach.y, 0, 1) * (1 - strength)
	values.blink = 0.0 if feeling == "relaxed" and strength > 0.5 else maxf(maxf(gaze.closed, low), idle.lids * (1 - strength)) * (1 - values.happy)
	if feeling == "sad":
		values.blink = maxf(values.blink * (1 - fright), 0.25 * slump + 0.5 * weeps)
		values.surprised = fright
		values.sad *= 1 - fright
	for face in _faces:
		var mesh: MeshInstance3D = face[0]
		var shapes: Dictionary = face[1]
		for what: String in values:
			if shapes.has(what):
				mesh.set_blend_shape_value(shapes[what], values[what])
