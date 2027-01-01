class_name KeywordMoments
extends Node3D
## What happens when a keyword matters: wings open and feathers fly, poison runs over a card, life streams to whoever
## gains it, the ground tears open below a creature that tramples on, a blade flashes before the others strike, an eye
## opens, a shield of honeycombs stands over a card, and more. TableStory says when, from the engine's events.
## Each of these is one mesh that the graphics card moves; a script only counts its time.

## How many there may be at once. More would be too much to look at.
const MOST := 8
## How long the poison needs to cover a card, and life to arrive.
const POISONED := 0.5
const ARRIVES := 0.75
## How long the ground needs to tear as far as a player.
const TEARS := 0.3
## How long a cut, a web or a bolt needs.
const CUTS := 0.16
const REACHES := 0.18
## How far a creature with haste leaps.
const LEAP := 0.06

const NOISE := "
float chance(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(chance(i), chance(i + vec2(1.0, 0.0)), f.x), mix(chance(i + vec2(0.0, 1.0)), chance(i + vec2(1.0, 1.0)), f.x), f.y);
}
"

## Runs over the card from where it was hit, in veins.
const POISON := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
instance uniform float t = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
" + NOISE + "
float smoke(vec2 p) { return cloud(p) * 0.6 + cloud(p * 2.1 + 3.7) * 0.28 + cloud(p * 4.3 + 9.2) * 0.12; }
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, 1.4);
	float n = smoke(p * 6.0 + seed);
	float edge = t * 1.45 - length(p - vec2(0.12, -0.16)) - n * 0.55;
	float covered = smoothstep(0.0, 0.03, edge);
	float rim = exp(-pow((edge - 0.01) / 0.035, 2.0)) * (1.0 - 0.7 * smoothstep(0.8, 1.0, t));
	float vein = pow(1.0 - abs(2.0 * smoke(p * 8.5 - seed) - 1.0), 9.0);
	float pulse = 0.7 + 0.3 * sin(TIME * 9.0 - length(p) * 14.0);
	vec3 color = mix(vec3(0.03, 0.055, 0.025), vec3(0.34, 0.95, 0.10) * 1.5 * pulse, vein);
	color = mix(color, vec3(0.75, 1.6, 0.30), clamp(rim, 0.0, 1.0));
	vec2 beyond = abs(p) - vec2(0.5, 0.7) + 0.05;
	float inside = smoothstep(0.012, -0.012, length(max(beyond, 0.0)) - 0.05);
	ALBEDO = color;
	ALPHA = clamp(covered * mix(0.66, 0.96, vein) + rim, 0.0, 1.0) * inside * fade;
}"

## Drops that leave one place after the other and come together at another one. They are red at first, and gold when
## they arrive.
const LIFE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled, blend_add, skip_vertex_transform;
instance uniform vec3 from;
instance uniform vec3 over;
instance uniform vec3 to;
instance uniform float t = 0.0;
instance uniform float many = 1.0;
varying float s;
float chance(float n) { return fract(sin(n * 91.17) * 43758.5453); }
vec3 way(float x, float n) {
	vec3 a = mix(from, over, x);
	vec3 b = mix(over, to, x);
	float turn = n * 2.39996 + x * 7.0;
	float wide = 0.045 * sin(min(x, 1.0) * 3.14159) * (0.3 + 0.7 * chance(n + 4.0));
	return mix(a, b, x) + vec3(cos(turn), 0.5 * sin(turn * 1.3), sin(turn)) * wide;
}
void vertex() {
	float n = UV2.x;
	// Each needs over half of the time, and the last ones leave when the first ones arrive.
	s = clamp((t - 0.42 * n / 32.0) / 0.58, 0.0, 1.0);
	float x = s * s * (2.4 - 1.4 * s);
	vec3 here = (VIEW_MATRIX * vec4(way(x, n), 1.0)).xyz;
	vec3 there = (VIEW_MATRIX * vec4(way(x + 0.03, n), 1.0)).xyz;
	vec2 along = normalize(there.xy - here.xy + vec2(0.00001, 0.0));
	vec2 across = vec2(-along.y, along.x);
	float size = (0.015 + 0.011 * chance(n)) * smoothstep(0.0, 0.12, s) * smoothstep(1.0, 0.94, s);
	// It swells before it leaves.
	size *= 1.0 + 0.7 * exp(-pow((s - 0.13) / 0.07, 2.0));
	size *= step(n, many - 0.5);
	float tall = 1.0 + 2.6 * sin(s * 3.14159);
	vec2 corner = UV * 2.0 - 1.0;
	VERTEX = here + vec3((across * corner.x + along * corner.y * tall) * size, 0.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// A drop with its head where it goes
	float wide = mix(0.12, 0.75, smoothstep(-1.0, 0.7, p.y));
	float light = clamp(1.0 - abs(p.x) / wide, 0.0, 1.0) * smoothstep(-1.0, 0.4, p.y) * smoothstep(1.0, 0.72, p.y);
	vec3 color = mix(vec3(1.0, 0.07, 0.12), vec3(1.0, 0.62, 0.22), smoothstep(0.7, 1.0, s));
	// Bright inside and dark at the edge, so that it is seen over white cards as well as over the dark cloth.
	vec3 inside = mix(color * 1.9, vec3(2.2, 1.5, 1.2), pow(light, 3.0) * 0.55);
	ALBEDO = mix(vec3(0.16, 0.0, 0.02), inside, smoothstep(0.16, 0.42, light));
	ALPHA = smoothstep(0.03, 0.22, light);
}"
const DROPS := 32

## A crack that runs over the cloth, with smaller ones beside it, and heat deep inside.
const CRACK := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
instance uniform vec2 size = vec2(1.0, 0.16);
instance uniform float t = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
" + NOISE + "
float bend(float x) { return (cloud(vec2(x * 24.0, seed)) - 0.5) * 0.055 + (cloud(vec2(x * 90.0, seed + 5.0)) - 0.5) * 0.016; }
void fragment() {
	float x = UV.x * size.x;
	float y = (UV.y - 0.5) * size.y;
	float gone = t * size.x - x;
	float off = abs(y - bend(x));
	float wide = 0.014 * smoothstep(0.0, 0.05, x) * smoothstep(0.0, 0.07, gone) * (0.65 + 0.35 * cloud(vec2(x * 60.0, 3.0)));
	float deep = off / max(wide, 0.0001);
	// Side cracks, that leave it to the left and to the right
	for (int i = 0; i < 3; i++) {
		float cell = floor(x / 0.05) - float(i) + 1.0;
		float begin = (cell + 0.2 + 0.6 * chance(vec2(cell, seed))) * 0.05;
		float side = chance(vec2(cell, seed + 2.0)) < 0.5 ? -1.0 : 1.0;
		float along = (y - bend(begin)) * side;
		float reach = (0.022 + 0.035 * chance(vec2(cell, seed + 8.0))) * smoothstep(0.02, 0.12, t * size.x - begin);
		float left = clamp(1.0 - along / max(reach, 0.0001), 0.0, 1.0) * step(0.0, along) * step(0.0, begin);
		float line = abs(x - begin - along * 0.75 - (cloud(vec2(along * 120.0, cell)) - 0.5) * 0.012);
		deep = min(deep, left > 0.02 ? line / (0.0048 * left) : 9.0);
	}
	float heat = exp(-max(gone, 0.0) * 1.6) * (0.75 + 0.25 * sin(TIME * 11.0 + x * 40.0));
	float core = smoothstep(0.75, 0.1, deep);
	float glow = exp(-deep * 0.55) * 0.55 * step(0.0, gone);
	vec3 color = mix(vec3(0.03, 0.012, 0.01), vec3(2.2, 0.85, 0.20), core * (0.35 + 0.65 * heat) * fade);
	float black = smoothstep(1.35, 0.95, deep);
	ALBEDO = mix(vec3(1.5, 0.45, 0.10), color, black);
	ALPHA = max(black, glow * heat) * smoothstep(0.0, 0.35, fade) * step(0.0, gone);
}"

## A blade went through here: a thin moon that is drawn in one stroke.
const CUT := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;
instance uniform float t = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
" + NOISE + "
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	vec2 c = p - vec2(0.0, 0.95);
	float along = atan(c.x, -c.y) / 0.82;
	float head = mix(-1.1, 1.3, t);
	float behind = head - along;
	// Broad where the blade was last, and sharp at both ends.
	float wide = 0.40 * pow(max(1.0 - along * along, 0.0), 0.75) * (0.55 + 0.45 * exp(-max(behind, 0.0) * 1.3)) * (0.15 + 0.85 * fade);
	float deep = (1.06 - length(c)) / max(wide, 0.0001);
	float there = smoothstep(0.0, 0.07, behind) * step(0.004, wide);
	float body = smoothstep(-0.20, -0.10, deep) * smoothstep(1.20, 0.80, deep);
	float core = smoothstep(0.0, 0.06, deep) * smoothstep(0.46, 0.16, deep);
	// Scratches along the way
	float lines = 0.65 + 0.35 * cloud(vec2(deep * 9.0 + seed, along * 2.0));
	// Dark at both edges, so that it is seen over white cards too.
	vec3 color = mix(vec3(0.01, 0.02, 0.07), vec3(0.35, 0.62, 1.30), smoothstep(-0.08, 0.02, deep) * smoothstep(0.95, 0.35, deep) * lines);
	ALBEDO = mix(color, vec3(2.2, 2.3, 2.5), core);
	ALPHA = max(body * 0.85, core) * there * smoothstep(0.0, 0.3, fade);
}"

