class_name Library
extends Node3D
## The world around the island in the plain look: what is left of a library without an end. Broken bookshelves, open
## books that shine and candles drift among the stars, over a light far below. It looks large and is small: every shape
## is made here, many of one kind are drawn in one step, and nothing of it is reached by a real lamp, because its light is
## painted on. The origin is on the height of the floor, under the middle of the table.
##
## Nothing comes between the camera and the table, wherever the camera goes: what is above DEEP keeps FAR away.

## As far out as the camera gets, and a little more. See CameraRig.
const FAR := 7.0
## From here on down, things may be closer, as the camera always looks at the table from above it.
const DEEP := -0.1
## How many shelves there are, and how many of them on weak computers, where only these, the sky and the stars are left.
const SHELVES := 34
const FEW := 9
const STARS := 1100
const CANDLES := 46
const OPEN := 15
const CLOSED := 70

## What a part of a shape is made of. Its color has the light of the candles beside it as alpha.
enum {WOOD, COVER, PAGES, WAX, SHINE}

## How bright the sky and everything in it is.
const SKY_LIGHT := 0.22
const LIGHT := 0.34
## OpenGL, for old graphics cards, makes what is dark even darker.
const OLD := 3.0

const WOODS: Array[Color] = [Color("7d5a42"), Color("6f5140"), Color("876349")]
const COVERS: Array[Color] = [Color("8e2f35"), Color("2f5c8c"), Color("2f7a5b"), Color("b9813a"), Color("6a3f8f"), Color("31808a"), Color("a04f2c"), Color("3d3f74"), Color("7d7a3c"), Color("93446b")]
const PAPER := Color("e8d9b4")

## The sky, seen from inside of a ball. Its color follows from the direction alone, so there are no edges to see.
const SKY := "
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float bright = 1.0;
varying vec3 way;
float cloud(vec3 d, float size, vec2 by) {
	return texture(noise, d.xz / (1.0 + abs(d.y)) * size + d.y * vec2(0.21, 0.13) * size + by).r;
}
void vertex() {
	way = VERTEX;
}
void fragment() {
	vec3 d = normalize(way);
	float big = cloud(d, 0.35, vec2(0.0));
	float fine = cloud(d, 1.1, vec2(0.4, TIME * 0.0006));
	float mist = big * 0.65 + fine * 0.35;
	vec3 color = mix(vec3(0.036, 0.040, 0.120), vec3(0.050, 0.036, 0.110), d.y * 0.5 + 0.5);
	// A bright river of stars and mist goes around, half above and half below the table.
	float off = dot(d, normalize(vec3(0.42, 0.80, 0.30))) + 0.16 + (fine - 0.5) * 0.5;
	float river = exp(-off * off * 11.0);
	color += mix(vec3(0.09, 0.07, 0.36), vec3(0.30, 0.08, 0.32), smoothstep(0.35, 0.7, big)) * river * smoothstep(0.22, 0.75, mist);
	color += vec3(0.02, 0.16, 0.21) * smoothstep(0.48, 0.8, cloud(d, 0.55, vec2(0.7, 0.2))) * (1.0 - river);
	// Far below, where all the shelves lead to, somebody left the light on.
	float down = max(-d.y, 0.0);
	color += vec3(0.50, 0.22, 0.07) * pow(down, 7.0) * (0.6 + 0.8 * mist) + vec3(0.17, 0.065, 0.075) * down * down;
	ALBEDO = color * bright;
}"

const STAR := "
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;
varying vec3 color;
void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float twinkle = 0.72 + 0.28 * sin(TIME * (0.5 + 1.6 * own.y) + own.x * 60.0);
	color = mix(vec3(0.55, 0.72, 1.0), vec3(1.0, 0.78, 0.50), smoothstep(0.35, 0.9, own.y)) * twinkle * (1.1 + 1.4 * own.z);
	vec4 middle = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	POSITION = PROJECTION_MATRIX * (middle + vec4(VERTEX.xy * (0.13 + 0.40 * own.z * own.z), 0.0, 0.0));
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float far = length(p);
	ALBEDO = color * (exp(-far * far * 7.0) + 0.4 * exp(-abs(p.x) * 18.0 - far * 2.5) + 0.4 * exp(-abs(p.y) * 18.0 - far * 2.5)) * smoothstep(1.0, 0.7, far);
}"

