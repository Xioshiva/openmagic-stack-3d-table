class_name Curtain
extends CanvasLayer
## Hides what is not ready to be seen: a night sky while the room is built, or the last picture before
## something changes. Then it burns away from the middle.

const CODE := "
shader_type canvas_item;
uniform sampler2D was : filter_linear;
uniform bool has_picture = false;
uniform float gone = 0.0;
uniform float done = 0.0;
uniform float shape = 1.7;
float chance(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(chance(i), chance(i + vec2(1, 0)), f.x), mix(chance(i + vec2(0, 1)), chance(i + vec2(1, 1)), f.x), f.y);
}
float smoke(vec2 p) { return soft(p) * 0.5 + soft(p * 2.1 + 7.0) * 0.3 + soft(p * 4.3 + 3.0) * 0.2; }
vec3 night(vec2 p) {
	vec3 sky = mix(vec3(0.010, 0.016, 0.040), vec3(0.055, 0.030, 0.095), smoke(p * 1.6 + TIME * 0.02));
	sky += vec3(0.0, 0.05, 0.07) * pow(smoke(p * 2.3 - TIME * 0.015 + 20.0), 3.0);
	for (int i = 0; i < 2; i++) {
		vec2 grid = p * (26.0 + 22.0 * float(i));
		vec2 cell = floor(grid);
		vec2 at = fract(grid) - 0.5 - (vec2(chance(cell), chance(cell + 9.0)) - 0.5) * 0.6;
		float bright = step(0.86, chance(cell + 3.0)) * (0.55 + 0.45 * sin(TIME * 2.0 + chance(cell) * 40.0));
		sky += vec3(1.0, 0.93, 0.8) * bright * smoothstep(0.10, 0.0, length(at));
	}
	// A ring that fills with light, around a moon
	float far = length(p);
	float turn = fract(atan(p.x, -p.y) / 6.2831853 + 1.0);
	float ring = smoothstep(0.0035, 0.0015, abs(far - 0.115));
	float full = step(turn, done);
	sky += vec3(1.0, 0.72, 0.32) * ring * mix(0.10, 1.0, full);
	sky += vec3(1.0, 0.55, 0.2) * full * exp(-abs(far - 0.115) * 90.0) * 0.4;
	float notch = smoothstep(0.006, 0.003, abs(far - 0.135)) * smoothstep(0.30, 0.22, abs(fract(turn * 24.0) - 0.5));
	sky += vec3(0.9, 0.65, 0.3) * notch * mix(0.08, 0.6, full);
	float moon = smoothstep(0.062, 0.060, far) * smoothstep(0.054, 0.056, length(p - vec2(0.026, -0.012)));
	return sky + vec3(1.0, 0.86, 0.58) * moon * 0.85;
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(shape, 1.0);
	vec3 color = has_picture ? texture(was, UV).rgb : night(p + vec2(0.0, 0.05));
	float reach = length(p) * 0.75 + (smoke(p * 5.0) - 0.5) * 0.42 + 0.12;
	float edge = reach - gone * (0.75 * length(vec2(shape, 1.0)) * 0.5 + 0.5);
	float burnt = smoothstep(0.16, 0.0, edge) * step(0.001, gone);
	color = mix(color, color * vec3(0.35, 0.16, 0.08), burnt * 0.9);
	color += vec3(1.0, 0.42, 0.10) * pow(burnt, 3.0) * 1.3 + vec3(1.0, 0.85, 0.5) * pow(burnt, 14.0);
	COLOR = vec4(color, smoothstep(-0.006, 0.006, edge));
}"

var _sheet := ColorRect.new()
var _paint := ShaderMaterial.new()
var _words := Style.label("", 24, Style.GOLD, true)
var _move: Tween


func _init() -> void:
	layer = 90
	_paint.shader = Shader.new()
	_paint.shader.code = CODE
	_sheet.material = _paint
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_words.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_words.offset_top = 150
	add_child(_words)
	Polish.gild(_words)
	visible = false


## Closes at once: a night sky with these words, and a ring that `show_done` fills.
func close(text := "") -> void:
	_close(text, null)


## Keeps the picture that is on the screen now, so that the next one can come out from under it.
func hold(text := "") -> void:
	# Without a screen there is no picture.
	var now := get_viewport().get_texture().get_image() if DisplayServer.get_name() != "headless" else null
	_close(text, ImageTexture.create_from_image(now) if now and not now.is_empty() else null)


func _close(text: String, picture: Texture2D) -> void:
	if _move:
		_move.kill()
	var window := get_viewport().get_visible_rect().size
	_paint.set_shader_parameter("shape", window.aspect())
	_paint.set_shader_parameter("was", picture)
	_paint.set_shader_parameter("has_picture", picture != null)
	_paint.set_shader_parameter("gone", 0.0)
	show_done(0)
	_words.text = text
	_words.modulate.a = 1
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true


## From 0 to 1, how much is ready.
func show_done(how_much: float) -> void:
	_paint.set_shader_parameter("done", how_much)


## Burns away, once what is behind it has been drawn a few times. The first pictures take long.
func open(seconds := 1.1) -> void:
	if not visible:
		return
	for i in 4:
		await get_tree().process_frame
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_move = create_tween()
	_move.tween_property(_words, "modulate:a", 0.0, 0.15)
	_move.parallel().tween_method(func(t: float) -> void: _paint.set_shader_parameter("gone", t), 0.0, 1.0, seconds)
	_move.tween_callback(func() -> void:
		visible = false
		_paint.set_shader_parameter("was", null))