## Streaks of hot air behind whoever is faster than it should be. `UV.x` goes from behind to the front.
const RUSH := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;
instance uniform vec2 size = vec2(0.3, 0.12);
instance uniform float t = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
" + NOISE + "
void fragment() {
	float across = UV.y * 7.0;
	float cell = floor(across);
	float n = chance(vec2(cell, seed));
	float x = UV.x * size.x;
	// All are there at once, and then each is used up from behind in its own time.
	float head = size.x * (0.35 + 0.65 * smoothstep(0.0, 0.2, t));
	float tail = size.x * max(0.30 * n, smoothstep(0.12, 1.0, t + 0.18 * n));
	float part = clamp((x - tail) / max(head - tail, 0.0001), 0.0, 1.0);
	float wide = (0.20 + 0.24 * chance(vec2(cell, seed + 3.0))) * pow(part, 0.8) * step(tail, head);
	float off = abs(fract(across) - 0.5) / max(wide, 0.0001);
	float there = step(0.0001, wide) * step(x, head) * step(tail, x);
	float body = smoothstep(1.25, 0.85, off) * there;
	float core = smoothstep(0.7, 0.1, off) * there;
	vec3 color = mix(vec3(0.75, 0.07, 0.01), vec3(1.5, 0.50, 0.05), part);
	ALBEDO = mix(vec3(0.16, 0.02, 0.0), mix(color, vec3(1.9, 1.25, 0.40), core * part), smoothstep(1.1, 0.7, off));
	ALPHA = body * smoothstep(0.0, 0.25, part) * smoothstep(0.0, 0.1, t) * fade;
}"

## An eye opens, looks to both sides and closes.
const EYE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;
instance uniform float t = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
" + NOISE + "
void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);
	float open = smoothstep(0.0, 0.2, t) * smoothstep(1.0, 0.85, t);
	float high = 0.40 * open;
	float lid = high * (1.0 - pow(min(abs(p.x) / 0.80, 1.0), 2.0));
	float soft = max(fwidth(p.y), 0.005);
	float out_ = max(abs(p.y) - lid, abs(p.x) - 0.80);
	// Where it looks
	float look = 0.25 * sin(clamp((t - 0.28) / 0.44, 0.0, 1.0) * 6.2831853);
	vec2 q = p - vec2(look, 0.0);
	float far = length(q);
	float iris = smoothstep(0.30 + soft, 0.30 - soft, far);
	float fibres = 0.6 + 0.4 * cloud(vec2(atan(q.y, q.x) * 7.0, far * 5.0 + seed));
	vec3 color = mix(vec3(0.98, 0.92, 0.80), vec3(0.62, 0.52, 0.42), smoothstep(0.35, 0.9, abs(p.x)) + smoothstep(0.1, 0.0, lid - abs(p.y)) * 0.6);
	// The upper lid throws a shadow.
	color *= mix(0.55, 1.0, smoothstep(0.0, 0.16, lid - p.y));
	color = mix(color, mix(vec3(1.9, 1.15, 0.25), vec3(0.55, 0.20, 0.02), smoothstep(0.12, 0.30, far)) * fibres, iris);
	color = mix(color, vec3(0.02, 0.01, 0.01), smoothstep(0.13 + soft, 0.13 - soft, far));
	color = mix(color, vec3(2.0), smoothstep(0.05 + soft, 0.05 - soft, length(q - vec2(0.08, 0.09))));
	float inside = smoothstep(soft, -soft, out_);
	// The dark line of the lids, and light that leaves it.
	float line = smoothstep(0.055, 0.035, abs(out_ - 0.02)) * step(abs(p.x), 0.86) * smoothstep(0.0, 0.1, open);
	float ray = 0.5 + 0.5 * sin(atan(p.y, p.x) * 16.0 + sin(atan(p.y, p.x) * 5.0) * 1.5);
	float light = exp(-max(out_, 0.0) * mix(13.0, 5.0, ray)) * smoothstep(1.0, 0.7, length(p)) * open;
	// Dusk around the light, so that it is seen on a white card.
	float dusk = smoothstep(1.0, 0.45, length(p * vec2(0.95, 1.15))) * open * 0.62;
	color = mix(mix(mix(vec3(0.16, 0.06, 0.02), vec3(1.7, 0.95, 0.30), light), vec3(0.10, 0.03, 0.01), line), color, inside);
	ALBEDO = color;
	ALPHA = max(max(inside, line), max(light * 0.8, dusk)) * fade;
}"

