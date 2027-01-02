class_name Effects
extends Node3D
## Short things to see when something happens: numbers that rise, sparks, a puff of dust.
## Also the slow ones that belong to a room: embers over a fire and dust in the light.

## How many short effects there may be at once. A fast game would pile them up otherwise.
const MOST := 10

## Off: only the numbers, which tell what happened.
var strong := true

var _bursts := 0
var _flash: OmniLight3D
var _flash_move: Tween

static var _digits := Style.numbers()
static var _speck: QuadMesh
static var _streak: QuadMesh
static var _streak_paint: Shader
static var _ring_paint: Shader
static var _splash_paint: Shader
static var _dot: GradientTexture2D
## One burst of each kind, so that there is always somebody who uses these materials. Godot throws the shader of a
## material away with the last one of its kind, and would make it anew for the next burst, which takes longer than a picture.
static var _kept := {}


## A number that pops up and rises, such as "-3".
func number(text: String, color: Color, at: Vector3, size := 1.0) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = _digits
	label.font_size = 96
	label.pixel_size = 0.0011 * size
	label.outline_size = 26
	label.modulate = color
	label.outline_modulate = Color("15121a")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 6
	label.outline_render_priority = 5
	label.shaded = false
	# Beside the numbers that are still there, not on top of them.
	var others := get_children().filter(func(n: Node) -> bool: return n is Label3D and not n.is_queued_for_deletion())
	var beside := others.filter(func(n: Node) -> bool: return n.get_meta("at").distance_to(at) < 0.1).size() % 4
	if others.size() >= MOST * 2:
		others[0].queue_free()
	label.set_meta("at", at)
	label.position = at + Vector3(0.1 * size * beside, 0.05, 0)
	label.scale = Vector3.ONE * 0.3
	if text.begins_with("-"):
		label.add_child(_splash(color, text.length(), size))
		label.modulate = Color("fff3e0")
	add_child(label)
	var move := create_tween().set_parallel()
	move.tween_property(label, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move.tween_property(label, "position:y", label.position.y + 0.13, 1.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	move.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.85)
	move.tween_property(label, "outline_modulate:a", 0.0, 0.4).set_delay(0.85)
	move.chain().tween_callback(label.queue_free)


## A burst with points behind a number that hurts. It always looks at the camera, like the number.
func _splash(color: Color, wide: int, size: float) -> MeshInstance3D:
	if not _splash_paint:
		_splash_paint = Shader.new()
		_splash_paint.code = "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_test_disabled, depth_draw_never;
uniform vec4 color : source_color;
uniform float seed;
uniform float fade = 1.0;
void vertex() {
	float big = length(MODEL_MATRIX[0].xyz);
	vec4 middle = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	POSITION = PROJECTION_MATRIX * (middle + vec4(VERTEX.xy * big, 0.0, 0.0));
}
float chance(float n) { return fract(sin(n * 78.233 + seed) * 43758.5453); }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float far = length(p);
	float turn = (atan(p.y, p.x) / 6.2831853 + 0.5) * 13.0;
	float point = floor(turn);
	float along = abs(fract(turn) - 0.5) * 2.0;
	float reach = mix(0.5 + 0.08 * chance(point), 0.74 + 0.24 * chance(point + 20.0), pow(1.0 - along, 1.5));
	float soft = fwidth(far) * 1.2;
	float shape = smoothstep(reach + soft, reach - soft, far);
	float inner = smoothstep(reach - 0.09 + soft, reach - 0.09 - soft, far);
	vec3 deep = color.rgb * vec3(0.42, 0.16, 0.2);
	vec3 body = mix(color.rgb * vec3(1.0, 0.62, 0.5), deep, smoothstep(0.1, 0.75, far));
	ALBEDO = mix(vec3(0.03, 0.008, 0.015), body, inner);
	ALPHA = shape * fade;
}"
	var paint := ShaderMaterial.new()
	paint.shader = _splash_paint
	paint.set_shader_parameter("color", color)
	paint.set_shader_parameter("seed", randf() * 10)
	paint.render_priority = 4
	var out := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2(0.13 + 0.045 * wide, 0.23) * size
	out.mesh = sheet
	out.material_override = paint
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.extra_cull_margin = 0.2
	create_tween().tween_method(func(t: float) -> void: paint.set_shader_parameter("fade", t), 1.0, 0.0, 0.4).set_delay(0.8)
	return out


