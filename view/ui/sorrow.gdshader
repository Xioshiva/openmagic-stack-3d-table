shader_type canvas_item;
// The round picture of somebody who is out of the game: within its ring the face hangs to one side, sobs and loses its
// colours, and tears run down.

// From 0 to 1, how sad it is, and how many tears have fallen so far.
uniform float sorrow = 0.0;
uniform float tears = 0.0;

const float RING = 0.425;

// In fragment(), COLOR has the picture in it already.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

// How far from the middle of a tear this is, where 1 is its edge: round below, with a point above.
float drop(vec2 p) {
	if (p.y >= 0.0) {
		return length(p);
	}
	float up = 1.0 + p.y / 2.3;
	return up > 0.0 ? abs(p.x) / pow(up, 1.25) : 10.0;
}

void fragment() {
	vec2 from = UV - 0.5;
	float within = 1.0 - smoothstep(RING - 0.006, RING, length(from));
	if (within > 0.0) {
		float turn = sorrow * (0.3 + 0.022 * sin(tears * 31.4159));
		from = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * from;
		from.y -= sorrow * 0.03;
	}
	vec4 color = texture(TEXTURE, from + 0.5);
	float grey = dot(color.rgb, vec3(0.3, 0.59, 0.11));
	color.rgb = mix(color.rgb, vec3(grey) * vec3(0.82, 0.95, 1.2), sorrow * 0.72 * within);
	float way = fract(tears);
	bool left = mod(floor(tears), 2.0) < 1.0;
	float size = 0.05 * smoothstep(0.0, 0.25, way) * (1.0 - smoothstep(0.88, 1.0, way));
	vec2 at = (UV - vec2(left ? 0.37 : 0.63, mix(0.5, 0.84, way * way))) / max(size, 0.0001);
	float far = drop(at);
	float soft = clamp(fwidth(far), 0.02, 0.4);
	vec3 water = mix(vec3(0.42, 0.78, 1.0), vec3(1.0), 1.0 - smoothstep(0.15, 0.5, length(at + vec2(0.3, -0.1))));
	color.rgb = mix(color.rgb, water, (1.0 - smoothstep(1.0 - soft, 1.0 + soft, far)) * step(0.002, size) * 0.95);
	COLOR = color * tint;
}
