class_name LifeToken
extends Node3D
## A player's life: a flame in their colour in a bronze bowl, with the number in front of it. It burns lower
## the less life there is, flares up when that changes, and has rays around it while it is that player's turn.

const RAYS := "
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;
uniform vec4 color : source_color;
uniform float lit = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float far = length(p);
	float turn = atan(p.y, p.x) / 6.2831853 + TIME * 0.012;
	float ray = abs(fract(turn * 12.0) - 0.5) * 2.0;
	float small_ray = abs(fract(turn * 12.0 + 0.5) - 0.5) * 2.0;
	float reach = 0.58 + 0.36 * pow(ray, 2.5);
	float reach_small = 0.58 + 0.2 * pow(small_ray, 3.0);
	float soft = fwidth(far) * 1.5;
	float shape = max(smoothstep(reach + soft, reach - soft, far), smoothstep(reach_small + soft, reach_small - soft, far));
	float glow = pow(clamp(1.0 - (far - 0.55) / 0.45, 0.0, 1.0), 2.0);
	float breath = 0.85 + 0.15 * sin(TIME * 2.0);
	ALBEDO = color.rgb;
	ALPHA = clamp(shape * (1.1 - far * 0.75) + glow * 0.35, 0.0, 1.0) * lit * breath * step(far, 1.0);
}"

## A dark disc with a rim in the colour of the player.
const PLATE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform vec4 color : source_color;
void fragment() {
	float far = length((UV - 0.5) * 2.0);
	float soft = fwidth(far);
	ALBEDO = mix(color.rgb * 0.08, color.rgb, smoothstep(0.84 - soft, 0.84 + soft, far));
	ALPHA = smoothstep(1.0, 1.0 - soft * 2.0, far);
}"

## Where the flames stand in the bowl, their size, and how much life there must be, compared to the most so
## far, for each to burn.
const FLAMES: Array = [[Vector2(0, 0), 1.0, 0.0], [Vector2(0.017, 0.006), 0.74, 0.25], [Vector2(-0.017, 0.004), 0.7, 0.4], [Vector2(0.004, 0.018), 0.58, 0.55], [Vector2(-0.006, -0.016), 0.8, 0.7]]
const BOWL := 0.056
## The outlines below are drawn for a smaller one.
const SIZE := 1.3

var color := Color.WHITE
## Whether it is this player's turn.
var active := false
## Only a round plate with the number, for the view from above.
var plain := false:
	set(now):
		plain = now
		for part: Node in _bowl:
			part.set("visible", not now)
		if _plate:
			_plate.visible = now
## Keeps its light while Veil darkens the table.
var spared := false:
	set(now):
		spared = now
		var light: Array[Material] = [_paint, _rays, _plate.material_override]
		for part: Node in get_children():
			if part is MeshInstance3D and part.material_override not in light:
				Veil.spare(part, now)
		for paint in light:
			paint.render_priority = Veil.late(0, now)
		_words.outline_render_priority = Veil.late(1, now)
		_words.render_priority = Veil.late(2, now)
