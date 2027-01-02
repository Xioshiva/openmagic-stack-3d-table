class_name LastPicture
extends TextureRect
## What was on the screen before something changed, such as the table that is looked at. It fades away over the new picture,
## and below everything that is written on the screen.

const FADES := 0.35


## Lets what this window shows now fade away over what it shows next.
static func fade(window: Viewport, under: Node) -> void:
	# Without a screen there is no picture.
	if DisplayServer.get_name() == "headless":
		return
	var now := window.get_texture().get_image()
	if not now or now.is_empty():
		return
	var out := LastPicture.new()
	out.texture = ImageTexture.create_from_image(now)
	under.add_child(out)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	size = get_viewport().get_visible_rect().size
	var move := create_tween()
	# The first new picture can take long, and must not use up the time.
	move.tween_interval(0.05)
	move.tween_property(self, "modulate:a", 0.0, FADES)
	move.tween_callback(queue_free)
