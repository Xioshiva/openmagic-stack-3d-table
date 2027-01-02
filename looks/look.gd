class_name Look
extends RefCounted
## Everything about the table that is taste: the room, the table, who sits there and the backs of
## the cards. This one needs no files. FolderLook reads a look from a folder; see looks/README.md.

const TABLE_HEIGHT := 0.5
## In the space of each seat, from its origin to the edge of the cloth. See TableShape.
const HALF := 1.0
const FRAME := 0.075
## If more sit at a table than there are characters, some are there again, in other colours: this is added to their
## position in `characters` once for the first color of `again`, twice for the second, and so on.
const AGAIN := 100

var name := "Library among the stars"
var credit := ""


## Who can sit at the table: {id, name, color}.
func characters() -> Array[Dictionary]:
	return [
		{"id": "ash", "name": "Ash", "color": Color("d9764a")},
		{"id": "fern", "name": "Fern", "color": Color("5f9e6e")},
		{"id": "sky", "name": "Sky", "color": Color("5b8fc9")},
		{"id": "plum", "name": "Plum", "color": Color("9a6bb5")},
	]


## The colours of those who are there again.
func again() -> Array[Color]:
	return [Color("ec4f86"), Color("e3c93f")]


## The same as in `characters` for one of them, also for somebody who is there again.
func about(index: int) -> Dictionary:
	var all := characters()
	var out := all[index % AGAIN % all.size()]
	@warning_ignore("integer_division")
	var times := index / AGAIN
	if times:
		var colors := again()
		# A look with few characters needs more of them: each a good way around the color wheel from the one before.
		out.color = colors[times - 1] if times <= colors.size() else Color.from_hsv(fmod(0.09 + times * 0.382, 1), 0.62, 0.95)
	return out


## Makes one of them, by its position in `characters`.
func character(index: int) -> TableCharacter:
	var out := TableCharacter.pawn(about(index).color)
	out.add_child(Library.seat(about(index).color))
	return out


## How far below its place the table begins when a game opens. Where there is no floor, it comes out of the deep.
func deep() -> float:
	return 3.4


## A round picture of one of them, by its position in `characters`.
func portrait(index: int) -> Texture2D:
	return Portraits.framed(null, about(index).color)


## The world around the table, with its lights.
func room() -> Node3D:
	var out := Node3D.new()
	out.add_child(Library.new())
	out.add_child(_lamp(Vector3(0, 2.6, 0.1), Color("ffecd4"), 6.0, 4.6, true, 40))
	out.add_child(_lamp(Vector3(0, 2.6, 0.6), Color("ffd9b0"), 1.0, 5.5))
	# The light of the stars falls on whoever sits at the table from behind.
	for i in 2:
		var lamp := _lamp(Vector3(-2.6 if i else 2.6, 1.9, -2.2 if i else 2.2), Color("7f8cff") if i else Color("ffb878"), 2.6, 4.2)
		Quality.only(lamp, "light")
		out.add_child(lamp)
	out.add_child(_reflections(AABB(Vector3(-4, -2, -4), Vector3(8, 6, 8))))
	out.add_child(_soft_edges())
	return out


## Sounds that replace those in `sounds`: {name: AudioStream}.
func sounds() -> Dictionary:
	return {}


## Where a fire crackles.
func fires() -> Array[Vector3]:
	return []


## The light that is everywhere, and what the camera makes of it. Quality decides which of it is shown.
func environment() -> Environment:
	var out := Environment.new()
	out.background_mode = Environment.BG_COLOR
	out.background_color = Color("14121c")
	out.set_meta(Quality.CRISP, true)
	out.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	out.ambient_light_color = Color("9aa3c0")
	out.ambient_light_energy = 0.4
	# Keeps the colours of what is very bright, such as lamps and fire, instead of turning it white.
	out.tonemap_mode = Environment.TONE_MAPPER_AGX
	out.tonemap_agx_white = 6.0
	out.adjustment_enabled = true
	out.adjustment_saturation = 1.12
	out.adjustment_contrast = 1.12
	out.ssao_radius = 0.22
	out.ssao_intensity = 2.0
	out.ssao_power = 1.4
	out.glow_enabled = true
	out.glow_intensity = 0.45
	out.glow_bloom = 0.0
	out.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	out.glow_hdr_threshold = 1.1
	# Light that bounces off what is on the screen.
	out.ssil_radius = 1.2
	out.ssil_intensity = 0.8
	return out


