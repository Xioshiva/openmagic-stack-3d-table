class_name ModelLoader
extends RefCounted
## Reads a glTF file while the program runs, and prepares it as well as the Godot editor would:
## smaller copies of its pictures and simpler versions of its shapes, for when it is far away.
## It also keeps what Godot leaves out: the sheen of velvet and fur, hair with clean edges, and
## flames that move.

static var _pictures: ModelPictures


## `flames` are names of materials that burn. `paints` changes materials by name:
## {name: {"glow": 0.5, "roughness": 0.3, "metallic": 1.0}}.
static func read(path: String, flames: Array = [], paints: Dictionary = {}) -> Node3D:
	if not _pictures:
		_pictures = ModelPictures.new()
		GLTFDocument.register_gltf_document_extension(_pictures, true)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	# Pictures stay as they are, because the runtime cannot compress them quickly.
	state.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_EMBED_AS_UNCOMPRESSED
	if document.append_from_file(path, state) != OK:
		push_warning("Could not read %s" % path)
		return null
	_improve_materials(state, paints)
	var meshes := state.meshes
	if flames:
		for m: GLTFMesh in meshes:
			_light_flames(m, flames)
	# This is slow, and shapes do not depend on each other. Hair is left as it is, because it would fall out.
	var solid := meshes.filter(func(m: GLTFMesh) -> bool: return not _has_hair(m.mesh))
	if solid:
		var task := WorkerThreadPool.add_group_task(func(i: int) -> void: (solid[i] as GLTFMesh).mesh.generate_lods(25, 0, []), solid.size())
		WorkerThreadPool.wait_for_group_task_completion(task)
	return document.generate_scene(state)


## Puts everything that never moves and has the same material into one mesh. The graphics card is told about each
## mesh on its own, several times in every picture, so a room of a hundred pieces is a lot to say.
static func join(model: Node3D) -> void:
	var tools := {}  # [material, format]: SurfaceTool
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var place := _place_in(model, mesh)
		if mesh.skin or mesh.get_blend_shape_count() or place.basis.determinant() <= 0 or mesh.get_child_count():
			continue
		var paints := range(mesh.mesh.get_surface_count()).map(func(i: int) -> Material: return mesh.get_active_material(i))
		# Flames are measured on their own. See-through things are sorted by where they are.
		if paints.any(func(paint: Material) -> bool: return not paint is BaseMaterial3D or (paint as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA):
			continue
		for i in paints.size():
			var kind := [paints[i], mesh.mesh.surface_get_format(i)]
			if not tools.has(kind):
				tools[kind] = SurfaceTool.new()
			(tools[kind] as SurfaceTool).append_from(mesh.mesh, i, place)
		mesh.mesh = null
	for kind: Array in tools:
		var out := MeshInstance3D.new()
		out.mesh = (tools[kind] as SurfaceTool).commit()
		out.mesh.surface_set_material(0, kind[0])
		out.name = "Joined"
		model.add_child(out)


static func _place_in(model: Node3D, node: Node3D) -> Transform3D:
	var out := Transform3D.IDENTITY
	while node != model:
		out = node.transform * out
		node = node.get_parent_node_3d()
	return out


# ---- Materials ----

static func _improve_materials(state: GLTFState, paints: Dictionary) -> void:
	var written: Array = state.json.get("materials", [])
	var cut: Array = state.get_additional_data("cut_out") if state.get_additional_data("cut_out") else []
	for i in mini(written.size(), state.materials.size()):
		var paint := state.materials[i] as BaseMaterial3D
		if not paint:
			continue
		var about: Dictionary = written[i]
		paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var more: Dictionary = about.get("extensions", {})
		if more.has("KHR_materials_sheen"):
			var sheen: Array = more.KHR_materials_sheen.get("sheenColorFactor", [0, 0, 0])
			var strength: float = maxf(sheen[0], maxf(sheen[1], sheen[2]))
			paint.rim_enabled = strength > 0
			paint.rim = 0.35 * strength
			paint.rim_tint = 0.7
		var coat: float = more.get("KHR_materials_clearcoat", {}).get("clearcoatFactor", 0.0)
		if coat > 0:
			paint.clearcoat_enabled = true
			paint.clearcoat = coat
			paint.clearcoat_roughness = more.KHR_materials_clearcoat.get("clearcoatRoughnessFactor", 0.0)
		if about.get("alphaMode") == "BLEND" and _picture_of(about, state) in cut:
			# See-through triangles are drawn in the wrong order when many lie on top of each other.
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			paint.alpha_scissor_threshold = 0.4
			paint.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
			paint.alpha_antialiasing_edge = 0.25
		var changes: Dictionary = paints.get(paint.resource_name, {})
		if changes.has("glow"):
			paint.emission_energy_multiplier = changes.glow
		if changes.has("roughness"):
			paint.roughness = changes.roughness
		if changes.has("metallic"):
			paint.metallic = changes.metallic


static func _has_hair(mesh: ImporterMesh) -> bool:
	return range(mesh.get_surface_count()).any(func(i: int) -> bool:
		var paint := mesh.get_surface_material(i) as BaseMaterial3D
		return paint and paint.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)


## The number of the picture that a material shows, or -1.
static func _picture_of(about: Dictionary, state: GLTFState) -> int:
	var texture: Variant = about.get("pbrMetallicRoughness", {}).get("baseColorTexture", {}).get("index")
	return int(state.json.textures[int(texture)].get("source", -1)) if texture != null else -1


## Reads the pictures in a file, with smaller copies for a distance, and notes which are cut out.
class ModelPictures extends GLTFDocumentExtension:
	func _import_preflight(_state: GLTFState, _extensions: PackedStringArray) -> Error:
		return OK

	func _parse_image_data(state: GLTFState, bytes: PackedByteArray, kind: String, out: Image) -> Error:
		if kind == "image/png":
			out.load_png_from_buffer(bytes)
		elif kind == "image/jpeg":
			out.load_jpg_from_buffer(bytes)
		var count: int = state.get_additional_data("pictures") if state.get_additional_data("pictures") else 0
		state.set_additional_data("pictures", count + 1)
		if out.is_empty():
			return OK
		if _is_cut_out(out):
			var cut: Array = state.get_additional_data("cut_out") if state.get_additional_data("cut_out") else []
			state.set_additional_data("cut_out", cut + [count])
		out.generate_mipmaps()
		return OK

	## Hair and leaves are mostly either solid or empty. Glass is in between.
	static func _is_cut_out(image: Image) -> bool:
		if image.get_format() != Image.FORMAT_RGBA8:
			return false
		var bytes := image.get_data()
		var step := maxi(1, bytes.size() / 4 / 4096) * 4
		var empty := 0
		var between := 0
		var all := 0
		for at in range(3, bytes.size(), step):
			all += 1
			if bytes[at] < 26:
				empty += 1
			elif bytes[at] < 230:
				between += 1
		return empty > all * 0.02 and between < all * 0.3


# ---- Flames ----

const FLAME := "
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec3 hot : source_color;
uniform vec3 cool : source_color;
uniform float bright = 2.0;
varying float up;
void vertex() {
	// Red: how far up this flame, green: a number for this flame, blue: how high it is.
	up = COLOR.r;
	float bend = up * up * COLOR.b * 0.6;
	float t = TIME * (3.2 + COLOR.g * 1.8) + COLOR.g * 40.0;
	VERTEX.x += bend * (0.26 * sin(t * 1.7 + up * 3.0) + 0.14 * sin(t * 3.9 - up * 6.0));
	VERTEX.z += bend * (0.2 * sin(t * 1.3 - up * 4.0 + 2.0) + 0.12 * sin(t * 4.3 + up * 5.0));
	VERTEX.y += bend * (0.2 * sin(t * 2.3) + 0.12 * sin(t * 5.7 + 1.0));
}
void fragment() {
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.6);
	ALBEDO = mix(hot, cool, smoothstep(0.15, 1.0, up * 0.75 + edge * 0.6)) * bright;
}"
static var _flame: Shader