## How everything drifts. Its four own numbers are: when it moves, its color, how much it turns, and how bright it is.
const DRIFT := "
vec3 drift(float when) {
	return vec3(0.05 * sin(TIME * 0.11 + when * 40.0), 0.11 * sin(TIME * 0.17 + when * 70.0), 0.05 * cos(TIME * 0.13 + when * 25.0));
}
vec3 glow_of(float which) {
	return which < 0.55 ? vec3(1.0, 0.62, 0.24) : which < 0.8 ? vec3(0.25, 0.72, 1.0) : vec3(0.70, 0.36, 1.0);
}
float flicker(float when) {
	return 0.86 + 0.09 * sin(TIME * 5.1 + when * 90.0) + 0.05 * sin(TIME * 12.7 + when * 31.0);
}
"

const THING := "
shader_type spatial;
render_mode unshaded, world_vertex_coords, shadows_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float bright = 1.0;
varying vec3 light;
varying vec3 paint;
varying vec3 glow;
varying flat float kind;
varying float mist;
" + DRIFT + "
void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	vec3 middle = MODEL_MATRIX[3].xyz;
	float turn = own.z * sin(TIME * 0.09 + own.x * 55.0);
	vec3 axis = normalize(vec3(fract(own.x * 13.1) - 0.5, fract(own.x * 5.7) + 0.3, fract(own.x * 31.7) - 0.5));
	mat3 cross_ = mat3(vec3(0.0, axis.z, -axis.y), vec3(-axis.z, 0.0, axis.x), vec3(axis.y, -axis.x, 0.0));
	mat3 turned = mat3(1.0) + sin(turn) * cross_ + (1.0 - cos(turn)) * cross_ * cross_;
	kind = UV2.x;
	// An open book beats its pages a little, like something that sleeps. This says how far out a page is.
	VERTEX += normalize(MODEL_MATRIX[1].xyz) * UV2.y * 0.16 * sin(TIME * 0.7 + own.x * 50.0);
	VERTEX = middle + turned * (VERTEX - middle) + drift(own.x);
	vec3 n = turned * NORMAL;
	vec3 inwards = vec3(0.0, 1.0, 0.0) - VERTEX;
	float far = length(inwards);
	// From the table, from the stars, from the deep, and from the candles on the shelf.
	light = vec3(4.2, 3.3, 2.6) * (0.25 + 0.75 * max(dot(n, inwards / far), 0.0)) * 36.0 / (36.0 + far * far);
	light += vec3(0.42, 0.44, 1.05) * (0.55 + 0.45 * n.y);
	light += vec3(0.95, 0.45, 0.17) * max(0.25 - n.y, 0.0) * smoothstep(1.0, -7.0, VERTEX.y);
	light += vec3(19.0, 9.5, 3.8) * COLOR.a * flicker(own.x);
	paint = COLOR.rgb;
	glow = glow_of(own.y) * own.w;
	mist = smoothstep(5.0, 17.0, far) * 0.72;
}
void fragment() {
	vec3 color = paint;
	if (kind == 0.0) {
		color *= 0.45 + 1.0 * texture(noise, UV * vec2(1.6, 0.16)).r;
	} else if (kind == 1.0) {
		// Gold at the head and the foot of a book
		float at = abs(abs(UV.y - 0.5) - 0.31);
		float soft = fwidth(UV.y);
		color = mix(color, vec3(0.62, 0.38, 0.13), smoothstep(0.028 + soft, 0.028, at) * 0.8 * 0.06 / (0.06 + soft));
	} else if (kind == 4.0) {
		// Words that nobody can read any more
		float row = fract(UV.y * 9.0);
		float word = step(0.42, texture(noise, vec2(UV.x * 1.7, floor(UV.y * 9.0) * 0.173)).r);
		color = mix(vec3(1.0), vec3(0.30), step(0.35, row) * step(row, 0.65) * word * step(0.1, UV.x) * step(UV.x, 0.9) * step(0.08, UV.y) * step(UV.y, 0.92));
		color *= glow;
	}
	color *= kind == 4.0 ? vec3(1.0) : light;
	ALBEDO = mix(color, vec3(0.055, 0.033, 0.114), mist) * bright;
}"

