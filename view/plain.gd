class_name Plain
## The views straight down are for reading: cards on plain areas, without the room, the island and everybody around it. Here is
## the light for that, and how the areas are painted. Main hides the rest, and TableView lays out the cards.

const GROUND := Color("0f121b")
## The part of a player who is out.
const OUT := Color("50535c")

## An area of one player, or the place of a pile. Nothing on it shines or has a pattern.
const AREA := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
instance uniform vec2 size = vec2(0.1, 0.1);
instance uniform vec4 color : source_color = vec4(1.0);
instance uniform float lit = 0.0;
// 0: a player's area, otherwise which pile, see Places
instance uniform float sign_of = 0.0;
varying vec2 at;
void vertex() { at = VERTEX.xz; }
" + Places.DRAWN + "
void fragment() {
	bool area = sign_of < 0.5;
	float round = area ? 0.02 : 0.008;
	float far = box(at, size * 0.5, round);
	float soft = max(length(fwidth(at)) * 0.7, 0.00005);
	float wide = area ? mix(0.0022, 0.0065, lit) : 0.0016;
	float line = smoothstep(wide + soft, wide - soft, -far);
	float mark = 0.0;
	if (!area) {
		float reach = size.x * 0.24;
		mark = smoothstep(soft, -soft, drawn(at / reach) * reach - 0.0012) * 0.55;
	}
	// The plain renderer for old graphics cards leaves colors as they are in files, for drawing without lights.
	vec3 own = OUTPUT_IS_SRGB ? pow(color.rgb, vec3(2.2)) : color.rgb;
	vec3 grey = vec3(dot(own, vec3(0.3, 0.55, 0.15)));
	vec3 ground = mix(grey, own, 0.85) * (area ? mix(0.07, 0.24, lit) : 0.05) + vec3(0.005, 0.006, 0.01);
	vec3 edge = own * (area ? mix(0.28, 1.0, lit) : 0.22);
	vec3 shown = mix(ground, edge, max(line, mark));
	ALBEDO = OUTPUT_IS_SRGB ? pow(shown, vec3(1.0 / 2.2)) : shown;
	ALPHA = smoothstep(soft, -soft, far);
}"


## Even light without lamps. Pictures on cards look like the files they come from.
static func light() -> Environment:
	var out := Environment.new()
	out.background_mode = Environment.BG_COLOR
	out.background_color = GROUND
	out.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	out.ambient_light_color = Color.WHITE
	out.ambient_light_energy = 0.5
	out.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	out.tonemap_exposure = 0.92
	return out
