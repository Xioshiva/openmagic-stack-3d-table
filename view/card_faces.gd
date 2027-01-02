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
## The same for the name of a card, or {} if there is none. It may be left out.
var called: Callable

var _materials := {}
## Pictures of cards that are printed sideways, turned for reading.
var _turned := {}
var _to_draw: Array[Dictionary] = []
## What to draw if a picture from the cache cannot be read.
var _drafts := {}
## The fronts that are drawn, because there is no picture of the card yet.
var _drawn := {}
## The abilities of each card, which are drawn with its picture: {key of the card: [what to draw]}.
var _abilities := {}
var _drawing := false
var _tasks: Array[int] = []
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
		pictures.found.connect(func(key: String, picture: Texture2D) -> void:
			_drawn.erase(key)
			_paint(key, picture))
		pictures.broken.connect(func(key: String) -> void: _draw_soon(_drafts[key]))


func _exit_tree() -> void:
	for task in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()


## Cards with the same key look the same.
static func key_of(card: Dictionary) -> String:
	var now: Dictionary = card.now
	return "%s%s|%s|%s%s" % ["token " if card.get("token") else "", now.name, "".join(PackedStringArray(now.colors)), card.card if card.get("token") else "", "|%s|%s" % [card.kind, card.says] if card.has("says") else ""]


## The definition of what a card is now: a copy of another card has that card's name, picture and abilities. If no card has its
## name, it is still the one that it was.
func printed(card: Dictionary) -> Dictionary:
	var own: Dictionary = definition.call(card.card)
	if _is_called(own, card) or not card.now.name or not called.is_valid():
		return own
	var other: Dictionary = called.call(card.now.name)
	return other if other else own


## Whether a card has the name of this definition. A word that is stuck on changes only the name.
static func _is_called(known: Dictionary, card: Dictionary) -> bool:
	var name: String = known.get("name", "")
	return name == card.now.name or plain_name(name, []) == plain_name(card.now.name, card.get("stickers", []))


## Its name without the words of stickers, and without the lines that such words can go on.
static func plain_name(name: String, stickers: Array) -> String:
	var out := " %s " % name
	for s: Dictionary in stickers:
		if s.kind != "name":
			continue
		var at := out.find(" %s " % s.text)
		# Or on a line that has more after it, such as "____-shaped".
		if at < 0:
			at = out.find(" %s-" % s.text)
		if at >= 0:
			out = out.erase(at + 1, s.text.length())
	return " ".join(out.replace("_", "").split(" ", false))


## The material of a card's front.
func front(card: Dictionary) -> StandardMaterial3D:
	var key := key_of(card)
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("6f6858")
		# Hardly any shine, because the lamp over the table would lie on the card like a veil.
		material.roughness = 0.7
		material.metallic_specular = 0.08
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_materials[key] = material
		if card.has("says"):
			_wait_for_card(key, card)
			return material
		var strength := Wording.printed_strength(definition.call(card.card))
		if "creature" in card.now.types or not strength:
			strength = Wording.strength(card)
		var draft := {"key": key, "card": card, "strength": strength}
		var is_here := false
		if pictures and card.now.name:
			var known := printed(card)
			if not _is_called(known, card):
				known = {"name": card.now.name, "colors": card.now.colors}
			is_here = pictures.want(key, known, card.get("token", false))
		if is_here:
			_drafts[key] = draft
		else:
			_draw_soon(draft)
	return _materials[key]


## An ability is drawn when there is something to see of its card, and again when its picture comes.
func _wait_for_card(key: String, ability: Dictionary) -> void:
	var whole := ability.duplicate()
	whole.erase("says")
	whole.text = definition.call(whole.card).get("text", "")
	var draft := {"key": key, "card": ability, "strength": "", "whole": whole}
	_abilities.get_or_add(key_of(whole), []).append(draft)
	# Of a card that is gone there is only what was seen of it before.
	if _materials[key_of(whole)].albedo_texture if _materials.has(key_of(whole)) else whole.card < 0 or picture(whole):
		_draw_soon(draft)


## The picture of a card without its frame, for its abilities: {art, region}, or {} if there is none. The whole card can be
## seen in the same game, as the rules of Scryfall want it.
func _art_of(whole: Dictionary) -> Dictionary:
	var key := key_of(whole)
	var odd: bool = definition.call(whole.card).get("layout", "normal") in ["split", "fuse", "aftermath", "room", "flip"]
	if odd or _drawn.has(key) or not _materials.has(key) or not _materials[key].albedo_texture:
		return {}
	var art := large_picture(whole)
	var place := Rect2(0.1, 0.13, 0.8, 0)
	if TableLayout.is_wide(whole):
		place = Rect2(0.25, 0.13, 0.5, 0)
	elif "Saga" in whole.now.subtypes:
		place = Rect2(0.52, 0.2, 0.4, 0)
	elif "Class" in whole.now.subtypes:
		place = Rect2(0.08, 0.2, 0.4, 0)
	return {"art": art, "region": Rect2(place.position * art.get_size(), Vector2(1, CardDrawer.EMBLEM.size.y / CardDrawer.EMBLEM.size.x) * place.size.x * art.get_width())}