## A shield of honeycombs that closes over a card from where it was touched, and comes off in pieces.
const SHIELD := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_back;
instance uniform vec2 hit = vec2(0.0, 0.8);
instance uniform float t = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
varying vec3 at;
" + NOISE + "
vec3 comb(vec2 p) {
	const vec2 STEP = vec2(1.0, 1.7320508);
	vec2 a = mod(p, STEP) - STEP * 0.5;
	vec2 b = mod(p - STEP * 0.5, STEP) - STEP * 0.5;
	vec2 c = dot(a, a) < dot(b, b) ? a : b;
	return vec3(0.5 - max(abs(c.x) * 0.5 + abs(c.y) * 0.8660254, abs(c.x)), p - c);
}
void vertex() {
	at = VERTEX;
	// Not round, but in the shape of the card
	float far = length(at.xz);
	if (far > 0.0001) {
		vec2 way = pow(abs(at.xz) / far, vec2(6.0));
		VERTEX.xz *= pow(way.x + way.y, -1.0 / 6.0);
	}
}
void fragment() {
	// As if it lay flat, so that the cells at the side are not drawn out.
	vec2 p = normalize(at.xz + vec2(0.00001)) * acos(clamp(at.y, 0.0, 1.0)) / 1.5707963;
	vec3 cell = comb(p * 5.5);
	vec2 middle = cell.yz / 5.5;
	float n = chance(middle * 37.0 + seed);
	float far = length(middle - hit) * 0.5;
	float came = smoothstep(far * 0.34, far * 0.34 + 0.07, t);
	float left = smoothstep(0.66 + 0.26 * n, 0.74 + 0.26 * n, t);
	float here = came * (1.0 - left);
	// Each cell lights up as it closes, and a wave runs over all of them from where it was hit.
	float flash = exp(-pow((t - far * 0.34 - 0.06) / 0.07, 2.0));
	float border = smoothstep(0.10, 0.04, cell.x);
	float dark = smoothstep(0.17, 0.10, cell.x);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float gloss = smoothstep(0.93, 1.0, dot(normalize(NORMAL + vec3(0.12, -0.25, 0.0)), VIEW));
	vec3 color = mix(vec3(0.02, 0.30, 0.27), vec3(0.18, 1.0, 0.85), rim + 0.5 * flash + 0.15 * n);
	color = mix(color, vec3(0.0, 0.10, 0.10), dark * 0.8);
	color = mix(color, vec3(0.45, 1.9, 1.6) * (0.75 + 0.8 * flash), border);
	ALBEDO = color + vec3(0.9, 1.3, 1.2) * gloss * 0.6;
	ALPHA = clamp(0.09 + 0.10 * n + 0.45 * rim + 0.55 * flash + border * 0.75 + dark * 0.15 + gloss * 0.3, 0.0, 0.95) * here * fade;
	// The words below can still be read.
	ALPHA *= mix(0.30, 1.0, smoothstep(0.35, 0.92, length(at.xz)));
}"

## Three rings of letters that nobody can read rise around a card, and each turns its own way. `UV2.x` is the ring.
const RINGS := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;
instance uniform float t = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
varying flat float ring;
" + NOISE + "
float line(vec2 p, vec2 a, vec2 b) { return length(p - a - (b - a) * clamp(dot(p - a, b - a) / dot(b - a, b - a), 0.0, 1.0)); }
float letter(vec2 p, float n) {
	float d = line(p, vec2(0.5, 0.1), vec2(0.5, 0.9));
	for (int i = 0; i < 2; i++) {
		float m = n * 7.0 + float(i) * 3.0;
		d = min(d, line(p, vec2(0.5, 0.25 + 0.5 * chance(vec2(m, 2.0))), vec2(chance(vec2(m, 1.0)) < 0.5 ? 0.12 : 0.88, floor(chance(vec2(m, 3.0)) * 3.0) * 0.4 + 0.1)));
	}
	return d;
}
void vertex() {
	ring = UV2.x;
	float up = smoothstep(0.05 * ring, 0.3 + 0.1 * ring, t);
	VERTEX.xz *= mix(0.94, 1.0, up) * (1.0 + 0.05 * (1.0 - fade));
	VERTEX.y = 0.002 + up * ring * 0.008;
}
void fragment() {
	// They wander around the card, each ring its own way.
	float many = 54.0;
	float along = (UV.x + (ring == 1.0 ? -1.0 : 1.0) * (0.25 * smoothstep(0.0, 0.5, t) + TIME * 0.05)) * many;
	vec2 p = vec2(fract(along), (UV.y - 0.2) / 0.6);
	float ink = letter(p, mod(floor(along), many) + seed + ring * 31.0);
	float inside = step(0.0, p.y) * step(p.y, 1.0);
	float edge = smoothstep(0.045, 0.015, min(abs(UV.y - 0.08), abs(UV.y - 0.92)));
	float bright = max(smoothstep(0.15, 0.07, ink) * inside, edge);
	float shade = max(smoothstep(0.34, 0.12, ink) * inside, smoothstep(0.10, 0.03, min(abs(UV.y - 0.08), abs(UV.y - 0.92))));
	float here = smoothstep(0.04 * ring, 0.16 + 0.06 * ring, t) * fade;
	ALBEDO = mix(vec3(0.07, 0.02, 0.16), mix(vec3(0.95, 0.50, 2.0), vec3(1.8, 1.5, 2.3), smoothstep(0.08, 0.0, ink) * inside), bright);
	ALPHA = max(max(bright, shade * 0.75), 0.22) * here;
}"

