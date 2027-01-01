class_name Garden
extends Node3D
## What grows on the island: grass that bends in the wind, flowers and mushrooms that glow at night. In every
## world other things grow. Green spells make everything bloom.

const BLADES := "
shader_type spatial;
render_mode cull_disabled;
uniform float bloom = 0.0;
varying vec3 tint;
varying float up;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	up = UV.y;
	float wind = sin(TIME * 1.6 + root.x * 7.0 + root.z * 5.0) * 0.6 + sin(TIME * 3.7 + root.x * 19.0) * 0.25;
	VERTEX.x += wind * 0.22 * up * up;
	VERTEX.y *= 1.0 + 0.35 * bloom;
	tint = COLOR.rgb;
	NORMAL = normalize(vec3(NORMAL.x * 0.3, 1.0, NORMAL.z * 0.3));
}
void fragment() {
	ALBEDO = tint * mix(0.22, 1.25, up);
	EMISSION = tint * (0.05 + 0.5 * bloom) * up * up;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	BACKLIGHT = tint * 0.3;
}"
const SHINING := "
shader_type spatial;
render_mode cull_disabled;
uniform float bloom = 0.0;
// How much it opens and shines while everything blooms
uniform float opens = 0.8;
uniform float glow = 0.25;
varying vec3 tint;
varying float up;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	VERTEX *= 1.0 + opens * bloom;
	VERTEX.x += sin(TIME * 1.6 + root.x * 7.0 + root.z * 5.0) * 0.0012;
	up = VERTEX.y;
	tint = COLOR.rgb;
	float breath = 0.75 + 0.25 * sin(TIME * 1.3 + root.x * 31.0 + root.z * 17.0);
	tint *= breath;
}
void fragment() {
	ALBEDO = tint * 0.8;
	EMISSION = tint * (glow + 0.55 * bloom);
	ROUGHNESS = 0.6;
}"

var _bloom := 0.0
var _paints: Array[ShaderMaterial] = []


