class_name Board
extends Node3D
## What the game is played on: a cloth on an island that floats in the air. Each corner is a world of its own,
## and a dragon goes from one to the next, to whoever's turn it is. Look says what the cloth is made of.
## Nothing of this means anything to the rules, and nothing of it reaches over the cloth.

## Something here makes a sound: a name from SoundMaker, where, how loud and how high.
signal sounded(name: String, at: Vector3, louder: float, pitch: float)
## Somebody clicked something here.
signal poked(at: Vector3)

## Cards, dice and characters in front of a world keep the click for themselves.
const BEFORE := 2 | 4 | 8
## Which world wakes for a spell of this colour. Green belongs to everything that grows.
const COLORS := {"R": Island.FIRE, "U": Island.WATER, "B": Island.CRYSTAL, "W": Island.SKY}
## Pieces that broke off the island: how far around, how far out, how high and how big.
const PIECES: Array = [[-2.62, 1.98, 0.42, 0.085], [-2.18, 1.86, 0.20, 0.13], [-2.02, 2.12, 0.62, 0.06], [-0.55, 1.92, 0.36, 0.10], [-0.92, 2.08, 0.58, 0.075], [-1.08, 1.84, 0.12, 0.07],
	[0.52, 1.88, 0.16, 0.09], [0.98, 1.95, 0.30, 0.07], [2.16, 1.95, 0.28, 0.08], [2.62, 1.88, 0.14, 0.095]]

var realms: Array[Realm] = []
var garden := Garden.new()
var dragon := Dragon.new()
var around := Around.new()
## A stone for every side of the island, from ours on, as the clock goes.
var _stones: Array[MeshInstance3D] = []
var _runes: ShaderMaterial
var _colors := PackedColorArray([Color.BLACK, Color.BLACK, Color.BLACK, Color.BLACK])
var _pieces: Array[Node3D] = []
var _time := 0.0


func _init(cloth: Material) -> void:
	add_to_group("board")
	var top := Vector3(0, Look.TABLE_HEIGHT, 0)
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * Look.HALF * 2
	Look._shape(self, sheet, cloth, top)
	# A gilded lip at the cloth, and a band of stone with runes around it.
	Look._shape(self, Shapes.frame(Look.HALF, [Vector2(-0.0005, -0.004), Vector2(-0.0005, 0.0065), Vector2(0.0012, 0.0105), Vector2(0.0038, 0.012), Vector2(0.0064, 0.0112), Vector2(0.0076, 0.008)]), Look._brass(), top)
	_runes = Look._shader(RUNES, {"noise": Realm.smoke(), "cracks": Island.cracks(), "half_size": Look.HALF, "colors": _colors, "lit": PackedFloat32Array([0, 0, 0, 0])})
	Look._shape(self, Shapes.frame(Look.HALF, [Vector2(0.0072, 0.006), Vector2(0.0085, 0.0125), Vector2(0.011, 0.0145), Vector2(0.0115, 0.0145), Vector2(0.0465, 0.0155), Vector2(0.0465, 0.0155), Vector2(0.0505, 0.012), Vector2(0.0515, 0.0)]), _runes, top)
	var land := Look._shape(self, Island.mesh(), Island.paint(), top)
	land.name = "Land"
	garden.position = top
	add_child(garden)
	_set_stones(top)
	for kind: Array in [[Volcano, Island.FIRE], [Lagoon, Island.WATER], [Crystals, Island.CRYSTAL], [Heavens, Island.SKY]]:
		var realm: Realm = kind[0].new(kind[1])
		realm.sounded.connect(func(name: String, louder: float, pitch: float) -> void: sounded.emit(name, realm.global_position, louder, pitch))
		add_child(realm)
		realms.append(realm)
	dragon.position = top
	dragon.broke_through.connect(_burst)
	add_child(dragon)
	for i in PIECES.size():
		_piece(i)
	add_child(around)
	# What keeps it in the air
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 0.03, 0)
	glow.light_color = Color("4fd8e8")
	glow.omni_range = 1.7
	glow.light_energy = 0.9
	Quality.only(glow, Quality.FROM_MEDIUM)
	add_child(glow)


## A small floating rock with something on it.
func _piece(i: int) -> void:
	var one: Array = PIECES[i]
	var size: float = one[3]
	var out := Node3D.new()
	out.position = Vector3(sin(one[0]) * one[1], one[2], cos(one[0]) * one[1])
	out.rotation.y = i * 1.9
	out.set_meta("high", one[2])
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color("5d564f").lerp(Color("4a4468"), 0.5 * (i % 3))
	rock.roughness = 0.95
	var points: Array = [Vector2(0, -1.25), Vector2(0.18, -0.95), Vector2(0.42, -0.6), Vector2(0.8, -0.28), Vector2(1.0, -0.05), Vector2(0.94, 0.03)]
	var under := Shapes.turned(PackedVector2Array(points.map(func(p: Vector2) -> Vector2: return p * size)), 9)
	Look._shape(out, under, rock)
	Look._shape(out, Shapes.stone(Vector3(1.0, 0.16, 1.0) * size, i + 80, 0.5), Realm._matte(Color("4f7a2a").lerp(Color("5a6fae"), 0.4 * (i % 3))), Vector3(0, 0.02 * size, 0))
	var glass := Look._shader(Crystals.CODE, {"color": Color(Crystals.PAINTS[i % 3][0]), "deep": Color(Crystals.PAINTS[i % 3][1]), "noise": Realm.smoke()})
	for k in 3:
		var stone := Look._shape(out, Shapes.crystal(size * 0.11, size * (0.85 - 0.22 * k)), glass, Vector3(0.28 * (k - 0.6), 0.08, 0.2 * (k % 2)) * size)
		stone.rotation = Vector3(0.25 * (k % 2), k, -0.3 * (k - 0.6))
	for part: MeshInstance3D in out.get_children():
		part.layers = 2
	Quality.only(out, Quality.FROM_MEDIUM)
	add_child(out)
	_pieces.append(out)