## From one place to another: a bolt that breaks (`kind` 0), or threads that are thrown (`kind` 1). `UV.x` runs along it,
## and `UV2.x` is the strand.
const BOLT := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled, skip_vertex_transform;
instance uniform vec3 from;
instance uniform vec3 to;
instance uniform int kind = 0;
instance uniform float t = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
varying float x;
varying flat float strand;
" + NOISE + "
float corner_of(float n, float salt) { return chance(vec2(n, seed + salt)) - 0.5; }
// Corners at uneven places, with smaller ones between them
vec2 zigzag(float s) {
	float a = s * 7.0;
	float b = s * 23.0;
	vec2 big = mix(vec2(corner_of(floor(a), 0.0), corner_of(floor(a), 5.0)), vec2(corner_of(floor(a) + 1.0, 0.0), corner_of(floor(a) + 1.0, 5.0)), fract(a));
	vec2 small = mix(vec2(corner_of(floor(b), 2.0), corner_of(floor(b), 7.0)), vec2(corner_of(floor(b) + 1.0, 2.0), corner_of(floor(b) + 1.0, 7.0)), fract(b));
	return (big * 0.07 + small * 0.025) * smoothstep(0.0, 0.1, s) * smoothstep(1.0, 0.9, s);
}
vec3 way(float s) {
	vec3 along = to - from;
	float far = length(along);
	vec3 side = normalize(cross(along, vec3(0.0, 1.0, 0.0)) + vec3(0.0001, 0.0, 0.0));
	vec3 up = normalize(cross(side, along));
	float ends = smoothstep(0.0, 0.12, s) * smoothstep(1.0, 0.88, s);
	vec3 out_ = mix(from, to, s);
	if (kind == 0) {
		if (strand == 0.0) {
			vec2 off = zigzag(s) * far;
			return out_ + side * off.x + up * off.y;
		}
		// The others leave the first one somewhere, and end in the air.
		float begin = 0.10 + 0.30 * strand + 0.2 * corner_of(strand, 3.0);
		vec2 off = (zigzag(begin) + vec2(strand == 1.0 ? 1.0 : -1.0, 0.5) * 0.15 * s + 0.6 * (zigzag(begin + s * 0.3) - zigzag(begin))) * far;
		return mix(from, to, begin + 0.17 * s) + side * off.x + up * off.y;
	}
	// Threads hang a little, spread, and swing until they are tight.
	float tight = smoothstep(0.9, 1.0, t);
	float spread = (strand - 1.0) * (0.006 * sin(s * 3.14159) + 0.016 * s);
	float swing = sin(s * 9.0 + TIME * 30.0 + strand * 2.0) * 0.006 * (1.0 - tight) * ends;
	return out_ + side * (spread + swing) + vec3(0.0, sin(s * 3.14159) * mix(0.07, 0.025, tight), 0.0);
}
void vertex() {
	strand = UV2.x;
	x = UV.x;
	vec3 here = (VIEW_MATRIX * vec4(way(x), 1.0)).xyz;
	vec3 there = (VIEW_MATRIX * vec4(way(x + 0.01), 1.0)).xyz;
	vec2 along = normalize(there.xy - here.xy + vec2(0.00001, 0.0));
	float wide = kind == 0 ? (strand == 0.0 ? 0.0055 * (1.0 - 0.3 * x) : 0.0035 * (1.0 - x)) : 0.0028;
	VERTEX = here + vec3(vec2(-along.y, along.x) * (UV.y * 2.0 - 1.0) * wide, 0.0);
}
void fragment() {
	float off = abs(UV.y * 2.0 - 1.0);
	float there = smoothstep(0.0, 0.02, t * 1.02 - x);
	if (kind == 0) {
		float core = smoothstep(0.42, 0.12, off);
		ALBEDO = mix(mix(vec3(0.10, 0.02, 0.24), vec3(0.85, 0.40, 2.0), smoothstep(1.0, 0.45, off)), vec3(2.2, 1.9, 2.6), core);
		ALPHA = smoothstep(1.0, 0.6, off) * there * fade;
	} else {
		float twist = 0.5 + 0.5 * sin(x * 130.0 + UV.y * 3.0 + strand);
		ALBEDO = mix(vec3(0.05, 0.05, 0.02), mix(vec3(0.50, 0.50, 0.26), vec3(1.25, 1.25, 1.0), twist), smoothstep(0.95, 0.55, off));
		ALPHA = smoothstep(1.0, 0.8, off) * there * fade;
	}
}"

## A net that spreads over a card and holds it.
const NET := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
instance uniform float t = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
" + NOISE + "
void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, 2.8);
	float far = length(p);
	// Spokes, and threads between them that hang towards the middle
	float turn = atan(p.y, p.x) / 6.2831853 * 11.0 + seed;
	float spoke = abs(fract(turn) - 0.5) * 2.0;
	float n = chance(vec2(mod(floor(turn), 11.0), seed));
	float across = (1.0 - spoke) * far * 0.2855;
	float ring = far * (1.0 + 0.13 * (1.0 - spoke * spoke)) + 0.05 * n;
	float between = abs(fract(ring / 0.235) - 0.5) * 0.235;
	float line = min(across, abs(0.1175 - between));
	float out_ = smoothstep(t * 2.1, t * 2.1 - 0.06, far);
	vec2 beyond = abs(p) - vec2(1.0, 1.4) + 0.1;
	float inside = smoothstep(0.024, -0.024, length(max(beyond, 0.0)) - 0.1);
	ALBEDO = mix(vec3(1.25, 1.25, 1.0), vec3(0.05, 0.05, 0.02), smoothstep(0.008, 0.016, line));
	ALPHA = smoothstep(0.028, 0.018, line) * out_ * inside * fade * 0.85;
}"

