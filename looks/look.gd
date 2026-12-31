class_name Look
extends RefCounted
## Everything about the table that is taste: the room, the table, who sits there and the backs of
## the cards. This one needs no files. FolderLook reads a look from a folder; see looks/README.md.

const TABLE_HEIGHT := 0.5
## From the middle of the table to the edge of the cloth.
const HALF := 1.0
const FRAME := 0.075

var name := "Simple"
var credit := ""


## Who can sit at the table: {id, name, color}.
func characters() -> Array[Dictionary]:
	return [
		{"id": "ash", "name": "Ash", "color": Color("d9764a")},
		{"id": "fern", "name": "Fern", "color": Color("5f9e6e")},
		{"id": "sky", "name": "Sky", "color": Color("5b8fc9")},
		{"id": "plum", "name": "Plum", "color": Color("9a6bb5")},
	]


## Makes one of them, by its position in `characters`.
func character(index: int) -> TableCharacter:
	return TableCharacter.pawn(characters()[index].color)


## The world around the table, with its lights.
func room() -> Node3D:
	var out := Node3D.new()
	var floor_plate := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 4
	disc.bottom_radius = 4
	disc.height = 0.02
	floor_plate.mesh = disc
	floor_plate.position.y = -0.01
	floor_plate.material_override = _wood(Color("6b4a33"), 3)
	out.add_child(floor_plate)
	out.add_child(_lamp(Vector3(0, 2.4, 0.1), Color("ffd9a8"), 5.0, 4.5, true, 42))
	out.add_child(_lamp(Vector3(0, 2.4, 0.1), Color("ffd9a8"), 1.2, 5))
	out.add_child(_lamp(Vector3(-2.2, 1.6, 1.8), Color("8fb4ff"), 1.2, 6))
	out.add_child(_lamp(Vector3(2.2, 1.6, -1.8), Color("ff9d6b"), 1.2, 6))
	out.add_child(Effects.dust(Color("ffd9a8")))
	return out


## Sounds that replace those of SoundMaker: {name: AudioStream}.
func sounds() -> Dictionary:
	return {}


## Where a fire crackles.
func fires() -> Array[Vector3]:
	return []


## The light that is everywhere, and what the camera makes of it. `fine` is for strong graphics cards.
func environment(fine := true) -> Environment:
	var out := Environment.new()
	out.background_mode = Environment.BG_COLOR
	out.background_color = Color("1b1520")
	out.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	out.ambient_light_color = Color("a89cb8")
	out.ambient_light_energy = 0.35
	out.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	out.ssao_enabled = fine
	out.ssao_radius = 0.25
	out.ssao_intensity = 1.6
	out.glow_enabled = true
	out.glow_intensity = 0.5
	out.glow_bloom = 0.02
	# Light that bounces off what is on the screen.
	out.ssil_enabled = fine
	out.ssil_radius = 1.2
	out.ssil_intensity = 0.9
	return out


## A square table. The cloth is at TABLE_HEIGHT and reaches from -HALF to HALF.
func table() -> Node3D:
	var out := Node3D.new()
	var wood := frame_material()
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color("c9814f")
	trim.metallic = 0.85
	trim.roughness = 0.35

	var cloth := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALF, HALF) * 2
	cloth.mesh = plane
	cloth.position.y = TABLE_HEIGHT
	cloth.material_override = cloth_material()
	out.add_child(cloth)

	var outer := HALF + FRAME
	_box(out, wood, Vector3(outer * 2 - 0.02, 0.035, outer * 2 - 0.02), Vector3(0, TABLE_HEIGHT - 0.0185, 0))
	_box(out, wood, Vector3(outer * 1.72, 0.07, outer * 1.72), Vector3(0, TABLE_HEIGHT - 0.07, 0))
	for i in 4:
		var side := Node3D.new()
		side.rotation.y = i * PI / 2
		out.add_child(side)
		_box(side, wood, Vector3(outer * 2 - FRAME, 0.05, FRAME), Vector3(-FRAME / 2, TABLE_HEIGHT - 0.012, HALF + FRAME / 2))
		_box(side, trim, Vector3(HALF * 2, 0.004, 0.006), Vector3(0, TABLE_HEIGHT + 0.0125, HALF + 0.006))
		var corner := MeshInstance3D.new()
		var cap := CylinderMesh.new()
		cap.top_radius = 0.016
		cap.bottom_radius = 0.022
		cap.height = 0.01
		corner.mesh = cap
		corner.material_override = trim
		corner.position = Vector3(HALF + FRAME / 2, TABLE_HEIGHT + 0.016, HALF + FRAME / 2)
		side.add_child(corner)
		var leg := MeshInstance3D.new()
		var post := CylinderMesh.new()
		post.top_radius = 0.06
		post.bottom_radius = 0.035
		post.height = TABLE_HEIGHT - 0.08
		leg.mesh = post
		leg.material_override = wood
		leg.position = Vector3(outer * 0.8, post.height / 2, outer * 0.8)
		side.add_child(leg)
	return out


func cloth_material() -> Material:
	var out := StandardMaterial3D.new()
	out.albedo_color = Color("1f4f4c")
	out.roughness = 1.0
	return out


func frame_material() -> Material:
	return _wood(Color("7a4a2a"), 6)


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


static func _box(parent: Node3D, material: Material, size: Vector3, at: Vector3) -> void:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	box.mesh = mesh
	box.material_override = material
	box.position = at
	parent.add_child(box)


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
	lamp.shadow_enabled = shadow
	lamp.shadow_blur = 1.5
	lamp.light_size = 0.06 if shadow else 0.0
	return lamp


## Something like wood, without a picture.
static func _wood(color: Color, detail: float) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var grain := NoiseTexture2D.new()
	grain.width = 512
	grain.height = 512
	grain.seamless = true
	grain.noise = noise
	var colors := Gradient.new()
	colors.set_color(0, color.darkened(0.45))
	colors.set_color(1, color.lightened(0.12))
	grain.color_ramp = colors
	var out := StandardMaterial3D.new()
	out.albedo_texture = grain
	out.uv1_triplanar = true
	out.uv1_scale = Vector3(0.25, 2.0, 2.0) * detail / 6
	out.roughness = 0.6
	return out
