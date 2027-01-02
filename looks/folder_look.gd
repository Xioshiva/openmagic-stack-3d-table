class_name FolderLook
extends Look
## A look from a folder with a look.json, see looks/README.md. The files are read while the
## program runs, so nobody has to open the Godot editor to add one.

var folder: String
var _about: Dictionary


## All looks in these folders, or none.
static func find_all() -> Array[Look]:
	var out: Array[Look] = []
	var places := [ProjectSettings.globalize_path("res://looks"), OS.get_executable_path().get_base_dir().path_join("looks"), ProjectSettings.globalize_path("user://looks")]
	for place: String in places:
		for sub in DirAccess.get_directories_at(place) if DirAccess.dir_exists_absolute(place) else PackedStringArray():
			var file := place.path_join(sub).path_join("look.json")
			if not FileAccess.file_exists(file):
				continue
			var about: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
			if about is Dictionary:
				out.append(FolderLook.new(file.get_base_dir(), about))
			else:
				push_warning("%s is not valid JSON" % file)
	return out


func _init(from: String, about: Dictionary) -> void:
	folder = from
	_about = about
	name = about.get("name", from.get_file())
	credit = about.get("credit", "")


func characters() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in _about.get("characters", []):
		out.append({"id": c.get("id", c.file), "name": c.get("name", "Player"), "color": Color(c.get("color", "#d9a85f"))})
	return out if out else super()


func again() -> Array[Color]:
	var out: Array[Color] = []
	out.assign(_about.get("again", ["#ec4f86", "#b066e6"]).map(func(color: String) -> Color: return Color(color)))
	return out if out else super()


func character(index: int) -> TableCharacter:
	var all: Array = _about.get("characters", [])
	if all.is_empty():
		return super(index)
	var who := index
	index = index % AGAIN % all.size()
	var one: Dictionary = all[index]
	var model := _model(one.file)
	var out: TableCharacter
	if model:
		_dress(model, one)
		model.position.y += one.get("up", 0.0)
		out = SkeletonCharacter.from_model(model, one.get("back", 0.0), one.get("hold", {}), _pose(one.get("pose", {})))
		var seat := _model(one.seat) if one.has("seat") else null
		if seat:
			seat.position.z -= one.get("back", 0.0)
			for mesh: MeshInstance3D in seat.find_children("*", "MeshInstance3D", true, false):
				mesh.layers = 2
			out.add_child(seat)
	else:
		out = TableCharacter.pawn(about(who).color)
	out.temper.merge(one.get("temper", {}), true)
	out.idle.likes = one.get("rest", {})
	if out is SkeletonCharacter:
		out.tucked = one.get("tucked", {})
		_paint(model, one.get("paint", {}))
		if who >= AGAIN:
			model.add_child(Dye.new(characters()[index].color, about(who).color))
	return out


func portrait(index: int) -> Texture2D:
	var who := about(index)
	var file := folder.path_join("portraits").path_join("%s.png" % who.id)
	var face := Image.load_from_file(file) if FileAccess.file_exists(file) else null
	if face and index >= AGAIN:
		face.resize(Portraits.SIZE, Portraits.SIZE, Image.INTERPOLATE_LANCZOS)
		face = Dye.picture(face, characters()[index % AGAIN].color, who.color)
	return Portraits.framed(face, who.color)


## Takes away what is not needed, and lets fur grow.
func _dress(model: Node3D, about: Dictionary) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if about.get("without", []).any(func(what: String) -> bool: return String(mesh.name).match(what)):
			mesh.free()
	for fur: Dictionary in about.get("fur", []):
		Fur.grow(model, fur.get("material", ""), fur.get("length", 0.02), _read_picture(fur.map) if fur.has("map") else null)


## How somebody sits: from look.json itself, or from a file of its own.
func _pose(from: Variant) -> Dictionary:
	if from is String:
		from = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(from)))
	return from if from is Dictionary else {}


## Gives materials of a model other colours, by their names.
static func _paint(model: Node3D, colors: Dictionary) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false) if colors else []:
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.get_active_material(i) as BaseMaterial3D
			if paint and colors.has(paint.resource_name):
				paint.albedo_color = Color(colors[paint.resource_name])