## Something with this much weight, from 0 to 1, came down on the cloth.
func land(at: Vector3, wide: float, weight: float) -> void:
	puff(at, wide, weight)
	if weight > 0.45:
		sparks(at, Color("ffd9a0"), roundi(8 + 20 * weight), 0.3 + 0.4 * weight, 0.009, 0.35)


## Glowing sparks that fly apart. Many of them mean something big: that also flashes and sends a ring
## over the cloth.
func sparks(at: Vector3, color: Color, count := 18, speed := 0.55, size := 0.012, light := 1.0) -> void:
	if not strong or _bursts >= MOST:
		return
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3.UP
	how.spread = 75
	how.initial_velocity_min = speed * 0.35
	how.initial_velocity_max = speed
	how.gravity = Vector3(0, -1.1, 0)
	how.damping_min = 0.4
	how.damping_max = 0.9
	how.scale_min = 0.4
	how.scale_curve = _falling()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	how.emission_sphere_radius = 0.025
	# Hot at first, then in their own colour.
	var cooling := Gradient.new()
	cooling.set_color(0, Color.WHITE)
	cooling.set_color(1, Color(1, 1, 1, 0))
	cooling.add_point(0.6, Color(1, 1, 1, 0.9))
	how.color_ramp = GradientTexture1D.new()
	(how.color_ramp as GradientTexture1D).gradient = cooling
	var out := _once("sparks", at, how, _streaks(color), count, 0.75, size)
	# Long and thin, along the way they fly
	out.draw_pass_1 = _streak
	out.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	if count >= 24:
		var power := minf(count / 44.0, 1.0)
		_shine(at, color, power * light)
		if at.y < Look.TABLE_HEIGHT + 0.12:
			_ring(at, color, power)


## Dust from the cloth, around something that landed on it.
func puff(at: Vector3, wide := 0.08, weight := 0.2) -> void:
	if not strong or _bursts >= MOST:
		return
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3.UP
	how.spread = 180
	how.flatness = 0.92
	how.initial_velocity_min = 0.05 + 0.1 * weight
	how.initial_velocity_max = 0.12 + 0.3 * weight
	how.gravity = Vector3(0, 0.03, 0)
	how.damping_min = 0.2
	how.damping_max = 0.3
	how.scale_min = 0.5
	how.scale_curve = _falling()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	how.emission_ring_axis = Vector3.UP
	how.emission_ring_radius = wide
	how.emission_ring_inner_radius = wide * 0.7
	how.emission_ring_height = 0.004
	_once("puff", at, how, _paint(Color(0.78, 0.83, 0.78, 0.12 + 0.2 * weight), 1.0, false), roundi(12 + 20 * weight), 0.65 + 0.3 * weight, 0.045 + 0.03 * weight)


## Golden specks that rise all around somebody who has come, and go out above them.
func glory(at: Vector3, wide: float, color: Color) -> void:
	if not strong or _bursts >= MOST:
		return
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3.UP
	how.spread = 12
	how.initial_velocity_min = 0.08
	how.initial_velocity_max = 0.3
	how.gravity = Vector3(0, 0.05, 0)
	how.scale_min = 0.35
	how.alpha_curve = _swell()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	how.emission_ring_axis = Vector3.UP
	how.emission_ring_radius = wide
	how.emission_ring_inner_radius = wide * 0.75
	how.emission_ring_height = 0.01
	_once("glory", at, how, _paint(color, 2.2, true), 34, 1.3, 0.0085).explosiveness = 0.7


## Feathers that burst from something that takes off, and then sail down.
func feathers(at: Vector3, picture: Texture2D, count := 9) -> void:
	if not strong or _bursts >= MOST:
		return
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3.UP
	how.spread = 80
	how.initial_velocity_min = 0.25
	how.initial_velocity_max = 0.6
	how.gravity = Vector3(0, -0.22, 0)
	how.damping_min = 0.5
	how.damping_max = 0.8
	how.angle_min = -180
	how.angle_max = 180
	how.angular_velocity_min = -110
	how.angular_velocity_max = 110
	how.scale_min = 0.6
	how.scale_curve = _falling()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	how.emission_sphere_radius = 0.05
	var paint := _paint(Color("dcefff"), 1.15, false)
	paint.albedo_texture = picture
	_once("feathers", at, how, paint, count, 1.5, 0.05).draw_pass_1 = _plume()
	_ring(at, Color("9fd0ff"), 0.45)


## A feather is twice as long as it is wide.
static func _plume() -> QuadMesh:
	var out := QuadMesh.new()
	out.size = Vector2(0.5, 1.0)
	return out


