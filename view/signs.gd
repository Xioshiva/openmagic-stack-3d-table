class_name Signs
extends RefCounted
## Own little pictures for mana and tapping, as letters of a font, so that every button and every
## text can show them: "{2}{R}" becomes a circle with a 2 and one with a flame.

const PAINTS := {
	"W": Color("f4ecd0"), "U": Color("a9d3ee"), "B": Color("bcb2bd"), "R": Color("f0a78d"), "G": Color("a5d1a8"),
	"C": Color("d5d0cb"), "S": Color("dcecf4"), "E": Color("f2d27a"),
}
const PLAIN := Color("d5d0cb")
const INK := Color("1e1a22")
const SIZE := 64
## Letters that no other font uses.
const FIRST := 0xF0000

static var _font: FontFile
static var _codes := {}  # "R": its letter
static var _finder: RegEx


## Add this to the fallbacks of a font whose text went through `text`.
static func font() -> FontFile:
	if not _font:
		_font = FontFile.new()
		_font.fixed_size = SIZE
		_font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
		_font.generate_mipmaps = true
		_font.set_cache_ascent(0, SIZE, SIZE * 0.8)
		_font.set_cache_descent(0, SIZE, SIZE * 0.2)
	return _font


## The same text, with signs instead of "{R}".
static func text(words: String) -> String:
	if not "{" in words:
		return words
	if not _finder:
		_finder = RegEx.create_from_string("\\{([0-9A-Z]{1,3}(?:/[0-9A-Z]){0,2})\\}")
	var out := ""
	var from := 0
	for found in _finder.search_all(words):
		out += words.substr(from, found.get_start() - from) + String.chr(_code(found.get_string(1)))
		from = found.get_end()
	return out + words.substr(from)


static func _code(sign: String) -> int:
	if not _codes.has(sign):
		var number := _codes.size()
		var code := FIRST + number
		_codes[sign] = code
		var size := Vector2i(SIZE, 0)
		var letters := font()
		letters.set_texture_image(0, size, number, picture(sign))
		letters.set_glyph_texture_idx(0, size, code, number)
		letters.set_glyph_uv_rect(0, size, code, Rect2(0, 0, SIZE, SIZE))
		letters.set_glyph_size(0, size, code, Vector2(SIZE, SIZE))
		letters.set_glyph_offset(0, size, code, Vector2(SIZE * 0.04, -SIZE * 0.8))
		letters.set_glyph_advance(0, SIZE, code, Vector2(SIZE * 1.08, 0))
	return _codes[sign]


## Draws one sign.
static func picture(sign: String) -> Image:
	var out := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var halves := sign.split("/")
	var two := halves.size() > 1
	var paints := [PAINTS.get(halves[0], PLAIN), PAINTS.get(halves[-1], PAINTS.get(halves[0], PLAIN))]
	for y in SIZE:
		for x in SIZE:
			# From -1 to 1, and up is up.
			var at := Vector2(x + 0.5, SIZE - y - 0.5) / SIZE * 2 - Vector2.ONE
			var paint: Color = paints[0] if not two or at.x < at.y else paints[1]
			var inside := 0.0
			if not two:
				inside = _shape(sign, at / 0.72)
			else:
				inside = maxf(_shape(halves[0], (at - Vector2(-0.34, 0.34)) / 0.4), _shape(halves[-1], (at - Vector2(0.34, -0.34)) / 0.4))
				if absf(at.x - at.y) < 0.05:
					paint = INK
			paint = paint.lerp(INK, clampf(inside, 0, 1))
			paint.a = clampf((0.97 - at.length()) * SIZE / 2, 0, 1)
			paint = INK.lerp(paint, clampf((0.9 - at.length()) * SIZE / 2, 0, 1)) if at.length() > 0.85 else paint
			paint.a = clampf((0.97 - at.length()) * SIZE / 2, 0, 1)
			out.set_pixel(x, y, paint)
	if two:
		for i in 2:
			if not halves[-i] in SHAPES:
				_write(out, halves[-i], Vector2(0.67, 0.67) if i else Vector2(0.33, 0.33), 0.42)
	elif not sign in SHAPES:
		_write(out, sign, Vector2(0.5, 0.5), 0.72 if sign.length() == 1 else 0.54)
	return out


