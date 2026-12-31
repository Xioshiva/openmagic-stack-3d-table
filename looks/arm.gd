class_name Arm
extends RefCounted
## An arm of a SkeletonCharacter, with the bones shoulder, upper_arm, lower_arm and hand. It brings the hand
## somewhere, and if there are fingers (index1 to index3, middle, ring, little and thumb) it puts them around
## the cards: the fingers behind them, the thumb in front. All places are in the space of the skeleton.

const FINGERS: Array[String] = ["index", "middle", "ring", "little"]

var skeleton: Skeleton3D
var bones: Array[int] = []
var fingers: Array[Array] = []  # three bones each, from the index finger down
var thumb: Array[int] = []
## How long the arm is, up to the wrist.
var length := 0.0
## The resting hand, in the space of its bone: X is where the fingers point, Y goes to the thumb, and Z comes
## out of the palm.
var palm := Basis.IDENTITY
## Where cards are held in it, in the same space.
var grip := Vector3.ZERO


## The arm of this side, "_L" or "_R", or null if the skeleton has none.
static func find(of: Skeleton3D, side: String) -> Arm:
	var out := Arm.new()
	out.skeleton = of
	for bone: String in ["shoulder", "upper_arm", "lower_arm", "hand"]:
		out.bones.append(of.find_bone(bone + side))
	if -1 in out.bones:
		return null
	var at: Array = out.bones.map(func(i: int) -> Vector3: return of.get_bone_global_rest(i).origin)
	out.length = at[1].distance_to(at[2]) + at[2].distance_to(at[3])
	for finger in FINGERS:
		var three := out._three(finger, side)
		if three:
			out.fingers.append(three)
	out.thumb.assign(out._three("thumb", side))
	out._read_hand()
	return out


func _three(finger: String, side: String) -> Array:
	var out: Array = [1, 2, 3].map(func(i: int) -> int: return skeleton.find_bone("%s%d%s" % [finger, i, side]))
	return [] if -1 in out else out


func _read_hand() -> void:
	var hand := skeleton.get_bone_global_rest(bones[3])
	var to_hand := hand.affine_inverse()
	var place := func(bone: int) -> Vector3: return to_hand * skeleton.get_bone_global_rest(bone).origin
	if fingers.size() < 2:
		# A wing or a paw. It holds the cards at its end.
		var way: Vector3 = to_hand.basis * (hand.origin - skeleton.get_bone_global_rest(bones[2]).origin)
		palm = _frame(way, to_hand.basis * Vector3.UP)
		grip = way * 0.4
		return
	var knuckles := Vector3.ZERO
	var tips := Vector3.ZERO
	for finger in fingers:
		knuckles += place.call(finger[0]) / fingers.size()
		tips += place.call(finger[2]) / fingers.size()
	palm = _frame(knuckles, place.call(fingers[0][0]) - place.call(fingers[-1][0]))
	# Fingers close to the side of the palm.
	if (tips - knuckles).dot(palm.z) < 0:
		palm.z = -palm.z
	var long := tips.distance_to(knuckles)
	grip = knuckles + palm.x * long * 0.35 + palm.y * long * 0.25 + palm.z * long * 0.5


## Three directions: along the first, near the second, and across both.
static func _frame(along: Vector3, up: Vector3) -> Basis:
	var x := along.normalized()
	var y := (up - x * up.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


## Moves the hand to a place, by how much `weight` says, and turns it as well if `turned` says how. The elbow
## bends to the side of `elbow`, or stays on the side where it is.
func bring(goal: Vector3, weight: float, turned: Variant = null, elbow := Vector3.ZERO) -> void:
	var shoulder := skeleton.get_bone_global_pose(bones[0])
	var upper := skeleton.get_bone_global_pose(bones[1])
	var lower := skeleton.get_bone_global_pose(bones[2])
	var hand := skeleton.get_bone_global_pose(bones[3])
	goal = hand.origin.lerp(goal, weight)
	# Two sides of a triangle are known, so the elbow follows.
	var a := upper.origin.distance_to(lower.origin)
	var b := lower.origin.distance_to(hand.origin)
	var way := goal - upper.origin
	var far := clampf(way.length(), absf(a - b) + 0.001, (a + b) * 0.995)
	way = way.normalized()
	goal = upper.origin + way * far
	var aside := lower.origin - upper.origin
	aside = (aside - way * aside.dot(way)).normalized()
	if elbow:
		aside = aside.lerp((elbow - way * elbow.dot(way)).normalized(), weight).normalized()
	var along := (a * a - b * b + far * far) / (2 * far)
	var bent := upper.origin + way * along + aside * sqrt(maxf(0, a * a - along * along))

	var first := Quaternion((lower.origin - upper.origin).normalized(), (bent - upper.origin).normalized())
	var new_upper := Basis(first) * upper.basis.orthonormalized()
	var old_way := first * (hand.origin - lower.origin)
	var second := Quaternion(old_way.normalized(), (goal - bent).normalized())
	var new_lower := Basis(second * first) * lower.basis.orthonormalized()
	# The hand itself keeps its direction, if it needs no other.
	var new_hand := hand.basis.orthonormalized()
	if turned != null:
		new_hand = new_hand.slerp(turned, weight)
	_set_turn(bones[1], shoulder.basis, new_upper)
	_set_turn(bones[2], new_upper, new_lower)
	_set_turn(bones[3], new_lower, new_hand)


func _set_turn(bone: int, parent: Basis, turned: Basis) -> void:
	skeleton.set_bone_pose_rotation(bone, (parent.orthonormalized().inverse() * turned).get_rotation_quaternion())


## Puts the fingers around cards, or lets go of them with a `weight` of 0.
func close(weight: float) -> void:
	for i in fingers.size():
		var down := i / maxf(fingers.size() - 1, 1)  # 0 for the index finger, 1 for the last
		_point(fingers[i], [Vector3(1, 0.3 - 0.55 * down, 0.1), Vector3(1, 0.2 - 0.35 * down, 0.12 + 0.3 * down), Vector3(1, 0.1, 0.2 + 0.7 * down)], weight)
	if thumb:
		_point(thumb, [Vector3(0.35, 0.6, 0.7), Vector3(0.7, 0.65, 0.3), Vector3(0.85, 0.45, -0.05)], weight)


## Points the parts of a finger in these directions of the palm.
func _point(finger: Array, ways: Array, weight: float) -> void:
	var parent := skeleton.get_bone_global_pose(bones[3]).basis.orthonormalized()
	var hand := parent * palm
	var along := Vector3.UP
	for i in 3:
		var rest := skeleton.get_bone_rest(finger[i]).basis.get_rotation_quaternion()
		if i < 2:
			along = skeleton.get_bone_rest(finger[i + 1]).origin.normalized()
		var now := parent * Basis(rest)
		var turned := Basis(Quaternion((now * along).normalized(), (hand * (ways[i] as Vector3)).normalized())) * now
		turned = now.slerp(turned, weight).orthonormalized()
		_set_turn(finger[i], parent, turned)
		parent = turned