## An oval stone in the middle of each side, which shines in a player's colour.
func _set_stones(top: Vector3) -> void:
	var brass := Look._brass()
	var mount := Shapes.turned([Vector2(0.0205, -0.004), Vector2(0.0195, 0.0035), Vector2(0.0165, 0.0055), Vector2(0.0145, 0.0045), Vector2(0.0135, 0.0035), Vector2(0.0135, 0.0035), Vector2(0, 0.0035)], 40)
	var stone := Shapes.turned([Vector2(0.0128, 0.002), Vector2(0.0125, 0.0052), Vector2(0.0108, 0.0082), Vector2(0.0075, 0.0105), Vector2(0.0038, 0.0117), Vector2(0, 0.012)], 40)
	var paint := Look._shader(STONE)
	for side in 4:
		var turned := Basis(Vector3.UP, TableLayout.TURNS[4][side])
		var place := Transform3D(turned * Basis.from_scale(Vector3(1.75, 1, 1)), top + turned * Vector3(0, 0.0142, Look.HALF + 0.029))
		Look._shape(self, mount, brass).transform = place
		var gem := Look._shape(self, stone, paint)
		gem.transform = place
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stones.append(gem)
		for way: int in [-1, 1]:
			var wing := Look._shape(self, Shapes.star(4, 0.0045, 0.019, 0.0045), brass)
			wing.transform = Transform3D(turned * Basis.from_scale(Vector3(1.1, 1, 0.6)), top + turned * Vector3(way * 0.043, 0.0152, Look.HALF + 0.029))


## Shows who sits where: a colour for each side with a player, by its turn around the table. On the `active`
## side the runes and the stone shine, and the dragon goes there.
func show_players(colors: Dictionary, active: float) -> void:
	for side in 4:
		var turn: float = TableLayout.TURNS[4][side]
		var color := Color("b98a4a")
		for at: float in colors:
			if absf(angle_difference(at, turn)) < 0.1:
				color = colors[at]
		_stones[side].set_instance_shader_parameter("color", color)
		_colors[side] = color
		var lit := 1.0 if absf(angle_difference(active, turn)) < 0.1 else 0.0
		if lit:
			# To the left of that player: from our seat, questions cover the other corner.
			dragon.visit((side + 1) % 4)
		var stone := _stones[side]
		if stone.get_meta("lit", 0.0) != lit:
			create_tween().tween_method(_light_up.bind(side), 1 - lit, lit, 0.9)
			stone.set_meta("lit", lit)
	_runes.set_shader_parameter("colors", _colors)


func _light_up(t: float, side: int) -> void:
	_stones[side].set_instance_shader_parameter("lit", t)
	var lit: PackedFloat32Array = _runes.get_shader_parameter("lit")
	lit[side] = t
	_runes.set_shader_parameter("lit", lit)


## How far one of `realms` has come out of the land, from 0 to 1. Opening lets them grow.
func grow(which: int, how_far: float) -> void:
	var realm := realms[which]
	realm.visible = how_far > 0.01
	realm.scale = Vector3.ONE * maxf(how_far, 0.01)
	if which == 1:
		garden.scale.y = maxf(how_far, 0.01)
	dragon.visible = realms.all(func(r: Realm) -> bool: return r.visible)


## Somebody played a spell of these colours. `power` goes from 0 to 1.
func stir(colors: Array, power: float) -> void:
	for realm in realms:
		if colors.is_empty():
			realm.stir(power * 0.4)
		elif colors.any(func(c: String) -> bool: return COLORS.get(c, -1) == realm.world):
			realm.stir(power)
	if "G" in colors or colors.is_empty():
		garden.bloom(power if colors else power * 0.4)
	if power > 0.8:
		dragon.roar()
	var tints: Array = colors.map(func(c: String) -> Color: return Dragon.GLOWS[COLORS[c]] if COLORS.has(c) else Color("7be04a"))
	around.stir(tints[0].lerp(tints[-1], 0.5) if tints else Color("d8c8a0"), power)


func _burst(at: Vector3) -> void:
	var world := realms.filter(func(r: Realm) -> bool: return r.world == dragon.at_home())
	if world:
		(world[0] as Realm)._sparks.sparks((world[0] as Realm).to_local(dragon.to_global(at)), Dragon.GLOWS[dragon.at_home()], 18, 0.45, 0.009)