const SHAPES := ["W", "U", "B", "R", "G", "C", "T", "Q"]


## How much of this point belongs to the shape of a sign, from 0 to 1. The shape fills -1 to 1.
static func _shape(sign: String, at: Vector2) -> float:
	const SHARP := 14.0
	match sign:
		"W":  # a sun
			var ray := absf(wrapf(at.angle(), -PI / 8, PI / 8)) * at.length()
			var rays := minf((0.98 - at.length()) * 0.22 - ray, at.length() - 0.5)
			return maxf(0.42 - at.length(), rays * 2) * SHARP
		"U":  # a drop
			return _drop(at + Vector2(0, 0.08)) * SHARP
		"B":  # a moon
			return minf(0.86 - at.length(), (at - Vector2(0.38, 0.2)).length() - 0.7) * SHARP
		"R":  # a flame
			var bent := at + Vector2(sin(at.y * 3.0 + 0.6) * 0.16, 0.05)
			return minf(_drop(bent), (at - Vector2(0.03, -0.62)).length() * 1.0 - 0.24) * SHARP
		"G":  # a leaf
			var turned := at.rotated(-PI / 4)
			var leaf := 1.18 - maxf((turned - Vector2(0.62, 0)).length(), (turned + Vector2(0.62, 0)).length())
			return minf(leaf, maxf(absf(turned.x) - 0.045, turned.y - 0.45)) * SHARP
		"C":  # a crystal
			return (0.78 - absf(at.x) * 1.25 - absf(at.y)) * SHARP
		"T", "Q":  # turning a card
			var way := at if sign == "T" else Vector2(-at.x, at.y)
			var ring := 0.13 - absf(way.length() - 0.62)
			var angle := way.angle()
			if angle > -0.35 and angle < 0.75:
				ring = -1
			var tip := way - Vector2(0.62, -0.02)
			return maxf(ring, minf(tip.y + 0.26, (0.36 - absf(tip.x) * 0.95 - tip.y) * 0.7)) * SHARP
	return 0.0


static func _drop(at: Vector2) -> float:
	if at.y < -0.2:
		return 0.58 - (at + Vector2(0, 0.2)).length()
	var up := (at.y + 0.2) / 1.12
	return 0.58 * sqrt(maxf(0, 1 - up * up)) * (1 - up * 0.75) - absf(at.x) if up < 1 else -1.0


## Writes letters into a picture, with the middle at this part of it.
static func _write(into: Image, words: String, middle: Vector2, height: float) -> void:
	var letters := ThemeDB.fallback_font as FontFile
	if not letters:
		return
	var size := Vector2i(int(SIZE * height), 0)
	var width := 0.0
	var glyphs: Array[int] = []
	for i in words.length():
		glyphs.append(letters.get_glyph_index(size.x, words.unicode_at(i), 0))
		letters.render_glyph(0, size, glyphs[-1])
		width += letters.get_glyph_advance(0, size.x, glyphs[-1]).x
	var x := SIZE * middle.x - width / 2
	# Capitals and digits are about seven tenths as high as the font.
	var base := SIZE * middle.y + size.x * 0.36
	for glyph in glyphs:
		var from := letters.get_glyph_uv_rect(0, size, glyph)
		var offset := letters.get_glyph_offset(0, size, glyph)
		var page := letters.get_texture_image(0, size, letters.get_glyph_texture_idx(0, size, glyph))
		for py in int(from.size.y):
			for px in int(from.size.x):
				var point := page.get_pixelv(Vector2i(from.position) + Vector2i(px, py))
				var to := Vector2i(roundi(x + offset.x) + px, roundi(base + offset.y) + py)
				if point.a > 0 and Rect2i(0, 0, SIZE, SIZE).has_point(to):
					into.set_pixelv(to, into.get_pixelv(to).lerp(INK, point.a))
		x += letters.get_glyph_advance(0, size.x, glyph).x
