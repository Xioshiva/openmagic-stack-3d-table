class_name Effects
extends Node3D
## Short things to see when something happens: numbers that rise, sparks, a puff of dust.
## Also the slow ones that belong to a room: embers over a fire and dust in the light.

## How many short effects there may be at once. A fast game would pile them up otherwise.
const MOST := 10

## Off: only the numbers, which tell what happened.
var strong := true

var _bursts := 0

static var _speck: QuadMesh
static var _dot: GradientTexture2D


## A number that pops up and rises, such as "-3".
func number(text: String, color: Color, at: Vector3, size := 1.0) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = Style.serif()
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
	add_child(label)
	var move := create_tween().set_parallel()
	move.tween_property(label, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move.tween_property(label, "position:y", label.position.y + 0.13, 1.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	move.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.85)
	move.tween_property(label, "outline_modulate:a", 0.0, 0.4).set_delay(0.85)
	move.chain().tween_callback(label.queue_free)


## Glowing sparks that fly apart.
func sparks(at: Vector3, color: Color, count := 18, speed := 0.55, size := 0.012) -> void:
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
	_once(at, how, _paint(color, 2.4, true), count, 0.75, size)


## Dust from the cloth, around something that landed on it.
func puff(at: Vector3, wide := 0.08) -> void:
	if not strong or _bursts >= MOST:
		return
	var how := ParticleProcessMaterial.new()
	how.direction = Vector3.UP
	how.spread = 180
	how.flatness = 0.92
	how.initial_velocity_min = 0.06
	how.initial_velocity_max = 0.17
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
	_once(at, how, _paint(Color(0.85, 0.8, 0.7, 0.16), 1.0, false), 14, 0.7, 0.05)


func _once(at: Vector3, how: ParticleProcessMaterial, paint: Material, count: int, seconds: float, size: float) -> void:
	var out := _particles(how, paint, count, seconds, size)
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
