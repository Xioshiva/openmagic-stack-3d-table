class_name Cloth
extends RefCounted
## What lies on the table: velvet with a pattern woven into it and a border of gold thread. The
## places of the players are made of the same velvet, see Places.

## Every shader that draws on velvet starts with this.
const PATTERN := "
uniform sampler2D fibres : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

float inked(float far, float soft) {
	return smoothstep(soft, -soft, far);
}
// A leaf that grows from the origin along +Y
float leaf(vec2 p, float reach, float wide) {
	float along = clamp(p.y / reach, 0.0, 1.0);
	return max(abs(p.x) - wide * sin(3.1416 * pow(along, 0.75)), max(-p.y, p.y - reach));
}
float star(vec2 p, float points, float inner, float outer) {
	float turn = abs(fract(atan(p.x, p.y) / 6.2831853 * points) - 0.5) * 2.0;
	return (length(p) - mix(inner, outer, turn * turn * turn)) * 0.6;
}
// Woven into the velvet: suns and moons in a net of curved lines. One of them is about 9 cm wide.
float woven(vec2 place, float soft) {
	const vec2 REPEAT = vec2(0.112, 0.168);
	vec2 p = place / REPEAT;
	vec2 a = fract(p + 0.5) - 0.5;
	float wide = 0.25 + 0.25 * cos(6.2831853 * a.y);
	float net = (abs(a.x) - wide) / sqrt(1.0 + pow(1.0472 * sin(6.2831853 * a.y), 2.0)) * REPEAT.x;
	bool sun = net < 0.0;
	vec2 c = (sun ? a : fract(p) - 0.5) * REPEAT;
	net = abs(net);
	float far = min(net - 0.0022, abs(net - 0.0062) - 0.0006);
	if (sun) {
		far = min(far, max(star(c, 8.0, 0.012, 0.031), 0.0085 - length(c)));
		far = min(far, length(c) - 0.0055);
	} else {
		far = min(far, max(length(c) - 0.0175, 0.0145 - length(c - vec2(0.0075, -0.003))));
		far = min(far, star(c - vec2(0.0085, -0.003), 4.0, 0.0016, 0.0075));
	}
	// A leaf where the net is narrow
	vec2 q = vec2(abs(c.x), abs(c.y));
	far = min(far, leaf(vec2(q.x, q.y - 0.036), 0.024, 0.0045));
	return mix(inked(far, soft), 0.32, smoothstep(0.002, 0.006, soft));
}
vec3 fibre_normal(vec2 place) {
	return texture(fibres, place * 7.0).rgb;
}
"

const CODE := "
shader_type spatial;
" + PATTERN + "
uniform vec3 paint : source_color;
uniform vec3 thread : source_color;
uniform float bends[6];
uniform vec2 marks[6];
varying vec2 place;
// How many bends of the vine it is to where the part of this player begins
varying float along;
void vertex() {
	place = VERTEX.xz;
	along = UV2.y * bends[int(UV2.x + 0.5)];
}

// A vine along the edge, `at` in bends and `off` from its own middle, with flowers in its bends.
float vine(float at, float off) {
	const float BEND = 0.0502;
	const float WAVE = 0.0085;
	float up = mod(floor(at), 2.0) < 0.5 ? 1.0 : -1.0;
	float u = (fract(at) - 0.5) * BEND;
	off *= up;
	float far = abs(off - WAVE * cos(3.1416 * u / BEND)) / sqrt(1.0 + pow(WAVE * 3.1416 / BEND * sin(3.1416 * u / BEND), 2.0)) - 0.0011;
	vec2 q = vec2(abs(u), WAVE - off);
	far = min(far, leaf(q - vec2(0.0, 0.0015), 0.0205, 0.0034));
	vec2 side = mat2(vec2(0.68, 0.733), vec2(-0.733, 0.68)) * (q - vec2(0.0005, 0.003));
	far = min(far, leaf(side, 0.0155, 0.0027));
	// Berries on the outer side
	far = min(far, length(q - vec2(0.0065, -0.0052)) - 0.0019);
	return min(far, length(q - vec2(0.0, -0.0068)) - 0.0024);
}

// How far this point is from the gold thread.
float sewn(vec2 at, float bend, float edge) {
	const float BAND = 0.047;
	// A star between two players
	vec2 star_at = at - marks[0];
	for (int i = 1; i < 6; i++) {
		if (length(at - marks[i]) < length(star_at)) star_at = at - marks[i];
	}
	float far = length(star_at);
	far = far < 0.034 ? min(min(star(star_at, 8.0, 0.009, 0.026), abs(far - 0.0285) - 0.0009), abs(far - 0.0065)) : vine(bend, BAND - edge);
	far = min(far, abs(edge - 0.0755) - 0.0014);
	far = min(far, abs(edge - 0.0805) - 0.0005);
	far = min(far, abs(edge - 0.0195) - 0.0008);
	return far;
}

