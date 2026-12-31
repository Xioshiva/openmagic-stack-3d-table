class_name Centre
extends Node3D
## The round thing in the middle of the table: under a sheet of glass, a night sky with a sun, a moon and
## small planets that slowly turn. The long hand of the sun points at whoever's turn it is.
## Cards can lie on it: nothing of it is higher than the cloth.

const RADIUS := 0.27
## With its rim.
const OUTER := RADIUS + 0.013
const DEEP := 0.03

const SKY := "
shader_type spatial;
uniform vec3 low : source_color;
uniform vec3 high : source_color;
uniform vec3 gold : source_color;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform float radius;
varying vec2 place;
void vertex() { place = VERTEX.xz; }
float chance(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
// Stars on a net, each somewhere in its square
float stars(vec2 p, float size, float big, float soft) {
	vec2 cell = floor(p / size);
	vec2 off = vec2(chance(cell), chance(cell + 7.3)) * 0.6 + 0.2;
	vec2 to = (fract(p / size) - off) * size;
	float own = chance(cell + 3.1);
	float shines = step(0.45, own) * (0.55 + 0.45 * sin(TIME * (0.6 + own * 1.7) + own * 40.0));
	float dot_ = smoothstep(big * own + soft, 0.0, length(to));
	float cross_ = smoothstep(big * 3.2 * own, 0.0, abs(to.x) + abs(to.y) + 5.0 * sqrt(abs(to.x * to.y))) * step(0.8, own);
	// From far away, many small stars must not add up to a bright fog.
	return max(dot_, cross_) * shines * min(1.0, pow(1.6 * big / soft, 1.5));
}
void fragment() {
	float from = length(place) / radius;
	float soft = fwidth(place.x) + fwidth(place.y);
	vec2 slow = vec2(TIME * 0.0016, -TIME * 0.001);
	float cloud = texture(clouds, place * 1.3 + slow).r;
	float veil = texture(clouds, place * 2.7 - slow * 1.6).r;
	vec3 color = mix(high, low, smoothstep(0.1, 1.0, from));
	color = mix(color, high * 1.7, pow(cloud, 3.0) * (1.0 - from * 0.5));
	color += vec3(0.11, 0.02, 0.10) * pow(veil * cloud * 1.6, 2.0) * (1.1 - from);
	// Fine circles and lines, as on an old map of the sky
	float line = 0.0;
	for (int i = 0; i < 4; i++) line = max(line, smoothstep(soft, 0.0, abs(length(place) - radius * (0.36 + 0.16 * float(i)))));
	float turn = atan(place.y, place.x) / 6.2831853 * 12.0;
	line = max(line, smoothstep(soft, 0.0, abs(fract(turn + 0.5) - 0.5) / 12.0 * 6.2831853 * length(place)) * step(0.36, from));
	color = mix(color, gold, line * 0.3);
	float light = stars(place, 0.021, 0.0016, soft) + stars(place + 0.37, 0.034, 0.0026, soft);
	ALBEDO = color * smoothstep(1.02, 0.86, from);
	EMISSION = (vec3(1.0, 0.92, 0.78) * light * 1.3 + color * 0.25) * smoothstep(1.0, 0.9, from);
	ROUGHNESS = 0.6;
	SPECULAR = 0.12;
}"
const GLASS := "
shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
void fragment() {
	float slope = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = vec3(0.02, 0.03, 0.04);
	ALPHA = 0.12 + 0.5 * pow(slope, 3.0);
	ROUGHNESS = 0.2;
	SPECULAR = 0.2;
}"
## Half of it is bright and half is dark, as the moon is. Its light comes along its own +X.
const MOON := "
shader_type spatial;
varying vec3 side;
void vertex() { side = NORMAL; }
void fragment() {
	float lit = smoothstep(-0.06, 0.06, side.x);
	float spots = 0.86 + 0.14 * sin(side.y * 9.0 + side.z * 7.0) * sin(side.z * 13.0 + side.x * 5.0);
	ALBEDO = mix(vec3(0.02, 0.03, 0.06), vec3(0.93, 0.87, 0.72) * spots, lit);
	EMISSION = vec3(0.9, 0.82, 0.62) * lit * 0.28;
	ROUGHNESS = 0.4;
}"

var _hand := Node3D.new()
var _sun := Node3D.new()
var _phases := Node3D.new()
var _planets: Array[Node3D] = []
var _glow: StandardMaterial3D
var _moves: Tween


## `sky` and `gold` are its colours.
func _init(sky: Color, gold: Color) -> void:
	var brass := metal(gold)
	var dark := metal(gold.darkened(0.45), 0.5)
	# The rim, and the wall down to the sky
	Look._shape(self, Shapes.turned([Vector2(OUTER, -0.001), Vector2(OUTER - 0.0015, 0.0009), Vector2(OUTER - 0.004, 0.0013), Vector2(OUTER - 0.009, 0.0013), Vector2(OUTER - 0.0115, 0.0008), Vector2(RADIUS, -0.0012), Vector2(RADIUS, -0.0012),
		Vector2(RADIUS, -DEEP)], 128), brass)
	Look._shape(self, Shapes.turned([Vector2(RADIUS, -0.0085), Vector2(RADIUS - 0.004, -0.0065), Vector2(RADIUS - 0.0095, -0.0085), Vector2(RADIUS - 0.0095, -0.0085), Vector2(RADIUS - 0.0095, -DEEP)], 128), dark)
	var marks := Node3D.new()
	add_child(marks)
	var mark := BoxMesh.new()
	mark.size = Vector3(0.0009, 0.0006, 0.006)
	_many(marks, mark, dark, 72, OUTER - 0.0065, 0.0012)

	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 5
	var clouds := NoiseTexture2D.new()
	clouds.width = 256
	clouds.height = 256
	clouds.seamless = true
	clouds.generate_mipmaps = true
	clouds.noise = noise
	var night := Look._shader(SKY, {"low": sky.darkened(0.72), "high": sky.darkened(0.25), "gold": gold, "clouds": clouds, "radius": RADIUS})
	Look._shape(self, Shapes.turned([Vector2(RADIUS, 0), Vector2(0, 0)], 96), night, Vector3(0, -DEEP, 0))

	# A ring with the moon as it waxes and wanes
	add_child(_phases)
	Look._shape(_phases, Shapes.turned([Vector2(0.243, -0.0215), Vector2(0.2425, -0.0195), Vector2(0.24, -0.0185), Vector2(0.24, -0.0185), Vector2(0.239, -0.02), Vector2(0.211, -0.02), Vector2(0.21, -0.0185), Vector2(0.21, -0.0185), Vector2(0.2075, -0.0195), Vector2(0.207, -0.0215)], 128), dark)
	for wide: float in [0.2412, 0.2088]:
		Look._shape(_phases, Shapes.turned([Vector2(wide + 0.0017, -0.0195), Vector2(wide + 0.0011, -0.018), Vector2(wide, -0.0175), Vector2(wide - 0.0011, -0.018), Vector2(wide - 0.0017, -0.0195)], 128), brass)
	var ball := SphereMesh.new()
	ball.radius = 0.0125
	ball.height = 0.025
	ball.radial_segments = 24
	ball.rings = 12
	var collar := Shapes.turned([Vector2(0.0155, -0.0025), Vector2(0.0148, 0.0002), Vector2(0.0135, 0.0008), Vector2(0.0122, 0)], 28)
	var moonlight := Look._shader(MOON)
	var stud := star(4, 0.0022, 0.0085, 0.0016)
	for i in 8:
		var way := Vector3(0, 0, -0.225).rotated(Vector3.UP, -i * TAU / 8)
		var moon := Look._shape(_phases, ball, moonlight, way + Vector3(0, -0.018, 0))
		# Seen from above, from a new moon to a full one and back
		moon.basis = Basis(Vector3.UP, -i * TAU / 8) * Basis(Vector3.BACK, -PI / 2 + i * TAU / 8)
		Look._shape(_phases, collar, brass, way + Vector3(0, -0.0175, 0))
		Look._shape(_phases, stud, brass, way.rotated(Vector3.UP, TAU / 16) + Vector3(0, -0.02, 0))

	# Orbits, each with a planet
	for orbit: Array in [[0.187, 0.0062, Color("c9573d"), 0.055], [0.163, 0.0075, Color("4fa3a5"), 0.085], [0.139, 0.005, Color("d8c08a"), 0.13]]:
		Look._shape(self, Shapes.turned([Vector2(orbit[0] + 0.0009, -0.021), Vector2(orbit[0], -0.02), Vector2(orbit[0] - 0.0009, -0.021)], 96), brass)
		var round := Node3D.new()
		round.rotation.y = randf() * TAU
		round.set_meta("pace", orbit[3])
		add_child(round)
		_planets.append(round)
		var gem := SphereMesh.new()
		gem.radius = orbit[1]
		gem.height = orbit[1] * 2
		gem.radial_segments = 20
		gem.rings = 10
		var paint := StandardMaterial3D.new()
		paint.albedo_color = orbit[2]
		paint.roughness = 0.22
		paint.rim_enabled = true
		paint.rim = 0.5
		Look._shape(round, gem, paint, Vector3(orbit[0], -0.0195, 0))

	# The sun, whose hand points at somebody
	_glow = metal(gold.lightened(0.12), 0.3)
	_glow.emission_enabled = true
	_glow.emission = Color("ff9a3c")
	_glow.emission_energy_multiplier = 0.12
	add_child(_sun)
	Look._shape(_sun, star(12, 0.058, 0.112, 0.0055), _glow, Vector3(0, -0.0215, 0))
	Look._shape(_sun, star(12, 0.056, 0.088, 0.0055, PI / 12), brass, Vector3(0, -0.0225, 0))
	add_child(_hand)
	Look._shape(_hand, _pointer(), _glow, Vector3(0, -0.013, 0))
	Look._shape(self, Shapes.turned([Vector2(0.0625, -0.022), Vector2(0.0615, -0.0125), Vector2(0.0585, -0.0095), Vector2(0.0555, -0.0095), Vector2(0.053, -0.0125), Vector2(0.053, -0.0125), Vector2(0.0525, -0.0145), Vector2(0.0525, -0.0145), Vector2(0, -0.0145)], 72), brass)
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = sky.darkened(0.6)
	enamel.roughness = 0.16
	enamel.clearcoat_enabled = true
	Look._shape(self, Shapes.turned([Vector2(0.0525, -0.0137), Vector2(0, -0.0125)], 48), enamel)
	var pearl := StandardMaterial3D.new()
	pearl.albedo_color = Color("ffeec2")
	pearl.metallic = 0.35
	pearl.roughness = 0.3
	pearl.emission_enabled = true
	pearl.emission = Color("ffdf9a")
	pearl.emission_energy_multiplier = 0.22
	Look._shape(self, crescent(0.041, 0.034, 0.0165, 0.0045), pearl, Vector3(0, -0.0135, 0))
	Look._shape(self, star(4, 0.0028, 0.0105, 0.0025), pearl, Vector3(0.0165, -0.0135, -0.006))
	Look._shape(self, star(4, 0.0016, 0.006, 0.0018), pearl, Vector3(0.027, -0.0135, 0.0125))

	var pane := Look._shape(self, Shapes.turned([Vector2(RADIUS, 0), Vector2(0, 0)], 96), Look._shader(GLASS), Vector3(0, 0.0001, 0))
	# Below the shadows of cards and the places
	pane.material_override.render_priority = -3
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_sun.rotate_y(delta * 0.02)
	_phases.rotate_y(-delta * 0.012)
	for one in _planets:
		one.rotate_y(delta * one.get_meta("pace"))


## Points the hand at the side of the table with this turn, the way a clock goes.
func point_at(turn: float) -> void:
	var by := wrapf(turn - _hand.rotation.y, -TAU, 0)
	if by > -0.01 or by < -TAU + 0.01:
		return
	if _moves:
		_moves.kill()
	_moves = create_tween()
	_moves.tween_property(_hand, "rotation:y", _hand.rotation.y + by, 0.6 + 0.35 * absf(by)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_moves.parallel().tween_property(_glow, "emission_energy_multiplier", 1.1, 0.35)
	_moves.tween_property(_glow, "emission_energy_multiplier", 0.12, 1.6)


static func metal(color: Color, rough := 0.34) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = color
	out.metallic = 1.0
	out.roughness = rough
	return out


func _many(parent: Node3D, mesh: Mesh, material: Material, count: int, from: float, high: float) -> void:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = mesh
	all.instance_count = count
	for i in count:
		var turned := Basis(Vector3.UP, i * TAU / count)
		all.set_instance_transform(i, Transform3D(turned, turned * Vector3(0, high, from)))
	var out := MultiMeshInstance3D.new()
	out.multimesh = all
	out.material_override = material
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(out)


## Flat rays with a ridge, from `inner` to `outer`. All corners lie at 0 and the ridge starts at `high`.
static func star(points: int, inner: float, outer: float, high: float, turn := 0.0) -> ArrayMesh:
	var out := PackedVector3Array()
	var half := PI / points
	for i in points:
		var way := func(angle: float, far: float, up: float) -> Vector3:
			return Vector3(sin(angle) * far, up, cos(angle) * far)
		var angle := turn + i * TAU / points
		var tip: Vector3 = way.call(angle, outer, 0.0)
		var ridge := Vector3(0, high, 0)
		out.append_array([ridge, tip, way.call(angle - half, inner, 0.0), ridge, way.call(angle + half, inner, 0.0), tip])
	return faceted(out)


## The long hand of the sun: a spear with a small crescent.
static func _pointer() -> ArrayMesh:
	var out := PackedVector3Array()
	var high := 0.0045
	var rows := [Vector2(0.052, 0.0085), Vector2(0.112, 0.0045), Vector2(0.128, 0.0125), Vector2(0.186, 0.0)]
	for i in rows.size() - 1:
		var a := Vector3(0, high, rows[i].x)
		var b := Vector3(0, high if i < rows.size() - 2 else 0.0, rows[i + 1].x)
		for side: int in [-1, 1]:
			var low_a := Vector3(rows[i].y * side, 0, rows[i].x)
			var low_b := Vector3(rows[i + 1].y * side, 0, rows[i + 1].x)
			out.append_array([a, low_a, b, b, low_a, low_b])
	return faceted(out)


## A crescent with a ridge: a circle without a second one, which lies `by` beside it.
static func crescent(big: float, small: float, by: float, high: float) -> ArrayMesh:
	# Where both circles meet
	var x := (big * big - small * small + by * by) / (2 * by)
	var from := acos(clampf(x / big, -1, 1))
	var from_small := atan2(sin(from) * big, x - by)
	const STEPS := 40
	var out := PackedVector3Array()
	var rows := []
	for i in STEPS + 1:
		var t := float(i) / STEPS
		var a := lerpf(from, TAU - from, t)
		var b := lerpf(from_small, TAU - from_small, t)
		var outside := Vector3(cos(a) * big, 0, sin(a) * big)
		var inside := Vector3(by + cos(b) * small, 0, sin(b) * small)
		rows.append([outside, outside.lerp(inside, 0.5) + Vector3(0, high * sin(PI * t) ** 0.5, 0), inside])
	for i in STEPS:
		for k in 2:
			var a: Vector3 = rows[i][k]
			var b: Vector3 = rows[i][k + 1]
			var c: Vector3 = rows[i + 1][k]
			var d: Vector3 = rows[i + 1][k + 1]
			out.append_array([a, b, c, c, b, d])
	return faceted(out)


## Makes flat triangles that can be seen from above.
static func faceted(corners: PackedVector3Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, corners.size(), 3):
		var a := corners[i]
		var b := corners[i + 1]
		var c := corners[i + 2]
		var normal := (b - a).cross(c - a)
		if normal.length_squared() < 1e-18:
			continue
		# Godot draws the side from which the corners run clockwise.
		if normal.y > 0:
			var other := b
			b = c
			c = other
		normal = normal.normalized() * (1.0 if normal.y > 0 else -1.0)
		for p: Vector3 in [a, b, c]:
			tool.set_normal(normal)
			tool.add_vertex(p)
	return tool.commit()