## Poisonous smoke that rises from a card.
func fumes(at: Vector3) -> void:
	if not strong or _bursts >= MOST:
		return
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3.UP
	how.spread = 30
	how.initial_velocity_min = 0.03
	how.initial_velocity_max = 0.12
	how.gravity = Vector3(0, 0.05, 0)
	how.scale_min = 0.5
	how.alpha_curve = _swell()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = Vector3(0.045, 0.004, 0.06)
	_once("fumes", at, how, _paint(Color(0.30, 0.62, 0.12, 0.3), 1.0, false), 16, 1.1, 0.06).explosiveness = 0.5


## What rises from a flame that just went out.
func smoke(at: Vector3) -> void:
	if not strong or _bursts >= MOST:
		return
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3.UP
	how.spread = 7
	how.initial_velocity_min = 0.07
	how.initial_velocity_max = 0.11
	how.gravity = Vector3(0, 0.015, 0)
	how.turbulence_enabled = true
	how.turbulence_noise_strength = 0.35
	how.turbulence_noise_scale = 2.2
	how.scale_min = 0.6
	how.scale_curve = _curve([Vector2(0, 0.25), Vector2(1, 1)])
	how.alpha_curve = _swell()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	how.emission_sphere_radius = 0.008
	_once("smoke", at, how, _paint(Color(0.72, 0.74, 0.8, 0.34), 1.0, false), 30, 2.8, 0.075).explosiveness = 0.0


## Pebbles and dust that jump out of a crack.
func rubble(at: Vector3) -> void:
	puff(at, 0.05, 0.5)
	sparks(at, Color("ffa24d"), 12, 0.5, 0.008)