void fragment() {
	float soft = max(length(fwidth(place)) * 0.6, 0.00005);
	float edge = -UV.y;
	float from = length(place);
	float inside = smoothstep(0.079, 0.084, edge);
	float pattern = woven(place, soft) * inside;
	// Darker outside the thread, and lighter towards the middle
	vec3 color = paint * mix(0.62, 1.0, inside) * mix(1.12, 0.82, smoothstep(0.2, 1.25, from));
	color *= mix(0.9, 1.34, pattern);
	float gold = 0.0;
	float shade = 0.0;
	if (edge < 0.084) {
		gold = inked(sewn(place, along, edge), soft);
		// Thread lies on the cloth, so it throws a small shadow.
		shade = inked(sewn(place + vec2(0.0008, -0.0012), along + 0.02, edge - 0.0012), 0.0016 + soft);
	}
	color *= 1.0 - 0.6 * shade;
	// A twisted cord where the cloth ends
	float cord = inked(abs(edge - 0.0085) - 0.0048, soft);
	float twist = sin((UV.x + (edge - 0.0085) * 1.1) * 900.0);
	float round = 1.0 - pow(abs(edge - 0.0085) / 0.0048, 2.0) * 0.55;
	float fine = smoothstep(0.0035, 0.001, soft);
	float stitches = mix(0.8, 0.72 + 0.28 * sin((place.x + place.y) * 2600.0), smoothstep(0.0011, 0.0004, soft));
	vec3 metal = thread * mix(stitches, round * mix(0.8, 0.62 + 0.38 * twist, fine), cord);
	gold = max(gold, cord);
	ALBEDO = mix(color, metal, gold) * mix(0.42, 1.0, smoothstep(-0.004, 0.05, edge));
	NORMAL_MAP = fibre_normal(place);
	NORMAL_MAP_DEPTH = mix(0.55, 0.3, gold);
	METALLIC = 0.55 * gold;
	ROUGHNESS = mix(mix(1.0, 0.72, pattern), 0.42, gold);
	SPECULAR = mix(mix(0.08, 0.24, pattern), 0.5, gold);
	RIM = 0.22 * (1.0 - gold);
	RIM_TINT = 0.9;
}"

## Shows a picture, with a soft shadow along the rim.
const PICTURE_CODE := "
shader_type spatial;
" + PATTERN + "
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float reach;
varying vec2 place;
void vertex() {
	place = VERTEX.xz;
}
// Close up, lines stay round instead of showing the squares of the picture.
vec3 smooth_picture(vec2 uv) {
	vec2 size = vec2(textureSize(picture, 0));
	vec2 near = fwidth(uv) * size;
	if (max(near.x, near.y) > 0.9) return texture(picture, uv).rgb;
	vec2 at = uv * size - 0.5;
	vec2 f = fract(at);
	at = floor(at);
	vec2 a = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 b = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
	vec2 d = f * f * f / 6.0;
	vec2 c = 1.0 - a - b - d;
	vec2 low = (at - 0.5 + b / (a + b)) / size;
	vec2 high = (at + 1.5 + d / (c + d)) / size;
	vec2 share = a + b;
	return mix(
		mix(textureLod(picture, high, 0.0).rgb, textureLod(picture, vec2(low.x, high.y), 0.0).rgb, share.x),
		mix(textureLod(picture, vec2(high.x, low.y), 0.0).rgb, textureLod(picture, low, 0.0).rgb, share.x), share.y);
}
void fragment() {
	float edge = -UV.y;
	NORMAL_MAP = fibre_normal(place);
	NORMAL_MAP_DEPTH = 0.55;
	ALBEDO = smooth_picture(place / reach * 0.5 + 0.5) * mix(0.5, 1.0, smoothstep(-0.005, 0.075, edge));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	RIM = 0.18;
	RIM_TINT = 0.9;
}"

static var _fibres: NoiseTexture2D


## Velvet in this colour, sewn with this thread.
static func velvet(color: Color, thread: Color) -> ShaderMaterial:
	return Look._shader(CODE, {"paint": color, "thread": thread, "fibres": fibres()})


static func printed(picture: Texture2D) -> ShaderMaterial:
	return Look._shader(PICTURE_CODE, {"picture": picture, "fibres": fibres()})


## Cuts the cloth for this table, and adds it to `parent`. What is sewn on it follows its edge.
static func cut(shape: TableShape, paint: Material, parent: Node3D, at: Vector3) -> void:
	# The border is as wide as what is sewn on it. Inside of that, nothing changes with the edge.
	const BORDER := 0.1
	Look._shape(parent, shape.band([Vector2(-BORDER, 0), Vector2(-0.047, 0), Vector2(0, 0)]), paint, at)
	Look._shape(parent, shape.sheet(-BORDER), paint, at)
	if paint is ShaderMaterial:
		var line := shape.ring(-0.047)
		var starts := shape.starts()
		var marks := PackedVector2Array()
		var bends := PackedFloat32Array()
		for i in 6:
			var from := starts[i % (starts.size() - 1)]
			var long := 0.0
			for k in range(from, starts[i % (starts.size() - 1) + 1]):
				long += line[k].distance_to(line[k + 1])
			marks.append(line[from])
			# An uneven number, so that the vine is the same at both ends of each part.
			bends.append(roundf(long / 0.0502 / 2) * 2 + 1)
		paint.set_shader_parameter("marks", marks)
		paint.set_shader_parameter("bends", bends)
		paint.set_shader_parameter("reach", Array(shape.ring(0)).reduce(func(most: float, p: Vector2) -> float: return maxf(most, maxf(absf(p.x), absf(p.y))), 0.0))


static func fibres() -> Texture2D:
	if not _fibres:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		noise.frequency = 0.11
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 14
		noise.fractal_octaves = 3
		_fibres = NoiseTexture2D.new()
		_fibres.width = 512
		_fibres.height = 512
		_fibres.seamless = true
		_fibres.as_normal_map = true
		_fibres.bump_strength = 2.5
		_fibres.generate_mipmaps = true
		_fibres.noise = noise
	return _fibres