## The flame of a candle with the light around it, or only the light around an open book. It always faces us.
const HALO := "
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;
varying vec3 color;
varying flat float flame;
" + DRIFT + "
void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	flame = own.z;
	vec3 at = MODEL_MATRIX[3].xyz + drift(own.x);
	color = glow_of(own.y) * own.w * mix(1.0, flicker(own.x), flame) * (1.0 - 0.72 * smoothstep(5.0, 17.0, length(at)));
	vec4 middle = VIEW_MATRIX * vec4(at, 1.0);
	// A little closer to us, so that it does not cut into the shelf behind it.
	middle.xyz *= 1.0 - 0.16 / max(length(middle.xyz), 0.5);
	POSITION = PROJECTION_MATRIX * (middle + vec4(VERTEX.xy * length(MODEL_MATRIX[0].xyz), 0.0, 0.0));
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);
	float far = length(p);
	float around = 0.26 * exp(-far * far * 6.0) + 0.34 * exp(-far * 9.0);
	// Round below and pointed above
	vec2 q = vec2(p.x, p.y - 0.02) * 11.0;
	q.x /= max(1.0 - 0.55 * q.y, 0.25);
	float fire = smoothstep(1.0, 0.25, length(q * vec2(1.7, 0.72))) * flame;
	ALBEDO = (color * around + mix(color, vec3(1.0, 0.86, 0.56), 0.6) * fire * 2.2) * smoothstep(1.0, 0.75, far);
}"

var _chance := RandomNumberGenerator.new()
var _paint: ShaderMaterial
var _more := OLD if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0
## Flames and lights, of what is always there and of the rest: [where, how wide, own numbers].
var _halos: Array[Array] = [[], []]
## The space that each shelf, book and candle takes up.
var boxes: Array[AABB] = []
## What has its place already: where, and how far others keep away from it.
var _taken: Array[Array] = []


func _init() -> void:
	_chance.seed = 11
	_sky()
	_paint = Calm.shader(THING, {"noise": Realm.smoke(), "bright": LIGHT * _more})
	_place_shelves()
	_place_candles()
	_place_books()
	_place_halos()


func _sky() -> void:
	var ball := SphereMesh.new()
	ball.radius = 30
	ball.height = 60
	ball.radial_segments = 32
	ball.rings = 16
	var sky := Look._shape(self, ball, Calm.shader(SKY, {"noise": Realm.smoke(), "bright": SKY_LIGHT * _more}))
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var places: Array[Transform3D] = []
	var own: Array[Color] = []
	for i in STARS:
		places.append(Transform3D(Basis.IDENTITY, _way() * 27))
		own.append(Color(_chance.randf(), _chance.randf(), pow(_chance.randf(), 5.0)))
	_strew(_sheet_of(1.0), Calm.shader(STAR), places, own)


## Any direction.
func _way() -> Vector3:
	var up := _chance.randf_range(-1, 1)
	return Vector3(sqrt(1 - up * up), up, 0).rotated(Vector3.UP, _chance.randf() * TAU)


static func _sheet_of(size: float) -> QuadMesh:
	var out := QuadMesh.new()
	out.size = Vector2.ONE * size
	return out


## Many of one thing in one step.
func _strew(mesh: Mesh, paint: Material, places: Array[Transform3D], own: Array[Color], paints: Array[Color] = [Color.WHITE]) -> MultiMeshInstance3D:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_custom_data = true
	# Without them, OpenGL multiplies the colors of the mesh with nothing.
	all.use_colors = true
	all.mesh = mesh
	all.instance_count = places.size()
	for i in places.size():
		all.set_instance_transform(i, places[i])
		all.set_instance_custom_data(i, own[i])
		all.set_instance_color(i, paints[i % paints.size()])
	var out := MultiMeshInstance3D.new()
	out.multimesh = all
	out.material_override = paint
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# They drift, and always look larger than they are.
	out.custom_aabb = AABB(Vector3.ONE * -30, Vector3.ONE * 60)
	# What is small or moves much is not in what shiny things reflect. See Look._reflections.
	out.layers = 2
	add_child(out)
	if paint == _paint:
		for place in places:
			boxes.append(place * mesh.get_aabb())
	return out