func room() -> Node3D:
	# One file or several
	var files: Array = _about.room if _about.get("room") is Array else [_about.room] if _about.has("room") else []
	var model := Node3D.new()
	for file: String in files:
		var part := _model(file)
		if part:
			model.add_child(part)
	ModelLoader.join(model)
	# The lamp that throws shadows hangs over the table, and the room is around it.
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not model.get_child_count():
		model.free()
		return super()
	var out := Node3D.new()
	out.add_child(model)
	for l: Dictionary in _about.get("lights", []):
		var at: Array = l.at
		var lamp := _lamp(Vector3(at[0], at[1], at[2]), Color(l.get("color", "#ffffff")), l.get("energy", 1.0), l.get("range", 4.0), l.get("shadow", false), l.get("spot", 0.0))
		if l.get("flicker", false):
			var script := Flicker.new()
			lamp.add_child(script)
			lamp.add_child(Effects.embers())
		if l.get("extra", false):
			Quality.only(lamp, "light")
		out.add_child(lamp)
	if _about.has("dust"):
		var air := Effects.dust(Color(_about.dust))
		Quality.only(air, "scenery")
		out.add_child(air)
	out.add_child(_reflections(_space(model)))
	out.add_child(_soft_edges())
	return out


func deep() -> float:
	return Opening.DEEP if _about.has("room") else super()


## The space that a model fills.
static func _space(model: Node3D) -> AABB:
	var out := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh:
			continue
		var box := ModelLoader._place_in(model, mesh) * mesh.get_aabb()
		out = out.merge(box) if out.size else box
	return out


func fires() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for l: Dictionary in _about.get("lights", []):
		if l.get("flicker", false):
			out.append(Vector3(l.at[0], l.at[1], l.at[2]))
	return out


func sounds() -> Dictionary:
	var out := {}
	var files: Dictionary = _about.get("sounds", {})
	for name: String in files:
		var path := folder.path_join(files[name])
		var stream: AudioStream
		match path.get_extension().to_lower():
			"ogg":
				stream = AudioStreamOggVorbis.load_from_file(path)
			"mp3":
				stream = AudioStreamMP3.load_from_file(path)
			"wav":
				stream = AudioStreamWAV.load_from_file(path)
		if not stream:
			push_warning("Could not read %s" % path)
			continue
		if name == "fire":
			if stream is AudioStreamWAV:
				stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
				stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
			else:
				stream.set("loop", true)
		out[name] = stream
	return out


func environment() -> Environment:
	var out := super()
	if _about.has("room"):
		out.remove_meta(Quality.CRISP)
	var about: Dictionary = _about.get("environment", {})
	out.background_color = Color(about.get("background", out.background_color.to_html()))
	out.ambient_light_color = Color(about.get("ambient", out.ambient_light_color.to_html()))
	out.ambient_light_energy = about.get("ambient_energy", out.ambient_light_energy)
	out.tonemap_exposure = about.get("exposure", 1.0)
	out.glow_intensity = about.get("glow", out.glow_intensity)
	out.tonemap_agx_white = about.get("white", out.tonemap_agx_white)
	out.adjustment_saturation = about.get("saturation", out.adjustment_saturation)
	out.adjustment_contrast = about.get("contrast", out.adjustment_contrast)
	return out


func cloth_material() -> Material:
	if _about.has("cloth"):
		return Cloth.printed(_picture("cloth"))
	if not _about.has("velvet"):
		return super()
	return Cloth.velvet(Color(_about.velvet), Color(_about.get("thread", "#d9a452")))


func card_back() -> Texture2D:
	return _picture("card_back") if _about.has("card_back") else super()


func _picture(key: String) -> Texture2D:
	return _read_picture(_about[key])


func _read_picture(file: String) -> Texture2D:
	var image := Image.load_from_file(folder.path_join(file))
	if not image:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _model(file: String) -> Node3D:
	return ModelLoader.read(folder.path_join(file), _about.get("flames", []), _about.get("materials", {}))


## Makes the light it hangs on move like a fire.
class Flicker extends Node:
	var _noise := FastNoiseLite.new()
	var _energy := 1.0
	var _time := randf() * 100

	func _ready() -> void:
		_noise.frequency = 0.9
		_energy = (get_parent() as Light3D).light_energy

	func _process(delta: float) -> void:
		_time += delta
		(get_parent() as Light3D).light_energy = _energy * (1.0 + 0.35 * _noise.get_noise_1d(_time * 4))
