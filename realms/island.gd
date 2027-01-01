class_name Island
extends RefCounted
## The land around the cloth: a floating island with a world in each bay between the players. This says where it ends
## and how high it is, and makes its shape. Heights count from the cloth. In front of the players it is low and narrow.

## The worlds. Where they are depends on the number of players, see TableShape. The last one is only there if five play.
enum {SKY, WATER, CRYSTAL, FIRE, GROVE}
## How far the land reaches beyond the cloth in front of a player, and beyond the middle of a world.
const NEAR := 0.088
const WIDE := 0.385
const COLUMNS := TableShape.COLUMNS
const ROWS := 26
const BELOW := 14

var shape: TableShape
# For each direction: the cloth's edge without its notches, where the land ends, how free it is, and the shares.
var _rim := PackedFloat32Array()
var _reach := PackedFloat32Array()
var _free := PackedFloat32Array()
var _shares: Array[PackedFloat32Array] = []
static var _rough: FastNoiseLite
static var _fine: FastNoiseLite


func _init(around: TableShape) -> void:
	shape = around
	_noise()
	# The land is wide enough for the rim, which is as wide beside a point of the cloth as before it.
	const BESIDE := 9
	const SOFT := 5
	var high := PackedFloat32Array()
	for i in COLUMNS:
		var most := 0.0
		for k in range(-BESIDE, BESIDE + 1, 3):
			most = maxf(most, shape.edge(TAU * (i + k) / COLUMNS))
		high.append(most)
	for i in COLUMNS:
		var all := 0.0
		for k in range(-SOFT, SOFT + 1):
			all += high[posmod(i + k, COLUMNS)]
		_rim.append(maxf(all / (2 * SOFT + 1), shape.edge(TAU * i / COLUMNS)))
	for world in shape.worlds.size():
		_shares.append(PackedFloat32Array())
	for i in COLUMNS:
		var angle := TAU * i / COLUMNS
		var way := Vector2.from_angle(angle)
		_free.append(_wild(way * _rim[i]))
		_share(angle)
		var wide := 0.0
		for at in shape.worlds:
			if way.dot(at) > 0:
				var hill := pow(smoothstep(0.76, 0.0, absf(way.cross(at))), 0.75) * (at.length() + WIDE - _rim[i] - NEAR)
				wide += pow(maxf(hill, 0), 4)
		wide = maxf(pow(wide, 0.25), 0.1) * _free[i]
		_reach.append(_rim[i] + NEAR + wide + minf(wide, 0.6) * 0.12 * _fine.get_noise_2dv(way * 3.1) + 0.02 * _free[i] * _fine.get_noise_2dv(way * 9.0))


## The middle of a world.
func corner(world: int) -> Vector2:
	return shape.worlds[world]


## How much a point belongs to each world. Together that is 1.
func shares(at: Vector2) -> Array[float]:
	var out: Array[float] = []
	for row in _shares:
		out.append(TableShape.look_up(row, at.angle()))
	return out


## Half way between two worlds, one turns into the other.
func _share(angle: float) -> void:
	for row in _shares:
		row.append(0.0)
	for i in shape.order.size():
		var one := shape.order[i]
		var next := shape.order[(i + 1) % shape.order.size()]
		var from := shape.worlds[one].angle()
		var wide := fposmod(shape.worlds[next].angle() - from, TAU)
		var at := fposmod(angle - from, TAU)
		if at < wide:
			var soft := minf(deg_to_rad(14) / wide, 0.35)
			var share := smoothstep(0.5 - soft, 0.5 + soft, at / wide)
			_shares[one][-1] += 1 - share
			_shares[next][-1] += share
			return


## From 0 in front of a player to 1 where nobody sits.
func wild(at: Vector2) -> float:
	return TableShape.look_up(_free, at.angle())


func _wild(at: Vector2) -> float:
	var out := 1.0
	for seat in shape.seats:
		var own := seat.affine_inverse() * Vector3(at.x, 0, at.y)
		if own.z > 0.3:
			out = minf(out, smoothstep(0.36, 0.65, absf(own.x)))
	return out


static func _noise() -> void:
	if _rough:
		return
	_rough = FastNoiseLite.new()
	_rough.seed = 11
	_rough.frequency = 3.2
	_rough.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_rough.fractal_octaves = 4
	_fine = FastNoiseLite.new()
	_fine.seed = 5
	_fine.frequency = 2.4
	_fine.fractal_octaves = 4


