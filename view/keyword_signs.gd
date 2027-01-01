class_name KeywordSigns
extends MeshInstance3D
## What a card on the battlefield shows of its keywords: small wings if it flies, a round sign at its left edge for each
## other one, and a little light, mist or cracks around it. Most of it only shows while it matters, see `allow` and
## CardPowers.that_matter, and all of it while somebody points at the card. It is nearly still and dark, so that nobody has
## to look at it, and only comes to life for a moment when something happens, with `stir` and `open_wings`.
## Everything is one mesh that the graphics card moves and draws by itself, without a picture and without a script that runs,
## like Zzz. So a full board of them costs the processor nothing.
##
## For a new keyword, add a bit to CardPowers, and here a colour, a shape in `icon` and, if it has any, what it does in
## `around`, all at the place of its bit.

const CODE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled, skip_vertex_transform;
// How far around the table we look from, see Card3D.facing.
uniform float facing = 0.0;
// 0: nothing, 1: the small signs and the wings, 2: also what is around the card.
uniform int level = 1;
// Off for whoever wants no moving effects.
uniform float moves = 1.0;
// The bits of CardPowers that are to be seen now, and those that were before. `change` goes from 0 to 1 between them.
instance uniform int shown = 0;
instance uniform int was = 0;
instance uniform float change = 1.0;
// The numbers of the signs from the top on, five bits for each.
instance uniform int signs = 0;
instance uniform float own = 0.0;
instance uniform float seen = 1.0;
// From 0 to 1: how far the wings are open, and how much everything glows, because it matters now.
instance uniform float spread = 0.0;
instance uniform float stir = 0.0;
// The bits of what it matters for.
instance uniform int about = 0;

const int AROUND = 0;
const int SIGN = 1;
const int WING = 2;
const int MOTE = 3;
const int FLYING = 1;
const int TRAMPLE = 2;
const int DEATHTOUCH = 4;
const int LIFELINK = 8;
const int STRIKES = 48;
const int HASTE = 64;
const int VIGILANCE = 128;
const int HEXPROOF = 256;
const int WARD = 512;
const int INDESTRUCTIBLE = 1024;
// What has something around the card all the time. The others only have it while they matter.
const int ALWAYS = TRAMPLE | DEATHTOUCH | LIFELINK | HEXPROOF | WARD | INDESTRUCTIBLE;

varying flat int part;
varying flat int which;
varying vec2 at;
varying float fade;

