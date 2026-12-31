class_name CardFaces
extends Node
## Keeps one material for each different card front. It starts as a drawn text card and gets the
## picture later, if there is one. Every card on the table that uses it changes with it.

signal changed(key: String)

const SIZE := Vector2i(512, 716)

var back: Texture2D
var pictures: Pictures
## Finds the engine's definition for a card number.
var definition: Callable

var _materials := {}
var _to_draw: Array[Dictionary] = []
var _drawing := false
var _viewport: SubViewport
var _drawer: CardDrawer


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.size = SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_drawer = CardDrawer.new()
	_drawer.size = SIZE
	_viewport.add_child(_drawer)
	add_child(_viewport)
	if pictures:
		pictures.found.connect(func(key: String, picture: Texture2D) -> void: _paint(key, picture))


## Cards with the same key look the same.
static func key_of(card: Dictionary) -> String:
	var now: Dictionary = card.now
	return "%s%s|%s|%s" % ["token " if card.get("token") else "", now.name, "".join(PackedStringArray(now.colors)), card.card if card.get("token") else ""]


## The material of a card's front.
func front(card: Dictionary) -> StandardMaterial3D:
	var key := key_of(card)
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("6f6858")
		material.roughness = 0.6
		material.metallic_specular = 0.25
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_materials[key] = material
		_to_draw.append({"key": key, "card": card})
		if not _drawing:
			_draw_all.call_deferred()
		if pictures and card.now.name:
			var printed: Dictionary = definition.call(card.card)
			# A copy of another card has that card's name and picture.
			var known := printed if printed.get("name") == card.now.name else {"name": card.now.name, "colors": card.now.colors}
			pictures.want(key, known, card.get("token", false))
	return _materials[key]


## The picture on the front for flat views, or null while it is not there yet.
func picture(card: Dictionary) -> Texture2D:
	return front(card).albedo_texture


func _paint(key: String, picture: Texture2D) -> void:
	var material: StandardMaterial3D = _materials[key]
	# Half of the light is the card's own, so that it can be read in every room.
	material.albedo_color = Color(0.5, 0.5, 0.5)
	material.albedo_texture = picture
	material.emission_enabled = true
	material.emission_texture = picture
	material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	material.emission = Color.WHITE
	material.emission_energy_multiplier = 0.42
	changed.emit(key)


func _draw_all() -> void:
	if _drawing:
		return
	_drawing = true
	while _to_draw and is_inside_tree():
		var next: Dictionary = _to_draw.pop_front()
		if _materials[next.key].albedo_texture:
			continue
		_drawer.card = next.card
		_drawer.queue_redraw()
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var image := _viewport.get_texture().get_image()
		# The picture may have been quicker.
		if image and not _materials[next.key].albedo_texture:
			image.generate_mipmaps()
			_paint(next.key, ImageTexture.create_from_image(image))
	_drawing = false