# ---- Where everything is ----

## A place from `choose` that touches nothing else, as far as one is found soon.
func _free(wide: float, choose: Callable) -> Vector3:
	var at: Vector3 = choose.call()
	for i in 30:
		if _taken.all(func(t: Array) -> bool: return at.distance_to(t[0]) > wide + t[1]):
			break
		at = choose.call()
	_taken.append([at, wide])
	return at


func _place_shelves() -> void:
	var kinds: Array[Shelf] = [Shelf.new(3, Shelf.WHOLE), Shelf.new(5, Shelf.FOOT), Shelf.new(8, Shelf.HEAD)]
	# For every kind, those that are always there, and the rest.
	var places: Array[Array] = [[], [], [], [], [], []]
	for i in SHELVES:
		var few := i < FEW
		var at: Vector3
		if few:
			# Where we see them from our seat between the others, and then all the way around
			at = Vector3(0, _chance.randf_range(-2.4, -2.1) if i < 2 else _chance.randf_range(-1.6, -0.9), _chance.randf_range(8.3, 9.0)).rotated(Vector3.UP, PI + deg_to_rad([-19, 21, -50, 54, -92, 90, 130, -134, 172][i]))
		elif i % 3:
			# Down to the light in the deep
			var down := float(i - FEW) / (SHELVES - FEW)
			at = Vector3(0, -3.2 - 7.5 * down, lerpf(8.5, 4.2, down) + _chance.randf_range(-0.8, 0.8)).rotated(Vector3.UP, i * 2.399963)
		else:
			at = Vector3(0, _chance.randf_range(0.2, 5.0), _chance.randf_range(8.6, 12.5)).rotated(Vector3.UP, i * 2.399963 / 3 * 2)
		# It looks at the table, more or less.
		var turned := Basis.looking_at(at - Vector3(0, 0.6, 0), Vector3.UP) * Basis.from_euler(Vector3(_chance.randf_range(-0.3, 0.15), _chance.randf_range(-0.45, 0.45), _chance.randf_range(-0.4, 0.4)))
		var place := Transform3D(turned.scaled(Vector3.ONE * _chance.randf_range(0.9, 1.15)), at)
		var which := i % 3
		_taken.append([at, 1.15])
		_add_shelf(kinds, places, which, few, place)
		# What broke off is still near.
		if which == 1:
			_add_shelf(kinds, places, 2, few, place * Transform3D(Basis.from_euler(Vector3(_chance.randf_range(-0.2, 0.3), 0.2, _chance.randf_range(0.25, 0.6))), Vector3(_chance.randf_range(0.15, 0.4), 0.42, _chance.randf_range(-0.1, 0.3))))
	for i in places.size():
		var own: Array[Color] = []
		own.assign(places[i].map(func(p: Array) -> Color: return p[1]))
		var at: Array[Transform3D] = []
		at.assign(places[i].map(func(p: Array) -> Transform3D: return p[0]))
		@warning_ignore("integer_division")
		var all := _strew(kinds[i / 2].mesh, _paint, at, own)
		if i % 2:
			Quality.only(all, "scenery")


func _add_shelf(kinds: Array[Shelf], places: Array[Array], which: int, few: bool, place: Transform3D) -> void:
	var own := Color(_chance.randf(), 0, 0.05, 1)
	places[which * 2 + (0 if few else 1)].append([place, own])
	for candle in kinds[which].flames:
		_halos[0 if few else 1].append([place * candle, 0.85, Color(own.r, 0, 1, 1)])


func _place_candles() -> void:
	var places: Array[Transform3D] = []
	var own: Array[Color] = []
	for i in CANDLES:
		var high := i % 4 == 0
		var at := _free(0.3, func() -> Vector3: return Vector3(0, _chance.randf_range(0.3, 4.5) if high else _chance.randf_range(-4.5, -1.2), _chance.randf_range(7.5, 12.0) if high else _chance.randf_range(3.4, 8.0)).rotated(Vector3.UP, i * 2.399963 + _chance.randf_range(-0.1, 0.1)))
		var size := _chance.randf_range(0.8, 1.3)
		places.append(Transform3D(Basis.from_scale(Vector3(size, size * _chance.randf_range(0.6, 1.3), size)), at))
		own.append(Color(_chance.randf(), 0, 0.03, 1))
		_halos[1].append([places[-1] * Vector3(0, 0.21, 0) + Vector3(0, 0.035, 0), 1.1, Color(own[-1].r, 0, 1, 1)])
	var made := Maker.new()
	made.flames.append(Vector3(0, 0.235, 0))
	made.candle(Vector3.ZERO, 0.045, 0.21)
	Quality.only(_strew(made.mesh(), _paint, places, own), "scenery")