## How far from the middle the land ends in this direction.
func reach(angle: float) -> float:
	return TableShape.look_up(_reach, angle)


## The same for the cloth, but without the notches between two players.
func rim(angle: float) -> float:
	return TableShape.look_up(_rim, angle)


## How high the land is at this point beside the cloth.
func height(at: Vector2) -> float:
	var beside := shape.beside(at)
	var angle := at.angle()
	var inside := shape.edge(angle)
	var out := clampf((at.length() - inside) / maxf(reach(angle) - inside, 0.01), 0, 1)
	var free := wild(at)
	var rough := _rough.get_noise_2dv(at) * 0.5 + 0.5
	var fine := _fine.get_noise_2dv(at * 4.0)
	# Below the cloth, and then a little higher
	var up := lerpf(-0.012, 0.012, smoothstep(0.0, 0.04, beside)) + 0.0035 * fine
	if free > 0:
		var near := smoothstep(0.02, 0.12, beside)
		for world in shape.worlds.size():
			var share := free * TableShape.look_up(_shares[world], angle)
			if share > 0:
				up += share * _world_height(world, at.distance_to(shape.worlds[world]), rough, near)
	return up * smoothstep(1.0, 0.9, out) - 0.03 * smoothstep(0.93, 1.0, out)


## How much higher the land is this far from the middle of a world. `near` goes from 0 at the cloth to 1.
static func _world_height(world: int, from: float, rough: float, near: float) -> float:
	match world:
		CRYSTAL:
			# Rocks that rise away from the cloth, and the bed of the crystals
			return 0.012 + 0.10 * rough * rough * near * smoothstep(0.2, 0.3, from)
		SKY:
			# Below the clouds
			return 0.03 * rough * near
		FIRE:
			# A cone with a crater, and rocks around it
			var cone := 0.31 * pow(clampf(1 - from / 0.42, 0, 1), 1.35) * (0.88 + 0.24 * rough) * near
			if from < 0.13:
				cone = minf(cone, 0.2 + 0.5 * maxf(from - 0.06, 0))
			return cone + 0.035 * rough * near
		GROVE:
			# A hill between its roots
			return 0.055 * pow(clampf(1 - from / 0.4, 0, 1), 0.8) * near + 0.03 * rough * near
	# A basin for the pond, with a rim that is open where the water falls off the island
	return 0.022 * smoothstep(0.23, 0.29, from) * (0.4 + rough) - 0.02 * smoothstep(0.27, 0.2, from)


## The point on the land over this point of the table.
func ground(at: Vector2) -> Vector3:
	return Vector3(at.x, height(at), at.y)


