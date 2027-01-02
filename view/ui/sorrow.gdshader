shader_type canvas_item;
// The picture of somebody who is out of the game: the face hangs to one side and loses its colours, and tears run down.

// From 0 to 1, how sad it is, and how many tears have fallen so far.
uniform float sorrow = 0.0;
uniform float tears = 0.0;

float drop(vec2 p) {
	// Round below, with a point above
	float wide = p.y > 0.0 ? 1.0 : max(1.0 + p.y * 0.42, 0.0);
	return length(vec2(p.x / max(wide, 0.001), p.y > 0.0 ? p.y : p.y * 0.42));
}

void fragment() {
	vec2 from = UV - 0.5;
	float turn = sorrow * 0.3;
	from = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * from;
	vec4 color = texture(TEXTURE, from + 0.5);
	float grey = dot(color.rgb, vec3(0.3, 0.59, 0.11));
	color.rgb = mix(color.rgb, vec3(grey) * vec3(0.62, 0.7, 0.88), sorrow * 0.85);
	float way = fract(tears);
	bool left = mod(floor(tears), 2.0) < 1.0;
	vec2 at = vec2(left ? 0.36 : 0.62, mix(0.5, 0.86, way * way));
	float size = 0.062 * smoothstep(0.0, 0.25, way) * smoothstep(1.0, 0.85, way);
	if (size > 0.002) {
		float far = drop((UV - at) / size);
		float soft = fwidth(far);
		vec3 water = mix(vec3(0.45, 0.8, 1.0), vec3(1.0), smoothstep(0.55, 0.2, length((UV - at) / size + vec2(0.3, 0.1))));
		color.rgb = mix(color.rgb, water, smoothstep(1.0 + soft, 1.0 - soft, far) * color.a);
	}
	COLOR = color * COLOR;
}
