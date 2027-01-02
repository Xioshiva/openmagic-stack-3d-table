class_name TableCharacter
extends Node3D
## Somebody who sits at the table, with their seat. The origin is on the floor and the
## character looks along +Z, to the table. This one is a simple pawn; SkeletonCharacter
## brings a 3D model to life. For your own kind of character, extend this class.

## The mouse finds characters in this layer.
const LAYER := 8
## How high a pawn sits.
const SEAT := 0.33
const FEELINGS: Array[String] = ["happy", "sad", "angry", "surprised", "relaxed"]
## What it does for each of Emotes: a feeling, if any, and one of Idle.HABITS, if any.
const EMOTES := {
	"hello": ["", "wave"], "nice": ["happy", "cheer"], "wow": ["surprised", "gasp"], "thanks": ["", "bow"], "good_game": ["", "bump"],
	"sorry": ["sad", "scratch"], "oops": ["", "palm"], "thinking": ["", "chin"],
}
## The same for what happens in the game, see Reactions.
const REACTIONS := {
	"proud": ["", "boast"], "cheers": ["happy", "cheer"], "amazed": ["surprised", "gasp"], "curious": ["", "peer"], "hurt": ["surprised", "flinch"],
	"cross": ["angry", "pound"], "foiled": ["", "palm"], "gleeful": ["", "scheme"], "relieved": ["", "wipe"], "puzzled": ["", "shrug"],
}

## The point that the character looks at, in the world, and how wide the thing is that it looks at.
var looking_at := Vector3(0, Look.TABLE_HEIGHT, 0)
var wide := 0.08
## Moves the eyes and the head there.
var gaze := Gaze.new()
var feeling := ""
## From 0 to 1, how much of the feeling shows.
var strength := 0.0
## What makes this one different: how fast it moves, how much, and how far it tilts its head. `eyes` is how
## far the eyes turn before the head follows, and `snap` how quickly the head does.
var temper := {"pace": 1.0, "lively": 1.0, "tilt": 0.12, "eyes": 0.55, "snap": 1.0}

## How many cards this one holds.
var holding := 0
## Whether it is this one's turn to think, and whether no game is going on.
var busy := false
var alone := true
## What it does while it has nothing to do.
var idle := Idle.new()
## Whether this one is out of the game. See `give_up`.
var beaten := false
## From 0 to 1, how far it has sunk down since then.
var slump := 0.0
## The first fright, and how much it weeps, both from 0 to 1, and the shaking while it does, from -1 to 1.
var fright := 0.0
var weeps := 0.0
var sob := 0.0
## What the voice of a real player does to the mouth: how much it shows of aa, oh and ee, from 0 to 1.
var spoken := Vector3.ZERO
## From 0 to 1, how far one of the held cards is pulled up, for a better look at it. See `consider`.
var lifted := 0.0
## Which one that is.
var lifted_card := 0

## How long the fright lasts, how long it takes to sink down after that, and when the first tears end.
const FRIGHT := 0.5
const SINKS := 1.2
const DRIES := 6.0
## After those, a tear falls about this often, in seconds.
const TEAR := 8.0

var _time := randf() * 10.0
var _lift_until := 0.0
var _feel_until := 0.0
var _felt_since := 0.0
var _gesture := 0.0
var _beaten_for := 0.0
## Whether it shows more of its sorrow than how it sits.
var _openly := true
var _sunk := 0.0
var _tears: Tears
## The part of a pawn that bends.
var _body: Node3D
var _head: Node3D
var _mouth: Node3D
var _frown: Node3D
var _grin: Node3D
var _brows: Array[Node3D] = []
var _pupils: Array[Node3D] = []
var _arm: Node3D
var _other_arm: Node3D
var _grip := 0.0


## Shows a feeling for a while: one of FEELINGS.
func feel(what: String, seconds := 2.5) -> void:
	if what != feeling or _time >= _feel_until:
		_felt_since = _time
	feeling = what
	_feel_until = _time + seconds


## Shows one of Emotes, because the player wants it. Other characters can do something else for it.
func emote(what: String) -> void:
	var how: Array = EMOTES.get(what, ["", ""])
	if how[0]:
		feel(how[0])
	if how[1]:
		idle.begin(how[1], true)