func mesh() -> ArrayMesh:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var size := ROWS + BELOW + 1
	for i in COLUMNS:
		var angle := TAU * i / COLUMNS
		var way := Vector2.from_angle(angle)
		var inside := shape.edge(angle) + 0.004
		var outside := reach(angle)
		var by := shares(way)
		# What is left belongs to the grove.
		var color := Color(by[FIRE], by[WATER], by[CRYSTAL], by[SKY])
		var free := wild(way)
		for k in ROWS + 1:
			var far := lerpf(inside, outside, float(k) / ROWS)
			points.append(ground(way * far))
			colors.append(color)
		# The rock below hangs in points, thickest under the corners.
		var edge := points[-1].y
		for k in range(1, BELOW + 1):
			var t := float(k) / BELOW
			var far := lerpf(outside, 0.12, pow(t, 1.5)) + 0.02 * free * sin(t * PI)
			var spikes := _rough.get_noise_2dv(way * far * 1.3 + Vector2(7, 3)) * 0.5 + 0.5
			var deep := 0.105 * smoothstep(0, 0.12, t) + 0.17 * pow(t, 0.8) + 0.16 * spikes * spikes * sin(t * PI) * (0.5 + 0.5 * free)
			points.append(Vector3(way.x * far, minf(edge, 0) - deep, way.y * far))
			colors.append(color)
	var indices := PackedInt32Array()
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in COLUMNS:
		var next := (i + 1) % COLUMNS
		for k in size - 1:
			var a := i * size + k
			var b := next * size + k
			for three: Array in [[a, a + 1, b], [b, a + 1, b + 1]]:
				var normal := (points[three[1]] - points[three[0]]).cross(points[three[2]] - points[three[0]])
				# Out of the ground: up on top, down below. Columns go around as angles grow, from +X to +Z.
				for c: int in three:
					normals[c] -= normal
				indices.append_array(three)
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Rock, sand, moss, lava and crystal veins, each where its world is.
const CODE := "
shader_type spatial;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D cracks : filter_linear_mipmap, repeat_enable;
// How awake each world is
uniform vec4 awake = vec4(0.0);
varying vec3 at;
varying vec3 up;
void vertex() {
	at = VERTEX;
	up = NORMAL;
}
float seen(sampler2D what, vec3 p, vec3 share) {
	return texture(what, p.zy).r * share.x + texture(what, p.xz).r * share.y + texture(what, p.xy).r * share.z;
}
float bumps(vec2 p) {
	return smoothstep(0.0, 0.3, texture(cracks, p * 6.1).r) * 0.5 + texture(noise, p * 17.0).r * 0.35;
}
void fragment() {
	vec3 share = pow(abs(normalize(up)), vec3(4.0));
	share /= share.x + share.y + share.z;
	float big = seen(noise, at * 1.1, share);
	float fine = seen(noise, at * 5.3, share);
	float grain = seen(noise, at * 17.0, share);
	float crack = seen(cracks, at * 2.3, share);
	float small = seen(cracks, at * 6.1, share);
	// Borders between the worlds are ragged.
	vec4 by = pow(max(COLOR + (big - 0.5) * 0.7 * step(0.02, COLOR), 0.0), vec4(3.0));
	float rest = 1.0 - COLOR.x - COLOR.y - COLOR.z - COLOR.w;
	float grove = pow(max(rest + (big - 0.5) * 0.7 * step(0.02, rest), 0.0), 3.0);
	float all = by.x + by.y + by.z + by.w + grove + 0.0001;
	by /= all;
	grove /= all;
	float flat_ = smoothstep(0.55, 0.85, up.y);
	// The rock that hangs below. No lamp reaches it, so it glows from within.
	float below = smoothstep(0.0, -0.06, at.y);
	float mixed = fine * 0.6 + grain * 0.4;
	float t = TIME;

	vec3 basalt = mix(vec3(0.012, 0.009, 0.011), vec3(0.085, 0.068, 0.066), mixed) * mix(0.55, 1.0, smoothstep(0.0, 0.3, small));
	float hot = clamp(0.33 + at.y * 4.5 + (big - 0.5) * 1.5 + awake.x * 0.7, 0.0, 1.35) * smoothstep(-0.34, 0.02, at.y);
	hot = max(hot, below * (0.34 + 0.5 * smoothstep(0.35, 0.7, big)) * (0.85 + 0.15 * sin(t * 0.8 + at.y * 14.0)));
	float river = smoothstep(0.02 + 0.115 * hot, 0.0, crack) * smoothstep(0.05, 0.45, hot);
	float crust = seen(noise, at * 7.0 + vec3(0.0, t * 0.09, 0.0), share);
	vec3 lava = mix(vec3(0.9, 0.05, 0.004), vec3(1.0, 0.5, 0.07), smoothstep(0.35, 0.8, crust * 0.6 + river * 0.5)) * river * mix(0.7, 1.4, crust) * 2.8;

	vec3 moss = mix(vec3(0.028, 0.055, 0.012), vec3(0.17, 0.25, 0.045), mixed);
	vec3 stone = mix(vec3(0.05, 0.043, 0.038), vec3(0.24, 0.205, 0.165), mixed) * mix(0.5, 1.0, smoothstep(0.0, 0.3, small));
	vec3 sand = mix(vec3(0.32, 0.23, 0.13), vec3(0.58, 0.46, 0.3), grain);
	vec3 shore = mix(stone, mix(moss, sand, smoothstep(0.009, -0.004, at.y)), flat_);

	vec3 geode = mix(vec3(0.02, 0.017, 0.045), vec3(0.15, 0.12, 0.24), mixed) * mix(0.5, 1.0, smoothstep(0.0, 0.3, small));
	float vein = smoothstep(0.075 + 0.05 * below, 0.0, crack) * smoothstep(0.35 - 0.2 * below, 0.7 - 0.2 * below, big);
	vec3 shine = mix(vec3(0.12, 0.75, 0.95), vec3(0.75, 0.25, 0.95), smoothstep(0.35, 0.65, fine)) * vein * (0.9 + 0.5 * sin(t * 1.1 + at.x * 9.0) + awake.z * 2.5);

	vec3 night = mix(vec3(0.02, 0.026, 0.08), vec3(0.14, 0.15, 0.33), mixed) * mix(1.0, 0.25 + 0.4 * smoothstep(0.0, 0.3, small), below);
	float star = smoothstep(0.90 - 0.08 * below, 0.97, seen(noise, at * 41.0, share)) * smoothstep(0.55 - 0.4 * below, 0.8 - 0.4 * below, big);
	vec3 cloud = mix(vec3(0.10, 0.03, 0.20), vec3(0.02, 0.10, 0.22), smoothstep(0.35, 0.65, big)) * smoothstep(0.5, 0.9, fine * 0.6 + big * 0.5) * below * 0.55;

	// Water that runs down the rock
	float runs = smoothstep(0.62, 0.8, seen(noise, vec3(at.x * 9.0, at.y * 1.3 + t * 0.11, at.z * 9.0), share)) * below * (1.0 - share.y);

	// Dark earth and roots, moss on top, and threads of light in it that answer each other.
	vec3 earth = mix(vec3(0.030, 0.020, 0.012), vec3(0.14, 0.095, 0.055), mixed) * mix(0.5, 1.0, smoothstep(0.0, 0.3, small));
	vec3 deep_moss = mix(vec3(0.012, 0.040, 0.010), vec3(0.09, 0.19, 0.035), mixed) * mix(0.6, 1.0, smoothstep(0.0, 0.3, crack));
	vec3 wood = mix(earth, deep_moss, smoothstep(0.35, 0.75, up.y + (big - 0.5) * 0.5));
	float root = smoothstep(0.05, 0.0, crack) * smoothstep(0.42 - 0.2 * below, 0.6 - 0.2 * below, big) * (0.5 + 0.5 * sin(t * 0.9 - length(at.xz) * 14.0));

	ALBEDO = basalt * by.x + shore * by.y + geode * by.z + night * by.w + wood * grove;
	EMISSION = lava * by.x + shine * by.z + (vec3(0.4, 0.5, 0.9) * star + night * 0.15 + cloud) * by.w + vec3(0.25, 0.9, 0.22) * root * (0.5 + 0.6 * below) * grove + vec3(0.06, 0.45, 0.5) * runs * by.y;
	EMISSION += ALBEDO * vec3(0.62, 0.5, 0.85) * max(below * 0.8, (1.0 - flat_) * 0.3);
	// Damp rock shines, moss does not.
	ROUGHNESS = mix(0.95, 0.5, by.x * 0.7 + by.z * 0.8 + by.w * 0.4 + by.y * smoothstep(0.006, -0.006, at.y) * 0.9);
	SPECULAR = 0.4;
	// Bumps, seen from the side that the ground looks to most
	vec2 flat_at = share.y > 0.45 ? at.xz : share.x > share.z ? at.zy : at.xy;
	const float STEP = 0.0016;
	float here = bumps(flat_at);
	vec2 lean = vec2(bumps(flat_at + vec2(STEP, 0.0)) - here, bumps(flat_at + vec2(0.0, STEP)) - here) * 1.5 * smoothstep(0.004, 0.001, length(fwidth(flat_at)));
	vec3 tilt = share.y > 0.45 ? vec3(lean.x, 0.0, lean.y) : share.x > share.z ? vec3(0.0, lean.y, lean.x) : vec3(lean, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(up) - tilt, 0.0)).xyz);
	AO = mix(0.6, 1.0, smoothstep(0.0, 0.3, small));
}"


static func paint() -> ShaderMaterial:
	return Look._shader(CODE, {"noise": Realm.smoke(), "cracks": cracks()})


static var _cracks: NoiseTexture2D

## Dark lines where cells meet.
static func cracks() -> NoiseTexture2D:
	if not _cracks:
		_cracks = NoiseTexture2D.new()
		_cracks.width = 512
		_cracks.height = 512
		_cracks.seamless = true
		_cracks.generate_mipmaps = true
		_cracks.normalize = true
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		noise.frequency = 0.02
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 18
		noise.domain_warp_frequency = 0.02
		_cracks.noise = noise
	return _cracks
