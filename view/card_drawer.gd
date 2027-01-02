class_name CardDrawer
extends Control
## Draws a card front as text, with a made-up emblem in place of art.
## Replace this for another style.

const PAINTS := {
	"W": Color("e9dfc0"), "U": Color("4f8fc4"), "B": Color("5a4f63"), "R": Color("c95a3c"), "G": Color("4e8a57"),
	"gold": Color("cfa550"), "none": Color("9aa0a6"),
}
const LAND_COLORS := {"Plains": "W", "Island": "U", "Swamp": "B", "Mountain": "R", "Forest": "G"}
const INK := Color("1e1a22")
## Where the emblem is on a card that stands upright.
const EMBLEM := Rect2(32, 88, 448, 300)

## Kept, because letters vanish with their font before they are drawn.
static var _serif := Style.serif()
static var _digits := Style.numbers()
static var _signs := {}  # "R": its picture
static var _edition := 0
static var _finder: RegEx

var card := {}
## What is printed in the corner, such as "2/2".
var strength := ""
## What is there instead of the emblem: {art, region}, or {}.
var picture := {}


static func paint_of(now: Dictionary) -> Color:
	var colors: Array = now.colors
	if "land" in now.types:
		colors = now.subtypes.filter(func(s: String) -> bool: return LAND_COLORS.has(s)).map(func(s: String) -> String: return LAND_COLORS[s])
	return PAINTS[colors[0]] if colors.size() == 1 else PAINTS.gold if colors else PAINTS.none


func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	if card.is_empty():
		return
	var now: Dictionary = card.now
	var paint := paint_of(now)
	var light := paint.lerp(Color.WHITE, 0.74)
	# Under the name lie the emblem, the types and the words. On a wide card, the emblem is beside them.
	var wide := size.x > size.y
	var emblem := Rect2(32, 88, 276, 380) if wide else EMBLEM
	var kind := Rect2(316, 88, 368, 42) if wide else Rect2(28, 396, 456, 42)
	var words := Rect2(320, 138, 360, 330) if wide else Rect2(32, 446, 448, 226)
	draw_rect(Rect2(Vector2.ZERO, size), Color("17141b"))
	_draw_panel(Rect2(16, 16, size.x - 32, size.y - 32), paint.lightened(0.12), paint.darkened(0.3), 18)
	_draw_panel(Rect2(28, 28, size.x - 56, 52), light.lightened(0.3), light.darkened(0.06), 12)
	if picture:
		draw_texture_rect_region(picture.art, emblem, picture.region)
		draw_rect(emblem, Color("17141b"), false, 3)
	else:
		_draw_emblem(emblem, paint, String(now.name).hash())
	_draw_panel(kind, light.lightened(0.3), light.darkened(0.06), 10)
	var paper := paint.lerp(Color("fffaf0"), 0.88)
	_draw_panel(words, paper, paper.darkened(0.05), 6)

	var name_text: String = now.name if now.name else "Face down"
	# An ability, which is on a card of its own, has neither a price nor types. Its few words can be larger.
	var says := card.has("says")
	var cost: Variant = card.get("mana_cost") if not says else null
	var room := size.x - 72
	if cost is String and cost:
		room -= _draw_cost(cost, Vector2(size.x - 38, 54)) + 8
	_draw_line_in(_serif, name_text, Vector2(40, 64), room, 30)
	_draw_line_in(_serif, card.kind if says else Wording.type_line(now, card.get("token", false)), kind.position + Vector2(12, 29), kind.size.x - 20, 23)
	_draw_rules(ThemeDB.fallback_font, Wording.rules(card.get("text", "")), words.grow_individual(-14, -10, -14, -10), 36 if says else 25)
	if strength:
		var corner := size - Vector2(136, 72)
		draw_style_box(_box(Color("17141b"), 14), Rect2(corner, Vector2(112, 48)))
		_draw_panel(Rect2(corner + Vector2(4, 4), Vector2(104, 40)), light.lightened(0.3), light.darkened(0.08), 12)
		draw_string(_digits, corner + Vector2(4, 35), strength, HORIZONTAL_ALIGNMENT_CENTER, 104, 30, INK)


