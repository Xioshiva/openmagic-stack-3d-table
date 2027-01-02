class_name TurnRope
extends Node3D
## The fuse that lies in front of a player who takes too long, and burns down. When it is gone, a red one begins: their
## spare time. Fuse says when that is so.

const THICK := 0.0125
const STEPS := 96
const SIDES := 8
## How far it lies before the player's cards, and how high, in metres.
const BEFORE := 0.03
const HIGH := 0.013
## How long it takes to appear and to vanish, in seconds.
const FADES := 0.35

const ROPE := "
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float left = 1.0;
uniform float shown = 0.0;
uniform float long = 1.0;
uniform float thick = 0.01;
uniform float spare = 0.0;
void vertex() {
	// What is burnt is thin.
	VERTEX -= NORMAL * thick * 0.55 * step(left, UV.x);
}
void fragment() {
	float away = (UV.x - left) * long;
	float strand = abs(fract(UV.x * long * 30.0 + UV.y * 2.0) * 2.0 - 1.0);
	vec3 hemp = mix(vec3(0.2, 0.11, 0.05), vec3(0.9, 0.68, 0.38), smoothstep(0.05, 0.75, strand));
	hemp = mix(hemp, hemp * vec3(1.25, 0.42, 0.3), spare);
	hemp *= 0.35 + 0.65 * clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 ash = vec3(0.045, 0.035, 0.04);
	vec3 fire = vec3(1.0, 0.36, 0.08) * 1.6;
	ALBEDO = away < 0.0 ? mix(hemp, fire, exp(away * 38.0)) : mix(ash, fire, exp(-away * 26.0));
	ALPHA = shown * (away < 0.0 ? 1.0 : 0.85);
}"

## A spark with rays that flicker. It always looks at the camera.
const SPARK := "
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;
uniform float shown = 0.0;
uniform float spare = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float far = length(p);
	float turn = atan(p.y, p.x);
	float flicker = 0.75 + 0.25 * sin(TIME * 31.0) * sin(TIME * 17.3);
	float rays = pow(abs(cos(turn * 2.5 + sin(TIME * 11.0) * 1.3)), 14.0) + pow(abs(cos(turn * 3.5 - TIME * 7.0)), 22.0);
	float light = exp(-far * far * 90.0) * 2.2 + exp(-far * 7.0) * 0.9 * flicker + rays * exp(-far * 4.6) * 0.9 * flicker;
	light *= smoothstep(1.0, 0.7, far);
	vec3 warm = mix(vec3(1.0, 0.62, 0.2), vec3(1.0, 0.28, 0.12), spare);
	ALBEDO = mix(warm, vec3(1.0, 0.97, 0.88), clamp(light - 0.55, 0.0, 1.0)) * 1.5;
	ALPHA = clamp(light, 0.0, 1.0) * shown;
}"

static var _mesh: ArrayMesh

var view: TableView
## Where the time comes from, see TableGame.
var clock: Callable
var limit: Callable
## What burns now, see Fuse.
var burns := {}

var _rope := MeshInstance3D.new()
var _spark := MeshInstance3D.new()
var _paints: Array[ShaderMaterial] = []
var _light := OmniLight3D.new()
var _embers := Effects.embers()
var _seconds := Label3D.new()
var _shown := 0.0
var _crackles := 0.0
var _counted := -1


func _init(for_view: TableView) -> void:
	view = for_view
	clock = view.game.clock
	limit = view.game.time_limit
	for code: String in [ROPE, SPARK]:
		var paint := ShaderMaterial.new()
		paint.shader = Shader.new()
		paint.shader.code = code
		_paints.append(paint)
	_paints[0].set_shader_parameter("thick", THICK)
	if not _mesh:
		_mesh = _twine()
	_rope.mesh = _mesh
	_rope.material_override = _paints[0]
	add_child(_rope)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.4
	_spark.mesh = quad
	_spark.material_override = _paints[1]
	# Over the cards on the stack, which float above it.
	_paints[1].render_priority = 4
	add_child(_spark)
	_light.light_color = Color("ff9a45")
	_light.omni_range = 0.55
	_spark.add_child(_light)
	(_embers.process_material as ParticleProcessMaterial).emission_box_extents = Vector3.ONE * 0.004
	_spark.add_child(_embers)
	_seconds.font = Style.numbers()
	_seconds.font_size = 72
	_seconds.outline_size = 22
	_seconds.pixel_size = 0.0009
	_seconds.outline_modulate = Color("15121a")
	_seconds.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_seconds.no_depth_test = true
	_seconds.render_priority = 6
	_seconds.outline_render_priority = 5
	# Above the spark on the screen, from wherever we look.
	_seconds.offset.y = 88
	_spark.add_child(_seconds)
	visible = false


