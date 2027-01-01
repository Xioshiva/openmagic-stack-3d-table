class_name Calm
## How loud everything around the cloth is. While the player has to decide, and while there is a fight, the scenery moves
## slower and shines less, so that the cards stand out. Afterwards it comes back. TableView says when, and Board keeps the
## time.
##
## What is part of the scenery takes its clock from here: `pace` for scripts, and `shader` for materials. Put particles
## into the group AIR, and lamps that no script changes into `lamp`.

## How fast and how bright the scenery is while it is calm. 1 is as usual.
const PACE := 0.3
const LIGHT := 0.5
## How many seconds it takes to become calm, how long it stays so after nobody asked for it any more, and how long it
## then takes to come back. Between two questions it does not flicker.
const DOWN := 0.9
const STAYS := 1.6
const UP := 1.8
const AIR := &"scenery_air"
const LAMPS := &"scenery_lamps"

static var pace := 1.0
static var light := 1.0
static var _wanted := false
static var _deep := 0.0
static var _stays := 0.0
static var _clock := 0.0


static func want(on: bool) -> void:
	_wanted = on


## At once, without a way there.
static func jump_to(on: bool) -> void:
	_wanted = on
	_stays = 0.0
	_deep = 1.0 if on else 0.0
	_set_out()


## A lamp of the scenery that shines evenly.
static func lamp(one: Light3D) -> void:
	one.set_meta("usual", one.light_energy)
	one.add_to_group(LAMPS)


## Once in every picture, for everything of the scenery in this tree.
static func go_on(delta: float, tree: SceneTree) -> void:
	var was := _deep
	if _wanted:
		_stays = STAYS
		_deep = move_toward(_deep, 1.0, delta / DOWN)
	elif _stays > 0:
		_stays -= delta
	else:
		_deep = move_toward(_deep, 0.0, delta / UP)
	if was != _deep:
		_set_out()
		for air: GPUParticles3D in tree.get_nodes_in_group(AIR):
			air.speed_scale = pace
			air.transparency = 1 - light
		for one: Light3D in tree.get_nodes_in_group(LAMPS):
			one.light_energy = one.get_meta("usual") * light
	# It begins anew before small steps are lost in large numbers, like TIME.
	_clock = fmod(_clock + delta * pace, 3600.0)
	RenderingServer.global_shader_parameter_set(&"scenery_time", _clock)


static func _set_out() -> void:
	var soft := smoothstep(0.0, 1.0, _deep)
	pace = lerpf(1.0, PACE, soft)
	light = lerpf(1.0, LIGHT, soft)
	RenderingServer.global_shader_parameter_set(&"scenery_light", light)


## Like Look._shader, for something that belongs to the scenery: TIME goes slower there while it is calm, and what it
## shines by itself gets darker.
static func shader(code: String, values := {}) -> ShaderMaterial:
	return Look._shader(quiet(code), values)


## The same code with the clock and the light of the scenery.
static func quiet(code: String) -> String:
	var time := RegEx.create_from_string("\\bTIME\\b")
	code = time.sub(code, "scenery_time", true)
	var kind := code.find(";", code.find("shader_type")) + 1
	code = code.insert(kind, "\nglobal uniform float scenery_time;\nglobal uniform float scenery_light;")
	var at := code.find("{", code.find("void fragment()"))
	var deep := 0
	while at < code.length():
		deep += int(code[at] == "{") - int(code[at] == "}")
		if deep == 0:
			break
		at += 1
	return code.insert(at, "\tALBEDO *= scenery_light;\n" if "unshaded" in code else "\tEMISSION *= scenery_light;\n\tALBEDO *= mix(1.0, scenery_light, 0.5);\n")
