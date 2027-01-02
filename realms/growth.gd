class_name Growth
extends Node3D
## What the lands in play let grow: on the strip of the island behind the runes, left and right of every player, a fir
## stands for each of their forests, a small volcano for each mountain, a palm in a pool for each island, wheat for each
## plains, a dead tree in a bog for each swamp, and old stones for every other land. Board says which lands there are.

enum {OTHER, PLAINS, ISLE, SWAMP, MOUNTAIN, FOREST}
## The colour of the mana of each of them.
const COLORS := {"W": PLAINS, "U": ISLE, "B": SWAMP, "R": MOUNTAIN, "G": FOREST}
const TYPES := {"Plains": PLAINS, "Island": ISLE, "Swamp": SWAMP, "Mountain": MOUNTAIN, "Forest": FOREST}
## So many stand beside a player at most. What comes after that lets them grow taller, up to TALL times as high.
const MOST := 14
const TALL := 1.5
## The middle belongs to the hands: the first ones stand so far to the left and right of it, the next ones STEP further.
const FREE := 0.29
const STEP := 0.078
## How far beyond the cloth: behind the runes, and then up to so much further where there is land.
const BEHIND := 0.071
const DEEP := 0.05
## Nothing stands closer to the middle of a world than this.
const AWAY := 0.43
## How large they are, and before us, because we look over them there.
const LARGE := 1.5
const OWN := 0.8

var land: Island
## For each place at the table: where its plants stand, see `spots`.
var _places: Array[Array] = []
## And what stands there: {number of the spot: [kind, MeshInstance3D]}.
var _plants: Array[Dictionary] = []
## The numbers of the lands that were there the last time, by place.
var _shown: Array = []

static var _meshes := {}
static var _paint: ShaderMaterial


func _init(on: Island) -> void:
	land = on
	for place in land.shape.seats.size():
		_places.append(spots(land, place))
		_plants.append({})


## Where things can stand beside this place, left and right in turn, from the middle outwards. Before us they start at the
## ends, because the cards in our hand are in front of the middle.
static func spots(on: Island, place: int) -> Array:
	var shape := on.shape
	var ring := shape.ring(BEHIND)
	var marks := shape.starts()
	var part := ring.slice(marks[place], marks[place + 1] + 1)
	var own := shape.seats[place] * Vector3(0, 0, Look.HALF)
	var line := Curve2D.new()
	line.bake_interval = 0.01
	for p in part:
		# Two points at the same place have no direction between them.
		if line.point_count == 0 or not p.is_equal_approx(line.get_point_position(line.point_count - 1)):
			line.add_point(p)
	var middle := line.get_closest_offset(Vector2(own.x, own.z))
	var chance := RandomNumberGenerator.new()
	chance.seed = 17 + place
	var out := []
	for i in 40:
		var way := 1 if i % 2 else -1
		@warning_ignore("integer_division")
		var along := middle + way * (FREE + STEP * (i / 2))
		if along < 0.05 or along > line.get_baked_length() - 0.05:
			continue
		var at := line.sample_baked(along)
		var there := minf(at.length() + DEEP * chance.randf(), on.reach(at.angle()) - 0.014)
		at = at.normalized() * maxf(there, at.length() - 0.004)
		if shape.worlds.all(func(world: Vector2) -> bool: return world.distance_to(at) > AWAY):
			out.append(Transform3D(Basis(Vector3.UP, chance.randf() * TAU) * Basis(Vector3.RIGHT, chance.randf_range(-0.08, 0.08)) * chance.randf_range(0.85, 1.15), on.ground(at) - Vector3(0, 0.001, 0)))
		if out.size() == MOST:
			break
	if place == 0:
		out.reverse()
	return out


## What grows for this land: what it is called decides, and if that says nothing, the mana that it makes.
static func kind_of(card: Dictionary) -> int:
	for type: String in card.now.subtypes:
		if TYPES.has(type):
			return TYPES[type]
	var makes: Array[String] = []
	var words := String(card.get("text", "")).to_lower().split("add ").slice(1)
	for color: String in COLORS:
		if Array(words).any(func(part: String) -> bool: return "{%s}" % color.to_lower() in part.get_slice(".", 0)):
			makes.append(color)
	# One of them, and always the same one.
	return COLORS[makes[int(card.id) % makes.size()]] if makes.size() in [1, 2] else OTHER