float shows(int power) { return mix(float((was & power) != 0), float((shown & power) != 0), change); }
float lit(int power) { return (about & (was | shown) & power) != 0 ? stir : 0.0; }
float chance(float n) { return fract(sin(n * 91.17) * 43758.5453); }
float chance2(vec2 p) {
	// Without a sine, which is not the same at both sides of a border on every graphics card.
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(chance2(i), chance2(i + vec2(1.0, 0.0)), f.x), mix(chance2(i + vec2(0.0, 1.0)), chance2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float smoke(vec2 p) { return cloud(p) * 0.65 + cloud(p * 2.3 + 7.1) * 0.35; }

void vertex() {
	part = int(UV2.x + 0.5);
	which = int(UV2.y + 0.5);
	at = UV;
	fade = 1.0;
	float time = TIME * moves;
	int powers = was | shown;
	float card = length(MODEL_MATRIX[0].xyz);
	vec3 place = VERTEX;
	vec3 beside = vec3(0.0);
	vec2 corner = UV * 2.0 - 1.0;
	bool there = false;
	if (part == AROUND) {
		at = VERTEX.xz;
		there = level > 1 && ((powers & ALWAYS) != 0 || max(stir, spread) > 0.01);
	} else if (part == SIGN) {
		which = (signs >> (which * 5)) & 31;
		int power = 1 << max(which - 1, 0);
		there = which > 0 && level > 0 && (powers & power) != 0;
		// Upright for whoever looks, however the card lies.
		vec3 right = vec3(cos(facing), 0.0, -sin(facing));
		vec3 down = vec3(sin(facing), 0.0, cos(facing));
		beside = (right * corner.x + down * corner.y) * 0.0092 * card * (0.7 + 0.3 * shows(power)) * (1.0 + 0.25 * lit(power));
	} else if (part == WING) {
		there = (powers & FLYING) != 0 && level > 0;
		// Folded and nearly still, or wide open and beating. They are at the left and the right for whoever looks, also
		// if the card is tapped: this is our right, seen from the card.
		vec3 right = vec3(cos(facing), 0.0, -sin(facing));
		vec2 r = normalize(vec2(dot(MODEL_MATRIX[0].xyz, right), dot(MODEL_MATRIX[2].xyz, right)) + vec2(0.0001, 0.0));
		vec2 reach = vec2(abs(r.x) * 0.05 + abs(r.y) * 0.07, abs(r.x) * 0.07 + abs(r.y) * 0.05) - 0.004;
		float beat = mix(0.05 * sin(time * 1.2 + own * 6.28), 0.7 * sin(time * 12.5 + own), spread);
		float along = UV.x;
		float turn = mix(0.95, 0.42, spread) + beat * (0.35 + 0.65 * along) - 0.5 * along;
		float span = mix(0.027, 0.112, spread) * along * mix(0.3, 1.0, shows(FLYING));
		float side = which == 0 ? -1.0 : 1.0;
		float back = mix(0.012, 0.05, spread) * along * along;
		vec2 there_ = vec2(side * (reach.x + cos(turn) * span), back + UV.y * mix(0.04, 0.085, spread) - reach.y);
		place = vec3(r.x * there_.x - r.y * there_.y, 0.0025 + sin(turn) * span, r.y * there_.x + r.x * there_.y);
	} else {
		// Only while it matters, so that the table is calm while somebody thinks.
		bool poison = which < 4;
		there = level > 1 && lit(poison ? DEATHTOUCH : LIFELINK) > 0.01;
		// Each rises from another place at the edge every time.
		float t = time * (poison ? 0.23 : 0.31) + chance(float(which) + own * 13.0);
		float turn = chance(floor(t) + float(which) * 3.7 + own * 11.0) * 6.2831853;
		t = fract(t);
		vec2 way = vec2(cos(turn), sin(turn));
		way /= max(abs(way.x) / 0.05, abs(way.y) / 0.07);
		float sway = 0.005 * sin(t * 9.0 + turn * 5.0);
		place = vec3(way.x + sway, 0.002 + (poison ? 0.034 : 0.056) * t, way.y);
		beside = vec3(corner.x, -corner.y, 0.0) * card * (poison ? mix(0.006, 0.015, t) : 0.0062 * sin(min(t * 1.6, 1.0) * 1.57)) * (0.8 + 0.8 * stir);
		fade = smoothstep(0.0, 0.18, t) * smoothstep(1.0, 0.55, t) * min(stir * 1.5, 1.0);
	}
	VERTEX = (VIEW_MATRIX * (MODEL_MATRIX * vec4(place, 1.0) + vec4(part == SIGN ? beside : vec3(0.0), 0.0))).xyz;
	if (part == MOTE) {
		VERTEX += beside;
	}
	// What this card does not have lies together outside the picture.
	POSITION = there ? PROJECTION_MATRIX * vec4(VERTEX, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

vec3 color_of(int number) {
	switch (number) {
		case 2: return vec3(1.0, 0.52, 0.14);
		case 3: return vec3(0.42, 0.90, 0.16);
		case 5: case 6: return vec3(0.74, 0.84, 1.0);
		case 7: return vec3(1.0, 0.80, 0.16);
		case 8: return vec3(1.0, 0.76, 0.42);
		case 9: return vec3(0.12, 0.84, 0.70);
		case 10: return vec3(0.64, 0.42, 1.0);
		case 11: return vec3(0.34, 0.66, 1.0);
		case 12: return vec3(0.88, 0.17, 0.48);
		case 13: return vec3(0.66, 0.74, 0.30);
		case 14: return vec3(0.70, 0.60, 0.50);
		default: return vec3(1.0, 0.36, 0.42);
	}
}

float box(vec2 p, vec2 reach) {
	vec2 d = abs(p) - reach;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}
float heart(vec2 p) {
	p = vec2(abs(p.x), p.y) / 1.12 + vec2(0.0, 0.54);
	if (p.y + p.x > 1.0) {
		return (length(p - vec2(0.25, 0.75)) - 0.35355) * 1.12;
	}
	float low = length(p - 0.5 * max(p.x + p.y, 0.0));
	return min(length(p - vec2(0.0, 1.0)), low) * sign(p.x - p.y) * 1.12;
}
float line(vec2 p, vec2 a, vec2 b) {
	return length(p - a - (b - a) * clamp(dot(p - a, b - a) / dot(b - a, b - a), 0.0, 1.0));
}
float triangle(vec2 p, vec2 a, vec2 b, vec2 c) {
	vec2 x = normalize(b - a);
	vec2 y = normalize(c - b);
	vec2 z = normalize(a - c);
	float side = sign(x.x * y.y - x.y * y.x);
	return max(max(side * dot(p - a, vec2(x.y, -x.x)), side * dot(p - b, vec2(y.y, -y.x))), side * dot(p - c, vec2(z.y, -z.x)));
}
// Turned to the right
float sword(vec2 p, float turn) {
	p = vec2(p.x * cos(turn) - p.y * sin(turn), p.x * sin(turn) + p.y * cos(turn));
	p.x = abs(p.x);
	float d = max(p.x - min(0.135, (0.9 - p.y) * 0.5), -0.25 - p.y);
	d = min(d, box(p - vec2(0.0, -0.28), vec2(0.33, 0.075)));
	return min(d, box(p - vec2(0.0, -0.58), vec2(0.075, 0.25)));
}
float shield(vec2 p) {
	return max(p.y - 0.66, length(vec2(abs(p.x) + 0.42, min(p.y - 0.24, 0.0))) - 1.06);
}
float six(vec2 p) {
	p = abs(p);
	return max(p.x * 0.8660254 + p.y * 0.5, p.y);
}
// How far outside the drawing this point is, in a circle of size 1.
float icon(int number, vec2 p) {
	float d = 9.0;
	switch (number) {
		case 2: // The head of a bull
			p.x = abs(p.x);
			d = max(p.x - mix(0.25, 0.14, clamp((0.12 - p.y) / 0.72, 0.0, 1.0)), max(p.y - 0.14, -0.62 - p.y)) * 0.9;
			float turn = atan(p.x, 0.4 - p.y);
			float horn = abs(length(p - vec2(0.0, 0.4)) - 0.44) - mix(0.15, 0.02, clamp(turn / 2.2, 0.0, 1.0));
			return min(d, max(horn, (turn - 2.2) * 0.44));
		case 3: // A skull
			p.x = abs(p.x);
			d = min(length(p - vec2(0.0, 0.13)) - 0.5, box(p - vec2(0.0, -0.44), vec2(0.22, 0.16)) - 0.05);
			d = max(d, 0.155 - length(p - vec2(0.215, 0.05)));
			d = max(d, 0.07 - length(p - vec2(0.0, -0.2)));
			return max(d, 0.03 - box(p - vec2(0.09, -0.58), vec2(0.005, 0.14)));
		case 5: // A sword
			return sword(p, 0.72);
		case 6: // Two of them, one over the other
			d = sword(p, 0.72);
			return min(d, max(sword(p, -0.72), 0.10 - d));
		case 7: // A flash of lightning
			return min(triangle(p, vec2(0.34, 0.86), vec2(-0.50, -0.10), vec2(0.16, -0.06)), triangle(p, vec2(-0.34, -0.86), vec2(0.50, 0.10), vec2(-0.16, 0.06)));
		case 8: // An eye
			d = length(vec2(p.x, abs(p.y) + 0.62)) - 1.03;
			return max(d, 0.085 - abs(length(p) - 0.25));
		case 9: // A shield with a honeycomb in it
			return max(shield(p), 0.07 - abs(six(p - vec2(0.0, 0.06)) - 0.30));
		case 10: // A star in a ring
			d = abs(length(p) - 0.66) - 0.085;
			return min(d, (pow(sqrt(abs(p.x)) + sqrt(abs(p.y)), 2.0) - 0.50) * 0.5);
		case 11: // A diamond
			d = max(max(p.y - 0.52, dot(vec2(abs(p.x) - 0.78, p.y - 0.14), vec2(0.73, 0.68))), dot(vec2(abs(p.x) - 0.78, p.y - 0.14), vec2(0.753, -0.658)));
			d = max(d, 0.045 - abs(p.y - 0.14));
			return max(d, 0.045 - line(vec2(abs(p.x), p.y), vec2(0.30, 0.14), vec2(0.0, -0.74)));
		case 12: // Angry eyes and teeth
			p.x = abs(p.x);
			d = triangle(p, vec2(0.13, 0.06), vec2(0.72, 0.56), vec2(0.62, 0.02));
			return min(d, max(abs(p.y + 0.43 - 0.34 * p.x * p.x - 0.42 * abs(fract(p.x * 2.7 + 0.5) - 0.5)) - 0.10, p.x - 0.60));
		case 13: // A bow with an arrow
			d = max(abs(length(p - vec2(0.0, -0.50)) - 0.84) - 0.075, -0.20 - p.y);
			d = min(d, line(vec2(abs(p.x), p.y), vec2(0.76, -0.18), vec2(0.0, -0.52)) - 0.04);
			d = min(d, line(p, vec2(0.0, -0.66), vec2(0.0, 0.6)) - 0.055);
			return min(d, triangle(p, vec2(0.0, 0.88), vec2(-0.25, 0.46), vec2(0.25, 0.46)));
		case 14: // A tower with a gate
			d = min(box(p - vec2(0.0, -0.22), vec2(0.42, 0.46)), box(p - vec2(0.0, 0.28), vec2(0.56, 0.12)));
			d = min(d, box(vec2(abs(abs(p.x) - 0.21) - 0.21, p.y - 0.48), vec2(0.13, 0.15)));
			return max(d, -min(length(p - vec2(0.0, -0.24)) - 0.17, box(p - vec2(0.0, -0.5), vec2(0.17, 0.26))));
		default:
			return heart(p);
	}
}

// Lays a colour over what is there.
vec4 over(vec4 below, vec3 color, float much) {
	much = clamp(much, 0.0, 1.0);
	float all = much + below.a * (1.0 - much);
	return vec4((color * much + below.rgb * below.a * (1.0 - much)) / max(all, 0.0001), all);
}

// On the way from the first one to the second one
vec4 between(vec4 a, vec4 b, float much) {
	float all = mix(a.a, b.a, much);
	return vec4(mix(a.rgb * a.a, b.rgb * b.a, much) / max(all, 0.0001), all);
}

// How far this point is from the border of its cell in a honeycomb, and which cell it is.
vec3 comb(vec2 p) {
	const vec2 STEP = vec2(1.0, 1.7320508);
	vec2 a = mod(p, STEP) - STEP * 0.5;
	vec2 b = mod(p - STEP * 0.5, STEP) - STEP * 0.5;
	vec2 c = dot(a, a) < dot(b, b) ? a : b;
	return vec3(0.5 - max(abs(c.x) * 0.5 + abs(c.y) * 0.8660254, abs(c.x)), p - c);
}
// Strokes of a letter that nobody can read, in a square from 0 to 1.
float letter(vec2 p, float which_one) {
	float d = line(p, vec2(0.5, 0.08), vec2(0.5, 0.92));
	for (int i = 0; i < 2; i++) {
		float n = which_one * 7.0 + float(i) * 3.0;
		float side = chance2(vec2(n, 1.0)) < 0.5 ? 0.0 : 1.0;
		d = min(d, line(p, vec2(0.5, 0.25 + 0.5 * chance2(vec2(n, 2.0))), vec2(mix(0.08, 0.92, side), floor(chance2(vec2(n, 3.0)) * 3.0) * 0.42 + 0.08)));
	}
	return d;
}

// What lies on the cloth around the card. `far` is how far outside the card this is.
vec4 around(float time) {
	vec2 beyond = abs(at) - vec2(0.05, 0.07) + 0.006;
	float far = length(max(beyond, 0.0)) + min(max(beyond.x, beyond.y), 0.0) - 0.006;
	vec4 out_ = vec4(0.0);
	int powers = was | shown;
	if (far < -0.002) {
		return out_;
	}
	far = max(far, 0.0);
	if ((powers & TRAMPLE) != 0) {
		float hot = lit(TRAMPLE);
		vec4 before = out_;
		// The cloth breaks before the card, and it is hot in the cracks.
		float along = atan(at.x, 0.012 - at.y) * 6.4 + own * 9.0;
		float cell = floor(along);
		float bend = (cloud(vec2(far * 330.0, cell * 7.3)) - 0.5) * 0.62 * smoothstep(0.0, 0.005, far);
		float off = abs(fract(along) - 0.5 - 0.3 * (chance(cell + own) - 0.5) - bend);
		float reach = (0.006 + 0.011 * chance(cell * 3.1 + own * 5.0)) * (1.0 + 0.6 * hot);
		float left = clamp(1.0 - far / reach, 0.0, 1.0) * smoothstep(0.012, -0.03, at.y);
		float heat = 0.42 + 0.08 * sin(time * 0.8 + cell * 2.0) + hot;
		out_ = over(out_, vec3(0.045, 0.016, 0.01), smoothstep(0.34, 0.16, off / max(left, 0.001)) * step(0.02, left) * 0.85);
		out_ = over(out_, vec3(1.5, 0.62, 0.16) * heat, smoothstep(0.15, 0.04, off / max(left, 0.001)) * step(0.02, left));
		out_ = between(before, out_, shows(TRAMPLE));
	}
	if ((powers & DEATHTOUCH) != 0) {
		float hot = lit(DEATHTOUCH);
		vec4 before = out_;
		// Poisonous mist creeps out from under it.
		float n = smoke(at * 70.0 + vec2(own * 31.0, own * 17.0) + vec2(sin(time * 0.21), cos(time * 0.17)) * 3.0);
		float reach = 0.002 + 0.0135 * n * (1.0 + 0.9 * hot);
		float deep = far / reach;
		vec3 color = mix(vec3(0.012, 0.035, 0.012), mix(vec3(0.07, 0.20, 0.03), vec3(0.45, 1.1, 0.15), hot), smoothstep(0.3, 0.95, deep) * (0.4 + 0.6 * n));
		out_ = over(out_, color, smoothstep(1.0, 0.55, deep) * 0.8);
		out_ = between(before, out_, shows(DEATHTOUCH));
	}
	if ((powers & LIFELINK) != 0) {
		float hot = lit(LIFELINK);
		vec4 before = out_;
		// Two beats and a rest, like a heart.
		float t = fract(time * 0.6 + own);
		float beat = exp(-pow((t - 0.12) * 13.0, 2.0)) + 0.7 * exp(-pow((t - 0.34) * 11.0, 2.0));
		float wave = exp(-pow((far - 0.002 - 0.02 * t) / 0.0022, 2.0)) * (1.0 - t) * hot;
		float light = pow(clamp(1.0 - far / 0.012, 0.0, 1.0), 2.0) * (0.5 + 0.08 * beat + hot);
		// Not red, which means an attack, and not gold, which means that it can be used.
		out_ = over(out_, mix(vec3(0.62, 0.34, 0.42), vec3(1.1, 0.72, 0.81), hot), light * 0.7 + wave * 0.55);
		out_ = between(before, out_, shows(LIFELINK));
	}
	if ((powers & FLYING) != 0) {
		float hot = lit(FLYING);
		vec4 before = out_;
		// Wind that runs around it, when it takes off.
		float turn = atan(at.y / 0.07, at.x / 0.05) / 6.2831853;
		for (int i = 0; i < 2; i++) {
			float f = float(i);
			float tail = fract(turn - time * (0.16 + 0.05 * f) + 0.5 * f + own);
			float line = exp(-pow((far - 0.008 - 0.006 * f - 0.0025 * sin(turn * 25.0 + time + f * 2.0)) / 0.0011, 2.0));
			out_ = over(out_, vec3(0.75, 0.9, 1.0) * 1.15, line * pow(tail, 2.5) * 0.9 * max(hot, spread));
		}
		out_ = between(before, out_, shows(FLYING));
	}
	if (lit(VIGILANCE) > 0.01) {
		float hot = lit(VIGILANCE);
		vec4 before = out_;
		float turn = atan(at.y, at.x);
		float ray = pow(0.5 + 0.5 * sin(turn * 28.0 + time * 0.8) * sin(turn * 11.0 - time * 0.5), 3.0);
		out_ = over(out_, vec3(1.3, 0.72, 0.20), max(exp(-far / 0.0018), 0.55 * exp(-far / (0.001 + 0.006 * ray))) * 0.85 * hot);
		out_ = between(before, out_, shows(VIGILANCE));
	}
	if (lit(HASTE) > 0.01) {
		float hot = lit(HASTE);
		vec4 before = out_;
		out_ = over(out_, vec3(1.7, 0.85, 0.15), 0.8 * exp(-far / 0.0035) * hot);
		out_ = between(before, out_, shows(HASTE));
	}
	if ((powers & HEXPROOF) != 0) {
		float hot = lit(HEXPROOF);
		vec4 before = out_;
		// Honeycombs that get thinner towards the outside
		vec3 cell = comb(at * 270.0);
		float here = smoothstep(0.0095 + 0.003 * hot, 0.001, far + 0.003 * chance2(cell.yz + own));
		float border = smoothstep(0.13, 0.05, cell.x);
		out_ = over(out_, vec3(0.03, 0.17, 0.15) * (1.0 + 2.0 * hot), here * 0.5);
		out_ = over(out_, mix(vec3(0.07, 0.36, 0.31), vec3(0.3, 1.5, 1.25), hot), border * here * 0.85);
		out_ = between(before, out_, shows(HEXPROOF));
	}
	if ((powers & WARD) != 0) {
		float hot = lit(WARD);
		vec4 before = out_;
		// A line, and letters that wander around the card very slowly
		float turn = atan(at.y / 0.07, at.x / 0.05) / 6.2831853;
		float along = (turn + time * 0.003) * 44.0;
		vec2 p = vec2(fract(along), (0.0108 - far) / 0.0055);
		float ink = smoothstep(0.17, 0.07, letter(p, floor(mod(along, 44.0)) + floor(own * 50.0))) * step(0.0, p.y) * step(p.y, 1.0);
		float ring = exp(-pow((far - 0.0035) / 0.0006, 2.0));
		out_ = over(out_, vec3(0.05, 0.02, 0.10), smoothstep(0.0125, 0.008, far) * (0.30 + 0.2 * hot));
		out_ = over(out_, mix(vec3(0.15, 0.09, 0.28), vec3(1.1, 0.72, 1.9), hot), max(ink, ring) * (0.75 + 0.2 * hot));
		out_ = between(before, out_, shows(WARD));
	}
	if (lit(STRIKES) > 0.01) {
		float hot = lit(STRIKES);
		vec4 before = out_;
		// Light that runs along a blade, twice for who strikes twice
		float turn = atan(at.y / 0.07, at.x / 0.05) / 6.2831853;
		float many = (powers & 32) != 0 ? 2.0 : 1.0;
		float tail = pow(fract(turn * many - time * 1.1), 5.0);
		out_ = over(out_, vec3(1.3, 1.5, 1.9), exp(-pow((far - 0.0022) / 0.0011, 2.0)) * (0.25 + tail) * hot);
		out_ = between(before, out_, shows(STRIKES));
	}
	if ((powers & INDESTRUCTIBLE) != 0) {
		float hot = lit(INDESTRUCTIBLE);
		vec4 before = out_;
		// A frame of dark steel, broader at the corners
		vec2 corner = abs(at) - vec2(0.05, 0.07);
		float wide = 0.0022 + 0.0026 * smoothstep(-0.0172, -0.0164, min(corner.x, corner.y));
		float in_ = far / wide;
		float shine = 0.5 + 0.5 * sin((at.x - at.y) * 62.0 + 1.0);
		vec3 steel = mix(vec3(0.014, 0.022, 0.036), vec3(0.10, 0.15, 0.23), shine * shine * (1.0 - in_ * 0.6));
		float gleam = exp(-pow((fract((at.x + at.y) * 2.2 - time * 0.9) - 0.5) / 0.09, 2.0));
		steel = mix(steel, vec3(1.3, 1.6, 2.0), smoothstep(0.22, 0.05, abs(in_ - 0.5)) * (0.05 + 0.5 * hot) + gleam * hot * 0.8);
		out_ = over(out_, steel, smoothstep(1.0, 0.9, in_));
		out_ = between(before, out_, shows(INDESTRUCTIBLE));
	}
	out_.a *= smoothstep(0.0255, 0.018, far);
	return out_;
}

vec4 sign_now() {
	vec2 p = vec2(at.x * 2.0 - 1.0, 1.0 - at.y * 2.0);
	float far = length(p);
	float soft = max(fwidth(far), 0.004);
	vec3 color = color_of(which);
	int power = 1 << max(which - 1, 0);
	float hot = lit(power);
	float shape = icon(which, p / 0.84) * 0.84;
	float border = smoothstep(0.76 - soft, 0.76 + soft, far);
	vec3 inside = mix(vec3(0.075, 0.055, 0.10), vec3(0.02, 0.014, 0.03), 0.5 - p.y * 0.5) + color * (0.10 + 0.5 * hot) * (1.0 - far);
	inside = mix(inside, mix(color, vec3(1.0), 0.45) * (1.0 + hot), smoothstep(soft, -soft, shape));
	// Dark again outside the ring, so that it is seen on white cards too.
	vec3 ring = mix(color * (0.72 + 0.28 * p.y + hot), vec3(0.03, 0.02, 0.05), smoothstep(0.90 - soft, 0.90 + soft, far) * 0.85);
	return vec4(mix(inside, ring, border), smoothstep(1.0, 1.0 - 2.0 * soft, far) * shows(power));
}

// Feathers in a row: `at.x` from the shoulder to the tip, `at.y` from the front to the back.
vec4 wing() {
	float along = at.x;
	float front = 0.26 * pow(1.0 - along, 2.0) + 0.10 * pow(along, 4.0);
	float feather = along * 7.0;
	float from_middle = abs(fract(feather) - 0.5) * 2.0;
	float back = mix(0.66, 1.0, sin(min(along * 1.35, 1.0) * 2.2)) - 0.16 * pow(from_middle, 2.5);
	back = mix(back, front + 0.1, smoothstep(0.72, 1.0, along));
	float soft = max(fwidth(at.y), 0.01);
	float shape = smoothstep(front - soft, front + soft, at.y) * smoothstep(back + soft, back - soft, at.y);
	float deep = clamp((at.y - front) / max(back - front, 0.01), 0.0, 1.0);
	float gap = smoothstep(0.82, 1.0, from_middle) * smoothstep(0.35, 0.8, deep);
	// Short feathers over the long ones
	float upper = smoothstep(0.5, 0.42, deep + 0.10 * pow(abs(fract(feather * 1.6) - 0.5) * 2.0, 2.0));
	vec3 color = mix(vec3(0.22, 0.38, 0.72) * (1.15 - 0.45 * from_middle), vec3(0.50, 0.66, 0.90), upper);
	color = mix(color, vec3(0.92, 0.97, 1.0), smoothstep(0.22, 0.0, deep)) * (1.0 + 0.4 * stir);
	float much = mix(0.62, 0.9, upper) * mix(0.8, 1.0, spread) * (1.0 - 0.75 * gap);
	return vec4(color, shape * much * shows(FLYING));
}

vec4 mote() {
	vec2 p = vec2(at.x * 2.0 - 1.0, 1.0 - at.y * 2.0);
	float far = length(p);
	if (which < 4) {
		float n = smoke(p * 1.7 + float(which) * 5.0 + TIME * 0.3 * moves);
		float much = smoothstep(1.0, 0.15, far + 0.5 * (n - 0.4));
		return vec4(mix(vec3(0.06, 0.2, 0.03), vec3(0.5, 1.0, 0.2), n * n * 1.6), much * 0.55 * fade);
	}
	float shape = heart(p * 1.45);
	float much = smoothstep(0.08, -0.08, shape) + 0.35 * smoothstep(0.9, 0.0, far);
	return vec4(mix(vec3(1.0, 0.30, 0.34), vec3(1.0, 0.86, 0.72), smoothstep(-0.05, -0.4, shape)) * 1.3, min(much, 1.0) * fade);
}

void fragment() {
	vec4 color;
	switch (part) {
		case 0: color = around(TIME * moves); break;
		case 1: color = sign_now(); break;
		case 2: color = wing(); break;
		default: color = mote(); break;
	}
	ALBEDO = color.rgb;
	ALPHA = color.a * seen;
}"
## So many signs fit on the edge of a card.
const MOST := 6
## The first sign lies below the name, and the others follow.
const FIRST := Vector3(-Card3D.WIDTH / 2 + 0.0035, Card3D.THICKNESS + 0.0019, -Card3D.HEIGHT / 2 + 0.0285)
const STEP := 0.0192
## How far what is around a card reaches over its edge.
const AROUND := 0.026

static var _mesh: ArrayMesh
static var _paint: ShaderMaterial

## How long it waits before signs come and go, so that nothing flickers while steps without a decision pass by.
const WAITS := 0.3

## All keywords of the card, those that may show in this step, those that matter for a moment, and those that are to be seen.
var _powers := 0
var _allowed := CardPowers.ALWAYS
var _about := 0
var _shown := 0
var _pointed := false
var _opened: Tween
var _stirred: Tween
var _waiting: Tween
var _changing: Tween


func _init() -> void:
	mesh = _sheets()
	material_override = _material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Not in what shiny things reflect, because it moves. See Look._reflections.
	layers = 2
	# The graphics card moves things out of the mesh: wings, and what rises.
	custom_aabb = AABB(Vector3(-0.2, -0.03, -0.14), Vector3(0.4, 0.18, 0.28))
	set_instance_shader_parameter("own", randf())


## For all of them at once: 0 nothing, 1 the signs and wings, 2 also what is around the cards; and whether they move.
static func use(level: int, moves: bool) -> void:
	_material().set_shader_parameter("level", level)
	_material().set_shader_parameter("moves", 1.0 if moves else 0.0)


## The signs turn to where we look from, in radians around the table.
static func face(turn: float) -> void:
	_material().set_shader_parameter("facing", turn)


## The keywords of the card, see CardPowers. Each sign keeps its place while others come and go.
func show_for(powers: int) -> void:
	if powers == _powers:
		return
	_powers = powers
	var signs := 0
	# The wings say that it flies, and the highest place is theirs. Then what always shows, and then all others.
	var count := 1 if powers & CardPowers.FLYING else 0
	for first: bool in [true, false]:
		for number in range(2, CardPowers.BITS.size() + 1):
			var power := 1 << (number - 1)
			if powers & power and (power & CardPowers.ALWAYS != 0) == first and count < MOST:
				signs |= number << (count * 5)
				count += 1
	set_instance_shader_parameter("signs", signs)
	_turn()


## Which keywords may show in this step of the game.
func allow(powers: int) -> void:
	if powers == _allowed:
		return
	_allowed = powers
	if _waiting:
		_waiting.kill()
	if not is_inside_tree():
		_turn()
		return
	_waiting = create_tween()
	_waiting.tween_callback(_turn).set_delay(WAITS)


## While somebody points at the card, it shows all that it has.
func point(on: bool) -> void:
	_pointed = on
	_turn()


## Lets signs come and go, if others are to be seen now.
func _turn() -> void:
	var now := _powers if _pointed else _powers & (_allowed | _about)
	visible = now | _shown != 0 and _powers != 0
	if now == _shown:
		return
	set_instance_shader_parameter("was", _shown & _powers)
	set_instance_shader_parameter("shown", now)
	_shown = now
	if _changing:
		_changing.kill()
	if not is_inside_tree():
		set_instance_shader_parameter("change", 1.0)
		return
	_changing = create_tween()
	_changing.tween_method(func(much: float) -> void: set_instance_shader_parameter("change", much), 0.0, 1.0, 0.25)
	_changing.tween_callback(func() -> void: visible = _shown != 0)


func fade(on: bool) -> void:
	set_instance_shader_parameter("seen", 0.4 if on else 1.0)


## These keywords matter now: their signs glow for a moment, also if they do not show otherwise.
func stir(powers: int, wait := 0.0) -> void:
	_about |= powers & _powers
	set_instance_shader_parameter("about", _about)
	_turn()
	_stirred = _swell(_stirred, "stir", wait, 0.12, 0.25, 0.7)
	_stirred.tween_callback(func() -> void:
		_about = 0
		_turn())


## The wings open wide, beat a few times and fold again.
func open_wings(wait := 0.0, seconds := 0.75) -> void:
	_opened = _swell(_opened, "spread", wait, 0.22, seconds, 0.4)


func _swell(before: Tween, what: String, wait: float, rise: float, stay: float, fall: float) -> Tween:
	if before:
		before.kill()
	var put := func(much: float) -> void: set_instance_shader_parameter(what, much)
	var out := create_tween()
	out.tween_method(put, 0.0, 1.0, rise).set_delay(wait).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	out.tween_method(put, 1.0, 0.0, fall).set_delay(stay).set_trans(Tween.TRANS_SINE)
	return out


static func _material() -> ShaderMaterial:
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = Shader.new()
		_paint.shader.code = CODE
		# Over the light around cards that can be used, and below the words.
		_paint.render_priority = 1
	return _paint


## UV2 says what a sheet is, and which one of its kind. Later ones are drawn over earlier ones.
static func _sheets() -> ArrayMesh:
	if _mesh:
		return _mesh
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A frame on the cloth around the card, without what the card covers anyway.
	var inner := Vector2(Card3D.WIDTH, Card3D.HEIGHT) / 2 - Vector2.ONE * 0.003
	var outer := Vector2(Card3D.WIDTH, Card3D.HEIGHT) / 2 + Vector2.ONE * AROUND
	const CORNERS: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in 4:
		var a := CORNERS[i]
		var b := CORNERS[(i + 1) % 4]
		for p: Vector2 in [a * outer, b * outer, b * inner, a * outer, b * inner, a * inner]:
			_point(tool, 0, 0, Vector2.ZERO, Vector3(p.x, -0.0003, p.y))
	for i in MOST:
		_sheet(tool, 1, i, 1, FIRST + Vector3(0, 0, STEP * i))
	for i in 2:
		_sheet(tool, 2, i, 5)
	for i in 8:
		_sheet(tool, 3, i, 1)
	_mesh = tool.commit()
	return _mesh


## A sheet with so many parts side by side, so that it can bend.
static func _sheet(tool: SurfaceTool, part: int, which: int, parts: int, at := Vector3.ZERO) -> void:
	for i in parts:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			_point(tool, part, which, Vector2((i + corner.x) / parts, corner.y), at)


static func _point(tool: SurfaceTool, part: int, which: int, uv: Vector2, at: Vector3) -> void:
	tool.set_uv(uv)
	tool.set_uv2(Vector2(part, which))
	tool.add_vertex(at)
