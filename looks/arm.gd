class_name Arm
extends RefCounted
## An arm of a SkeletonCharacter, with the bones shoulder, upper_arm, lower_arm and hand. It brings the hand
## somewhere, and if there are fingers (index1 to index3, middle, ring, little and thumb) it puts them around
## the cards: the fingers behind them, the thumb in front. All places are in the space of the skeleton.

const FINGERS: Array[String] = ["index", "middle", "ring", "little"]
## No wrist bends further than this, in radians, and none twists further. What goes beyond that stays undone.
const BEND := 0.95
const TWIST := 1.9

var skeleton: Skeleton3D
var side := ""
var bones: Array[int] = []
var fingers: Array[Array] = []  # three bones each, from the index finger down
var thumb: Array[int] = []
## How long the arm is, up to the wrist.
var length := 0.0
## The resting hand, in the space of its bone: X is where the fingers point, Y goes to the thumb, and Z comes
## out of the palm. For the right hand this is a mirror image.
var palm := Basis.IDENTITY
## How far a wing or a paw reaches from the wrist, or 0 for a hand with fingers, in the skeleton's measure.
var reach := 0.0
## Where cards are held in it, in the same space.
var grip := Vector3.ZERO
## How the bones lie around their own direction and the hinge of the elbow, as the model was built.
var _built: Array[Basis] = []


## The arm of this side, "_L" or "_R", or null if the skeleton has none.
static func find(of: Skeleton3D, side: String) -> Arm:
	var out := Arm.new()
	out.skeleton = of
	out.side = side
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
	out._read_build(out.bones.map(func(i: int) -> Transform3D: return of.get_bone_global_rest(i)))
	return out


## The model was built around this skin. That says better than the pose it sits in how its arm lies without a
## twist.
func read_skin(skin: Skin) -> void:
	var places: Array = [null, null, null, null]
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		var at := bones.find(bone if bone >= 0 else skeleton.find_bone(skin.get_bind_name(i)))
		if at >= 0:
			places[at] = skin.get_bind_pose(i).affine_inverse()
	if not null in places.slice(1):
		_read_build(places)


## `places` are those of the four bones.
func _read_build(places: Array) -> void:
	var upper: Transform3D = places[1]
	var lower: Transform3D = places[2]
	var hand: Transform3D = places[3]
	var first := (lower.origin - upper.origin).normalized()
	var second := (hand.origin - lower.origin).normalized()
	var ahead := second - first * second.dot(first)
	if ahead.length() < 0.17:
		# A straight arm. It bends to where the thumb is.
		ahead = hand.basis.orthonormalized() * palm.y
	var hinge := first.cross(ahead)
	_built = [
		_frame(first, hinge).inverse() * upper.basis.orthonormalized(),
		_frame(second, hinge).inverse() * lower.basis.orthonormalized(),
		_frame(second, hinge).inverse() * hand.basis.orthonormalized(),
	]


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
		if side == "_R":
			palm.z = -palm.z
		grip = way * 0.4
		return
	var knuckles := Vector3.ZERO
	var tips := Vector3.ZERO
	for finger in fingers:
		knuckles += place.call(finger[0]) / fingers.size()
		tips += place.call(finger[2]) / fingers.size()
	var long := tips.distance_to(knuckles)
	# Feathers begin at the wrist, so there only their ends say where they point.
	var feathers := knuckles.length() < long * 0.5
	palm = _frame(tips if feathers else knuckles, place.call(fingers[0][0]) - place.call(fingers[-1][0]))
	if side == "_R":
		palm.z = -palm.z
	grip = knuckles + palm.x * long * 0.35 + palm.y * long * (0.75 if feathers else 0.25) + palm.z * long * 0.5


## A wing or a paw has no fingers that say where it points, but its shape does. `points` are in the space of its bone.
func read_shape(points: PackedVector3Array) -> void:
	if fingers.size() >= 2 or points.size() < 8:
		return
	var middle := Vector3.ZERO
	for p in points:
		middle += p / points.size()
	var along := middle.normalized()
	# It is flat across the direction in which it is thinnest.
	var thin := INF
	var out := palm.z
	var first := _frame(along, palm.y)
	for i in 18:
		var way := first.y.rotated(along, i * PI / 18)
		var wide := 0.0
		for p in points:
			wide += absf((p - middle).dot(way))
		if wide < thin:
			thin = wide
			out = way
	if out.dot(palm.z) < 0:
		out = -out
	palm = Basis(along, out.cross(along) * signf(palm.determinant()), out)
	for p in points:
		reach = maxf(reach, p.dot(along))