func _process(delta: float) -> void:
	_time += delta
	for i in _pieces.size():
		_pieces[i].position.y = _pieces[i].get_meta("high") + 0.02 * sin(_time * (0.5 + 0.07 * (i % 4)) + i * 2)
		_pieces[i].rotation.y += delta * 0.03 * (1 if i % 2 else -1)


const STONE := "
shader_type spatial;
instance uniform vec4 color : source_color = vec4(0.05, 0.06, 0.08, 1.0);
instance uniform float lit = 0.0;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Light gathers opposite of where it comes in.
	float inside = smoothstep(-0.012, 0.012, at.z) * smoothstep(0.013, 0.004, length(at.xz));
	float breath = 0.85 + 0.15 * sin(TIME * 2.0);
	ALBEDO = color.rgb * mix(0.35, 0.9, inside);
	EMISSION = color.rgb * (inside * 0.35 + lit * breath * (0.5 + 1.6 * inside) + 0.25 * pow(1.0 - facing, 2.0));
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.04;
}"

## Old stone with signs cut into it. They glow in the colour of who sits there, and light runs through them
## while it is that player's turn. The signs are made up: a stave with two or three strokes.
const RUNES := "
shader_type spatial;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D cracks : filter_linear_mipmap, repeat_enable;
uniform float half_size;
uniform vec4 colors[4] : source_color;
uniform float lit[4];
varying vec3 at;
float chance(float n) { return fract(sin(n * 78.233 + 3.7) * 43758.5453); }
float bar(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
void vertex() { at = VERTEX; }
void fragment() {
	bool wide = abs(at.x) > abs(at.z);
	int side = wide ? (at.x < 0.0 ? 1 : 3) : (at.z < 0.0 ? 2 : 0);
	float along = side == 0 ? at.x : side == 1 ? at.z : side == 2 ? -at.x : -at.z;
	float off = (wide ? abs(at.x) : abs(at.z)) - half_size;
	const float CELL = 0.036;
	float number = floor(along / CELL) + float(side) * 101.0;
	vec2 p = vec2((fract(along / CELL) - 0.5) * CELL, off - 0.029);
	// A sign reaches 11 millimetres up and down.
	float h = 0.0112;
	float x = chance(number) < 0.6 ? 0.0 : -0.005;
	float far = bar(p, vec2(x, -h), vec2(x, h));
	for (int i = 0; i < 3; i++) {
		float n = number * 3.1 + float(i) * 17.0;
		if (i == 2 && chance(n + 5.0) < 0.5) break;
		float from = (floor(chance(n) * 5.0) / 2.0 - 1.0) * h;
		float to = (floor(chance(n + 1.0) * 5.0) / 2.0 - 1.0) * h;
		float way = chance(n + 2.0) < 0.5 && x == 0.0 ? -1.0 : 1.0;
		far = min(far, bar(p, vec2(x, from), vec2(x + way * 0.009, to)));
	}
	// The stone of the player is in the middle.
	far += step(abs(along), 0.072);
	float soft = max(fwidth(along) * 0.7, 0.0001);
	float up = smoothstep(0.7, 0.95, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	float carved = smoothstep(0.0014 + soft, 0.0014 - soft, far) * up;
	float halo = exp(-far / 0.0045) * up;
	float a = texture(noise, at.xz * 6.0).r;
	float b = texture(noise, at.xz * 27.0).r;
	float crack = smoothstep(0.0, 0.12, texture(cracks, at.xz * 5.0).r);
	vec3 stone = mix(vec3(0.045, 0.045, 0.06), vec3(0.23, 0.215, 0.205), a * 0.5 + b * 0.5) * mix(0.35, 1.0, crack);
	vec3 color = pow(colors[side].rgb, vec3(1.35));
	// Light that runs from the middle to both ends
	float run = pow(0.5 + 0.5 * sin(abs(along) * 9.0 - TIME * 3.2), 6.0);
	float strong = 0.9 + lit[side] * (0.9 + 2.4 * run);
	ALBEDO = stone * (1.0 - 0.8 * carved);
	EMISSION = color * (carved * strong * 1.7 + halo * 0.24 * strong);
	ROUGHNESS = 0.75;
	SPECULAR = 0.35;
}"


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var camera := get_viewport().get_camera_3d()
	var from := camera.project_ray_origin(event.position)
	var way := camera.project_ray_normal(event.position)
	var query := PhysicsRayQueryParameters3D.create(from, from + way * 10, Realm.LAYER | BEFORE)
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit and not hit.collider is Realm:
		return
	if dragon.touched(from, way):
		dragon.roar()
		sounded.emit("cast_R", dragon.to_global(dragon.head()), 0.0, 0.6)
		poked.emit(dragon.to_global(dragon.head()))
	elif hit:
		hit.collider.poke(from, way)
		poked.emit(hit.collider.global_position + Vector3(0, 0.1, 0))
	else:
		return
	get_viewport().set_input_as_handled()
