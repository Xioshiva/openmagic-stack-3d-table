class_name SpeechBubble
extends PanelContainer
## What somebody shows with one of Emotes: a little face with its words, over their head, or beside or below it if there is
## no room above. It goes away by itself.

enum Where {ABOVE, BESIDE, BELOW}

## How long it is there, in seconds.
const STAYS := 3.2
const FACE := 46
## How far its tip reaches to whoever speaks, and how wide that is, in pixels.
const TIP := 15.0
const WIDE := 22.0
## How close it comes to the edge of the screen. The buttons and the last lines of the log are at the top.
const EDGE := 8.0
const TOP := 56.0

## func() -> Rect2: the head on the screen that it belongs to.
var _where: Callable
var _side: Where
## Where it goes if there is no room above.
var _otherwise: Where
var _edge: Color
## Where the end of its tip is.
var _tip := Vector2.ZERO


## With `side` it goes there, or for ABOVE to `otherwise` if there is no room.
func _init(what: String, color: Color, where: Callable, side := Where.ABOVE, otherwise := Where.BESIDE) -> void:
	_where = where
	_side = side
	_otherwise = otherwise
	_edge = color.darkened(0.25)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme_type_variation = &"NotePanel"
	var back := StyleBoxFlat.new()
	back.bg_color = Style.CREAM
	back.border_color = _edge
	back.set_border_width_all(3)
	back.set_corner_radius_all(18)
	back.content_margin_left = 8
	back.content_margin_right = 16
	back.content_margin_top = 5
	back.content_margin_bottom = 5
	back.shadow_color = Color(Style.NIGHT, 0.45)
	back.shadow_size = 5
	back.shadow_offset = Vector2(0, 3)
	add_theme_stylebox_override("panel", back)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	add_child(line)
	line.add_child(face_of(what, FACE))
	line.add_child(Style.label(Emotes.WORDS[what], 22, Style.NIGHT, true))


func _ready() -> void:
	reset_size()
	_process(0)
	modulate.a = 0
	scale = Vector2.ONE * 0.4
	var move := create_tween().set_parallel()
	move.tween_property(self, "modulate:a", 1.0, 0.12)
	move.tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move.tween_property(self, "modulate:a", 0.0, 0.35).set_delay(STAYS - 0.35)
	move.chain().tween_callback(queue_free)


func _process(_delta: float) -> void:
	var head: Rect2 = _where.call()
	var screen := get_parent_area_size()
	var middle := head.get_center()
	var at := Vector2(middle.x - size.x / 2, head.position.y - size.y - TIP)
	var side := _otherwise if _side == Where.ABOVE and at.y < TOP else _side
	if side == Where.BELOW:
		at.y = head.end.y + TIP
	elif side == Where.BESIDE:
		# Towards the middle of the screen, where there is always room.
		at = Vector2(head.end.x + TIP if middle.x < screen.x * 0.6 else head.position.x - TIP - size.x, middle.y - size.y / 2)
	position = at.clamp(Vector2(EDGE, TOP), (screen - size - Vector2(EDGE, EDGE)).max(Vector2(EDGE, TOP)))
	var tip := Vector2(clampf(middle.x - position.x, WIDE, size.x - WIDE), -TIP if side == Where.BELOW else size.y + TIP)
	if position.x > middle.x:
		tip = Vector2(-TIP, clampf(middle.y - position.y, WIDE, size.y - WIDE))
	elif position.x + size.x < middle.x:
		tip = Vector2(size.x + TIP, clampf(middle.y - position.y, WIDE, size.y - WIDE))
	pivot_offset = tip
	if not tip.is_equal_approx(_tip):
		_tip = tip
		queue_redraw()


func _draw() -> void:
	# It starts a little inside, so that it opens the border.
	var foot := _tip.clamp(Vector2(3, 3), size - Vector2(3, 3))
	var out := (_tip - foot).normalized()
	var side := out.orthogonal() * WIDE / 2
	draw_colored_polygon([foot - side, foot + side, _tip], Style.CREAM)
	draw_polyline([foot - side + out, _tip, foot + side + out], _edge, 3.0, true)


## The face of one of Emotes, so many pixels high.
static func face_of(what: String, high: int) -> TextureRect:
	var face := Style.card_picture(Vector2.ONE * high)
	face.texture = Style.drawing("emote_" + what, {}, high)
	return face
