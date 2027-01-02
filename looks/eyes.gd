class_name Eyes
extends RefCounted
## The eyeballs of a model whose eyes are only drawn on its face, with the shapes lookLeft and lookUp to move
## them. It takes what these shapes move off the face and turns it around the middle of each eye instead. So
## both eyes can look at the same point, also when that is close.

## How much of the way that eyes look outwards at rest is taken back, because they are at the sides of the head.
const INWARDS := 0.6

## A ball can turn further than the shapes slide.
const MORE := 1.6

var reach := Vector2(0.35, 0.3)

var _balls: Array[Dictionary] = []  # middle, side, out, parts: [[MeshInstance3D, how far it goes along]]
var _head: BoneAttachment3D


## Finds the eyes in a face, or returns null. `to_head` goes from the space of the mesh to that of the head's bone.
static func find(face: MeshInstance3D, skeleton: Skeleton3D, to_head: Transform3D) -> Eyes:
	var mesh := face.mesh as ArrayMesh
	if not mesh or not mesh.has_method("surface_remove"):
		return null
	var left := -1
	var up := -1
	for i in mesh.get_blend_shape_count():
		if mesh.get_blend_shape_name(i) == &"lookLeft":
			left = i
		elif mesh.get_blend_shape_name(i) == &"lookUp":
			up = i
	if left < 0 or up < 0:
		return null
	var out := Eyes.new()
	var taken: Array[int] = []
	for s in mesh.get_surface_count():
		var parts := out._split(mesh, s, left, up)
		if parts:
			taken.append(s)
			for part: Dictionary in parts:
				out._add(part, mesh.surface_get_material(s))
	if out._balls.size() != 2:
		return null
	# What moves most is the pupil. The light on the eye follows only a part of the way.
	for ball in out._balls:
		var most := 0.0
		for part: Array in ball.parts:
			most = maxf(most, part[1].x)
		out.reach = Vector2(MORE * most, 0)
		for part: Array in ball.parts:
			out.reach.y = maxf(out.reach.y, MORE * part[1].y)
			part[1] = clampf(part[1].x / most, 0, 1)
	out._head = BoneAttachment3D.new()
	out._head.bone_name = "head"
	skeleton.add_child(out._head)
	var space := Node3D.new()
	space.transform = to_head
	out._head.add_child(space)
	for ball in out._balls:
		for part: Array in ball.parts:
			part[0].layers = face.layers
			space.add_child(part[0])
	var rest := mesh.duplicate() as ArrayMesh
	taken.reverse()
	for s in taken:
		rest.surface_remove(s)
	face.mesh = rest
	return out


## Both halves of a surface that these shapes move as a whole.
func _split(mesh: ArrayMesh, s: int, left: int, up: int) -> Array[Dictionary]:
	var arrays := mesh.surface_get_arrays(s)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var shapes := mesh.surface_get_blend_shape_arrays(s)
	var to_left: PackedVector3Array = shapes[left][Mesh.ARRAY_VERTEX]
	var to_top: PackedVector3Array = shapes[up][Mesh.ARRAY_VERTEX]
	var whole := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var out: Array[Dictionary] = [{}, {}]
	for side in 2:
		out[side] = {"points": [], "far": Vector2.ZERO, "numbers": {}}
	for i in points.size():
		var by := to_left[i] - points[i] if whole else to_left[i]
		var by_top := to_top[i] - points[i] if whole else to_top[i]
		if by.length() < 0.0001 and by_top.length() < 0.0001:
			return []
		var half := out[0 if points[i].x < 0 else 1]
		half.numbers[i] = half.points.size()
		half.points.append(points[i])
		half.far = half.far.max(Vector2(by.length(), by_top.length()))
	for half in out:
		if half.points.size() < 12:
			return []
		half.merge(_ball_of(half.points))
		if half.off > half.radius * 0.05:
			return []
		var new := []
		new.resize(Mesh.ARRAY_MAX)
		for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
			if arrays[kind] != null and not arrays[kind].is_empty():
				var some: Variant = arrays[kind].duplicate()
				some.clear()
				for i: int in half.numbers:
					some.append(arrays[kind][i] - half.middle if kind == Mesh.ARRAY_VERTEX else arrays[kind][i])
				new[kind] = some
		var corners := PackedInt32Array()
		var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
		for k in range(0, all.size(), 3):
			if half.numbers.has(all[k]) and half.numbers.has(all[k + 1]) and half.numbers.has(all[k + 2]):
				corners.append_array([half.numbers[all[k]], half.numbers[all[k + 1]], half.numbers[all[k + 2]]])
		new[Mesh.ARRAY_INDEX] = corners
		half.mesh = ArrayMesh.new()
		half.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new)
	return out


