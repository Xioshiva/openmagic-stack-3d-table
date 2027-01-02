class_name WideTable
extends Node3D
## The tables that are as wide as the screen, and at which nobody sits. In the essential view it lies in the middle of the sky:
## the cloth, the runes and the island with its worlds. In the view from above it is the cloth with its rim, and nothing
## else. Places paints the parts of the players, and Quarters says where they are.

var board: Board
## What it was made for.
var quarters: Quarters


func _init(look: Look, for_board: Quarters) -> void:
	quarters = for_board
	var shape := quarters.table()
	board = look.table(quarters.players, shape)
	var middle := quarters.middle_of_table()
	board.position = Vector3(middle.x, 0, middle.y)
	# What flies around the other tables would fly between us and the cards.
	if board.around:
		board.around.visible = false
		board.around.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(board)
	var sun := DirectionalLight3D.new()
	# From the upper left, as on a screen. There it also lies on one's own hand.
	sun.rotation = Vector3(-PI * 0.31, -PI * 0.8, 0)
	sun.light_color = Color("fff0d8")
	sun.light_energy = 1.25
	# Nothing may glare on the cards.
	sun.light_specular = 0.2
	sun.light_angular_distance = 1.5
	sun.shadow_blur = 1.6
	sun.directional_shadow_max_distance = 6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	Quality.shades(sun)
	add_child(sun)


## Whether it fits this board as well. Then only the camera is somewhere else.
func fits(other: Quarters) -> bool:
	return other.players == quarters.players and other.all().size.is_equal_approx(quarters.all().size) and is_equal_approx(other.dot, quarters.dot)


## Even light, so that all cards can be read equally well.
static func light(look: Look) -> Environment:
	var out := look.environment()
	out.background_mode = Environment.BG_COLOR
	out.background_color = Color("0b0d18")
	out.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	out.ambient_light_color = Color("c3c8e0")
	out.ambient_light_energy = 0.62
	# Pictures on cards look like the files they come from. The plain renderer for old graphics cards has too much light for that.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		out.tonemap_exposure = 0.85
	else:
		out.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	out.set_meta(Quality.CRISP, true)
	return out
