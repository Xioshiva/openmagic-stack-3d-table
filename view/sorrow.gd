class_name Sorrow
extends TextureRect
## The round picture of somebody who is out, large over their part of the table: it hangs its head, loses its colours and
## weeps, and fades away by itself. For the view from above, where no characters sit, and for one's own, who is not on the
## screen.

## How long it is there, in seconds.
const STAYS := 4.2

## Where its middle is on the screen, or null once their character can be seen.
var _where: Callable


func _init(face: Texture2D, high: float, where: Callable) -> void:
	_where = where
	texture = face
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2.ONE * high
	pivot_offset = size / 2
	modulate.a = 0
	scale = Vector2.ONE * 0.7


func _ready() -> void:
	mourn(self)
	var move := create_tween().set_parallel()
	move.tween_property(self, "modulate:a", 1.0, 0.25)
	move.tween_property(self, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move.tween_property(self, "modulate:a", 0.0, 0.6).set_delay(STAYS - 0.6)
	move.chain().tween_callback(queue_free)
	_process(0)


func _process(_delta: float) -> void:
	var at: Variant = _where.call()
	if at == null:
		queue_free()
	else:
		position = at - size / 2


## Makes any picture of a face sad, and lets five tears run down. The returned tween can be stopped.
static func mourn(picture: TextureRect) -> Tween:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://view/ui/sorrow.gdshader")
	picture.material = paint
	var move := picture.create_tween()
	move.tween_method(func(how: float) -> void: paint.set_shader_parameter("sorrow", how), 0.0, 1.0, 1.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move.tween_method(func(how: float) -> void: paint.set_shader_parameter("tears", how), 0.0, 5.0, 4.5)
	return move
