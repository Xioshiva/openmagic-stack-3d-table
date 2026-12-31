class_name Portraits
extends RefCounted
## Round pictures of the characters, in a ring of gold: from a picture of a face, or with a pawn on it.
## looks/take_portraits.gd takes those pictures.

const SIZE := 192
const GROUND := '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96"><defs><radialGradient id="g" cx="0.5" cy="0.38" r="0.6"><stop offset="0" stop-color="#%s"/><stop offset="1" stop-color="#%s"/></radialGradient></defs><circle cx="48" cy="48" r="41.5" fill="%s"/>%s</svg>'
const PAWN := '<path d="M48 22A12 12 0 0 1 55.6 43.3H60V48.6H54.6C55.4 57 58.6 62.4 65 67.4V74H31V67.4C37.4 62.4 40.6 57 41.4 48.6H36V43.3H40.4A12 12 0 0 1 48 22Z" fill="#%s"/>'


## `face` is a square picture with nothing behind the face, or null.
static func framed(face: Image, color: Color) -> Texture2D:
	var all := Rect2i(0, 0, SIZE, SIZE)
	var out := _drawn(GROUND % [color.lightened(0.15).to_html(false), color.darkened(0.75).to_html(false), "url(#g)", "" if face else PAWN % color.lightened(0.7).to_html(false)])
	if face:
		face.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		face.convert(Image.FORMAT_RGBA8)
		# Round as well. The ring covers the edge.
		var within := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		within.blit_rect_mask(face, _drawn(GROUND % ["ffffff", "ffffff", "#fff", ""]), all, Vector2i.ZERO)
		out.blend_rect(within, all, Vector2i.ZERO)
	out.blend_rect(_drawn((load("res://view/ui/ring.svg") as DPITexture).get_source()), all, Vector2i.ZERO)
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)


static func _drawn(svg: String) -> Image:
	var out := Image.new()
	out.load_svg_from_string(svg, SIZE / 96.0)
	out.convert(Image.FORMAT_RGBA8)
	return out
