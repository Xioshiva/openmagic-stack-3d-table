class_name Shapes
extends RefCounted
## Makes shapes from an outline: turned ones, as on a lathe, and frames around a square.
## An outline is a row of points. Write a point twice for a sharp edge there.


## Turns an outline around the upright axis. Its points are (distance from the middle, height). Going up
## gives a shape to look at from outside, going down one to look at from inside.
## UV is in metres: around, and along the outline.
static func turned(outline: PackedVector2Array, sides := 40) -> ArrayMesh:
	var normals := _normals(outline, 1)
	var out := Builder.new()
	var widest := 0.0
	for p in outline:
		widest = maxf(widest, p.x)
	for i in sides + 1:
		var angle := TAU * i / sides
		var way := Vector3(sin(angle), 0, cos(angle))
		var along := 0.0
		for k in outline.size():
			along += outline[k].distance_to(outline[maxi(k - 1, 0)])
			out.add(way * outline[k].x + Vector3(0, outline[k].y, 0), way * normals[k].x + Vector3(0, normals[k].y, 0), Vector2(angle * widest, along))
	out.join(sides, outline.size(), outline)
	return out.mesh()


## Draws an outline along the four sides of a square that reaches `half` to every side. Its points are
## (distance outwards, height), from the inside to the outside. UV follows each side in metres, so that wood
## looks sawn.
static func frame(half: float, outline: PackedVector2Array) -> ArrayMesh:
	var normals := _normals(outline, -1)
	var out := Builder.new()
	for side in 4:
		var turned := Basis(Vector3.UP, side * PI / 2)
		var first := out.count()
		for i in 2:
			for k in outline.size():
				var end := (half + outline[k].x) * (i * 2 - 1)
				var p := Vector3(end, outline[k].y, half + outline[k].x)
				out.add(turned * p, turned * Vector3(0, normals[k].y, normals[k].x), Vector2(p.x + side * 0.37, p.z - p.y), turned.x)
		out.join(1, outline.size(), outline, first)
	return out.mesh()


## A crystal with six sides and a crooked tip.
static func crystal(radius: float, height: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(radius * 0.25, height, -radius * 0.15)
	for i in 6:
		var a := Vector3(radius, 0, 0).rotated(Vector3.UP, i * TAU / 6)
		var b := Vector3(radius, 0, 0).rotated(Vector3.UP, (i + 1) * TAU / 6)
		var high_a := a * 1.12 + Vector3(0, height * (0.7 + 0.07 * (i % 3)), 0)
		var high_b := b * 1.12 + Vector3(0, height * (0.7 + 0.07 * ((i + 1) % 3)), 0)
		for corners: Array in [[a, high_a, b], [b, high_a, high_b], [high_a, tip, high_b]]:
			var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
			if normal.dot(a + b) < 0:
				normal = -normal
				corners.reverse()
			for c: Vector3 in corners:
				tool.set_normal(normal)
				tool.set_uv(Vector2(c.y / height, i / 6.0))
				tool.add_vertex(c)
	return tool.commit()


## A stone: a ball with dents. The same `number` gives the same stone.
static func stone(size: Vector3, number: int, dents := 0.35) -> ArrayMesh:
	const ROWS := 9
	const SIDES := 14
	var noise := FastNoiseLite.new()
	noise.seed = number
	noise.frequency = 0.9
	var made := Builder.new()
	var outline := PackedVector2Array()
	for k in ROWS + 1:
		outline.append(Vector2(k, 0))
	for i in SIDES + 1:
		for k in ROWS + 1:
			var normal := Vector3(0, cos(PI * k / ROWS), 0) + Vector3(sin(TAU * i / SIDES), 0, cos(TAU * i / SIDES)) * sin(PI * k / ROWS)
			made.add(normal * size * (1 + dents * noise.get_noise_3dv(normal * 1.4)), normal / size, Vector2(float(i) / SIDES, float(k) / ROWS))
	made.join(SIDES, ROWS + 1, outline)
	return made.mesh()


## Flat rays with a ridge, from `inner` to `outer`. All corners lie at 0 and the ridge starts at `high`.
static func star(points: int, inner: float, outer: float, high: float, turn := 0.0) -> ArrayMesh:
	var out := PackedVector3Array()
	var half := PI / points
	for i in points:
		var way := func(angle: float, far: float, up: float) -> Vector3:
			return Vector3(sin(angle) * far, up, cos(angle) * far)
		var angle := turn + i * TAU / points
		var tip: Vector3 = way.call(angle, outer, 0.0)
		var ridge := Vector3(0, high, 0)
		out.append_array([ridge, tip, way.call(angle - half, inner, 0.0), ridge, way.call(angle + half, inner, 0.0), tip])
	return faceted(out)


## Makes flat triangles that can be seen from above.
static func faceted(corners: PackedVector3Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, corners.size(), 3):
		var a := corners[i]
		var b := corners[i + 1]
		var c := corners[i + 2]
		var normal := (b - a).cross(c - a)
		if normal.length_squared() < 1e-18:
			continue
		# Godot draws the side from which the corners run clockwise.
		if normal.y > 0:
			var other := b
			b = c
			c = other
		normal = normal.normalized() * (1.0 if normal.y > 0 else -1.0)
		for p: Vector3 in [a, b, c]:
			tool.set_normal(normal)
			tool.add_vertex(p)
	return tool.commit()


## Joins rings of points into a skin that looks outwards. The rings have the same number of points.
static func skin(rings: Array[PackedVector3Array]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size := rings[0].size()
	var points := PackedVector3Array()
	var middles := PackedVector3Array()
	for ring in rings:
		points.append_array(ring)
		var middle := Vector3.ZERO
		for p in ring:
			middle += p / size
		middles.append(middle)
	tool.set_smooth_group(0)
	for i in rings.size() - 1:
		for k in size:
			var a := i * size + k
			var b := i * size + (k + 1) % size
			for three: Array in [[a, b, a + size], [b, b + size, a + size]]:
				var out := points[three[0]] + points[three[1]] + points[three[2]] - (middles[i] + middles[i + 1]) * 1.5
				# Godot draws the side from which the corners run clockwise.
				if (points[three[1]] - points[three[0]]).cross(points[three[2]] - points[three[0]]).dot(out) > 0:
					three.reverse()
				for c: int in three:
					tool.add_vertex(points[c])
	tool.index()
	tool.generate_normals()
	return tool.commit()


## A body along +Z, round in cross-section. Each part is [z, y, half its width, half its height].
static func loft(parts: Array, sides := 20) -> ArrayMesh:
	var rings: Array[PackedVector3Array] = []
	for i in parts.size() + 2:
		var part: Array = parts[clampi(i - 1, 0, parts.size() - 1)]
		# Closed at both ends
		var open := 0.02 if i == 0 or i == parts.size() + 1 else 1.0
		var ring := PackedVector3Array()
		for k in sides:
			var turn := TAU * k / sides
			ring.append(Vector3(cos(turn) * part[2] * open, part[1] + sin(turn) * part[3] * open, part[0]))
		rings.append(ring)
	return skin(rings)


## A horn along these points, smoothly bent, which gets thinner towards its tip.
static func horn(points: Array, thick: float, sides := 9) -> ArrayMesh:
	const STEPS := 6
	var way := PackedVector3Array()
	for i in points.size() - 1:
		for k in STEPS:
			way.append((points[i] as Vector3).cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], float(k) / STEPS))
	way.append(points[-1])
	var rings: Array[PackedVector3Array] = []
	var side := Vector3.UP.cross(way[1] - way[0])
	if side.length_squared() < 1e-12:
		side = Vector3.RIGHT
	for i in way.size():
		var along := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]).normalized()
		side = (side - along * side.dot(along)).normalized()
		var up := along.cross(side)
		var wide := thick * maxf(1 - pow(float(i) / (way.size() - 1), 1.4), 0.03)
		var ring := PackedVector3Array()
		for k in sides:
			var turn := TAU * k / sides
			ring.append(way[i] + (side * cos(turn) + up * sin(turn)) * wide)
		rings.append(ring)
	return skin(rings)


