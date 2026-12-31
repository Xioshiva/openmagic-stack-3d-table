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


func character(index: int) -> TableCharacter:
	var all: Array = _about.get("characters", [])
	if all.is_empty():
		return super(index)
	var model := _model(all[index].file)
	var out: TableCharacter = SkeletonCharacter.from_model(model, all[index].get("back", 0.0)) if model else TableCharacter.pawn(Color(all[index].get("color", "#d9a85f")))
	out.temper.merge(all[index].get("temper", {}), true)
	if out is SkeletonCharacter:
		out.tucked = all[index].get("tucked", {})
	return out


func room() -> Node3D:
	# One file or several
	var files: Array = _about.room if _about.get("room") is Array else [_about.room] if _about.has("room") else []
	var model := Node3D.new()
	for file: String in files:
		var part := _model(file)
		if part:
			model.add_child(part)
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
			Quality.only(lamp, Quality.FROM_MEDIUM)
		out.add_child(lamp)
	if _about.has("dust"):
		var air := Effects.dust(Color(_about.dust))
		Quality.only(air, Quality.FROM_MEDIUM)
		out.add_child(air)
	out.add_child(_reflections(_space(model)))
	out.add_child(_soft_edges())
	return out


## The space that a model fills.
static func _space(model: Node3D) -> AABB:
	var out := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var place := Transform3D.IDENTITY
		var node: Node3D = mesh
		while node:
			place = node.transform * place
			node = node.get_parent_node_3d()
		var box := place * mesh.get_aabb()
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
	return Cloth.velvet(Color(_about.velvet), Color(_about.get("thread", "#d9a452")), Centre.OUTER)


## A picture has its own middle.
func centre() -> Centre:
	if _about.has("cloth"):
		return null
	return Centre.new(Color(_about.sky), Color(_about.get("thread", "#e0a95a"))) if _about.has("sky") else super()


func frame_material() -> Material:
	if not _about.has("wood"):
		return super()
	var out := StandardMaterial3D.new()
	out.albedo_texture = _picture("wood")
	out.albedo_color = Color(_about.get("varnish", "#ffffff"))
	out.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	out.uv1_scale = Vector3.ONE * 1.6
	out.roughness = 0.45
	out.clearcoat_enabled = true
	out.clearcoat = 0.35
	out.clearcoat_roughness = 0.3
	return out


func card_back() -> Texture2D:
	return _picture("card_back") if _about.has("card_back") else super()


func _picture(key: String) -> Texture2D:
	var image := Image.load_from_file(folder.path_join(_about[key]))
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