## A rope along one metre, a little crooked, as somebody would put it down. UV.x is how far along a point is.
static func _twine() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS + 1:
		var along := float(i) / STEPS
		for k in SIDES + 1:
			var turn := TAU * k / SIDES
			var out := Vector3(0, cos(turn), sin(turn))
			tool.set_normal(out)
			tool.set_uv(Vector2(along, float(k) / SIDES))
			tool.add_vertex(_at(along) + out * THICK)
	for i in STEPS:
		for k in SIDES:
			var a := i * (SIDES + 1) + k
			var b := a + SIDES + 1
			for corner: int in [a, b, a + 1, a + 1, b, b + 1]:
				tool.add_index(corner)
	return tool.commit()


## Where the middle of the rope is.
static func _at(along: float) -> Vector3:
	return Vector3(along, 0, 0.008 * sin(along * 17) + 0.005 * sin(along * 41 + 1))


func _process(delta: float) -> void:
	var now := Fuse.of(clock.call(), limit.call())
	# One that is still there vanishes before another one begins.
	var other: bool = burns and now and (now.seat != burns.seat or now.spare != burns.spare)
	if now and not other:
		if not burns:
			_begin(now)
		burns = now
		_shown = move_toward(_shown, 1, delta / FADES)
	elif burns:
		if _shown >= 1 and not view.plain:
			view.effects.smoke(_spark.global_position)
		_shown = move_toward(_shown, 0, delta / FADES)
		if _shown <= 0:
			burns = {}
	visible = not burns.is_empty()
	if visible:
		_show(delta, now and not other)


func _begin(now: Dictionary) -> void:
	_counted = -1
	_crackles = 0.4
	view.sounds.play("ignite", view.life_point(now.seat), -5.0, 1.35)
	if now.seat == view.game.seat:
		view.hud.nudge()


func _show(delta: float, burning: bool) -> void:
	var line := view.rope_line(burns.seat)
	global_transform = line
	_rope.position.y = HIGH
	_spark.position = _at(burns.left) + Vector3(0, HIGH + THICK, 0)
	# It is as long as the line, but not thicker.
	var long := line.basis.x.length()
	_spark.scale = Vector3(1 / long, 1, 1)
	for paint in _paints:
		paint.set_shader_parameter("shown", _shown)
		paint.set_shader_parameter("spare", 1.0 if burns.spare else 0.0)
	_paints[0].set_shader_parameter("left", burns.left)
	_paints[0].set_shader_parameter("long", long)
	_light.visible = not view.plain
	_light.light_energy = _shown * randf_range(0.5, 0.8)
	_embers.emitting = burning and view.effects.strong
	_count(ceili(burns.seconds), burning)
	_crackles -= delta
	if burning and _crackles < 0:
		_crackles = randf_range(0.25, 0.8)
		view.sounds.play("ember", _spark.global_position, randf_range(-16, -10), randf_range(1.4, 2.0))


## The seconds that are left stand at the spark, always for the spare time. One's own last ones tick.
func _count(seconds: int, burning: bool) -> void:
	_seconds.visible = burning and (burns.spare or seconds <= Fuse.COUNTED)
	if seconds == _counted:
		return
	_counted = seconds
	_seconds.text = str(seconds) if seconds < 60 else "%d:%02d" % [seconds / 60, seconds % 60]
	_seconds.modulate = Color("ffe9c4") if seconds > Fuse.COUNTED else Color("ff9a7a")
	if burning and seconds <= Fuse.COUNTED and burns.seat == view.game.seat:
		view.sounds.play("click", null, -4.0, 1.5 if seconds % 2 else 1.3)