## Shows one of REACTIONS to what happened in the game. Whoever is out does not care any more.
func react(what: String) -> void:
	if beaten:
		return
	var how: Array = REACTIONS.get(what, ["", ""])
	if how[0]:
		feel(how[0], Idle.HABITS[how[1]][1] * 0.8)
	idle.begin(how[1], true)


## How much of a laugh there is in being happy, from 0 to 1. A laugh shuts the eyes, so it comes in short bursts, and in
## between one can see what goes on.
func laugh() -> float:
	var t := fposmod(_time - _felt_since, 3.4)
	return strength * smoothstep(0.0, 0.15, t) * smoothstep(0.95, 0.65, t) if feeling == "happy" else 0.0


## This one is out of the game: after a fright it sinks down with its face in its hands and weeps, and then it sits there
## sadly until `take_heart`. With `long_ago` it has done all that already, as in a game from the disk. Without `openly`
## it only sinks down.
func give_up(long_ago := false, openly := true) -> void:
	if beaten:
		return
	feel("sad", INF)
	beaten = true
	_openly = openly
	_beaten_for = DRIES if long_ago else 0.0
	_sunk = 1.0 if long_ago else 0.0
	_lift_until = 0.0
	idle.grieves = true
	idle.begin("weep" if openly and not long_ago else "")


## Sits up again.
func take_heart() -> void:
	if not beaten:
		return
	beaten = false
	idle.grieves = false
	feel("", 0)


## Moves the sorrow on.
func _grieve(delta: float) -> void:
	if not beaten and _sunk <= 0 and not (_tears and _tears.are_falling()):
		return
	if beaten and _time >= _feel_until:
		# After whatever it felt in between.
		feel("sad", INF)
	_beaten_for += delta
	var t := _beaten_for
	_sunk = move_toward(_sunk, 1.0 if beaten and (t > FRIGHT or not _openly) else 0.0, delta / SINKS)
	fright = smoothstep(0, 0.14, t) * smoothstep(FRIGHT + 0.25, FRIGHT - 0.05, t) if beaten and _openly else 0.0
	weeps = smoothstep(FRIGHT + 0.5, FRIGHT + 1.2, t) * smoothstep(DRIES, DRIES - 1.2, t) * _sunk if _openly else 0.0
	# In bursts, with a breath between them.
	sob = sin(t * 21) * smoothstep(-0.1, 0.5, sin(t * 3.3)) * weeps
	# Later, a deep sigh now and then.
	var sigh := pow(maxf(0, sin(t * 0.7)), 8) * smoothstep(DRIES, DRIES + 2, t)
	slump = smoothstep(0, 1, _sunk) * (1 - 0.22 * sigh)
	if not _openly:
		return
	if not _tears:
		_tears = Tears.new()
		add_child(_tears)
	var pause := INF if not beaten or t < FRIGHT + 0.7 else 0.42 if t < DRIES - 0.8 else TEAR
	_tears.step(delta, below_eyes(), pause)


## Where tears come from, in the world.
func below_eyes() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for eye in _pupils:
		out.append(eye.global_position + _head.global_basis * Vector3(signf(eye.position.x) * 0.012, -0.036, 0.022))
	return out


## Moves the free hand, as if to play a card.
func reach() -> void:
	_gesture = 1.0


## Pulls up one of the held cards for a while, as if to play it.
func consider(which: int, seconds := 1.2) -> void:
	if lifted <= 0:
		lifted_card = which
		_lift_until = _time + seconds


## The game is over, or left.
func go_free() -> void:
	take_heart()
	feel("", 0)
	holding = 0
	busy = false
	alone = true


## Where the name belongs, in the world.
func top() -> Vector3:
	return global_transform * Vector3(0, 1.3, 0)


## Between the eyes, in the world.
func face() -> Vector3:
	return _head.global_position + _head.global_basis.z * 0.12 if _head else top() - Vector3(0, 0.35, 0)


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


## Whoever is not to be seen does not move either: who does not play this time, and oneself behind the camera.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_READY:
		set_process(is_visible_in_tree())


func _process(delta: float) -> void:
	_time += delta
	strength = move_toward(strength, 1.0 if _time < _feel_until else 0.0, delta * 4)
	_gesture = move_toward(_gesture, 0.0, delta * 0.85)
	_grieve(delta)
	idle.step(delta, temper, holding > 0, busy and not beaten, beaten or _gesture <= 0 and lifted <= 0 and _time > _feel_until, alone)
	lifted = move_toward(lifted, 1.0 if _time < _lift_until and holding > 0 else 0.0, delta * 3)
	animate(delta)