## Makes the parts of a mesh burn that have one of these materials.
static func _light_flames(from: GLTFMesh, flames: Array) -> void:
	var old := from.mesh
	var burns := range(old.get_surface_count()).filter(func(i: int) -> bool:
		return old.get_surface_material(i) and old.get_surface_material(i).resource_name in flames)
	if burns.is_empty() or old.get_blend_shape_count():
		return
	if not _flame:
		_flame = Shader.new()
		_flame.code = FLAME
	var mesh := ImporterMesh.new()
	mesh.resource_name = old.resource_name
	for i in old.get_surface_count():
		var arrays := old.get_surface_arrays(i)
		var paint := old.get_surface_material(i)
		if i in burns:
			arrays[Mesh.ARRAY_COLOR] = _measure_flames(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX])
			var glow: Color = (paint as BaseMaterial3D).emission
			paint = ShaderMaterial.new()
			paint.shader = _flame
			paint.set_shader_parameter("cool", glow)
			paint.set_shader_parameter("hot", glow.lerp(Color(1, 0.93, 0.62), 0.75))
		mesh.add_surface(old.get_surface_primitive_type(i), arrays, [], {}, paint, old.get_surface_name(i))
	from.mesh = mesh


## Finds the single flames in a surface. Returns for every corner how far up its flame it is, a
## number for that flame, and how high the flame is (1 is 0.6 metres), as a colour.
static func _measure_flames(points: PackedVector3Array, indices: PackedInt32Array) -> PackedColorArray:
	var group := PackedInt32Array(range(points.size()))
	var same := {}
	for i in points.size():
		group[i] = same.get_or_add(points[i].snappedf(0.0004), i)
	for i in range(0, indices.size(), 3):
		var a := _root(group, indices[i])
		for k in [1, 2]:
			group[_root(group, indices[i + k])] = a
	var low := {}
	var high := {}
	for i in points.size():
		var g := _root(group, i)
		low[g] = minf(low.get(g, INF), points[i].y)
		high[g] = maxf(high.get(g, -INF), points[i].y)
	var out := PackedColorArray()
	for i in points.size():
		var g := _root(group, i)
		var tall: float = high[g] - low[g]
		out.append(Color((points[i].y - low[g]) / maxf(tall, 0.0001), fposmod(g * 0.618, 1.0), minf(1, tall / 0.6)))
	return out


static func _root(group: PackedInt32Array, i: int) -> int:
	while group[i] != i:
		i = group[i]
	return i