## Which way each point of an outline looks: to the right (1) or left (-1) of the way along it.
static func _normals(outline: PackedVector2Array, side: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in outline.size():
		var way := Vector2.ZERO
		if i > 0:
			way += (outline[i] - outline[i - 1]).normalized()
		if i < outline.size() - 1:
			way += (outline[i + 1] - outline[i]).normalized()
		way = way.normalized()
		out.append(Vector2(way.y, -way.x) * side)
	return out


## Collects corners in rows and joins them.
class Builder:
	var _points := PackedVector3Array()
	var _normals := PackedVector3Array()
	var _tangents := PackedFloat32Array()
	var _uvs := PackedVector2Array()
	var _indices := PackedInt32Array()

	func count() -> int:
		return _points.size()

	func add(point: Vector3, normal: Vector3, uv: Vector2, along := Vector3.ZERO) -> void:
		_points.append(point)
		_normals.append(normal.normalized())
		_uvs.append(uv)
		var tangent := along if along else Vector3.UP.cross(normal).normalized()
		if not tangent:
			tangent = Vector3.RIGHT
		_tangents.append_array([tangent.x, tangent.y, tangent.z, 1.0])

	## Joins `rows` + 1 rows of `size` corners. Where the outline has a point twice, it needs no triangles.
	func join(rows: int, size: int, outline: PackedVector2Array, first := 0) -> void:
		for i in rows:
			for k in size - 1:
				if outline[k] == outline[k + 1]:
					continue
				var a := first + i * size + k
				_triangle(a, a + 1, a + size)
				_triangle(a + 1, a + size + 1, a + size)

	func _triangle(a: int, b: int, c: int) -> void:
		var way := (_points[b] - _points[a]).cross(_points[c] - _points[a])
		if way.length_squared() < 1e-16:
			return
		# Godot draws the side from which the corners run clockwise.
		if way.dot(_normals[a] + _normals[b] + _normals[c]) > 0:
			_indices.append_array([a, c, b])
		else:
			_indices.append_array([a, b, c])

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_TANGENT] = _tangents
		arrays[Mesh.ARRAY_TEX_UV] = _uvs
		arrays[Mesh.ARRAY_INDEX] = _indices
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return out