## Three directions: along the first, near the second, and across both.
static func _frame(along: Vector3, up: Vector3) -> Basis:
	var x := along.normalized()
	var y := (up - x * up.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


## Moves the hand to a place, by how much `weight` says, and turns it as well if `turned` says how. The elbow
## bends to the side of `elbow`, or stays on the side where it is. The forearm shares the twist of the hand, as
## the two bones in it do.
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
	# Arms never get quite straight. The last part comes slowly, or the elbow would snap.
	var far := way.length()
	const EASY := 0.86
	if far > (a + b) * EASY:
		far = (a + b) * (0.97 - (0.97 - EASY) * exp(-(far / (a + b) - EASY) / (0.97 - EASY)))
	far = maxf(far, absf(a - b) + 0.001)
	way = way.normalized()
	goal = upper.origin + way * far
	var aside := lower.origin - upper.origin
	aside = (aside - way * aside.dot(way)).normalized()
	if elbow:
		aside = aside.lerp((elbow - way * elbow.dot(way)).normalized(), weight).normalized()
	var along := (a * a - b * b + far * far) / (2 * far)
	var bent := upper.origin + way * along + aside * sqrt(maxf(0, a * a - along * along))

	var hinge := aside.cross(way)
	var forearm := _frame(goal - bent, hinge)
	var easy := forearm * _built[2]
	var new_hand := hand.basis.orthonormalized()
	if turned != null:
		new_hand = new_hand.slerp(turned, weight)
	new_hand = _as_far_as_it_goes(new_hand, forearm.x, easy)
	var new_upper := _frame(bent - upper.origin, hinge) * _built[0]
	var new_lower := Basis(forearm.x, twist_of(new_hand * easy.inverse(), forearm.x) / 2) * forearm * _built[1]
	_set_turn(bones[1], shoulder.basis, new_upper)
	_set_turn(bones[2], new_upper, new_lower)
	_set_turn(bones[3], new_lower, new_hand)


## `way` is where the forearm points, and `easy` how the hand lies if the wrist does nothing.
func _as_far_as_it_goes(hand: Basis, way: Vector3, easy: Basis) -> Basis:
	var points := hand * palm.x
	var angle := way.angle_to(points)
	if angle > BEND and angle < PI - 0.001:
		hand = Basis(points.cross(way).normalized(), angle - BEND) * hand
	var twist := twist_of(hand * easy.inverse(), way)
	return Basis(way, clampf(twist, -TWIST, TWIST) - twist) * hand


## How much of a turn goes around this axis.
static func twist_of(turn: Basis, axis: Vector3) -> float:
	var q := turn.get_rotation_quaternion()
	return wrapf(2 * atan2(Vector3(q.x, q.y, q.z).dot(axis), q.w), -PI, PI)


func _set_turn(bone: int, parent: Basis, turned: Basis) -> void:
	skeleton.set_bone_pose_rotation(bone, (parent.orthonormalized().inverse() * turned).get_rotation_quaternion())


## Forgets how the arm was moved.
func rest() -> void:
	for i: int in bones.slice(1):
		skeleton.reset_bone_pose(i)


## How the hand is turned if the fingers point `along` and the palm looks `out`. Both are in the same space as
## the result.
func turned_to(along: Vector3, out: Vector3) -> Basis:
	along = along.normalized()
	out = (out - along * out.dot(along)).normalized()
	return Basis(along, out.cross(along) * signf(palm.determinant()), out) * palm.inverse()


## Puts the fingers around cards by how much `weight` says. Without cards, `curl` closes them from flat to a fist,
## and `drum` lifts one after the other, at this `time`.
func close(weight: float, curl := 0.3, drum := 0.0, time := 0.0) -> void:
	for i in fingers.size():
		var down := i / maxf(fingers.size() - 1, 1)  # 0 for the index finger, 1 for the last
		var up := 0.9 * drum * maxf(0, sin(time * 17 + i * 1.3))
		var free: Array[Vector3] = [_bent(curl * 0.9 - up, 0.12 - 0.24 * down), _bent(curl * 2.1 - up * 0.6, 0.08 - 0.16 * down), _bent(curl * 3.0 - up * 0.4, 0)]
		_point(fingers[i], free, [Vector3(1, 0.3 - 0.55 * down, 0.1), Vector3(1, 0.2 - 0.35 * down, 0.12 + 0.3 * down), Vector3(1, 0.1, 0.2 + 0.7 * down)], weight)
	if thumb:
		_point(thumb, [Vector3(0.6, 0.75, 0.2), Vector3(0.85, 0.5, 0.2 + 0.2 * curl), Vector3(1, 0.3 - 0.3 * curl, 0.15 + 0.5 * curl)],
			[Vector3(0.35, 0.6, 0.7), Vector3(0.7, 0.65, 0.3), Vector3(0.85, 0.45, -0.05)], weight)


static func _bent(angle: float, aside: float) -> Vector3:
	return Vector3(cos(angle), aside, sin(angle))


## Points the parts of a finger in directions of the palm: from the first ones, `free`, to `ways`.
func _point(finger: Array, free: Array, ways: Array, weight: float) -> void:
	var parent := skeleton.get_bone_global_pose(bones[3]).basis.orthonormalized()
	var hand := parent * palm
	var along := Vector3.UP
	for i in 3:
		var rest := skeleton.get_bone_rest(finger[i]).basis.get_rotation_quaternion()
		if i < 2:
			along = skeleton.get_bone_rest(finger[i + 1]).origin.normalized()
		var now := parent * Basis(rest)
		var way := (free[i] as Vector3).normalized().slerp((ways[i] as Vector3).normalized(), weight)
		var turned := (Basis(Quaternion((now * along).normalized(), (hand * way).normalized())) * now).orthonormalized()
		_set_turn(finger[i], parent, turned)
		parent = turned