## Not lit yet, before a game begins.
var asleep := false:
	set(now):
		if asleep and not now:
			_flare = 1.8
			_sparks.sparks(Vector3(0, BOWL + 0.03, 0), color.lightened(0.35), 30, 0.7, 0.009)
			_words.scale = Vector3.ONE * 2.2
			create_tween().tween_property(_words, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		asleep = now
		_words.visible = not now
		if now:
			_level = 0

## What belongs to the fire and its bowl, and what is there instead of them.
var _bowl: Array[Node] = []
var _plate: MeshInstance3D
var _paint: ShaderMaterial
var _coals: ShaderMaterial
var _rays: ShaderMaterial
var _flames: Array[MeshInstance3D] = []
var _light := OmniLight3D.new()
var _sparks := Effects.new()
var _time := randf() * 20
## The life now, the most so far, and what the flame shows, which follows slowly.
var _life := 0.0
var _most := 1.0
var _level := 1.0
var _lit := 0.0
var _flare := 0.0

@onready var _words: Label3D = $Words


func _ready() -> void:
	scale = Vector3.ONE * SIZE
	var bronze := Look.bronze()
	Look._shape(self, Shapes.turned([Vector2(0.05, 0), Vector2(0.051, 0.004), Vector2(0.048, 0.0075), Vector2(0.043, 0.009), Vector2(0.041, 0.0115), Vector2(0.026, 0.015), Vector2(0.013, 0.02), Vector2(0.0115, 0.026), Vector2(0.018, 0.0285),
		Vector2(0.018, 0.031), Vector2(0.03, 0.035), Vector2(0.043, 0.045), Vector2(0.0485, BOWL), Vector2(0.0485, BOWL), Vector2(0.052, 0.0575), Vector2(0.0525, 0.061), Vector2(0.0495, 0.063), Vector2(0.046, 0.0615), Vector2(0.044, BOWL), Vector2(0.032, 0.046), Vector2(0, 0.043)], 48), bronze)
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = color
	enamel.roughness = 0.2
	enamel.clearcoat_enabled = true
	enamel.emission_enabled = true
	enamel.emission = color
	enamel.emission_energy_multiplier = 0.2
	Look._shape(self, Shapes.turned([Vector2(0.0476, 0.0078), Vector2(0.0462, 0.0098), Vector2(0.0432, 0.0092)], 48), enamel)

	# The colour of the player, stronger than on their clothes, and nearly white where it is hottest.
	var strong := Color.from_hsv(color.h, minf(1, color.s * 1.35 + 0.12), 1.0)
	var deep := Color.from_hsv(color.h, minf(1, color.s * 1.6 + 0.2), 0.75)
	var values := func(paint: Color) -> Vector3:
		var linear := paint.srgb_to_linear()
		return Vector3(linear.r, linear.g, linear.b)
	_coals = Look._shader(Volcano.COALS, {"noise": Realm.smoke(), "deep": values.call(deep), "warm": values.call(strong)})
	for i in 8:
		var way := Vector3(0.0 if i == 0 else 0.024, BOWL - 0.005, 0).rotated(Vector3.UP, i * TAU / 7)
		Look._shape(self, Shapes.stone(Vector3(0.013, 0.01, 0.0145), i + 50, 0.6), _coals, way).rotation.y = i * 1.7
	_paint = Look._shader(Volcano.FLAME, {"noise": Realm.smoke(), "deep": values.call(deep), "warm": values.call(strong), "hot": values.call(strong.lerp(Color("fff4dc"), 0.72))})
	var sheet := QuadMesh.new()
	sheet.size = Vector2(0.1, 0.17)
	sheet.center_offset = Vector3(0, 0.079, 0)
	for i in FLAMES.size():
		var flame := Look._shape(self, sheet, _paint, Vector3(FLAMES[i][0].x, BOWL - 0.004, FLAMES[i][0].y))
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.extra_cull_margin = 0.2
		flame.set_instance_shader_parameter("own", i * 0.37 + _time)
		_flames.append(flame)

	_bowl.assign(get_children().filter(func(part: Node) -> bool: return part is MeshInstance3D))
	_plate = MeshInstance3D.new()
	_plate.mesh = PlaneMesh.new()
	(_plate.mesh as PlaneMesh).size = Vector2.ONE * 0.11
	_plate.position.y = 0.002
	_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plate.material_override = Look._shader(PLATE, {"color": color})
	add_child(_plate)
	_rays = Look._shader(RAYS, {"color": color.lightened(0.15)})
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * 0.2
	Look._shape(self, ground, _rays, Vector3(0, 0.0012, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part in get_children():
		if part is MeshInstance3D:
			part.layers = 2
	_light.position.y = 0.12
	_light.light_color = strong
	_light.omni_range = 0.55
	Quality.only(_light, "light")
	add_child(_light)
	add_child(_sparks)
	plain = plain
	add_child(_touchable())
	_words.font = Card3D.number_font()


## The mouse finds it like a character: whoever clicks the number means the player.
static func _touchable() -> Area3D:
	var out := Area3D.new()
	out.collision_layer = TableCharacter.LAYER
	out.collision_mask = 0
	out.monitoring = false
	var shape := CollisionShape3D.new()
	var round := CylinderShape3D.new()
	round.radius = 0.055
	round.height = 0.11
	shape.shape = round
	shape.position.y = 0.055
	out.add_child(shape)
	return out


func write(text: String) -> void:
	if text == _words.text:
		return
	var first := _words.text == ""
	_words.text = text
	var before := _life
	_life = maxf(0, float(text)) if text.is_valid_int() else 0.0
	_most = maxf(_most, _life)
	if first:
		_level = _life / _most
		return
	_flare = 1.0
	_sparks.sparks(Vector3(0, BOWL + 0.03, 0), color.lightened(0.35), 22 if _life < before else 12, 0.55, 0.008)
	_words.scale = Vector3.ONE * 1.6
	create_tween().tween_property(_words, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_time += delta
	_level = lerpf(_level, 0.0 if asleep else _life / _most, 1 - exp(-3 * delta))
	_lit = move_toward(_lit, 1.0 if active and not asleep else 0.0, delta * 2)
	_flare = lerpf(_flare, 0, 1 - exp(-2.6 * delta))
	var out := (_life <= 0 or asleep) and _level < 0.03
	for i in _flames.size():
		var flame := _flames[i]
		var burns := smoothstep(FLAMES[i][2] - 0.12, FLAMES[i][2] + 0.12, _level) if i else 1.0
		var size: float = FLAMES[i][1] * burns * (0.45 + 0.55 * _level)
		flame.visible = size > 0.05 and not out and not plain
		flame.scale = Vector3.ONE * maxf(size, 0.01)
		flame.set_instance_shader_parameter("high", 1.0 + 0.1 * sin(_time * (3.1 + i) + i * 2) + 0.18 * _lit + _flare * 0.6)
	var strength := 0.0 if out else 0.25 + 0.75 * _level
	_coals.set_shader_parameter("hot", strength + _flare)
	_light.light_energy = 0.0 if plain else strength * (0.2 + 0.16 * _lit) * (1 + 0.16 * sin(_time * 9.1) + 0.12 * sin(_time * 14.7 + 1)) + _flare * 0.5
	_rays.set_shader_parameter("lit", _lit)
	# The number stays in front of the bowl, from wherever one looks, and is larger if it is far away.
	var camera := get_viewport().get_camera_3d()
	if camera:
		var middle := Vector3(0, 0.04, 0)
		var way := to_local(camera.global_position) - middle
		_words.position = middle + way.normalized() * 0.064
		_words.pixel_size = 0.00047 * clampf(way.length() * SIZE / 1.5, 1.0, 1.7)
