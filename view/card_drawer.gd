class_name CardDrawer
extends Control
## Draws a card front as text, with a made-up emblem in place of art.
## Replace this for another style.

const PAINTS := {
	"W": Color("e9dfc0"), "U": Color("4f8fc4"), "B": Color("5a4f63"), "R": Color("c95a3c"), "G": Color("4e8a57"),
	"gold": Color("cfa550"), "none": Color("9aa0a6"),
}
const PIPS := {"W": Color("f4ecd0"), "U": Color("a9d3ee"), "B": Color("bcb2bd"), "R": Color("f0a78d"), "G": Color("a5d1a8")}
const LAND_COLORS := {"Plains": "W", "Island": "U", "Swamp": "B", "Mountain": "R", "Forest": "G"}
const INK := Color("1e1a22")

var card := {}


static func paint_of(now: Dictionary) -> Color:
	var colors: Array = now.colors
	if "land" in now.types:
		colors = now.subtypes.filter(func(s: String) -> bool: return LAND_COLORS.has(s)).map(func(s: String) -> String: return LAND_COLORS[s])
	return PAINTS[colors[0]] if colors.size() == 1 else PAINTS.gold if colors else PAINTS.none


func _draw() -> void:
	if card.is_empty():
		return
	var now: Dictionary = card.now
	var paint := paint_of(now)
	draw_rect(Rect2(Vector2.ZERO, size), Color("17141b"))
	draw_style_box(_box(paint, 18), Rect2(16, 16, 480, 684))
	draw_style_box(_box(paint.lerp(Color.WHITE, 0.72), 10), Rect2(28, 28, 456, 52))
	_draw_emblem(Rect2(32, 88, 448, 300), paint, String(now.name).hash())
	draw_style_box(_box(paint.lerp(Color.WHITE, 0.72), 10), Rect2(28, 396, 456, 42))
	draw_style_box(_box(paint.lerp(Color.WHITE, 0.86), 6), Rect2(32, 446, 448, 226))

	var font := get_theme_default_font()
	var name_text: String = now.name if now.name else "Face down"
	var cost: Variant = card.get("mana_cost")
	var room := 440.0
	if cost is String and cost:
		room -= _draw_cost(cost, Vector2(474, 54)) + 8
	_draw_line_in(font, name_text, Vector2(40, 64), room, 30)
	_draw_line_in(font, Wording.type_line(now, card.get("token", false)), Vector2(40, 425), 436, 23)
	_draw_rules(font, card.get("text", ""), Rect2(46, 456, 420, 206))
	var strength := Wording.strength(card)
	if strength:
		draw_style_box(_box(Color("17141b"), 12), Rect2(376, 644, 112, 48))
		draw_style_box(_box(paint.lerp(Color.WHITE, 0.72), 10), Rect2(380, 648, 104, 40))
		draw_string(font, Vector2(380, 679), strength, HORIZONTAL_ALIGNMENT_CENTER, 104, 30, INK)


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box


func _draw_line_in(font: Font, text: String, at: Vector2, width: float, font_size: int) -> void:
	while font_size > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		font_size -= 1
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)


func _draw_rules(font: Font, text: String, area: Rect2) -> void:
	var font_size := 25
	while font_size > 11 and font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, area.size.x, font_size).y > area.size.y:
		font_size -= 1
	draw_multiline_string(font, area.position + Vector2(0, font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, area.size.x, font_size, -1, INK)


## Draws "{2}{G}" as circles that end at this point. Returns the width.
func _draw_cost(cost: String, right: Vector2) -> float:
	var signs := cost.trim_prefix("{").trim_suffix("}").split("}{")
	var step := minf(38, 220.0 / signs.size())
	for i in signs.size():
		var s := signs[i]
		var center := right - Vector2(step * (signs.size() - i) - step / 2, 0)
		draw_circle(center, step * 0.46, Color("17141b"), true, -1, true)
		draw_circle(center, step * 0.42, PIPS.get(s[0], Color("d9d4cf")), true, -1, true)
		draw_string(get_theme_default_font(), center + Vector2(-step / 2, step * 0.24), s, HORIZONTAL_ALIGNMENT_CENTER, step, int(step * (0.68 if s.length() == 1 else 0.42)), INK)
	return step * signs.size()


## A night sky with a sign for the type, different for every name.
func _draw_emblem(area: Rect2, paint: Color, number: int) -> void:
	var chance := RandomNumberGenerator.new()
	chance.seed = number
	var dark := paint.darkened(0.72)
	draw_rect(area, dark)
	var center := area.get_center()
	for i in range(9, 0, -1):
		draw_circle(center, i * 17.0, dark.lerp(paint, (10 - i) * 0.045), true, -1, true)
	var stars: Array[Vector2] = []
	for i in chance.randi_range(5, 8):
		stars.append(area.position + Vector2(chance.randf_range(0.08, 0.92) * area.size.x, chance.randf_range(0.1, 0.9) * area.size.y))
	for i in stars.size() - 1:
		draw_line(stars[i], stars[i + 1], paint.lightened(0.3) * Color(1, 1, 1, 0.35), 1.5, true)
	for s in stars:
		_draw_star(s, chance.randf_range(5, 11), paint.lightened(0.6))
	var types: Array = card.now.types
	var light := paint.lightened(0.45)
	if "land" in types:
		var ridge := PackedVector2Array([Vector2(area.position.x, area.end.y)])
		for i in 7:
			ridge.append(Vector2(area.position.x + i * area.size.x / 6, area.end.y - chance.randf_range(30, 150)))
		ridge.append(area.end)
		draw_colored_polygon(ridge, paint.darkened(0.25))
		draw_circle(center + Vector2(chance.randf_range(-120, 120), -70), 30, light, true, -1, true)
	elif "creature" in types:
		# A paw
		draw_circle(center + Vector2(0, 26), 40, light, true, -1, true)
		for i in 4:
			var a := -PI / 2 + (i - 1.5) * 0.55
			draw_circle(center + Vector2(0, 26) + Vector2.from_angle(a) * 68, 16, light, true, -1, true)
	else:
		_draw_star(center, 78, light)
		draw_circle(center, 20, dark, true, -1, true)
	draw_rect(area, Color("17141b"), false, 3)


func _draw_star(at: Vector2, reach: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.from_angle(i * PI / 4) * (reach if i % 2 == 0 else reach * 0.24))
	draw_colored_polygon(points, color)
