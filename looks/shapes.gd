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
## looks sawn. The sides end at round corner pieces: `corner` is where their middle is and `reach` how big.
static func frame(half: float, outline: PackedVector2Array, corner: float, reach: float) -> ArrayMesh:
	var normals := _normals(outline, -1)
	var out := Builder.new()
	for side in 4:
		var turned := Basis(Vector3.UP, side * PI / 2)
		var first := out.count()
		for i in 2:
			for k in outline.size():
				var end := (corner - _chord(corner - half - outline[k].x, reach)) * (i * 2 - 1)
				var p := Vector3(end, outline[k].y, half + outline[k].x)
				out.add(turned * p, turned * Vector3(0, normals[k].y, normals[k].x), Vector2(p.x + side * 0.37, p.z - p.y), turned.x)
		out.join(1, outline.size(), outline, first)
	return out.mesh()


## A flat square that reaches `half` to every side, with a round hole in the middle.
static func sheet(half: float, hole := 0.0) -> ArrayMesh:
	const SIDES := 96
	var out := Builder.new()
	for i in SIDES + 1:
		var way := Vector3(sin(TAU * i / SIDES), 0, cos(TAU * i / SIDES))
		for p: Vector3 in [way * hole, way * half / maxf(absf(way.x), absf(way.z))]:
			out.add(p, Vector3.UP, Vector2(p.x, p.z) / half / 2 + Vector2.ONE / 2, Vector3.RIGHT)
	out.join(SIDES, 2, [Vector2(hole, 0), Vector2(half, 0)])
	return out.mesh()


## Half the length of a line through a circle, so far from its middle.
static func _chord(from_middle: float, radius: float) -> float:
	return sqrt(maxf(radius * radius - from_middle * from_middle, 0))


## A carved rope along the same four sides, `out` from the edge and `thick` in radius.
static func rope(half: float, out: float, thick: float, corner: float, reach: float, pitch := 0.03) -> ArrayMesh:
	const ROUND := 10
	const STEP := 0.0045
	var made := Builder.new()
	var length := (corner - _chord(corner - half - out, reach)) * 2
	var steps := ceili(length / STEP)
	var outline := PackedVector2Array()
	for k in ROUND + 1:
		outline.append(Vector2(k, 0))
	for side in 4:
		var turned := Basis(Vector3.UP, side * PI / 2)
		var first := made.count()
		for i in steps + 1:
			var way := length * i / steps
			for k in ROUND + 1:
				var around := TAU * k / ROUND
				var turn := PI * (way / pitch + float(k) / ROUND)
				var wave := absf(sin(turn))
				var normal := Vector3(0, sin(around), cos(around))
				# Leans into the grooves
				var slope := -cos(turn) * signf(sin(turn)) * (1 - wave) * 0.9
				made.add(turned * (Vector3(way - length / 2, 0, half + out) + normal * thick * (0.72 + 0.28 * sqrt(wave))), turned * (normal + Vector3.RIGHT * slope), Vector2(way, around * thick), turned.x)
		made.join(steps, ROUND + 1, outline, first)
	return made.mesh()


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
