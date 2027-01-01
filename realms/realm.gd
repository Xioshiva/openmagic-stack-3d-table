class_name Realm
extends Area3D
## A world on the island, between two players. It lives by itself, answers when it is clicked, and wakes when somebody
## plays a spell of its colour. It means nothing to the game. The origin is over its middle at the height
## of the cloth, and +Z leads away from the table. For your own, extend this class, override `_build`,
## `poke` and `_stir`, and name it in Board.

signal sounded(name: String, louder: float, pitch: float)

const LAYER := 16
const REACH := 0.3

## Which one this is, see Island.
var world := 0
var land: Island
## From 1, just woken, down to 0.
var awake := 0.0
var _time := randf() * 20
var _sparks := Effects.new()
static var _noise: NoiseTexture2D


func _init(which: int, on: Island) -> void:
	world = which
	land = on
	var at := land.corner(world)
	transform = Transform3D(Basis(Vector3.UP, PI / 2 - at.angle()), Vector3(at.x, Look.TABLE_HEIGHT, at.y))
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false
	var shape := CollisionShape3D.new()
	var around := CylinderShape3D.new()
	around.radius = REACH
	around.height = 0.2
	shape.shape = around
	shape.position.y = 0.09
	add_child(shape)
	add_child(_sparks)
	_build()


func _build() -> void:
	pass


## Somebody clicked it. The click comes from this point and goes this way, in the world.
func poke(_from: Vector3, _way: Vector3) -> void:
	pass


## Wakes it, from 0 to 1.
func stir(power: float) -> void:
	awake = maxf(awake, power)
	_stir(power)


func _stir(_power: float) -> void:
	pass


## The point on the land here, for a place in this world.
func _on_land(x: float, z: float, deep := 0.0) -> Vector3:
	var turned := transform.basis * Vector3(x, 0, z)
	return Vector3(x, land.height(Vector2(position.x + turned.x, position.z + turned.z)) - deep, z)


## The same for a place beside the cloth. A world has two sides: 1 and -1. `along` is 1 where the world is, and less
## towards the player at that side: by metres, and nothing may stand below 0.5. `out` is how far it is from the cloth.
## The dragon comes and goes there, up to 0.1 from the cloth.
func _beside(side: int, along: float, out: float, deep := 0.0) -> Vector3:
	var angle := land.corner(world).angle()
	angle += (1 - along) / land.rim(angle) * side * (1 if world % 2 == 0 else -1)
	var at := Vector2.from_angle(angle) * (land.rim(angle) + out)
	var here := transform.basis.inverse() * (Vector3(at.x, 0, at.y) - Vector3(position.x, 0, position.z))
	return _on_land(here.x, here.z, deep)


## Adds a part that moves or shines, so it is not in what shiny things reflect. See Look._reflections.
func _part(mesh: Mesh, paint: Material, at := Vector3.ZERO, to: Node3D = self) -> MeshInstance3D:
	var out := Look._shape(to, mesh, paint, at)
	out.layers = 2
	return out


## Something that only shines. It throws no shadow.
func _glow(mesh: Mesh, paint: Material, at := Vector3.ZERO, to: Node3D = self) -> MeshInstance3D:
	var out := _part(mesh, paint, at, to)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


func _lamp(color: Color, at: Vector3, reach: float, energy: float) -> OmniLight3D:
	var out := OmniLight3D.new()
	out.position = at
	out.light_color = color
	out.omni_range = reach
	out.light_energy = energy
	Quality.only(out, "light")
	add_child(out)
	return out


## A stream over the land from `near` metres out to the edge in this direction, and then down into the deep.
## UV: across, and metres along. Red: how far it has fallen.
func _stream(angle: float, near: float, wide: float, deep: float, lift := 0.004) -> ArrayMesh:
	var way := Vector3(sin(angle), 0, cos(angle))
	var side := Vector3(cos(angle), 0, -sin(angle))
	var points := PackedVector3Array()
	var fallen := PackedFloat32Array()
	var ends := func(far: float) -> bool:
		var turned := transform.basis * (way * far)
		var flat := Vector2(position.x + turned.x, position.z + turned.z)
		return flat.length() > land.reach(flat.angle()) - 0.004
	# Where the land is narrow, it falls sooner.
	var far := near
	while ends.call(far) and far > 0.05:
		far -= 0.012
	while points.is_empty() or far < 1.0 and not ends.call(far):
		points.append(_on_land(way.x * far, way.z * far, -lift))
		fallen.append(0.0)
		far += 0.012
	var edge := points[-1]
	const STEPS := 22
	for i in range(1, STEPS + 1):
		var t := float(i) / STEPS
		points.append(edge + way * 0.075 * sqrt(t) + Vector3.DOWN * deep * t * t)
		fallen.append(t)
	const ACROSS := 6
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	for i in points.size():
		if i:
			along += points[i].distance_to(points[i - 1])
		for k in ACROSS + 1:
			var x := float(k) / ACROSS
			tool.set_uv(Vector2(x, along))
			tool.set_color(Color(fallen[i], 0, 0))
			var at := points[i] + side * (x - 0.5) * wide * (1 + 0.35 * fallen[i])
			if fallen[i] == 0:
				at.y = maxf(at.y, _on_land(at.x, at.z, -lift).y)
			tool.add_vertex(at + way * 0.012 * (1 - pow(2 * x - 1, 2)) * fallen[i])
	for i in points.size() - 1:
		for k in ACROSS:
			var a := i * (ACROSS + 1) + k
			for index: int in [a, a + 1, a + ACROSS + 1, a + 1, a + ACROSS + 2, a + ACROSS + 1]:
				tool.add_index(index)
	tool.generate_normals()
	return tool.commit()


## Soft noise that fire, water and clouds are made of.
static func smoke() -> NoiseTexture2D:
	if not _noise:
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.normalize = true
		_noise.noise = FastNoiseLite.new()
		(_noise.noise as FastNoiseLite).frequency = 0.02
	return _noise


static func _ball(radius: float) -> SphereMesh:
	var out := SphereMesh.new()
	out.radius = radius
	out.height = radius * 2
	out.radial_segments = 24
	out.rings = 12
	return out


static func _matte(color: Color, roughness := 0.9) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = color
	out.roughness = roughness
	return out


## Copies of one shape, each with its place and colour.
static func _many(mesh: Mesh, paint: Material, places: Array[Transform3D], colors: Array[Color] = []) -> MultiMeshInstance3D:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_colors = not colors.is_empty()
	all.mesh = mesh
	all.instance_count = places.size()
	for i in places.size():
		all.set_instance_transform(i, places[i])
		if colors:
			all.set_instance_color(i, colors[i])
	var out := MultiMeshInstance3D.new()
	out.multimesh = all
	out.material_override = paint
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out
