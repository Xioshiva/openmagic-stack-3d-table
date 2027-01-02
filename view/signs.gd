class_name Signs
extends RefCounted
## Little pictures for mana and tapping, as letters of a font, so that every button and every
## text can show them: "{2}{R}" becomes a circle with a 2 and one with a flame.
## They are drawn here, unless somebody has others to `use`, such as ManaSymbols.

const PAINTS := {
	"W": Color("f4ecd0"), "U": Color("a9d3ee"), "B": Color("bcb2bd"), "R": Color("f0a78d"), "G": Color("a5d1a8"),
	"C": Color("d5d0cb"), "S": Color("dcecf4"), "E": Color("f2d27a"),
}
const PLAIN := Color("d5d0cb")
const INK := Color("1e1a22")
const SIZE := 64
## The same for drawings from elsewhere, which also have to look well on a large screen.
const SHARP := 128
## How much of the square such a drawing fills. Around it is a dark edge.
const EDGE := 0.91
## Letters that no other font uses.
const FIRST := 0xF0000

static var _font: FontFile
static var _codes := {}  # "R": its letter
static var _finder: RegEx
## Drawings from elsewhere, which take the place of ours: {the sign as `_known_as` has it: path of an SVG file}
static var _others := {}
## Goes up whenever signs change, for whoever keeps pictures of them.
static var edition := 0


## Shows these drawings from now on, {"R": path of an SVG file}, and our own for every sign that is not among them. What is
## already on the screen changes with them.
static func use(drawings: Dictionary) -> void:
	var others := {}
	for sign: String in drawings:
		others[_known_as(sign)] = drawings[sign]
	if others == _others:
		return
	_others = others
	edition += 1
	for sign: String in _codes:
		_engrave(sign)
	if _font:
		_font.emit_changed()


## "{U/W}" is the same as "{W/U}".
static func _known_as(sign: String) -> String:
	var halves := sign.split("/")
	halves.sort()
	return "/".join(halves)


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
		_codes[sign] = FIRST + _codes.size()
		_engrave(sign)
	return _codes[sign]


## Makes the letter for a sign, or makes it anew.
static func _engrave(sign: String) -> void:
	var code: int = _codes[sign]
	var number := code - FIRST
	var size := Vector2i(SIZE, 0)
	var letters := font()
	var image := picture(sign)
	letters.set_texture_image(0, size, number, image)
	letters.set_glyph_texture_idx(0, size, code, number)
	letters.set_glyph_uv_rect(0, size, code, Rect2(Vector2.ZERO, image.get_size()))
	letters.set_glyph_size(0, size, code, Vector2(SIZE, SIZE))
	letters.set_glyph_offset(0, size, code, Vector2(SIZE * 0.04, -SIZE * 0.8))
	letters.set_glyph_advance(0, SIZE, code, Vector2(SIZE * 1.08, 0))


## One sign, as a square picture.
static func picture(sign: String) -> Image:
	var other := _other(sign)
	return other if other else _own(sign)


## The drawing from elsewhere, or null if there is none.
static func _other(sign: String) -> Image:
	var file: String = _others.get(_known_as(sign), "")
	var source := FileAccess.get_file_as_bytes(file) if file else PackedByteArray()
	if not source:
		return null
	# A thin dark edge keeps it apart from a button of its own colour.
	var out := _circle(INK, 0.98)
	var drawn := _drawn(source, EDGE)
	if not drawn:
		return null
	if _is_bare(drawn):
		# It is made for white paper, such as the sign for energy, and would be lost on a dark button.
		_lay(out, _circle(PAINTS.get(sign, PLAIN), EDGE))
		drawn = _drawn(source, 0.7)
	_lay(out, drawn)
	out.fix_alpha_edges()
	return out


static func _circle(color: Color, part: float) -> Image:
	return _drawn(("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 2 2'><circle fill='#%s' cx='1' cy='1' r='1'/></svg>" % color.to_html(false)).to_utf8_buffer(), part)


static func _lay(on: Image, image: Image) -> void:
	on.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)


## An SVG drawing in the middle of a square, filling so much of it. Null if it cannot be read.
static func _drawn(source: PackedByteArray, part: float) -> Image:
	var image := Image.new()
	if image.load_svg_from_buffer(source) != OK or image.load_svg_from_buffer(source, SHARP * part / maxi(image.get_width(), image.get_height())) != OK:
		return null
	image.convert(Image.FORMAT_RGBA8)
	var out := Image.create_empty(SHARP, SHARP, false, Image.FORMAT_RGBA8)
	out.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), (out.get_size() - image.get_size()) / 2)
	return out


## Only the shape of a sign without its circle, white on black, as large as it fits into the square.
static func mark(sign: String, wide: int) -> Image:
	var out := Image.create_empty(wide, wide, false, Image.FORMAT_L8)
	var file: String = _others.get(_known_as(sign), "")
	var other := _drawn(FileAccess.get_file_as_bytes(file), 1.0) if file else null
	if not other:
		for y in wide:
			for x in wide:
				var at := Vector2(x + 0.5, wide - y - 0.5) / wide * 2 - Vector2.ONE
				out.set_pixel(x, y, Color.BLACK.lerp(Color.WHITE, clampf(_shape(sign, at * 1.04), 0, 1)))
		return out
	# The shape is what is dark on the circle.
	var paper := 0.0
	for i in SHARP * SHARP:
		var color := other.get_pixel(i % SHARP, i / SHARP)
		paper = maxf(paper, color.get_luminance() * color.a)
	var dark := Image.create_empty(SHARP, SHARP, false, Image.FORMAT_L8)
	var filled := Rect2i()
	for y in SHARP:
		for x in SHARP:
			var color := other.get_pixel(x, y)
			var ink := clampf(1.15 * (1 - color.get_luminance() / maxf(paper, 0.01)), 0, 1) * color.a
			if ink > 0.1:
				dark.set_pixel(x, y, Color(ink, ink, ink))
			if ink > 0.5:
				filled = filled.expand(Vector2i(x, y)) if filled.size else Rect2i(x, y, 1, 1)
	var side := maxi(filled.size.x, filled.size.y) + 6
	var part := Image.create_empty(side, side, false, Image.FORMAT_L8)
	part.blit_rect(dark, filled.grow(3), (Vector2i(side, side) - filled.grow(3).size) / 2)
	part.resize(wide, wide, Image.INTERPOLATE_CUBIC)
	return part


## Whether this is a sign without a circle behind it.
static func _is_bare(image: Image) -> bool:
	for i in 12:
		if image.get_pixelv(Vector2i((Vector2.from_angle(i * TAU / 12) * 0.85 + Vector2.ONE) * SHARP / 2)).a < 0.5:
			return true
	return false


## Draws one sign.
static func _own(sign: String) -> Image:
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