func _add(part: Dictionary, paint: Material) -> void:
	var show := MeshInstance3D.new()
	show.mesh = part.mesh
	show.material_override = paint
	show.position = part.middle
	show.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ball in _balls:
		if ball.middle.distance_to(part.middle) < ball.radius * 0.2:
			ball.parts.append([show, part.far / part.radius])
			return
	var middle := Vector3.ZERO
	for p: Vector3 in part.points:
		middle += p / part.points.size()
	var way: Vector3 = (middle - part.middle).normalized()
	_balls.append({"middle": part.middle, "radius": part.radius, "out": atan2(way.x, way.z), "parts": [[show, part.far / part.radius]]})


## The place under each eye where tears come from, in the space of the mesh.
func below() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for ball in _balls:
		out.append(ball.middle + Vector3(sin(ball.out), 0, cos(ball.out)) * ball.radius * 0.9 + Vector3(0, -ball.radius * 0.75, 0))
	return out


## Turns both eyes towards a point in the space of the mesh.
func look_at(point: Vector3) -> void:
	for ball in _balls:
		var way: Vector3 = point - ball.middle
		var turn: float = atan2(way.x, way.z) - ball.out * INWARDS
		var up := atan2(way.y, Vector2(way.x, way.z).length())
		turn = _soft(turn, reach.x)
		up = _soft(up, reach.y)
		for part: Array in ball.parts:
			part[0].basis = Basis(Vector3.UP, turn * part[1]) * Basis(Vector3.RIGHT, -up * part[1])


## Slows down before the end instead of stopping there.
static func _soft(angle: float, most: float) -> float:
	return most * tanh(angle / most)


## The ball that fits these points best, by least squares.
static func _ball_of(points: Array) -> Dictionary:
	var first: Vector3 = points[0]
	var size := 0.0
	for p: Vector3 in points:
		size = maxf(size, p.distance_to(first))
	var m: Array[PackedFloat64Array] = []
	for i in 4:
		m.append(PackedFloat64Array([0, 0, 0, 0, 0]))
	for p: Vector3 in points:
		var v := (p - first) / size
		var row := [2 * v.x, 2 * v.y, 2 * v.z, 1.0]
		for i in 4:
			for j in 4:
				m[i][j] += row[i] * row[j]
			m[i][4] += row[i] * v.length_squared()
	for i in 4:
		var best := i
		for j in range(i, 4):
			if absf(m[j][i]) > absf(m[best][i]):
				best = j
		var other := m[i]
		m[i] = m[best]
		m[best] = other
		if absf(m[i][i]) < 1e-9:
			return {"middle": first, "radius": 0.0, "off": 1.0}
		for j in 4:
			if j != i:
				var times := m[j][i] / m[i][i]
				for k in 5:
					m[j][k] -= times * m[i][k]
	var middle := Vector3(m[0][4] / m[0][0], m[1][4] / m[1][1], m[2][4] / m[2][2])
	var radius := sqrt(maxf(0, m[3][4] / m[3][3] + middle.length_squared()))
	var off := 0.0
	for p: Vector3 in points:
		off = maxf(off, absf(((p - first) / size - middle).length() - radius))
	return {"middle": first + middle * size, "radius": radius * size, "off": off * size}