func _draw_soon(draft: Dictionary) -> void:
	_to_draw.append(draft)
	if not _drawing:
		_draw_all.call_deferred()


## Makes what lies outside of the round corners of a card invisible, for flat views. Before mipmaps!
static func round_corners(image: Image) -> void:
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	var end := image.get_size() - Vector2i.ONE
	var radius := image.get_width() * 0.048
	for y in ceili(radius):
		for x in ceili(radius):
			var shown := clampf(radius - Vector2(radius - x - 0.5, radius - y - 0.5).length() + 0.5, 0, 1)
			if shown >= 1:
				continue
			for at: Vector2i in [Vector2i(x, y), Vector2i(end.x - x, y), Vector2i(x, end.y - y), end - Vector2i(x, y)]:
				var color := image.get_pixelv(at)
				color.a = minf(color.a, shown)
				image.set_pixelv(at, color)


## The picture on the front for flat views, or null while it is not there yet.
func picture(card: Dictionary) -> Texture2D:
	return front(card).albedo_texture


## The same for reading it in large: what is printed sideways is turned.
func large_picture(card: Dictionary) -> Texture2D:
	var out := picture(card)
	if not out or not TableLayout.is_wide(card):
		return out
	var key := key_of(card)
	if not _turned.has(key):
		var image := out.get_image()
		image.rotate_90(CLOCKWISE)
		_turned[key] = ImageTexture.create_from_image(image)
	return _turned[key]


func _paint(key: String, picture: Texture2D) -> void:
	var material: StandardMaterial3D = _materials[key]
	_turned.erase(key)
	_drafts.erase(key)
	# Half of the light is the card's own, so that it can be read in every room.
	material.albedo_color = Color(0.5, 0.5, 0.5)
	material.albedo_texture = picture
	material.emission_enabled = true
	material.emission_texture = picture
	material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	material.emission = Color.WHITE
	material.emission_energy_multiplier = 0.85
	changed.emit(key)
	for draft: Dictionary in _abilities.get(key, []):
		_draw_soon(draft)


func _draw_all() -> void:
	if _drawing:
		return
	_drawing = true
	while _to_draw and is_inside_tree():
		var next: Dictionary = _to_draw.pop_front()
		if _materials[next.key].albedo_texture and not next.has("whole"):
			continue
		var wide := TableLayout.is_wide(next.card)
		_viewport.size = Vector2i(SIZE.y, SIZE.x) if wide else SIZE
		_drawer.size = _viewport.size
		_drawer.strength = next.strength
		_drawer.card = next.card
		_drawer.picture = _art_of(next.whole) if next.has("whole") else {}
		_drawer.queue_redraw()
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		_fetch(next.key, wide)
	_drawing = false


## Gets what was drawn from the graphics card. To ask for it at once would stop the table until the card has finished
## everything else, so it comes a few pictures later.
func _fetch(key: String, wide: bool) -> void:
	var drawn := _viewport.get_texture()
	var device := RenderingServer.get_rendering_device()
	var texture := RenderingServer.texture_get_rd_texture(drawn.get_rid()) if device else RID()
	if texture.is_valid() and device.texture_get_format(texture).format == RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM \
			and device.texture_get_data_async(texture, 0, _on_fetched.bind(weakref(self), key, wide, _viewport.size)) == OK:
		return
	var image := drawn.get_image()
	if image:
		_finish(key, wide, image)


## The table may be gone when this comes.
static func _on_fetched(data: PackedByteArray, to: WeakRef, key: String, wide: bool, size: Vector2i) -> void:
	var faces: CardFaces = to.get_ref()
	if faces and faces.is_inside_tree() and data.size() == size.x * size.y * 4:
		faces._finish(key, wide, Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data))


## Cuts the card out of the picture, on another thread.
func _finish(key: String, wide: bool, image: Image) -> void:
	_tasks = _tasks.filter(func(task: int) -> bool:
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			return false
		return true)
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		if wide:
			image.rotate_90(COUNTERCLOCKWISE)
		round_corners(image)
		image.generate_mipmaps()
		_show.call_deferred(key, image)))


func _show(key: String, image: Image) -> void:
	# The picture may have been quicker.
	if not _materials[key].albedo_texture or _drawn.has(key):
		_drawn[key] = true
		_paint(key, ImageTexture.create_from_image(image))
