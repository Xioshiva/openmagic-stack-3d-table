class_name Mood
extends TextureRect
## The face that somebody makes at what has just happened in the game, see Reactions, for the views from above, where nobody
## sits at the table. It has the color of its player and no words, so that nobody takes it for one of Emotes, which a player
## shows on purpose. It sits at the corner of their name, is small, and is soon gone.

## How long it is there, in seconds, how wide it is, and how far it sits on the frame of the name, in pixels.
const STAYS := 1.9
const WIDE := 38
const OVER := 10.0

## func() -> Rect2: the name on the screen that it belongs to.
var _where: Callable


func _init(what: String, color: Color, where: Callable) -> void:
	_where = where
	mouse_filter = MOUSE_FILTER_IGNORE
	# It has the player's color, but stays bright enough for its eyes and mouth.
	var skin := color.lerp(Color("f2c879"), 0.15).lightened(0.15)
	texture = Style.drawing("mood_" + what, {"#fff0c4": skin.lightened(0.55), "#f2c879": skin, "#d4875a": skin.darkened(0.25), "#7d4a22": color.darkened(0.55)}, WIDE)


func _ready() -> void:
	size = Vector2.ONE * WIDE
	pivot_offset = size / 2
	_process(0)
	scale = Vector2.ZERO
	var move := create_tween()
	move.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move.tween_property(self, "scale", Vector2.ZERO, 0.18).set_delay(STAYS - 0.48).set_ease(Tween.EASE_IN)
	move.tween_callback(queue_free)


func _process(_delta: float) -> void:
	position = place(_where.call(), get_parent_area_size())


## On the upper left corner of the name and the life total. Piles are to the right of them and no cards to the left.
static func place(name: Rect2, screen: Vector2) -> Vector2:
	return (name.position + Vector2(OVER - WIDE, -OVER)).clamp(Vector2(2, 2), screen - Vector2.ONE * (WIDE + 2.0))