## One lamp for all flashes. A new one takes it over.
func _shine(at: Vector3, color: Color, power: float) -> void:
	if not _flash:
		_flash = OmniLight3D.new()
		_flash.omni_range = 1.3
		_flash.omni_attenuation = 1.4
		add_child(_flash)
	if _flash_move:
		_flash_move.kill()
	_flash.light_color = color.lerp(Color.WHITE, 0.25)
	_flash.position = at + Vector3(0, 0.12, 0)
	_flash.light_energy = 1.6 * power
	_flash.show()
	_flash_move = create_tween()
	_flash_move.tween_property(_flash, "light_energy", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_flash_move.tween_callback(_flash.hide)


## A ring that runs over the cloth.
func _ring(at: Vector3, color: Color, power: float) -> void:
	if not _ring_paint:
		_ring_paint = Shader.new()
		_ring_paint.code = "
shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never;
uniform vec4 color : source_color;
instance uniform float t = 0.0;
void fragment() {
	float far = length(UV - 0.5) * 2.0;
	float place = 1.0 - pow(1.0 - t, 2.2);
	float wide = mix(0.16, 0.05, t);
	float ring = exp(-pow((far - place * 0.92) / wide, 2.0));
	ALBEDO = color.rgb * 1.6;
	ALPHA = ring * pow(1.0 - t, 1.5) * step(far, 1.0) * 0.8;
}"
	var paint := ShaderMaterial.new()
	paint.shader = _ring_paint
	paint.set_shader_parameter("color", color)
	paint.render_priority = 1
	var out := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * lerpf(0.3, 0.62, power)
	out.mesh = sheet
	out.material_override = paint
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.position = Vector3(at.x, Look.TABLE_HEIGHT + 0.004, at.z)
	add_child(out)
	var move := create_tween()
	move.tween_method(func(t: float) -> void: out.set_instance_shader_parameter("t", t), 0.0, 1.0, 0.55)
	move.tween_callback(out.queue_free)


func _once(what: String, at: Vector3, how: ParticleProcessMaterial, paint: Material, count: int, seconds: float, size: float) -> GPUParticles3D:
	var out := _particles(how, paint, count, seconds, size)
	if not _kept.has(what):
		_kept[what] = [how, paint]
	# They emit from the start, and then they would never say that they have finished.
	out.emitting = false
	out.one_shot = true
	out.explosiveness = 0.95
	out.position = at
	out.visibility_aabb = AABB(Vector3.ONE * -0.8, Vector3.ONE * 1.6)
	add_child(out)
	out.emitting = true
	_bursts += 1
	out.finished.connect(func() -> void:
		_bursts -= 1
		out.queue_free())
	return out


## Embers that rise from a fire, for as long as it burns.
static func embers() -> GPUParticles3D:
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3.UP
	how.spread = 18
	how.initial_velocity_min = 0.12
	how.initial_velocity_max = 0.4
	how.gravity = Vector3(0, 0.12, 0)
	how.turbulence_enabled = true
	how.turbulence_noise_strength = 0.6
	how.turbulence_noise_scale = 2.5
	how.scale_min = 0.3
	how.scale_curve = _falling()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = Vector3(0.16, 0.02, 0.1)
	var out := _particles(how, _paint(Color("ff8a2e"), 3.0, true), 14, 1.9, 0.011)
	out.visibility_aabb = AABB(Vector3(-0.8, -0.4, -0.8), Vector3(1.6, 2.2, 1.6))
	out.add_to_group(Calm.AIR)
	return out


## Dust that floats in the light over the table.
static func dust(color: Color) -> GPUParticles3D:
	var how := ParticleProcessMaterial.new()
	how.gravity = Vector3.ZERO
	how.spread = 180
	how.initial_velocity_min = 0.004
	how.initial_velocity_max = 0.02
	how.turbulence_enabled = true
	how.turbulence_noise_strength = 0.12
	how.turbulence_noise_scale = 1.6
	how.scale_min = 0.35
	how.alpha_curve = _swell()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = Vector3(1.5, 0.65, 1.5)
	var out := _particles(how, _paint(Color(color, 0.5), 1.0, true), 70, 12, 0.0065)
	out.preprocess = 12
	out.position = Vector3(0, Look.TABLE_HEIGHT + 0.75, 0)
	out.visibility_aabb = AABB(Vector3(-2, -1.2, -2), Vector3(4, 2.4, 4))
	out.add_to_group(Calm.AIR)
	return out


static func _particles(how: ParticleProcessMaterial, paint: Material, count: int, seconds: float, size: float) -> GPUParticles3D:
	if not _speck:
		_speck = QuadMesh.new()
		_speck.size = Vector2.ONE
	var out := GPUParticles3D.new()
	how.scale_min *= size
	how.scale_max = size
	out.process_material = how
	out.draw_pass_1 = _speck
	out.material_override = paint
	out.amount = count
	out.lifetime = seconds
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


static func _streaks(color: Color) -> ShaderMaterial:
	if not _streak:
		_streak = QuadMesh.new()
		_streak.size = Vector2(0.9, 4.6)
		_streak_paint = Shader.new()
		_streak_paint.code = "
shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never, cull_disabled;
uniform vec4 color : source_color;
void fragment() {
	float across = clamp(1.0 - abs(UV.x - 0.5) * 2.0, 0.0, 1.0);
	// Bright at the head, which is up, with a tail
	float along = smoothstep(1.0, 0.15, UV.y) * smoothstep(0.0, 0.12, UV.y);
	float light = pow(across, 1.6) * along;
	ALBEDO = mix(color.rgb * 1.8, vec3(3.0, 2.8, 2.4), pow(light, 2.0) * 0.8);
	ALPHA = light * COLOR.a;
}"
	var out := ShaderMaterial.new()
	out.shader = _streak_paint
	out.set_shader_parameter("color", color)
	return out


static func _paint(color: Color, bright: float, glowing: bool) -> StandardMaterial3D:
	if not _dot:
		_dot = GradientTexture2D.new()
		_dot.width = 64
		_dot.height = 64
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
		var fade := Gradient.new()
		fade.set_color(0, Color.WHITE)
		fade.set_color(1, Color(1, 1, 1, 0))
		fade.add_point(0.35, Color(1, 1, 1, 0.55))
		_dot.gradient = fade
	var out := StandardMaterial3D.new()
	out.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if glowing else BaseMaterial3D.BLEND_MODE_MIX
	out.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	out.billboard_keep_scale = true
	out.vertex_color_use_as_albedo = true
	out.albedo_color = Color(color.r * bright, color.g * bright, color.b * bright, color.a)
	out.albedo_texture = _dot
	return out


static func _falling() -> CurveTexture:
	return _curve([Vector2(0, 1), Vector2(0.5, 0.75), Vector2(1, 0)])


static func _swell() -> CurveTexture:
	return _curve([Vector2(0, 0), Vector2(0.25, 1), Vector2(0.75, 1), Vector2(1, 0)])


static func _curve(points: Array[Vector2]) -> CurveTexture:
	var curve := Curve.new()
	for p in points:
		curve.add_point(p)
	var out := CurveTexture.new()
	out.curve = curve
	return out