func _place_books() -> void:
	var places: Array[Transform3D] = []
	var own: Array[Color] = []
	for i in OPEN:
		var high := i % 3 == 0
		var at := _free(0.45, func() -> Vector3: return Vector3(0, _chance.randf_range(0.4, 3.5) if high else _chance.randf_range(-3.4, -1.1), _chance.randf_range(7.8, 10.0) if high else _chance.randf_range(4.0, 7.0)).rotated(Vector3.UP, i * 2.399963 + _chance.randf_range(0.8, 1.2)))
		# Its pages look up, and a little towards the table.
		var turned := Basis(Vector3.UP, atan2(at.x, at.z) + _chance.randf_range(-0.5, 0.5)) * Basis.from_euler(Vector3(-0.75 if high else -0.35, 0, _chance.randf_range(-0.3, 0.3)))
		places.append(Transform3D(turned.scaled(Vector3.ONE * _chance.randf_range(0.9, 1.5)), at))
		own.append(Color(_chance.randf(), _chance.randf(), 0.12, 1))
		_halos[1].append([at + turned.y * 0.12, 1.9, Color(own[-1].r, own[-1].g, 0, 0.8)])
	Quality.only(_strew(_open_book(), _paint, places, own), "scenery")
	places = []
	own = []
	# A slow river of those that fell out
	for i in CLOSED:
		var a := TAU * i / CLOSED * 2
		var at := _free(0.25, func() -> Vector3: return Vector3(0, -1.9 + 0.75 * sin(a * 1.5 + 0.6) + _chance.randfn(0, 0.2), 5.2 + 1.1 * cos(a * 0.5) + _chance.randfn(0, 0.3)).rotated(Vector3.UP, a + _chance.randf_range(-0.12, 0.12)))
		places.append(Transform3D(Basis(_way(), _chance.randf() * TAU).scaled(Vector3.ONE * _chance.randf_range(0.8, 1.2)), at))
		own.append(Color(_chance.randf(), 0, 0.7, 1))
	var made := Maker.new()
	made.book(Transform3D.IDENTITY, Vector3(0.06, 0.3, 0.21), Color.WHITE, true)
	var paints: Array[Color] = []
	paints.assign(COVERS.map(func(c: Color) -> Color: return c.darkened(0.3).srgb_to_linear()))
	Quality.only(_strew(made.mesh(), _paint, places, own, paints), "scenery")


func _place_halos() -> void:
	var paint := Calm.shader(HALO)
	for i in 2:
		var places: Array[Transform3D] = []
		places.assign(_halos[i].map(func(h: Array) -> Transform3D: return Transform3D(Basis.from_scale(Vector3.ONE * h[1]), h[0])))
		var own: Array[Color] = []
		own.assign(_halos[i].map(func(h: Array) -> Color: return h[2]))
		var all := _strew(_sheet_of(1.0), paint, places, own)
		if i:
			Quality.only(all, "scenery")


## Two big books that a chair stands on, as there is no floor. Their top is at 0. In a room with a floor, they are below
## it. This one is close to the table, where real lamps shine.
static func seat(color: Color) -> MeshInstance3D:
	var made := Maker.new()
	made.tome(Transform3D(Basis(Vector3.UP, 0.12), Vector3(0, -0.05, 0.02)), Vector3(0.66, 0.1, 0.5), color.darkened(0.45))
	made.tome(Transform3D(Basis(Vector3.UP, -0.3), Vector3(0.02, -0.155, 0)), Vector3(0.74, 0.11, 0.56), color.lerp(Color("2a1f3c"), 0.7))
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.65
	var out := Look._shape(null, made.mesh(), paint)
	out.layers = 2
	return out