## A board that is lighter at its top, with a bright line there and a dark one around it.
func _draw_panel(area: Rect2, top: Color, bottom: Color, radius: int) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for corner in 4:
		var center: Vector2 = area.position + Vector2.ONE * radius + (area.size - Vector2.ONE * radius * 2) * [Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)][corner]
		for i in 9:
			var at := center + Vector2.from_angle((corner + i / 8.0) * PI / 2) * radius
			points.append(at)
			colors.append(top.lerp(bottom, (at.y - area.position.y) / area.size.y))
	draw_polygon(points, colors)
	points.append(points[0])
	draw_polyline(points, Color(0.06, 0.05, 0.08, 0.9), 2.5, true)
	draw_line(area.position + Vector2(radius, 2), Vector2(area.end.x - radius, area.position.y + 2), top.lightened(0.5), 1.5, true)


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box


func _draw_line_in(font: Font, text: String, at: Vector2, width: float, font_size: int) -> void:
	while font_size > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		font_size -= 1
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)


## Words with signs between them. The signs keep their own colours, so they are drawn on their own.
func _draw_rules(font: Font, text: String, area: Rect2, font_size: int) -> void:
	var signs := {}
	var words := _paragraph(font, text, area.size.x, font_size, signs)
	while font_size > 11 and words.get_size().y > area.size.y:
		font_size -= 1
		words = _paragraph(font, text, area.size.x, font_size, signs)
	words.draw(get_canvas_item(), area.position, INK)
	for line in words.get_line_count():
		for key: int in words.get_line_objects(line):
			var place := words.get_line_object_rect(line, key)
			draw_texture_rect(_sign(signs[key]), Rect2(place.position + area.position, place.size), false)


## `signs` gets what is drawn where: {number: "R"}.
func _paragraph(font: Font, text: String, width: float, font_size: int, signs: Dictionary) -> TextParagraph:
	var out := TextParagraph.new()
	out.width = width
	signs.clear()
	var from := 0
	if not _finder:
		_finder = RegEx.create_from_string("\\{([0-9A-Z]{1,3}(?:/[0-9A-Z]){0,2})\\}")
	for found in _finder.search_all(text):
		out.add_string(text.substr(from, found.get_start() - from), font, font_size)
		signs[signs.size()] = found.get_string(1)
		out.add_object(signs.size() - 1, Vector2.ONE * font_size * 0.98, INLINE_ALIGNMENT_CENTER)
		from = found.get_end()
	out.add_string(text.substr(from), font, font_size)
	return out


static func _sign(what: String) -> Texture2D:
	if _edition != Signs.edition:
		_edition = Signs.edition
		_signs.clear()
	if not _signs.has(what):
		var image := Signs.picture(what)
		image.generate_mipmaps()
		_signs[what] = ImageTexture.create_from_image(image)
	return _signs[what]


## Draws "{2}{G}" as circles that end at this point. Returns the width.
func _draw_cost(cost: String, right: Vector2) -> float:
	var signs := cost.trim_prefix("{").trim_suffix("}").split("}{")
	var step := minf(38, 220.0 / signs.size())
	for i in signs.size():
		var s := signs[i]
		var center := right - Vector2(step * (signs.size() - i) - step / 2, 0)
		draw_circle(center + Vector2(0, 1.5), step * 0.47, Color(0.06, 0.05, 0.08, 0.7), true, -1, true)
		draw_texture_rect(_sign(s), Rect2(center - Vector2.ONE * step * 0.47, Vector2.ONE * step * 0.94), false)
	return step * signs.size()


