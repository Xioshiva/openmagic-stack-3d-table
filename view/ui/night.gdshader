shader_type canvas_item;
// Behind the options: the table far away and out of focus, a night with stars and mist, and a golden astrolabe that turns.
uniform sampler2D table : hint_screen_texture, repeat_disable, filter_linear_mipmap;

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

// A line at this distance, one pixel wide or a little more.
float line(float far, float wide, float dot) {
	return smoothstep(wide + dot, wide, abs(far));
}

// One ring with `marks` around it. `turn` is from 0 to 1.
float ring(float far, float turn, float radius, float marks, float dot) {
	float out_of = far - radius;
	float all = line(out_of, 0.0007, dot) + 0.6 * line(out_of - 0.012, 0.0003, dot);
	float at = (fract(turn * marks) - 0.5) / marks * 6.2831853 * radius;
	float long_one = step(fract(floor(turn * marks) / 5.0), 0.1);
	all += line(at, 0.0005, dot) * step(-0.012 - 0.01 * long_one, out_of) * step(out_of, 0.0) * (0.5 + 0.5 * long_one);
	return min(all, 1.0);
}

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (SCREEN_UV - vec2(0.5)) * vec2(size.x / size.y, 1.0);
	float dot = 1.2 / size.y;

	vec3 behind = vec3(0.0);
	for (int i = 0; i < 12; i++) {
		float turn = float(i) * 2.399963;
		vec2 off = vec2(cos(turn), sin(turn)) * sqrt((float(i) + 0.5) / 12.0) * 0.035;
		behind += textureLod(table, SCREEN_UV + off * vec2(size.y / size.x, 1.0), 4.0).rgb;
	}
	behind /= 12.0;
	vec3 night = mix(vec3(0.030, 0.036, 0.105), vec3(0.062, 0.040, 0.128), smoothstep(-0.5, 0.5, p.y));
	vec3 color = night + behind * vec3(0.17, 0.17, 0.23);
	float mist = soft(p * 3.1 + vec2(TIME * 0.012, 0.0)) * soft(p * 7.3 - vec2(TIME * 0.009, TIME * 0.006));
	color += mist * vec3(0.045, 0.030, 0.085);

	for (int i = 0; i < 2; i++) {
		float wide = i == 0 ? 0.034 : 0.021;
		vec2 grid = p / wide + float(i) * 7.3 + 90.0;
		vec2 cell = floor(grid);
		vec2 off = (fract(grid) - 0.5 - (vec2(chance(cell), chance(cell + 9.0)) - 0.5) * 0.7) * wide;
		float bright = step(0.88, chance(cell + 3.0)) * (0.5 + 0.5 * sin(TIME * (0.6 + chance(cell + 5.0)) + chance(cell) * 40.0));
		color += bright * (i == 0 ? 0.5 : 0.25) * smoothstep(0.0017, 0.0003, length(off)) * vec3(1.0, 0.93, 0.8);
	}

	// The astrolabe rises behind the lower edge.
	vec2 q = p - vec2(0.0, 0.62);
	float far = length(q);
	float turn = atan(q.y, q.x) / 6.2831853 + 0.5;
	float gold = ring(far, fract(turn + TIME * 0.0011), 0.98, 180.0, dot) + ring(far, fract(turn - TIME * 0.0017), 0.80, 120.0, dot)
			+ ring(far, fract(turn + TIME * 0.0026), 0.56, 60.0, dot);
	// A ring that is not in the middle of the others, as on a real one.
	vec2 aside = q - vec2(cos(TIME * 0.013), sin(TIME * 0.013)) * 0.12;
	gold += 0.8 * line(length(aside) - 0.68, 0.0006, dot);
	color += min(gold, 1.0) * vec3(0.95, 0.72, 0.40) * 0.17 * smoothstep(0.62, -0.35, abs(p.x) - 0.45 * size.x / size.y + 0.35);

	color *= 1.0 - 0.45 * smoothstep(0.35, 1.05, length(p * vec2(0.62, 1.0)));
	COLOR = vec4(color, COLOR.a);
}