func _init(land: Island) -> void:
	var chance := RandomNumberGenerator.new()
	chance.seed = 3
	var blades: Array[Transform3D] = []
	var greens: Array[Color] = []
	var flowers: Array[Transform3D] = []
	var petals: Array[Color] = []
	var caps: Array[Transform3D] = []
	var lights: Array[Color] = []
	for i in 9000:
		var angle := chance.randf() * TAU
		var way := Vector2.from_angle(angle)
		var inside := land.rim(angle) + 0.052
		var end := land.reach(angle) - 0.012
		var at := way * lerpf(inside, end, sqrt(chance.randf()))
		var by := land.shares(at)
		var free := land.wild(at)
		var world := 0
		for k in by.size():
			if by[k] > by[world]:
				world = k
		var from := at.distance_to(land.corner(world))
		# Not in the water, on the fire, between crystals or under clouds
		if free > 0.2 and from < {Island.FIRE: 0.33, Island.WATER: 0.275, Island.CRYSTAL: 0.3, Island.SKY: 0.36, Island.GROVE: 0.12}[world]:
			continue
		var place := land.ground(at)
		var turned := Basis(Vector3.UP, chance.randf() * TAU)
		var small := lerpf(0.62, 1.0, free)
		var pick := chance.randf()
		var some := chance.randf()
		if world == Island.FIRE and pick > 0.45:
			continue
		if pick < 0.82:
			var color: Color = {Island.FIRE: Color("b8431a"), Island.WATER: Color("5f9a2c"), Island.CRYSTAL: Color("3c5fb0"), Island.SKY: Color("6f86c9"), Island.GROVE: Color("3f8a2a")}[world]
			color = color.lerp(Color("74a838"), (1 - free) * 0.75)
			blades.append(Transform3D(turned.scaled(Vector3(0.02, chance.randf_range(0.013, 0.028), 0.02) * small), place - Vector3(0, 0.001, 0)))
			greens.append(color.lerp(Color("d9d060"), some * 0.3).darkened(chance.randf() * 0.25))
		elif pick < (0.93 if world == Island.WATER else 0.865) or world == Island.WATER:
			var kinds: Array = {Island.FIRE: ["ff7a2a", "ffc04a"], Island.WATER: ["ff8fc0", "ffe27a", "ffffff"], Island.CRYSTAL: ["8f9bff", "e08cff"], Island.SKY: ["dfe8ff", "9fc4ff"], Island.GROVE: ["fff3b0", "b6ff8a", "ffd0f0"]}[world]
			flowers.append(Transform3D((turned * Basis(Vector3.RIGHT, chance.randf_range(-0.4, 0.4))).scaled(Vector3.ONE * chance.randf_range(0.75, 1.35) * small), place + Vector3(0, 0.013 * small, 0)))
			petals.append(Color(kinds[chance.randi() % kinds.size()]))
		else:
			caps.append(Transform3D((turned * Basis(Vector3.RIGHT, chance.randf_range(-0.2, 0.2))).scaled(Vector3.ONE * chance.randf_range(0.6, 1.5) * small), place - Vector3(0, 0.001, 0)))
			lights.append(Color({Island.FIRE: "ff6a2a", Island.WATER: "ffb04a", Island.CRYSTAL: "4fe3ff", Island.SKY: "a8b8ff", Island.GROVE: "8dff6a"}[world]))
	_grow(_tuft(), Look._shader(BLADES), blades, greens)
	_grow(Shapes.star(5, 0.0026, 0.0088, 0.0018), Look._shader(SHINING), flowers, petals)
	_grow(Shapes.turned([Vector2(0.0002, 0.0135), Vector2(0.0075, 0.0125), Vector2(0.0085, 0.0145), Vector2(0.0062, 0.0195), Vector2(0.003, 0.0215), Vector2(0, 0.022)], 12), Look._shader(SHINING, {"opens": 0.35, "glow": 0.7}), caps, lights)
	var pale: Array[Color] = []
	for color in lights:
		pale.append(Color("d8cdb8").lerp(color, 0.25))
	_grow(Shapes.turned([Vector2(0.0032, 0), Vector2(0.0021, 0.006), Vector2(0.0019, 0.014)], 8), Look._shader(SHINING, {"opens": 0.35, "glow": 0.06}), caps, pale)


func _grow(mesh: Mesh, paint: ShaderMaterial, places: Array[Transform3D], colors: Array[Color]) -> void:
	for i in colors.size():
		colors[i] = colors[i].srgb_to_linear()
	var out := Realm._many(mesh, paint, places, colors)
	out.layers = 2
	add_child(out)
	_paints.append(paint)


## Five blades that spread, one metre high and wide.
static func _tuft() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var turned := Basis(Vector3.UP, i * 2.4)
		var lean := 0.25 + 0.14 * (i % 3)
		var high := 1.0 - 0.13 * i
		var wide := 0.075
		for one: Array in [[Vector3(-wide, 0, 0), 0.0], [Vector3(wide, 0, 0), 0.0], [Vector3(wide * 0.7, high * 0.55, lean * 0.35), 0.55],
			[Vector3(-wide, 0, 0), 0.0], [Vector3(wide * 0.7, high * 0.55, lean * 0.35), 0.55], [Vector3(-wide * 0.7, high * 0.55, lean * 0.35), 0.55],
			[Vector3(-wide * 0.7, high * 0.55, lean * 0.35), 0.55], [Vector3(wide * 0.7, high * 0.55, lean * 0.35), 0.55], [Vector3(0, high, lean), 1.0]]:
			tool.set_normal(turned * Vector3(0, 0.3, 1))
			tool.set_uv(Vector2(0.5, one[1]))
			tool.add_vertex(turned * one[0])
	return tool.commit()


func bloom(power: float) -> void:
	_bloom = maxf(_bloom, power * 1.2)


func _process(delta: float) -> void:
	if _bloom > 0:
		_bloom = move_toward(_bloom, 0, delta * 0.3)
		for paint in _paints:
			paint.set_shader_parameter("bloom", smoothstep(0.0, 0.5, _bloom) * minf(_bloom, 1.0))
