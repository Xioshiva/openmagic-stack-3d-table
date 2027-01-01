class_name Dye
extends Node
## Gives the model that it is added to other colours, so that somebody can sit at a table twice: everything turns around
## the color wheel until `from` has become `to`, and what was grey takes on a little of it. The graphics card does
## that once for each picture, in the first frame, and then this node goes away.

const CODE := "
shader_type canvas_item;
uniform float turn;
uniform vec3 to;
void fragment() {
	vec4 color = texture(TEXTURE, UV);
	vec3 was = color.rgb;
	// Around the axis from black to white
	vec3 axis = vec3(0.57735);
	vec3 now = was * cos(turn) + cross(axis, was) * sin(turn) + axis * dot(axis, was) * (1.0 - cos(turn));
	float bright = dot(was, vec3(0.3, 0.59, 0.11));
	COLOR = vec4(clamp(mix(now, to * bright * 1.7, 0.32), 0.0, 1.0), color.a);
}"

var _turn: float
var _to: Color


func _init(from: Color, to: Color) -> void:
	_turn = turn_between(from, to)
	_to = to


## How far around the color wheel it is from one color to another, as an angle.
static func turn_between(from: Color, to: Color) -> float:
	return angle_difference(from.h * TAU, to.h * TAU)


func _ready() -> void:
	# Without a graphics card there are no pictures to paint.
	if DisplayServer.get_name() == "headless":
		return queue_free()
	var paints := {}  # the picture of a material, or null: [materials]
	for mesh: MeshInstance3D in get_parent().find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count() if mesh.mesh else 0:
			var paint := mesh.get_active_material(i) as BaseMaterial3D
			if not paint or paint.emission_enabled:
				continue
			if not paint.albedo_texture:
				paint.albedo_color = one_color(paint.albedo_color, _turn, _to)
			elif not paint in paints.get_or_add(paint.albedo_texture, []):
				paints[paint.albedo_texture].append(paint)
	var shader := Shader.new()
	shader.code = CODE
	var wet := {}
	for picture: Texture2D in paints:
		var view := SubViewport.new()
		view.size = picture.get_size()
		view.transparent_bg = true
		view.disable_3d = true
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		var sheet := TextureRect.new()
		sheet.texture = picture
		sheet.material = ShaderMaterial.new()
		sheet.material.shader = shader
		sheet.material.set_shader_parameter("turn", _turn)
		sheet.material.set_shader_parameter("to", Vector3(_to.r, _to.g, _to.b))
		view.add_child(sheet)
		add_child(view)
		wet[picture] = view
	await RenderingServer.frame_post_draw
	for picture: Texture2D in wet:
		var done: Image = wet[picture].get_texture().get_image()
		done.generate_mipmaps()
		var dry := ImageTexture.create_from_image(done)
		for paint: BaseMaterial3D in paints[picture]:
			paint.albedo_texture = dry
	for fur: Fur in get_parent().find_children("*", "Fur", true, false):
		fur.paint_again()
	queue_free()


## The same for a small picture, without the graphics card.
static func picture(was: Image, from: Color, to: Color) -> Image:
	var out := Image.create_empty(was.get_width(), was.get_height(), false, Image.FORMAT_RGBA8)
	var turn := turn_between(from, to)
	for y in was.get_height():
		for x in was.get_width():
			out.set_pixel(x, y, one_color(was.get_pixel(x, y), turn, to))
	return out


static func one_color(was: Color, turn: float, to: Color) -> Color:
	var color := Vector3(was.r, was.g, was.b).rotated(Vector3.ONE.normalized(), turn)
	color = color.lerp(Vector3(to.r, to.g, to.b) * (was.r * 0.3 + was.g * 0.59 + was.b * 0.11) * 1.7, 0.32).clampf(0, 1)
	return Color(color.x, color.y, color.z, was.a)