## Moves the body. Called for every frame.
func animate(delta: float) -> void:
	if not _head:
		return
	var time: float = _time * temper.pace
	var sad := strength * (1 - fright) if feeling == "sad" else 0.0
	_body.transform = Transform3D(Basis(Vector3.RIGHT, 0.3 * slump - 0.13 * fright + 0.02 * sob + 0.7 * idle.lean * (1 - slump)), Vector3(0, SEAT, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, -SEAT, 0))
	var there := _body.to_local(looking_at) - _head.position
	gaze.follow(Vector2(atan2(there.x, there.z), atan2(there.y, Vector2(there.x, there.z).length())), atan2(wide / 2, there.length()), temper, delta)
	# It nods a little with every syllable. Between them, and while it is silent, its mouth is a line.
	var silent := fright < 0.3 and spoken.length() < 0.1
	var gasp := strength if feeling == "surprised" else 0.0
	_frown.visible = silent and sad > 0.4
	_grin.visible = silent and not _frown.visible and maxf(strength if feeling == "happy" else 0.0, idle.smile * (1 - strength)) > 0.4
	_mouth.visible = not _frown.visible and not _grin.visible
	_mouth.scale = Vector3(1.0 - 0.35 * maxf(spoken.y, gasp) + 0.25 * spoken.z, 0.12 + 1.1 * spoken.x + 1.0 * spoken.y + 0.45 * spoken.z + 0.9 * maxf(fright, gasp), 0.35)
	_head.rotation = Vector3(-gaze.head.y + idle.nod + 0.12 * (spoken.x + spoken.y + spoken.z) + 0.35 * sad * (1 - 0.8 * slump) + 0.05 * sob, gaze.head.x + idle.shake * 2, gaze.tilt + idle.tilt + 0.12 * slump)
	for pupil in _pupils:
		pupil.rotation = Vector3(-gaze.eyes.y, gaze.eyes.x, 0) * 1.7
		pupil.scale.y = lerpf(1.0, 0.08, maxf(maxf(gaze.closed, idle.lids), 0.3 * slump + 0.45 * weeps))
	for brow in _brows:
		# The inner ends go up.
		brow.rotation.z = signf(brow.position.x) * lerpf(0.1, -0.42, maxf(sad, fright * 0.5))
		brow.position.y = 0.072 + 0.02 * maxf(fright, gasp) + 0.006 * sad
	var jump := absf(sin(time * 9)) * 0.03 * strength if feeling in ["happy", "surprised"] else -0.03 * sad
	_head.position.y = 0.95 + sin(time * 1.8) * 0.004 + jump - 0.03 * slump + 0.025 * fright
	# The hands hang around the body. The right one goes to the table, and the left one holds the cards.
	_grip = move_toward(_grip, 1.0 if holding > 0 else 0.0, delta * 2)
	var played := sin(_gesture * PI)
	_arm.position = _hand(idle.right).lerp(Vector3(-0.2, 0.72, 0.42), played)
	_other_arm.position = _hand(idle.left).lerp(Vector3(0.06, 0.66, 0.22), smoothstep(0, 1, _grip))


## Where a hand of a pawn is, also one that lies on the head when that moves.
func _hand(hand: Idle.Hand) -> Vector3:
	var at := _round(hand)
	return at.lerp(_body.transform * at, hand.head)


## A pawn is not as wide as others, and its hands float next to it.
static func _round(hand: Idle.Hand) -> Vector3:
	var at := hand.at + hand.by
	var flat := Vector2(at.x, at.z)
	flat = flat.normalized() * maxf(flat.length(), 0.17)
	return Vector3(flat.x, at.y, flat.y)