## It lies open, looks up, and shines.
static func _open_book() -> ArrayMesh:
	var made := Maker.new()
	const WIDE := 0.24
	const HIGH := 0.34
	for side: int in [-1, 1]:
		# The pages bend from the middle outwards.
		var last := Vector2(0, 0.0)
		const STEPS := 5
		for i in STEPS:
			var t := (i + 1.0) / STEPS
			var next := Vector2(WIDE * t, 0.075 * sin(t * PI * 0.75) - 0.01 * t)
			var along := Vector3((next.x - last.x) * side, next.y - last.y, 0)
			made.page(Vector3(last.x * side, last.y, HIGH / 2), along, Vector3(0, 0, -HIGH), float(i) / STEPS, t, side, last.x / WIDE, next.x / WIDE)
			last = next
		made.box(Transform3D(Basis(Vector3.BACK, 0.1 * side), Vector3(side * (WIDE / 2 + 0.005), -0.02, 0)), Vector3(WIDE + 0.03, 0.014, HIGH + 0.03), Color("5b2f6e"), COVER)
	return made.mesh()


## Puts shapes together from sheets, and paints the light of the candles on them.
class Maker:
	## Where candles burn, for everything that is added later.
	var flames := PackedVector3Array()
	var _tool := SurfaceTool.new()

	func _init() -> void:
		_tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	func mesh() -> ArrayMesh:
		_tool.index()
		return _tool.commit()

	func _corner(at: Vector3, normal: Vector3, uv: Vector2, color: Color, kind: int, out := 0.0) -> void:
		var warm := 0.0
		for flame in flames:
			var to := flame - at
			warm += maxf(0.25 + 0.75 * normal.dot(to.normalized()), 0.0) / (1 + 26 * to.length_squared())
		_tool.set_normal(normal)
		_tool.set_uv(uv)
		_tool.set_uv2(Vector2(kind, out))
		_tool.set_color(Color(color.srgb_to_linear(), minf(warm, 1.0)))
		_tool.add_vertex(at)

	## A sheet from a corner along two sides, seen from where they turn to the left. It gets so many parts along the first
	## one and the second, because light is only painted on corners.
	func sheet(corner: Vector3, x: Vector3, y: Vector3, color: Color, kind: int, parts := Vector2i.ONE, size := Vector2.ONE) -> void:
		var normal := x.cross(y).normalized()
		for i in parts.x:
			for k in parts.y:
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					var at := Vector2(float(i + c.x) / parts.x, float(k + c.y) / parts.y)
					_corner(corner + x * at.x + y * at.y, normal, at * size, color, kind)

	## The same for a part of a page, from `first` to `last` of its width.
	func page(corner: Vector3, x: Vector3, y: Vector3, first: float, last: float, side: int, out: float, far: float) -> void:
		var normal := x.cross(y).normalized() * side
		var corners := [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]
		if side < 0:
			corners.reverse()
		for c: Vector2i in corners:
			_corner(corner + x * c.x + y * c.y, normal, Vector2(lerpf(first, last, c.x), 1 - c.y), PAPER, SHINE, lerpf(out, far, c.x))

	## Around the middle of `place`. Long ones get more parts.
	func box(place: Transform3D, size: Vector3, color: Color, kind := WOOD) -> void:
		for axis in 3:
			for side: int in [-1, 1]:
				var x := Vector3.ZERO
				var y := Vector3.ZERO
				x[(axis + 1) % 3] = size[(axis + 1) % 3] * side
				y[(axis + 2) % 3] = size[(axis + 2) % 3]
				var out := Vector3.ZERO
				out[axis] = size[axis] * side
				# The grain goes along the longer side.
				if y.length_squared() < x.length_squared():
					var other := x
					x = -y
					y = other
				var flat := Vector2(x.length(), y.length())
				sheet(place * ((out - x - y) / 2), place.basis * x, place.basis * y, color, kind, Vector2i(maxi(1, roundi(flat.x / 0.3)), maxi(1, roundi(flat.y / 0.25))), flat if kind == WOOD else Vector2.ONE)

	## It stands, with its back to us. Nobody sees the other end if it stands on a shelf.
	func book(place: Transform3D, size: Vector3, color: Color, all_around := false) -> void:
		var h := size / 2
		var x := place.basis.x * size.x
		var y := place.basis.y * size.y
		var z := place.basis.z * size.z
		sheet(place * Vector3(-h.x, -h.y, h.z), x, y, color, COVER)
		sheet(place * Vector3(h.x, -h.y, h.z), -z, y, color, COVER)
		sheet(place * Vector3(-h.x, -h.y, -h.z), z, y, color, COVER)
		sheet(place * Vector3(-h.x, h.y, h.z), x, -z, PAPER, PAGES)
		if all_around:
			sheet(place * Vector3(h.x, -h.y, -h.z), -x, y, PAPER, PAGES)
			sheet(place * Vector3(-h.x, -h.y, -h.z), x, z, PAPER, PAGES)

	## A large one that lies, with its back to -Z. Its covers reach over its pages.
	func tome(place: Transform3D, size: Vector3, color: Color) -> void:
		const THICK := 0.014
		const OVER := 0.022
		for side: int in [-1, 1]:
			box(place * Transform3D(Basis.IDENTITY, Vector3(0, side * (size.y - THICK) / 2, 0)), Vector3(size.x, THICK, size.z), color, COVER)
		box(place, Vector3(size.x - OVER * 2, size.y - THICK * 2, size.z - OVER * 2), PAPER, PAGES)
		box(place * Transform3D(Basis.IDENTITY, Vector3(0, 0, THICK / 2 - size.z / 2)), Vector3(size.x, size.y, THICK), color, COVER)
		# Gold across its back
		for at: float in [-0.36, -0.28, 0.28, 0.36]:
			box(place * Transform3D(Basis.IDENTITY, Vector3(at * size.x, 0, THICK / 2 - size.z / 2)), Vector3(0.018, size.y + 0.006, THICK + 0.006), Color("c08a3c"), COVER)

	## With its foot here. Its flame is a halo, and no part of this.
	func candle(foot: Vector3, wide: float, high: float) -> void:
		const SIDES := 8
		for i in SIDES:
			var a := Vector3(sin(TAU * i / SIDES), 0, cos(TAU * i / SIDES)) * wide
			var b := Vector3(sin(TAU * (i + 1) / SIDES), 0, cos(TAU * (i + 1) / SIDES)) * wide
			var top := Vector3(0, high + 0.012 * (i % 3), 0)
			for three: Array in [[a, a + top, b], [b, a + top, b + top], [a + top, Vector3(0, high - 0.006, 0), b + top], [a, b, Vector3.ZERO]]:
				var normal: Vector3 = (three[2] - three[0]).cross(three[1] - three[0]).normalized()
				for p: Vector3 in three:
					_corner(foot + p, normal, Vector2(0.5, 0.5), Color("f0dfc0"), WAX)