## It turns to steel for a moment, from where it was hit, and a gleam runs over it.
const STEEL := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
instance uniform vec2 hit = vec2(0.0);
instance uniform float t = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
" + NOISE + "
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, 1.4);
	float far = length(p - hit);
	// Only where the wave is now, so that the card is never covered as a whole.
	float edge = smoothstep(0.0, 1.0, t) * 1.85 - far;
	float covered = smoothstep(0.0, 0.05, edge) * smoothstep(0.50, 0.26, edge);
	float front = exp(-pow((edge - 0.02) / 0.035, 2.0)) * (1.0 - smoothstep(0.75, 1.0, t));
	// Brushed along the card, with the faces of a cut stone below
	float brushed = cloud(vec2(p.x * 5.0 + seed, p.y * 190.0)) * 0.5 + cloud(vec2(p.x * 13.0, p.y * 430.0 + seed)) * 0.5;
	float face = abs(p.x) * 1.4 + abs(p.y);
	float faces = face < 0.42 ? 0.62 : (p.x * p.y > 0.0 ? 0.36 : 0.50);
	float groove = smoothstep(0.016, 0.005, min(abs(face - 0.42), face > 0.42 ? min(abs(p.x), abs(p.y)) : 1.0));
	float gleam = exp(-pow((edge - 0.22) / 0.05, 2.0)) * 0.7;
	vec3 color = mix(vec3(0.012, 0.020, 0.036), vec3(0.20, 0.28, 0.42), pow(faces * (0.55 + 0.75 * brushed), 1.5));
	color = mix(color, vec3(0.004, 0.008, 0.016), groove * 0.85);
	color += vec3(0.9, 1.2, 1.6) * gleam * (0.5 + 0.5 * brushed);
	color = mix(color, vec3(1.3, 1.8, 2.4), front);
	vec2 beyond = abs(p) - vec2(0.5, 0.7) + 0.05;
	float inside = smoothstep(0.012, -0.012, length(max(beyond, 0.0)) - 0.05);
	ALBEDO = color;
	ALPHA = clamp(covered * 0.94 + front, 0.0, 1.0) * inside * fade;
}"

## Jaws that close around a card, below it: small teeth look out before and behind it.
const JAWS := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Half of the card, as it lies there
instance uniform vec2 room = vec2(0.07, 0.05);
instance uniform float t = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
" + NOISE + "
void fragment() {
	vec2 p = (UV - 0.5) * (room * 2.0 + vec2(0.03, 0.05));
	// Open, and then shut with a snap that springs back a little
	float shut = smoothstep(0.34, 0.50, t) * (1.0 + 0.3 * exp(-pow((t - 0.54) / 0.05, 2.0)));
	float grown = smoothstep(0.0, 0.25, t);
	float curve = p.x / room.x;
	float gum = room.y + mix(0.0165, 0.0105, shut) * grown - 0.0055 * curve * curve;
	float off = abs(p.y);
	float ends = smoothstep(0.011, 0.008, abs(p.x) - room.x);
	float n = cloud(p * 120.0 + seed);
	// The dark inside
	float mouth = smoothstep(0.0006, -0.0012, off - gum) * ends;
	// Teeth of uneven length, each bent a little
	float cell = p.x / 0.0125 + (p.y > 0.0 ? 0.5 : 0.0);
	float high = (0.0085 + 0.0035 * chance(vec2(floor(cell), seed + sign(p.y)))) * grown;
	float up = (gum - off) / max(high, 0.0001);
	float side = abs(fract(cell + 0.10 * up * up) - 0.5) * 2.0;
	float tooth = up + pow(side, 1.3) * 1.08;
	float is_tooth = smoothstep(1.0, 0.88, tooth) * step(0.0, up) * ends;
	float lip = abs(off - gum - 0.0012) / (0.0018 + 0.0006 * n);
	float is_lip = smoothstep(1.0, 0.7, lip) * ends;
	vec3 color = mix(vec3(0.015, 0.0, 0.008), vec3(0.10, 0.004, 0.03), n * 0.6);
	color = mix(color, mix(vec3(0.95, 0.88, 0.74), vec3(0.16, 0.03, 0.05), smoothstep(0.25, 1.0, side) * 0.7 + smoothstep(0.30, 0.0, up) * 0.5), is_tooth);
	color = mix(color, mix(vec3(0.55, 0.03, 0.20), vec3(0.09, 0.004, 0.03), smoothstep(0.0, 0.8, lip)), is_lip);
	ALBEDO = color;
	ALPHA = clamp(max(mouth * 0.93, is_lip), 0.0, 1.0) * smoothstep(0.0, 0.15, t) * fade;
}"

## Stones that come out of the cloth one after the other, and sink again. `UV2.x` is the number of the stone.
const WALL := "
shader_type spatial;
render_mode cull_back;
instance uniform float t = 0.0;
instance uniform float seed = 0.0;
varying vec3 at;
varying flat float stone;
" + NOISE + "
void vertex() {
	stone = UV2.x;
	// The lower rows come first and go last, so that no stone hangs in the air.
	float comes = 0.03 * chance(vec2(stone, seed)) + 0.035 * UV2.y;
	float goes = 0.03 * chance(vec2(stone, seed + 1.0)) + 0.035 * (2.0 - UV2.y);
	float up = smoothstep(0.02 + comes, 0.14 + comes, t) * (1.0 + 0.16 * exp(-pow((t - 0.20 - comes) / 0.03, 2.0)));
	float down = smoothstep(0.72 + goes, 0.90 + goes, t);
	at = VERTEX;
	VERTEX.y += (up - down - 1.0) * 0.032;
}
void fragment() {
	float n = chance(vec2(stone, seed + 4.0));
	float rough = cloud(at.xy * 700.0 + stone * 7.0) * 0.6 + cloud((at.xz + at.yy) * 1800.0) * 0.4;
	ALBEDO = mix(vec3(0.05, 0.043, 0.04), vec3(0.25, 0.21, 0.18), rough * 0.6 + n * 0.4);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}"

## The corners of the two triangles of a sheet
const SQUARE: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]

static var _paints := {}
static var _drops: ArrayMesh
static var _rings: ArrayMesh
static var _bolts: ArrayMesh
static var _stones: ArrayMesh
static var _dome: SphereMesh
static var _sheet: PlaneMesh
static var _feather: ImageTexture

## Has the sparks, and knows whether anything of this is wanted.
var effects: Effects