## What grows for everybody: for each seat, {the number of a land: its kind}, in the order in which they came.
static func lands_of(view: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in view.players:
		out.append({})
	for card: Dictionary in view.battlefield:
		if "land" in card.now.types and not card.has("phased_out"):
			out[card.now.controller][card.id] = kind_of(card)
	return out


## Lets everything grow that is in `lands`, for each place at the table as in `lands_of`, and what is gone sinks into the
## ground. With `at_once` it is simply there.
func show_lands(lands: Array, at_once := false) -> void:
	if lands == _shown:
		return
	_shown = lands.duplicate(true)
	for place in _plants.size():
		_plant(place, lands[place] if place < lands.size() else {}, at_once)


func _plant(place: int, lands: Dictionary, at_once: bool) -> void:
	var here := _plants[place]
	for id: int in here.keys():
		if lands.get(id, -1) != here[id][0]:
			_sink(here[id][2], at_once)
			here.erase(id)
	var taken := {}
	for id: int in here:
		taken[here[id][1]] = true
	var tall := lerpf(1.0, TALL, clampf((lands.size() - _places[place].size()) / 10.0, 0.0, 1.0)) * (OWN if place == 0 else LARGE)
	for id: int in lands:
		if here.has(id):
			continue
		var spot := range(_places[place].size()).filter(func(i: int) -> bool: return not taken.has(i))
		if spot.is_empty():
			break
		taken[spot[0]] = true
		var plant := MeshInstance3D.new()
		plant.mesh = _mesh(lands[id])
		plant.material_override = _material()
		plant.layers = 2
		plant.transform = _places[place][spot[0]]
		plant.set_meta("size", plant.scale.x)
		plant.scale = Vector3.ONE * 0.001
		add_child(plant)
		here[id] = [lands[id], spot[0], plant]
	for id: int in here:
		_rise(here[id][2], here[id][2].get_meta("size") * tall, at_once)


func _rise(plant: MeshInstance3D, size: float, at_once: bool) -> void:
	if is_equal_approx(plant.get_meta("goal", 0.0), size):
		return
	var is_new := not plant.has_meta("goal")
	plant.set_meta("goal", size)
	if at_once:
		plant.scale = Vector3.ONE * size
		return
	var move := plant.create_tween().set_parallel()
	move.tween_property(plant, "scale", Vector3.ONE * size, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_new:
		move.tween_method(func(t: float) -> void: plant.set_instance_shader_parameter("fresh", t), 1.0, 0.0, 2.2)


func _sink(plant: MeshInstance3D, at_once: bool) -> void:
	if at_once:
		plant.queue_free()
		return
	var move := plant.create_tween()
	move.tween_property(plant, "scale", Vector3.ONE * 0.001, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	move.tween_callback(plant.queue_free)


# ---- What they look like. Each is one mesh, and the colour of a point says how much it shines: 1 - alpha. ----

const CODE := "
shader_type spatial;
render_mode cull_disabled;
// It has just come.
instance uniform float fresh = 0.0;
varying vec4 tint;
varying float high;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	high = VERTEX.y;
	float wind = sin(TIME * 1.3 + root.x * 7.0 + root.z * 5.0) * 0.6 + sin(TIME * 3.1 + root.x * 19.0) * 0.25;
	VERTEX.x += wind * UV2.x * high * high * 1.2;
	tint = COLOR;
}
void fragment() {
	vec3 color = pow(tint.rgb, vec3(2.2));
	float shines = 1.0 - tint.a;
	float breath = 0.85 + 0.15 * sin(TIME * 1.7 + high * 60.0);
	ALBEDO = color * (1.0 - 0.6 * shines);
	EMISSION = color * (0.17 + shines * 2.2 * breath + fresh * 1.1);
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
}"


static func _material() -> ShaderMaterial:
	if not _paint:
		_paint = Calm.shader(CODE)
	return _paint


static func _mesh(kind: int) -> ArrayMesh:
	if not _meshes.has(kind):
		_meshes[kind] = _merged([_stones, _wheat, _palm, _bog, _peak, _fir][kind].call())
	return _meshes[kind]


static func _fir() -> Array:
	var out := [[_lathe([[0.0062, 0], [0.0042, 0.022]], 7), Color("7a5230")]]
	const TIERS := [[0.013, 0.0235, 0.034, "3a8f48"], [0.030, 0.0185, 0.031, "55b257"], [0.047, 0.0130, 0.028, "86d772"]]
	for i in TIERS.size():
		var t: Array = TIERS[i]
		out.append([_lathe([[t[1] * 0.35, t[0] + 0.004], [t[1], t[0]], [t[1] * 0.45, t[0] + t[2] * 0.45], [0.0, t[0] + t[2]]], 9), Color(t[3]), 0.0, Transform3D(Basis(Vector3.UP, i * 0.7), Vector3.ZERO), 1.0])
	return out


static func _peak() -> Array:
	var rock := Color("4a3a3a")
	var out := [[_lathe([[0.034, -0.004], [0.027, 0.010], [0.0165, 0.031], [0.0095, 0.050], [0.0062, 0.0475]], 7), rock], [_lathe([[0.0064, 0.0478], [0.0, 0.0484]], 7), Color("ffae3a"), 1.0]]
	# Two streams of lava, and a smaller peak beside it
	for i in 2:
		var turned := Basis(Vector3.UP, 0.5 + i * 2.5)
		var way: Array = [Vector3(0, 0.0495, 0.0085), Vector3(0.002, 0.032, 0.0168), Vector3(-0.002, 0.012, 0.0268), Vector3(0.001, 0.002, 0.0325)]
		out.append([Shapes.horn(way.map(func(p: Vector3) -> Vector3: return turned * p), 0.0031, 5), Color("ff6a1c"), 1.0])
	out.append([_lathe([[0.017, -0.004], [0.010, 0.012], [0.0, 0.026]], 6), rock.lightened(0.08), 0.0, Transform3D(Basis(Vector3.UP, 1.0), Vector3(0.027, 0, 0.010))])
	return out


static func _palm() -> Array:
	var out := [[_lathe([[0.034, 0.0], [0.033, 0.0026], [0.0, 0.0030]], 18), Color("2aa3e0"), 0.45], [_lathe([[0.0185, 0.001], [0.0125, 0.0062], [0.0, 0.0082]], 12), Color("e8cf94")]]
	var top := Vector3(0.011, 0.055, 0.002)
	out.append([Shapes.horn([Vector3(0, 0.004, 0), Vector3(0.002, 0.022, 0), Vector3(0.006, 0.041, 0.001), top, top + Vector3(0.003, 0.010, 0)], 0.0036, 6), Color("8a6238"), 0.0, Transform3D.IDENTITY, 0.6])
	for i in 7:
		out.append([_frond(0.029 - 0.003 * (i % 2)), Color("4caf3c").lerp(Color("9ad04a"), 0.4 * (i % 2)), 0.0, Transform3D(Basis(Vector3.UP, i * TAU / 7), top), 1.0])
	return out


## A leaf that bends down, along +Z.
static func _frond(long: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 5
	for i in STEPS + 1:
		var t := float(i) / STEPS
		var wide := 0.0062 * sin(PI * clampf(t * 0.85 + 0.12, 0, 1))
		for side: float in [-1.0, 0.0, 1.0]:
			tool.set_normal(Vector3(side * 0.5, 1, t).normalized())
			tool.add_vertex(Vector3(side * wide, 0.011 * sin(t * 2.0) - 0.026 * t * t - 0.0028 * absf(side), long * t))
	for i in STEPS:
		for k in 2:
			var a := i * 3 + k
			for index: int in [a, a + 1, a + 3, a + 1, a + 4, a + 3]:
				tool.add_index(index)
	return tool.commit()


static func _wheat() -> Array:
	var chance := RandomNumberGenerator.new()
	chance.seed = 4
	var out := []
	for i in 19:
		var from := Vector2.from_angle(i * 2.4) * 0.0062 * sqrt(i)
		var high := 0.036 + 0.013 * chance.randf() - 0.35 * from.length()
		var tip := Vector3(from.x * 1.7, high, from.y * 1.7)
		out.append([Shapes.horn([Vector3(from.x, 0, from.y), Vector3(from.x * 1.1, high * 0.5, from.y * 1.1), tip], 0.0013, 3), Color("c79a3c"), 0.0, Transform3D.IDENTITY, 1.0])
		out.append([_lathe([[0.0, -0.003], [0.0034, 0.003], [0.0028, 0.010], [0.0, 0.017]], 6), Color("f0c255").lerp(Color("ffe08a"), chance.randf()), 0.12, Transform3D(Basis(Vector3(from.y, 0, -from.x).normalized() if i else Vector3.RIGHT, 0.25), tip), 1.0])
	for i in 4:
		out.append([Shapes.star(6, 0.002, 0.0056, 0.0016), Color("ffffff"), 0.25, Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(0.028 * cos(i * 1.9), 0.010 + 0.004 * (i % 2), 0.028 * sin(i * 1.9)))])
	return out


static func _bog() -> Array:
	var bark := Color("4b4152")
	var out := [[_lathe([[0.032, 0.0], [0.031, 0.0022], [0.0, 0.0026]], 16), Color("3c5a34"), 0.18]]
	out.append([Shapes.horn([Vector3(0, -0.002, 0), Vector3(0.002, 0.020, 0.001), Vector3(-0.003, 0.040, -0.001), Vector3(0.004, 0.062, 0.002)], 0.0058, 6), bark])
	for one: Array in [[0.022, 0.4, 0.027], [0.031, 2.6, 0.024], [0.039, 4.4, 0.020], [0.046, 1.4, 0.014]]:
		var way: Vector3 = Vector3(cos(one[1]), 0, sin(one[1]))
		var from := Vector3(0, one[0], 0)
		out.append([Shapes.horn([from, from + way * one[2] * 0.55 + Vector3(0, 0.006, 0), from + way * one[2] + Vector3(0, 0.019, 0)], 0.0024, 5), bark.lightened(0.05)])
	for one: Array in [[0.021, 0.9, 1.0], [0.024, 1.5, 0.7], [0.019, 3.9, 0.85]]:
		var at: Vector3 = Vector3(cos(one[1]), 0, sin(one[1])) * one[0]
		out.append([_lathe([[0.0016, 0], [0.0014, 0.009]], 6), Color("c9bfd8"), 0.2, Transform3D(Basis.IDENTITY * one[2], at)])
		out.append([_lathe([[0.0, 0.007], [0.0062, 0.0075], [0.005, 0.0115], [0.0, 0.0140]], 9), Color("b45cff"), 0.9, Transform3D(Basis.IDENTITY * one[2], at)])
	return out


static func _stones() -> Array:
	var rock := Color("8d8a96")
	var out := []
	for side: float in [-1.0, 1.0]:
		out.append([Shapes.stone(Vector3(0.0068, 0.024, 0.0062), 5 + int(side), 0.3), rock.darkened(0.06 * side), 0.0, Transform3D(Basis(Vector3.BACK, 0.06 * side), Vector3(0.0165 * side, 0.020, 0))])
	out.append([Shapes.stone(Vector3(0.0265, 0.0058, 0.0078), 9, 0.25), rock.lightened(0.06), 0.0, Transform3D(Basis(Vector3.BACK, 0.05), Vector3(0, 0.046, 0))])
	out.append([Shapes.crystal(0.0042, 0.019), Color("7fe8ff"), 0.8, Transform3D(Basis.IDENTITY, Vector3(0, 0.012, 0))])
	return out


static func _lathe(outline: Array, sides: int) -> ArrayMesh:
	return Shapes.turned(PackedVector2Array(outline.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))), sides)


## Makes one mesh of these parts, each [mesh, colour, how much it shines, where, how much the wind moves it].
static func _merged(parts: Array) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var winds := PackedVector2Array()
	var indices := PackedInt32Array()
	for part: Array in parts:
		var place: Transform3D = part[3] if part.size() > 3 else Transform3D.IDENTITY
		var all := (part[0] as ArrayMesh).surface_get_arrays(0)
		var first := points.size()
		for i in all[Mesh.ARRAY_VERTEX].size():
			points.append(place * (all[Mesh.ARRAY_VERTEX][i] as Vector3))
			normals.append((place.basis * (all[Mesh.ARRAY_NORMAL][i] as Vector3)).normalized())
			colors.append(Color(part[1], 1.0 - (part[2] if part.size() > 2 else 0.0)))
			winds.append(Vector2(part[4] if part.size() > 4 else 0.0, 0))
		var order: Variant = all[Mesh.ARRAY_INDEX]
		for i: int in order if order else range(points.size() - first):
			indices.append(first + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = winds
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