## A bookshelf with its books, whole or a part of one. The origin is in its middle, and +Z leads to who takes a book.
class Shelf:
	enum {WHOLE, FOOT, HEAD}
	const WIDE := 1.35
	const DEEP := 0.34
	const ROWS := 6
	const ROW := 0.4
	const BOARD := 0.04
	const HIGH := ROWS * ROW

	var mesh: ArrayMesh
	var flames := PackedVector3Array()
	var _made := Maker.new()
	var _chance := RandomNumberGenerator.new()
	var _part: int

	func _init(number: int, part: int) -> void:
		_chance.seed = number
		_part = part
		var wood := WOODS[part]
		var candles: Array = [[[1, -0.42], [4, 0.3]], [[1, 0.25]], [[4, -0.28]]][part]
		for one: Array in candles:
			flames.append(Vector3(one[1], _floor(one[0]) + 0.245, 0.06))
		_made.flames = flames
		# Planks at the back, with a gap now and then
		const PLANKS := 7
		for i in PLANKS:
			if i == [5, 2, 4][part]:
				continue
			var x := ((i + 0.5) / PLANKS - 0.5) * WIDE
			_upright(x, WIDE / PLANKS - 0.012, -DEEP / 2, 0.02, wood.darkened(0.25 + 0.1 * (i % 2)))
		for side: int in [-1, 1]:
			_upright(side * (WIDE / 2 - BOARD / 2), BOARD, 0, DEEP, wood)
		for row in ROWS + 1:
			_row(row, wood, candles)
		if part != FOOT:
			for step: Array in [[0.05, 0.06, 0.03], [0.11, 0.05, 0.07]]:
				_made.box(Transform3D(Basis.IDENTITY, Vector3(0, HIGH / 2 + step[0], step[2] / 2)), Vector3(WIDE + step[2] * 2, step[1], DEEP + step[2]), wood.lightened(0.08))
		if part != HEAD:
			_made.box(Transform3D(Basis.IDENTITY, Vector3(0, -HIGH / 2 - 0.06, 0.015)), Vector3(WIDE + 0.06, 0.12, DEEP + 0.05), wood.darkened(0.1))
		for i in candles.size():
			var one: Array = candles[i]
			_made.candle(Vector3(one[1], _floor(one[0]), 0.06), 0.032, 0.2)
			_made.candle(Vector3(one[1] + 0.075, _floor(one[0]), 0.1), 0.026, 0.1)
		mesh = _made.mesh()
		_made = null

	## Where books stand in this row.
	func _floor(row: int) -> float:
		return -HIGH / 2 + row * ROW + BOARD / 2

	## Where it broke: it is there from the first height to the second.
	func _there(x: float) -> Vector2:
		var broken := 0.1 + 0.42 * x + 0.10 * sin(x * 23.0)
		return Vector2(broken + 0.05 if _part == HEAD else -HIGH / 2, broken - 0.05 if _part == FOOT else HIGH / 2)

	func _upright(x: float, wide: float, z: float, deep: float, color: Color) -> void:
		var there := _there(x)
		if _part == FOOT:
			there.y += _chance.randf_range(-0.16, 0.1)
		elif _part == HEAD:
			there.x += _chance.randf_range(-0.1, 0.16)
		_made.box(Transform3D(Basis.IDENTITY, Vector3(x, (there.x + there.y) / 2, z)), Vector3(wide, there.y - there.x, deep), color)
		if _part == WHOLE:
			return
		# Splinters
		var end := there.y if _part == FOOT else there.x
		for i in 2:
			var long := _chance.randf_range(0.08, 0.2)
			_made.box(Transform3D(Basis(Vector3.BACK, _chance.randf_range(-0.12, 0.12)), Vector3(x + (i - 0.5) * wide * 0.5, end + long * (0.4 if _part == FOOT else -0.4), z + (i - 0.5) * deep * 0.5)), Vector3(wide * 0.3, long, minf(deep, 0.06)), color.lightened(0.15))

	func _row(row: int, wood: Color, candles: Array) -> void:
		var high := _floor(row)
		# From where to where there still is a board
		var from := INF
		var to := -INF
		const STEPS := 24
		for i in STEPS + 1:
			var x := (float(i) / STEPS - 0.5) * (WIDE - BOARD * 2)
			var there := _there(x)
			if high > there.x and high < there.y + BOARD:
				from = minf(from, x)
				to = maxf(to, x)
		if to - from < 0.12:
			return
		_made.box(Transform3D(Basis.IDENTITY, Vector3((from + to) / 2, high - BOARD / 2, 0)), Vector3(to - from, BOARD, DEEP - 0.02), wood.lightened(0.05))
		if row == ROWS:
			return
		var x := from + 0.01
		var gap := _chance.randf_range(from, to)
		while x < to - 0.05:
			var wide := _chance.randf_range(0.038, 0.082)
			var tall := _chance.randf_range(0.21, 0.33)
			var deep := _chance.randf_range(0.19, 0.26)
			var middle := x + wide / 2
			x += wide + 0.002
			var lit: bool = candles.any(func(c: Array) -> bool: return c[0] == row and absf(middle - c[1] - 0.03) < 0.15)
			if lit or absf(middle - gap) < 0.1 or middle + wide / 2 > to or _there(middle).y < high + tall * 0.7:
				continue
			var color := COVERS[_chance.randi() % COVERS.size()].darkened(_chance.randf_range(0, 0.35))
			var lean := 0.0
			if _chance.randf() < 0.1 or absf(middle - gap + 0.14) < 0.05:
				lean = -0.2
				x += 0.04
			_made.book(Transform3D(Basis(Vector3.BACK, lean), Vector3(middle, high + tall / 2 + absf(lean) * 0.02, DEEP / 2 - deep / 2 - _chance.randf_range(0.02, 0.07))), Vector3(wide, tall, deep), color)
