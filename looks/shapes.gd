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


## Draws an outline around a square that reaches `half` to every side. Its points are (distance outwards,
## height), from the inside to the outside. The sides meet in corners cut at 45 degrees, and UV follows
## each side in metres, so that wood looks sawn and joined.
static func frame(half: float, outline: PackedVector2Array, rounding := 0.015) -> ArrayMesh:
	const STEPS := 6
	var normals := _normals(outline, -1)
	var out := Builder.new()
	for side in 4:
		var away := Vector3.BACK.rotated(Vector3.UP, side * PI / 2)
		var along := Vector3.RIGHT.rotated(Vector3.UP, side * PI / 2)
		var first := out.count()
		for i in STEPS * 2 + 2:
			var right := i > STEPS
			var angle := (i - (STEPS + 1 if right else STEPS)) * PI / 4 / STEPS
			var center := (away + along * (1.0 if right else -1.0)) * (half - rounding)
			var way := away * cos(angle) + along * sin(angle)
			for k in outline.size():
				var p := center + way * (rounding + outline[k].x) + Vector3(0, outline[k].y, 0)
				out.add(p, way * normals[k].x + Vector3(0, normals[k].y, 0), Vector2(p.dot(along) + side * 0.37, p.dot(away) - p.y), along)
		out.join(STEPS * 2 + 1, outline.size(), outline, first)
	return out.mesh()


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