## A night sky with a sign for the type, different for every name.
func _draw_emblem(area: Rect2, paint: Color, number: int) -> void:
	var chance := RandomNumberGenerator.new()
	chance.seed = number
	var dark := paint.darkened(0.74)
	var center := area.get_center()
	const BANDS := 30
	for i in BANDS:
		draw_rect(Rect2(area.position + Vector2(0, area.size.y * i / BANDS), Vector2(area.size.x, area.size.y / BANDS + 1)), dark.darkened(0.35).lerp(dark.lerp(paint, 0.3), float(i) / BANDS))
	for i in range(14, 0, -1):
		draw_circle(center, i * 10.0, Color(paint.lightened(0.2), 0.022), true, -1, true)
	for i in 46:
		draw_circle(area.position + Vector2(chance.randf(), chance.randf()) * area.size, chance.randf_range(0.6, 1.7), Color(paint.lightened(0.7), chance.randf_range(0.2, 0.7)), true, -1, true)
	var stars: Array[Vector2] = []
	for i in chance.randi_range(5, 8):
		stars.append(area.position + Vector2(chance.randf_range(0.06, 0.94) * area.size.x, chance.randf_range(0.08, 0.9) * area.size.y))
	stars.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	for i in stars.size() - 1:
		draw_line(stars[i], stars[i + 1], Color(paint.lightened(0.4), 0.3), 1.5, true)
	for s in stars:
		_draw_star(s, chance.randf_range(5, 11), paint.lightened(0.6))
	var types: Array = card.now.types
	var light := paint.lightened(0.45)
	if "land" in types:
		_draw_country(area, paint, chance)
	else:
		# A medal, with the sign on it
		for i in 24:
			var way := Vector2.from_angle(i * TAU / 24)
			draw_line(center + way * 104, center + way * (118 if i % 2 else 128), Color(light, 0.6), 2, true)
		draw_circle(center, 100, dark.darkened(0.3), true, -1, true)
		draw_arc(center, 98, 0, TAU, 96, light, 3, true)
		draw_arc(center, 90, 0, TAU, 96, Color(light, 0.45), 1.5, true)
		_draw_sign(types, center, light, dark.darkened(0.3))
	draw_rect(area, Color("17141b"), false, 3)
	draw_rect(area.grow(-4), Color(light, 0.35), false, 1)


func _draw_sign(types: Array, at: Vector2, light: Color, dark: Color) -> void:
	if "creature" in types:
		# A paw
		_draw_oval(at + Vector2(0, 26), Vector2(38, 31), light)
		for i in 4:
			var a := -PI / 2 + (i - 1.5) * 0.58
			_draw_oval(at + Vector2(0, 28) + Vector2.from_angle(a) * 64, Vector2(13, 18), light, a + PI / 2)
	elif "planeswalker" in types:
		_draw_star(at, 80, light)
		_draw_star(at, 46, dark)
		_draw_star(at, 34, light)
	elif "instant" in types:
		# A flash
		draw_colored_polygon(PackedVector2Array([Vector2(14, -78), Vector2(-40, 12), Vector2(-5, 12), Vector2(-16, 78), Vector2(42, -18), Vector2(6, -18)].map(func(p: Vector2) -> Vector2: return at + p)), light)
	elif "sorcery" in types:
		# A flame with a flame in it
		for size_and_color: Array in [[1.0, light], [0.52, dark]]:
			var flame := PackedVector2Array()
			for i in 40:
				var t := i / 40.0 * TAU
				var wide := sin(t) * 44 * pow(sin(t / 2), 1.6)
				flame.append(at + Vector2(0, 62) + Vector2(wide + 10 * sin(t / 2) * sin(cos(t / 2) * 3), -68 - 68 * cos(t)) * size_and_color[0])
			draw_colored_polygon(flame, size_and_color[1])
	elif "battle" in types:
		# A shield with a star on it
		for size_and_color: Array in [[1.0, light], [0.86, dark], [0.76, light]]:
			var shield := PackedVector2Array([Vector2(-54, -56), Vector2(0, -70), Vector2(54, -56)])
			for i in 13:
				var t := i / 12.0 * PI
				shield.append(Vector2(54 * cos(t), 4 + 68 * pow(sin(t), 0.8)))
			draw_colored_polygon(PackedVector2Array(Array(shield).map(func(p: Vector2) -> Vector2: return at + p * size_and_color[0])), size_and_color[1])
		_draw_star(at, 38, dark)
	elif "artifact" in types:
		# A cogwheel
		var wheel := PackedVector2Array()
		for i in 8:
			for corner: Vector2 in [Vector2(-0.2, 50), Vector2(-0.13, 70), Vector2(0.13, 70), Vector2(0.2, 50)]:
				wheel.append(at + Vector2.from_angle(i * TAU / 8 + corner.x) * corner.y)
		draw_colored_polygon(wheel, light)
		draw_circle(at, 26, dark, true, -1, true)
		draw_circle(at, 12, light, true, -1, true)
	else:
		# A moon and its stars, for enchantments and what is left
		draw_circle(at + Vector2(-8, 0), 60, light, true, -1, true)
		draw_circle(at + Vector2(16, -10), 50, dark, true, -1, true)
		_draw_star(at + Vector2(24, -14), 26, light)
		_draw_star(at + Vector2(52, 24), 12, light)