## A pawn in this colour on a stool.
static func pawn(color: Color) -> TableCharacter:
	var out := TableCharacter.new()
	var skin := _paint(color, 0.35)
	var dark := _paint(color.darkened(0.55), 0.45)
	var wood := _paint(Color("5a3a22"), 0.55)
	out._part(Shapes.turned([Vector2(0, 0), Vector2(0.15, 0), Vector2(0.155, 0.012), Vector2(0.14, 0.03), Vector2(0.06, 0.05), Vector2(0.045, 0.08), Vector2(0.06, 0.14), Vector2(0.045, 0.2),
		Vector2(0.06, 0.24), Vector2(0.19, 0.255), Vector2(0.205, 0.265), Vector2(0.205, 0.29), Vector2(0.19, 0.3), Vector2(0, 0.3)]), wood, Vector3.ZERO)
	out._body = Node3D.new()
	out.add_child(out._body)
	out._part(Shapes.turned([Vector2(0.17, 0.295), Vector2(0.195, 0.305), Vector2(0.2, 0.33), Vector2(0.19, 0.36), Vector2(0.165, 0.38), Vector2(0.17, 0.4), Vector2(0.16, 0.44),
		Vector2(0.125, 0.54), Vector2(0.095, 0.66), Vector2(0.082, 0.76), Vector2(0.085, 0.8), Vector2(0, 0.83)], 48), skin, Vector3.ZERO, out._body)
	out._part(Shapes.turned([Vector2(0.08, 0.765), Vector2(0.12, 0.775), Vector2(0.142, 0.79), Vector2(0.142, 0.8), Vector2(0.12, 0.815), Vector2(0.075, 0.822)], 48), dark, Vector3.ZERO, out._body)
	out._head = Node3D.new()
	out._head.position.y = 0.95
	out._body.add_child(out._head)
	out._part(_ball(0.155), skin, Vector3.ZERO, out._head)
	out._part(Shapes.turned([Vector2(0.03, 0.14), Vector2(0.02, 0.16), Vector2(0.032, 0.178), Vector2(0.02, 0.198), Vector2(0, 0.203)], 24), dark, Vector3.ZERO, out._head)
	for side: float in [-1.0, 1.0]:
		var eye := Node3D.new()
		eye.position = Vector3(side * 0.056, 0.022, 0.128)
		out._head.add_child(eye)
		out._pupils.append(eye)
		out._part(_ball(0.036), _paint(Color("f4efe6"), 0.12), Vector3.ZERO, eye)
		out._part(_ball(0.02), _paint(Color("16161c"), 0.05), Vector3(side * -0.002, 0, 0.0225), eye)
		var brow := out._part(_ball(0.03), dark, Vector3(side * 0.062, 0.072, 0.132), out._head)
		brow.scale = Vector3(1.1, 0.28, 0.4)
		brow.rotation = Vector3(-0.4, 0, side * 0.1)
		out._brows.append(brow)
	out._mouth = out._part(_ball(0.036), _paint(Color("2a0f14"), 0.4), Vector3(0, -0.062, 0.138), out._head)
	out._frown = out._part(_bow_on(0.155, -1), _paint(Color("2a0f14"), 0.4), Vector3.ZERO, out._head)
	out._grin = out._part(_bow_on(0.155, 1), _paint(Color("2a0f14"), 0.4), Vector3.ZERO, out._head)
	out._frown.hide()
	out._grin.hide()
	out._arm = out._part(_ball(0.045), dark, Vector3(-0.2, 0.62, 0.2))
	out._other_arm = out._part(_ball(0.045), dark, Vector3(0.06, 0.66, 0.22))
	return out


func _part(mesh: Mesh, paint: Material, at: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint
	part.position = at
	# Not in what shiny things reflect, because it moves. See Look._reflections.
	part.layers = 2
	parent.add_child(part)
	return part


## A mouth on the front of a ball of this size, whose corners go up, or down with -1.
static func _bow_on(radius: float, up: float) -> ArrayMesh:
	const STEPS := 14
	const WIDE := 0.036
	var rings: Array[PackedVector3Array] = []
	for i in STEPS + 1:
		var turn := lerpf(-1.1, 1.1, float(i) / STEPS)
		var at := Vector3(-up * sin(turn) * WIDE, -up * cos(turn) * WIDE - (0.094 if up < 0 else 0.036), 0)
		at.z = sqrt(radius * radius - at.length_squared())
		var out := at.normalized()
		var across := out.cross(Vector3(cos(turn), -sin(turn), 0) * -up).normalized()
		var thick := 0.0075 * sqrt(1 - pow(turn / 1.14, 2))
		var ring := PackedVector3Array()
		for k in 10:
			ring.append(at + (out * cos(k * TAU / 10) + across * sin(k * TAU / 10)) * thick)
		rings.append(ring)
	return Shapes.skin(rings)


static func _ball(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2
	return mesh


static func _paint(color: Color, roughness: float) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = roughness
	paint.clearcoat_enabled = true
	paint.clearcoat = 0.5
	paint.clearcoat_roughness = 0.2
	return paint