## What the game is played on, for so many players. The cloth is at TABLE_HEIGHT, and TableShape says how far it reaches.
## `shape` is another one than the usual for that number, for the views at which nobody sits at the table.
func table(players := 4, shape: TableShape = null) -> Board:
	var out := Board.new(cloth_material(), shape if shape else TableShape.of(players))
	if out.around:
		out.around.show_back(card_back())
	return out


func cloth_material() -> Material:
	return Cloth.velvet(Color("14463f"), Color("d9a452"))


## The picture on the back of every card.
func card_back() -> Texture2D:
	var fade := GradientTexture2D.new()
	fade.width = 256
	fade.height = 358
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 1.0)
	var colors := Gradient.new()
	colors.set_color(0, Color("d9a85f"))
	colors.set_color(1, Color("20305c"))
	colors.add_point(0.18, Color("d9a85f"))
	colors.add_point(0.2, Color("2b3f78"))
	fade.gradient = colors
	return fade


static func _shape(parent: Node3D, mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.material_override = material
	out.position = at
	if parent:
		parent.add_child(out)
	return out


static func _box(parent: Node3D, material: Material, size: Vector3, at: Vector3) -> void:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	box.mesh = mesh
	box.material_override = material
	box.position = at
	parent.add_child(box)


## What shines shows the room around it. `room` is the space inside the walls.
static func _reflections(room: AABB) -> ReflectionProbe:
	var out := ReflectionProbe.new()
	out.size = room.size
	out.position = room.get_center()
	out.origin_offset = Vector3(0, TABLE_HEIGHT + 0.7, 0) - out.position
	out.box_projection = true
	out.interior = true
	out.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	# Drawn once. People and cards move, so they are not in it.
	out.update_mode = ReflectionProbe.UPDATE_ONCE
	out.cull_mask = 1
	out.max_distance = 12
	Quality.only(out, "light")
	return out


## The corners of the picture get a little darker, below all buttons and words.
static func _soft_edges() -> CanvasLayer:
	const CODE := "
shader_type canvas_item;
void fragment() {
	vec2 from = (UV - 0.5) * vec2(1.0, 0.92);
	COLOR = vec4(0.03, 0.015, 0.04, smoothstep(0.36, 0.86, length(from)) * 0.55);
}"
	var out := CanvasLayer.new()
	out.layer = -1
	var sheet := ColorRect.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.material = _shader(CODE)
	out.add_child(sheet)
	return out


## A lamp that shines everywhere, or only down, in a cone of so many degrees.
static func _lamp(at: Vector3, color: Color, energy: float, reach: float, shadow := false, cone := 0.0) -> Light3D:
	var lamp: Light3D
	if cone > 0:
		var spot := SpotLight3D.new()
		spot.rotation.x = -PI / 2
		spot.spot_range = reach
		spot.spot_angle = cone
		spot.spot_angle_attenuation = 0.8
		lamp = spot
	else:
		var omni := OmniLight3D.new()
		omni.omni_range = reach
		lamp = omni
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	if shadow:
		Quality.shades(lamp)
	lamp.shadow_blur = 1.5
	lamp.light_size = 0.06 if shadow else 0.0
	return lamp


static func _shader(code: String, values := {}) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var out := ShaderMaterial.new()
	out.shader = shader
	for name: String in values:
		out.set_shader_parameter(name, values[name])
	return out


static func _brass() -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = Color("d9a15a")
	out.metallic = 1.0
	out.roughness = 0.38
	return out


## Darker than brass, and worn bright where hands touch it.
static func bronze() -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = Color("b0713c")
	out.metallic = 1.0
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var worn := NoiseTexture2D.new()
	worn.width = 256
	worn.height = 256
	worn.seamless = true
	worn.generate_mipmaps = true
	worn.noise = noise
	out.roughness_texture = worn
	out.roughness = 0.8
	out.uv1_triplanar = true
	out.uv1_scale = Vector3.ONE * 5
	return out