## Hills, water, a wood, mountains or a moor, whatever the land is.
func _draw_country(area: Rect2, paint: Color, chance: RandomNumberGenerator) -> void:
	var kinds: Array = card.now.subtypes
	var ground := area.end.y
	var sun := Vector2(area.position.x + chance.randf_range(0.25, 0.75) * area.size.x, area.position.y + 84)
	for i in 8:
		draw_circle(sun, 34 + i * 9.0, Color(paint.lightened(0.5), 0.05), true, -1, true)
	draw_circle(sun, 32, paint.lightened(0.7), true, -1, true)
	var peaks := 1.0 if "Mountain" in kinds else 0.3 if "Plains" in kinds or "Island" in kinds or "Swamp" in kinds else 0.55
	for layer in 3:
		var ridge := PackedVector2Array([Vector2(area.position.x, ground)])
		var parts := 9 if peaks == 1.0 else 28
		var shift := chance.randf() * 10
		for i in parts + 1:
			var x := float(i) / parts
			var up := 150.0 - layer * 44
			if peaks == 1.0:
				up += (40 if i % 2 else -34) * chance.randf_range(0.5, 1.3)
			else:
				up = up * 0.8 + 34 * peaks * 2 * sin(x * (5 + layer * 2) + shift)
			ridge.append(Vector2(area.position.x + x * area.size.x, ground - up))
		ridge.append(area.end)
		var color := paint.lerp(paint.darkened(0.68), 0.25 + layer * 0.33)
		if "Island" in kinds and layer == 2:
			# Water with light on it
			draw_rect(Rect2(area.position.x, ground - 80, area.size.x, 80), color)
			for i in 26:
				var from := Vector2(sun.x + chance.randf_range(-1, 1) * (20 + i * 5), ground - 76 + i * 2.8)
				draw_line(from - Vector2(12, 0), from + Vector2(12, 0), Color(paint.lightened(0.7), 0.45), 2, true)
		else:
			draw_colored_polygon(ridge, color)
		if ("Forest" in kinds or "Swamp" in kinds) and layer > 0:
			for i in 9 + layer * 3:
				var foot := Vector2(area.position.x + chance.randf_range(0.04, 0.96) * area.size.x, ground - 118 + layer * 40 + chance.randf_range(0, 26))
				var tall := chance.randf_range(34, 62)
				if "Forest" in kinds:
					for part in 3:
						var wide := tall * (0.34 - part * 0.08)
						var y := foot.y - tall * part * 0.27
						draw_colored_polygon(PackedVector2Array([Vector2(foot.x - wide, y), Vector2(foot.x + wide, y), Vector2(foot.x, y - tall * 0.5)]), color.darkened(0.2))
				else:
					draw_line(foot, foot - Vector2(chance.randf_range(-7, 7), tall), color.darkened(0.35), 2.5, true)


func _draw_oval(at: Vector2, reach: Vector2, color: Color, turned := 0.0) -> void:
	var points := PackedVector2Array()
	for i in 40:
		points.append(at + (Vector2.from_angle(i * TAU / 40) * reach).rotated(turned))
	draw_colored_polygon(points, color)


func _draw_star(at: Vector2, reach: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.from_angle(i * PI / 4) * (reach if i % 2 == 0 else reach * 0.24))
	draw_colored_polygon(points, color)
