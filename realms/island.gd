class_name Island
extends RefCounted
## The land around the cloth: a floating island with a world at each corner. This says where it ends and how
## high it is, and makes its shape. Heights count from the cloth. In front of the players it is low and narrow.

## The worlds, by their corner, in the order of turns from our own right hand on.
enum {SKY, WATER, CRYSTAL, FIRE}
## Where the middle of each world is, on both axes.
const AT := 1.24
## How far the land reaches in front of a player.
const NEAR := 1.088
const COLUMNS := 640
const ROWS := 26
const BELOW := 14

static var _rough: FastNoiseLite
static var _fine: FastNoiseLite


static func corner(world: int) -> Vector2:
	return [Vector2(AT, AT), Vector2(-AT, AT), Vector2(-AT, -AT), Vector2(AT, -AT)][world]


## How much a point belongs to each world. Together that is 1.
static func shares(at: Vector2) -> Array[float]:
	var out: Array[float] = []
	var angle := at.angle()
	for world in 4:
		var off := absf(angle_difference(angle, corner(world).angle()))
		out.append(smoothstep(deg_to_rad(58), deg_to_rad(32), off))
	var all: float = out[0] + out[1] + out[2] + out[3]
	for world in 4:
		out[world] /= all
	return out


## From 0 in front of a player to 1 in the corners.
static func wild(at: Vector2) -> float:
	var off := absf(angle_difference(at.angle(), roundf(at.angle() / (PI / 2)) * PI / 2))
	return smoothstep(deg_to_rad(20), deg_to_rad(33), off)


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
static func reach(angle: float) -> float:
	_noise()
	var way := Vector2.from_angle(angle)
	var off := absf(angle_difference(angle, roundf(angle / (PI / 2)) * PI / 2))
	var bulge := pow(smoothstep(deg_to_rad(20), deg_to_rad(45), off), 0.75)
	return NEAR / cos(off) + bulge * (0.6 + 0.07 * _fine.get_noise_2dv(way * 3.1)) + 0.02 * wild(way) * _fine.get_noise_2dv(way * 9.0)


## How high the land is at this point beside the cloth.
static func height(at: Vector2) -> float:
	_noise()
	var beside := maxf(absf(at.x), absf(at.y)) - Look.HALF
	var out := clampf((at.length() - at.length() / (1 + beside)) / maxf(reach(at.angle()) - at.length() / (1 + beside), 0.01), 0, 1)
	var free := wild(at)
	var rough := _rough.get_noise_2dv(at) * 0.5 + 0.5
	var fine := _fine.get_noise_2dv(at * 4.0)
	var up := 0.012 * smoothstep(0.0, 0.03, beside) + 0.0035 * fine
	if free > 0:
		var by := shares(at)
		var from: Array[float] = []
		for world in 4:
			from.append(at.distance_to(corner(world)))
		# Rocks that rise away from the cloth, and the bed of the crystals
		var crystal := 0.012 + 0.10 * rough * rough * smoothstep(0.02, 0.2, beside) * smoothstep(0.2, 0.3, from[CRYSTAL])
		# Below the clouds
		var sky := 0.0 + 0.03 * rough * smoothstep(0.02, 0.15, beside)
		# A cone with a crater, and rocks around it
		var cone := 0.31 * pow(clampf(1 - from[FIRE] / 0.42, 0, 1), 1.35) * (0.88 + 0.24 * rough)
		cone = minf(cone, 0.2 + 0.5 * maxf(from[FIRE] - 0.06, 0)) if from[FIRE] < 0.13 else cone
		var fire := cone + 0.035 * rough * smoothstep(0.02, 0.12, beside)
		# A basin for the pond, with a rim that is open where the water falls off the island
		var water := 0.022 * smoothstep(0.23, 0.29, from[WATER]) * (0.4 + rough) - 0.02 * smoothstep(0.27, 0.2, from[WATER])
		up += free * (by[CRYSTAL] * crystal + by[SKY] * sky + by[FIRE] * fire + by[WATER] * water)
	return up * smoothstep(1.0, 0.9, out) - 0.03 * smoothstep(0.93, 1.0, out)


## The point on the land over this point of the table.
static func ground(at: Vector2) -> Vector3:
	return Vector3(at.x, height(at), at.y)


static func mesh() -> ArrayMesh:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var size := ROWS + BELOW + 1
	for i in COLUMNS:
		var angle := TAU * i / COLUMNS
		var way := Vector2.from_angle(angle)
		var inside := Look.HALF / maxf(absf(way.x), absf(way.y)) + 0.004
		var outside := reach(angle)
		var by := shares(way)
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
	by /= by.x + by.y + by.z + by.w + 0.0001;
	float flat_ = smoothstep(0.55, 0.85, up.y);
	float mixed = fine * 0.6 + grain * 0.4;
	float t = TIME;

	vec3 basalt = mix(vec3(0.012, 0.009, 0.011), vec3(0.085, 0.068, 0.066), mixed) * mix(0.55, 1.0, smoothstep(0.0, 0.3, small));
	float hot = clamp(0.33 + at.y * 4.5 + (big - 0.5) * 1.5 + awake.x * 0.7, 0.0, 1.35) * smoothstep(-0.34, 0.02, at.y);
	float river = smoothstep(0.02 + 0.115 * hot, 0.0, crack) * smoothstep(0.05, 0.45, hot);
	float crust = seen(noise, at * 7.0 + vec3(0.0, t * 0.09, 0.0), share);
	vec3 lava = mix(vec3(0.9, 0.05, 0.004), vec3(1.0, 0.5, 0.07), smoothstep(0.35, 0.8, crust * 0.6 + river * 0.5)) * river * mix(0.7, 1.4, crust) * 2.8;

	vec3 moss = mix(vec3(0.028, 0.055, 0.012), vec3(0.17, 0.25, 0.045), mixed);
	vec3 stone = mix(vec3(0.05, 0.043, 0.038), vec3(0.24, 0.205, 0.165), mixed) * mix(0.5, 1.0, smoothstep(0.0, 0.3, small));
	vec3 sand = mix(vec3(0.32, 0.23, 0.13), vec3(0.58, 0.46, 0.3), grain);
	vec3 shore = mix(stone, mix(moss, sand, smoothstep(0.009, -0.004, at.y)), flat_);

	vec3 geode = mix(vec3(0.02, 0.017, 0.045), vec3(0.15, 0.12, 0.24), mixed) * mix(0.5, 1.0, smoothstep(0.0, 0.3, small));
	float vein = smoothstep(0.075, 0.0, crack) * smoothstep(0.35, 0.7, big);
	vec3 shine = mix(vec3(0.12, 0.75, 0.95), vec3(0.75, 0.25, 0.95), smoothstep(0.35, 0.65, fine)) * vein * (0.9 + 0.5 * sin(t * 1.1 + at.x * 9.0) + awake.z * 2.5);

	vec3 night = mix(vec3(0.02, 0.026, 0.08), vec3(0.14, 0.15, 0.33), mixed);
	float star = smoothstep(0.90, 0.97, seen(noise, at * 41.0, share)) * smoothstep(0.55, 0.8, big);

	ALBEDO = basalt * by.x + shore * by.y + geode * by.z + night * by.w;
	EMISSION = lava * by.x + shine * by.z + (vec3(0.4, 0.5, 0.9) * star + night * 0.15) * by.w;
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
