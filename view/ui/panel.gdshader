shader_type canvas_item;
// For frames: stars far behind the glass, and a glint that wanders over the gold.
varying vec2 at;

// `p` are whole numbers. Whole numbers inside as well, because every pixel around a cell has to get the same.
float chance(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334677u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334677u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float(n >> 8u) / 16777216.0;
}

float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(chance(i), chance(i + vec2(1.0, 0.0)), f.x), mix(chance(i + vec2(0.0, 1.0)), chance(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float gold = smoothstep(0.12, 0.4, COLOR.r - COLOR.b);
	float sweep = (fract((at.x + at.y * 0.6) / 1700.0 - TIME * 0.07) - 0.5) * 30.0;
	COLOR.rgb += gold * exp(-sweep * sweep) * vec3(0.8, 0.7, 0.5);
	float night = smoothstep(0.03, 0.09, COLOR.b - COLOR.r) * (1.0 - smoothstep(0.16, 0.3, COLOR.g));
	float mist = soft(at / 150.0 + vec2(TIME * 0.02, 0.0)) * soft(at / 67.0 - vec2(0.0, TIME * 0.015));
	COLOR.rgb += night * mist * vec3(0.10, 0.04, 0.17);
	for (int i = 0; i < 2; i++) {
		vec2 grid = at / (i == 0 ? 31.0 : 19.0) + float(i) * 7.3;
		vec2 cell = floor(grid);
		vec2 off = (fract(grid) - 0.5 - (vec2(chance(cell), chance(cell + 9.0)) - 0.5) * 0.7) * (i == 0 ? 31.0 : 19.0);
		float bright = step(0.86, chance(cell + 3.0)) * (0.5 + 0.5 * sin(TIME * (0.8 + chance(cell + 5.0)) + chance(cell) * 40.0));
		COLOR.rgb += night * bright * (i == 0 ? 0.55 : 0.28) * smoothstep(1.5, 0.2, length(off)) * vec3(1.0, 0.93, 0.8);
	}
}