func _init(with_effects: Effects) -> void:
	effects = with_effects


func may() -> bool:
	return effects.strong and get_child_count() < MOST


## It takes off to attack: the wings open, and feathers sail down.
func take_wing(card: Card3D, wait := 0.0) -> void:
	if not effects.strong or not card.signs:
		return
	card.signs.open_wings(wait)
	_later(card, wait, func() -> void:
		card.bump(0.07)
		effects.feathers(card.global_position, _feather_picture()))


## Poison covers this card after `wait`, and stays on it wherever it goes.
func poison(card: Card3D, wait := 0.0) -> void:
	if not may():
		return
	var out := _mesh("poison", POISON, _card_sheet(), card)
	out.position = Vector3(0, Card3D.THICKNESS + 0.0012, 0)
	out.scale = Vector3(Card3D.WIDTH, 1, Card3D.HEIGHT)
	var move := out.create_tween()
	move.tween_method(_put(out, "t"), 0.0, 1.0, POISONED).set_delay(wait).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	move.tween_method(_put(out, "fade"), 1.0, 0.0, 0.5).set_delay(0.45)
	move.tween_callback(out.queue_free)
	_later(card, wait, func() -> void: effects.fumes(card.global_position))


## Life leaves `from` after `wait` and reaches `to` so many seconds later: ARRIVES.
func give_life(from: Vector3, to: Vector3, amount: int, wait := 0.0) -> void:
	if not may():
		return
	var out := _mesh("life", LIFE, _drop_sheets(), self)
	var far := from.distance_to(to)
	out.set_instance_shader_parameter("from", from)
	out.set_instance_shader_parameter("over", from.lerp(to, 0.5) + Vector3(0, 0.08 + far * 0.22, 0))
	out.set_instance_shader_parameter("to", to)
	out.set_instance_shader_parameter("many", float(clampi(8 + amount * 4, 12, DROPS)))
	out.custom_aabb = AABB(from, Vector3.ZERO).expand(to).expand(from.lerp(to, 0.5) + Vector3(0, 0.08 + far * 0.22, 0)).grow(0.1)
	var move := out.create_tween()
	# The last drops come a little later.
	move.tween_method(_put(out, "t"), 0.0, 1.0, ARRIVES + 0.3).set_delay(wait)
	move.tween_callback(out.queue_free)


## The ground tears open from one place to another, and what lies beside it jumps. It is there `seconds` after `wait`.
func tear(from: Vector3, to: Vector3, wait: float, cards: Array, seconds := TEARS) -> void:
	if not may():
		return
	var along := Vector3(to.x - from.x, 0, to.z - from.z)
	var far := along.length()
	if far < 0.05:
		return
	var out := _mesh("crack", CRACK, _card_sheet(), self)
	# Below the cards
	out.position = Vector3(from.x, Look.TABLE_HEIGHT + 0.0011, from.z) + along / 2
	out.basis = Basis(Vector3.UP, atan2(-along.z, along.x)).scaled_local(Vector3(far, 1, 0.2))
	out.set_instance_shader_parameter("size", Vector2(far, 0.2))
	var move := out.create_tween()
	move.tween_method(_put(out, "t"), 0.0, 1.0, seconds).set_delay(wait)
	move.tween_method(_put(out, "fade"), 1.0, 0.0, 1.1).set_delay(0.35)
	move.tween_callback(out.queue_free)
	for i in 2:
		var at := out.position + along * (i * 0.5 - 0.3)
		_later(self, wait + seconds * (0.2 + i * 0.5), func() -> void: effects.rubble(at))
	for card: Card3D in cards:
		if not card.lies():
			continue
		var there := Vector3(card.goal.origin.x - from.x, 0, card.goal.origin.z - from.z)
		var part := clampf(there.dot(along) / (far * far), 0, 1)
		var beside := there.distance_to(along * part)
		if beside < 0.16:
			_later(card, wait + seconds * part, card.bump.bind(0.03 * (1 - beside / 0.2)))


## A blade goes through what lies there. The second cut of two crosses the first one. It is through so many seconds after
## `wait`: CUTS. `big` is the size of the card that it goes through.
func cut(at: Vector3, wait := 0.0, second := false, big := 1.0) -> void:
	if not may():
		return
	var out := _mesh("cut", CUT, _card_sheet(), self)
	# Upright before the eyes of whoever looks, or it would be a thin line.
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_basis if camera else Basis.IDENTITY
	out.position = at + (Vector3(0, 0.012, 0) + eye.z * 0.03) * big
	var size := 0.17 * big
	out.basis = Basis(eye.x, eye.z, -eye.y).rotated(eye.z, -0.6 if second else 0.6).scaled_local(Vector3(-size if second else size, 1, size))
	_play(out, CUTS, wait, 0.16, 0.4)
	_later(self, wait + CUTS * 0.5, func() -> void: effects.sparks(at, Color("cfe2ff"), 8, 0.35, 0.006))


## It is faster than it should be: streaks stay behind it on its way.
func rush(card: Card3D, wait := 0.0) -> void:
	if not may():
		return
	var to := card.goal.origin
	var along := to - card.global_position
	along.y = 0
	# Towards the middle of the table, if it stays where it is.
	if along.length() < 0.02:
		along = Vector3(-to.x * 0.2, 0, -to.z).normalized() * 0.02
	var way := along.normalized()
	# It leaps forward before it turns.
	var big := card.goal.basis.x.length()
	var there := card.strike(card.global_position + way * LEAP * big / 0.6, wait)
	var far := (LEAP + 0.11) * big
	var out := _mesh("rush", RUSH, _card_sheet(), self)
	# Below the cards
	out.position = card.global_position + way * (LEAP * big - far / 2)
	out.position.y = Look.TABLE_HEIGHT + 0.0011
	out.basis = Basis(Vector3.UP, atan2(-way.z, way.x)).scaled_local(Vector3(far, 1, 0.08 * big))
	out.set_instance_shader_parameter("size", Vector2(far, 0.08 * big))
	_play(out, 0.75, there - 0.11, 0.0, 0.1)
	_later(card, there, func() -> void: effects.sparks(card.global_position, Color("ffc24a"), 7, 0.3, 0.006))


