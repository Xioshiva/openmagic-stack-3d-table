shader_type canvas_item;
// Letters of gold. Their shadow and outline are dark and stay as they are.
uniform float high = 42.0;
varying float down;
varying float at;

void vertex() {
	down = VERTEX.y;
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).x;
}

void fragment() {
	float k = clamp(down / high, 0.0, 1.0);
	vec3 foil = k < 0.55 ? mix(vec3(1.0, 0.97, 0.86), vec3(0.97, 0.76, 0.42), smoothstep(0.2, 0.55, k)) : mix(vec3(0.80, 0.47, 0.20), vec3(1.0, 0.86, 0.56), smoothstep(0.55, 0.9, k));
	float sweep = (fract((at + down) / 900.0 - TIME * 0.11) - 0.5) * 22.0;
	foil += exp(-sweep * sweep) * vec3(0.45, 0.4, 0.3);
	COLOR.rgb = mix(COLOR.rgb, foil, smoothstep(0.45, 0.7, COLOR.r));
}
