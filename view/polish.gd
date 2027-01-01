class_name Polish
extends Node
## Gives every screen what a theme cannot hold: stars and glints on frames, gold in titles, and buttons that
## rise under the mouse. It finds new screens by itself, once it is in the tree.

const FRAMES := preload("res://view/ui/panel.tres")
const LETTERS := preload("res://view/ui/title.gdshader")
## How many pixels a button grows to the sides, and how much at most.
const RISE := 6.0
const MOST := 1.07


func _enter_tree() -> void:
	get_tree().node_added.connect(_dress)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_dress)


func _dress(node: Node) -> void:
	if node is PanelContainer:
		if node.theme_type_variation in [&"", &"SolidPanel"]:
			node.material = FRAMES
	elif node is Label:
		if node.theme_type_variation == &"Title":
			gild(node)
	elif node is BaseButton and not node is CheckBox:
		node.mouse_entered.connect(_rise.bind(node, 1.0))
		node.mouse_exited.connect(_rise.bind(node, 0.0))
		node.button_down.connect(_rise.bind(node, -0.7))
		node.button_up.connect(func() -> void: _rise(node, 1.0 if node.is_hovered() else 0.0))


## Letters of gold, with a light that wanders over them.
static func gild(words: Label) -> void:
	var foil := ShaderMaterial.new()
	foil.shader = LETTERS
	var size := words.get_theme_font_size("font_size")
	foil.set_shader_parameter("high", words.get_theme_font("font").get_height(size))
	words.material = foil


## For what opens: it comes a little closer while it fades in.
static func appear(what: Control) -> void:
	what.modulate.a = 0
	# What covers the screen has to do so from the start.
	var small := 1.0 if what.size.is_equal_approx(what.get_viewport_rect().size) else 0.93
	what.create_tween().tween_method(func(t: float) -> void:
		what.pivot_offset = what.size / 2
		what.scale = Vector2.ONE * lerpf(small, 1.0, t)
		what.modulate.a = t, 0.0, 1.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func _rise(b: BaseButton, how_far: float) -> void:
	if b.disabled and how_far > 0:
		return
	if b.has_meta("moves"):
		(b.get_meta("moves") as Tween).kill()
	b.pivot_offset = b.size / 2
	var goal := 1 + how_far * minf(RISE / maxf(b.size.x, 1), MOST - 1)
	var move := b.create_tween()
	move.tween_property(b, "scale", Vector2.ONE * goal, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	b.set_meta("moves", move)