## It stays awake: an eye opens on it, looks around and closes again. It moves with the card.
func watch(card: Card3D, wait := 0.0) -> void:
	if not may():
		return
	var out := _mesh("eye", EYE, _card_sheet(), card)
	# On the picture of the card, so that its words stay free.
	out.position = Vector3(0, Card3D.THICKNESS + 0.004, -0.024)
	out.scale = Vector3(0.07, 1, 0.07)
	_play(out, 1.15, wait, 0.0, 0.05)


## Nobody else can aim at it: a shield closes over it, from the side where this comes from.
func guard(card: Card3D, from: Vector3, wait := 0.0) -> void:
	if not may():
		return
	var out := _mesh("shield", SHIELD, _half_ball(), card)
	out.scale = Vector3(0.0535, 0.014, 0.0735)
	var side := card.global_transform.affine_inverse() * from
	out.set_instance_shader_parameter("hit", Vector2(side.x / 0.0535, side.z / 0.0735).normalized() * 0.8)
	_play(out, 1.0, wait, 0.0, 0.1)


## Somebody aims at it, and has to pay for that: letters rise around it.
func warn(card: Card3D, wait := 0.0) -> void:
	if not may():
		return
	_play(_mesh("rings", RINGS, _letter_rings(), card), 0.9, wait, 0.25, 0.4)


## And this is what happens to whoever does not pay.
func refuse(from: Vector3, to: Vector3, wait := 0.0) -> void:
	if not may():
		return
	_play(_bolt(from, to, 0), 0.10, wait, 0.12, 0.35)
	_later(self, wait + 0.10, func() -> void: effects.sparks(to, Color("c49bff"), 20, 0.5))


## Threads fly to this card, spread over it as a net and pull it down for a moment.
func catch(card: Card3D, from: Vector3, wait := 0.0) -> void:
	if not may():
		return
	_play(_bolt(from, card.global_position, 1), REACHES, wait, 0.45, 0.3)
	var out := _mesh("net", NET, _card_sheet(), card)
	out.position = Vector3(0, Card3D.THICKNESS + 0.0014, 0)
	out.scale = Vector3(Card3D.WIDTH, 1, Card3D.HEIGHT)
	_play(out, 0.25, wait + REACHES * 0.9, 0.45, 0.35)
	_later(card, wait + REACHES, card.bump)


## It was hit as hard as others die from, and it is still there: for a moment it is steel. `from` is where the blow came from.
func withstand(card: Card3D, from: Vector3, wait := 0.0) -> void:
	if not may():
		return
	var out := _mesh("steel", STEEL, _card_sheet(), card)
	out.position = Vector3(0, Card3D.THICKNESS + 0.0016, 0)
	out.scale = Vector3(Card3D.WIDTH, 1, Card3D.HEIGHT)
	var side := card.global_transform.affine_inverse() * from
	out.set_instance_shader_parameter("hit", Vector2(side.x, side.z).normalized() * 0.42)
	_play(out, 0.85, wait, 0.0, 0.35)
	_later(card, wait, func() -> void: effects.sparks(card.global_position, Color("d5ebff"), 10, 0.4, 0.006))


## One alone cannot stand in its way: jaws close around it.
func threaten(card: Card3D, wait := 0.0) -> void:
	if not may():
		return
	var out := _mesh("jaws", JAWS, _card_sheet(), self)
	# Before and behind it, also if it is tapped, and below the cards.
	var room := Vector2(Card3D.HEIGHT, Card3D.WIDTH) / 2 if card.data.tapped else Vector2(Card3D.WIDTH, Card3D.HEIGHT) / 2
	out.set_instance_shader_parameter("room", room)
	out.basis = card.goal.basis.rotated(Vector3.UP, PI / 2 if card.data.tapped else 0.0).scaled_local(Vector3(room.x * 2 + 0.03, 1, room.y * 2 + 0.05))
	out.position = Vector3(card.goal.origin.x, Look.TABLE_HEIGHT + 0.0012, card.goal.origin.z)
	_play(out, 0.9, wait, 0.2, 0.35)


## A wall rises before this card, towards the middle of the table.
func wall(card: Card3D, wait := 0.0) -> void:
	if not may():
		return
	var out := _mesh("wall", WALL, _stone_wall(), self)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Cards are larger where there is room for it, and the wall with them.
	var big := card.goal.basis.z.length()
	var way := Vector3(card.goal.basis.z.x, 0, card.goal.basis.z.z).normalized()
	# Cards of others can be turned to you, so their top is not always towards the middle.
	if way.dot(card.goal.origin) > 0:
		way = -way
	out.basis = Basis(Vector3.UP, atan2(way.x, way.z)).scaled(Vector3.ONE * big)
	out.position = Vector3(card.goal.origin.x, Look.TABLE_HEIGHT, card.goal.origin.z) + way * (Card3D.HEIGHT / 2 + 0.010) * big
	_play(out, 1.7, wait, 0.0, 0.01)
	_later(out, wait + 0.15, func() -> void: effects.puff(out.position, 0.02 * big, 0.3))


## Runs `t` from 0 to 1 after `wait`, stays, fades and is gone.
func _play(out: MeshInstance3D, seconds: float, wait: float, stay: float, fall: float) -> void:
	out.visible = wait <= 0
	var move := out.create_tween()
	if wait > 0:
		move.tween_callback(out.show).set_delay(wait)
	move.tween_method(_put(out, "t"), 0.0, 1.0, seconds)
	move.tween_method(_put(out, "fade"), 1.0, 0.0, fall).set_delay(stay)
	move.tween_callback(out.queue_free)


func _bolt(from: Vector3, to: Vector3, kind: int) -> MeshInstance3D:
	var out := _mesh("bolt", BOLT, _strands(), self)
	out.set_instance_shader_parameter("from", from)
	out.set_instance_shader_parameter("to", to)
	out.set_instance_shader_parameter("kind", kind)
	out.custom_aabb = AABB(from, Vector3.ZERO).expand(to).grow(0.15)
	return out


## Does it so many seconds later, if this node is still there.
func _later(node: Node, seconds: float, what: Callable) -> void:
	node.create_tween().tween_callback(what).set_delay(maxf(seconds, 0.001))


static func _put(mesh: MeshInstance3D, what: String) -> Callable:
	return func(much: float) -> void: mesh.set_instance_shader_parameter(what, much)


func _mesh(name_: String, code: String, sheet: Mesh, on: Node3D) -> MeshInstance3D:
	if not _paints.has(name_):
		var paint := ShaderMaterial.new()
		paint.shader = Shader.new()
		paint.shader.code = code
		# What lies on a card stays below its numbers.
		paint.render_priority = -1 if code in [NET, STEEL] else 2
		_paints[name_] = paint
	var out := MeshInstance3D.new()
	out.mesh = sheet
	out.material_override = _paints[name_]
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.layers = 2
	if code != LIFE:
		out.set_instance_shader_parameter("seed", randf() * 40)
	on.add_child(out)
	return out


static func _card_sheet() -> PlaneMesh:
	if not _sheet:
		_sheet = PlaneMesh.new()
		_sheet.size = Vector2.ONE
	return _sheet


static func _drop_sheets() -> ArrayMesh:
	if not _drops:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in DROPS:
			for corner: Vector2 in SQUARE:
				tool.set_uv(corner)
				tool.set_uv2(Vector2(i, 0))
				tool.add_vertex(Vector3(corner.x, corner.y, 0) * 0.01)
		_drops = tool.commit()
	return _drops


static func _half_ball() -> SphereMesh:
	if not _dome:
		_dome = SphereMesh.new()
		_dome.radius = 1
		_dome.height = 1
		_dome.is_hemisphere = true
		_dome.radial_segments = 40
		_dome.rings = 12
	return _dome


## Three rings with room for letters, each smaller than the one below it.
static func _letter_rings() -> ArrayMesh:
	if not _rings:
		# The edge of a card, as points at even distances, and which way is out there
		var edge := Curve2D.new()
		var middle := Vector2(Card3D.WIDTH, Card3D.HEIGHT) / 2 - Vector2.ONE * 0.006
		for i in 29:
			var out := Vector2.from_angle((i % 28) * TAU / 28 + TAU / 56)
			edge.add_point(middle * out.sign() + out * 0.009)
		const PARTS := 72
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ring in 3:
			for i in PARTS:
				for corner: Vector2 in SQUARE:
					var part := (i + corner.x) / PARTS
					var at := edge.sample_baked(part * edge.get_baked_length())
					var out := (at - at.clamp(-middle, middle)).normalized()
					at += out * 0.0085 * (1 - corner.y)
					tool.set_uv(Vector2(part, corner.y))
					tool.set_uv2(Vector2(ring, 0))
					tool.add_vertex(Vector3(at.x, 0, at.y))
		_rings = tool.commit()
		# They rise, and grow a little as they fade.
		_rings.custom_aabb = AABB(Vector3(-0.08, 0, -0.1), Vector3(0.16, 0.03, 0.2))
	return _rings


## Three ribbons that the graphics card lays from one place to another.
static func _strands() -> ArrayMesh:
	if not _bolts:
		const PARTS := 36
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for strand in 3:
			for i in PARTS:
				for corner: Vector2 in SQUARE:
					tool.set_uv(Vector2((i + corner.x) / PARTS, corner.y))
					tool.set_uv2(Vector2(strand, 0))
					tool.add_vertex(Vector3(corner.x, corner.y, 0) * 0.01)
		_bolts = tool.commit()
	return _bolts


## Two rows of stones, and every other one of a third.
static func _stone_wall() -> ArrayMesh:
	if not _stones:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		# As wide as a card, and lower than the edge around its picture, seen from where we sit.
		const SIZE := Vector3(0.0122, 0.0075, 0.008)
		var number := 0
		for row in 3:
			for i in 8 if row != 1 else 9:
				if row == 2 and i % 2:
					continue
				var half := 0.5 if row == 1 and i in [0, 8] else 1.0
				var x := (i - 3.5) * SIZE.x if row != 1 else clampf((i - 4) * SIZE.x, -3.75 * SIZE.x, 3.75 * SIZE.x)
				_stone(tool, Vector3(x, (row + 0.5) * SIZE.y, 0), SIZE * Vector3(half, 1, 1) * 0.475, number, row)
				number += 1
		_stones = tool.commit()
		_stones.custom_aabb = AABB(Vector3(-0.06, -0.04, -0.01), Vector3(0.12, 0.08, 0.02))
	return _stones


## A block with edges that are cut off, so that they catch the light.
static func _stone(tool: SurfaceTool, at: Vector3, half: Vector3, number: int, row: int) -> void:
	tool.set_uv2(Vector2(number, row))
	const CUT_OFF := 0.0006
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var right := Vector3.ZERO
			right[(axis + 1) % 3] = 1
			var up := Vector3.ZERO
			up[(axis + 2) % 3] = side
			var inner: Array[Vector3] = []
			var outer: Array[Vector3] = []
			for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
				var there := out + right * corner.x + up * corner.y
				inner.append(at + there * half - (right * corner.x + up * corner.y) * CUT_OFF)
				outer.append(at + there * half - out * CUT_OFF)
			for i: int in [0, 1, 2, 0, 2, 3]:
				tool.set_normal(out)
				tool.add_vertex(inner[i])
			for i in 4:
				var next := (i + 1) % 4
				var slope := (out + ((outer[i] + outer[next]) / 2 - at - out * (half[axis] - CUT_OFF)).normalized()).normalized()
				for p: Vector3 in [inner[i], outer[i], outer[next], inner[i], outer[next], inner[next]]:
					tool.set_normal(slope)
					tool.add_vertex(p)


## A white feather with a bent quill.
static func _feather_picture() -> ImageTexture:
	if not _feather:
		const SIZE := Vector2i(32, 64)
		var image := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
		for y in SIZE.y:
			for x in SIZE.x:
				var t := (y + 0.5) / SIZE.y
				var off := (x + 0.5) / SIZE.x - 0.5 - 0.12 * sin(t * PI)
				var wide := 0.3 * pow(sin(clampf(t * 1.12, 0, 1) * PI), 0.6) if t < 0.89 else 0.0
				var barbs := 0.82 + 0.18 * sin((t * 34 - absf(off) * 26))
				var vane := smoothstep(wide, wide - 0.07, absf(off)) if wide > 0 else 0.0
				var quill := smoothstep(0.045, 0.015, absf(off)) * smoothstep(1.0, 0.95, t)
				image.set_pixel(x, y, Color(barbs, barbs, barbs).lerp(Color.WHITE, quill) * Color(1, 1, 1, maxf(vane * 0.9, quill)))
		image.generate_mipmaps()
		_feather = ImageTexture.create_from_image(image)
	return _feather
