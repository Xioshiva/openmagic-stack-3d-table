class_name NamePlate
extends PanelContainer
## Name, life and what else can be known about a player, above or beside their character.

signal picked

const MANA := ["W", "U", "B", "R", "G", "C"]

var _color := Color.WHITE


func _ready() -> void:
	(%Life as Label).add_theme_font_override("font", Style.numbers())
	gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			picked.emit())


## `portrait` is for the player's own name, whose character is not on the screen.
func belongs_to(who: String, color: Color, portrait: Texture2D = null) -> void:
	_color = color
	(%Portrait as TextureRect).texture = portrait
	%Portrait.visible = portrait != null
	(%Who as Label).text = who
	(%Who as Label).add_theme_color_override("font_color", color.lightened(0.4))


## `marked` when the player can be chosen or is attacked, `active` when it is their turn.
func show_player(p: Dictionary, commander_damage: int, marked: bool, active: bool) -> void:
	var edge := Style.GOLD if marked else _color if active else _color.darkened(0.45)
	var colors := {"#ffe9b0": edge.lightened(0.55), "#c98f45": edge, "#7d4a22": edge.darkened(0.45)}
	if marked or active:
		colors["#1d2250"] = edge.darkened(0.62)
	add_theme_stylebox_override("panel", Style.frame(Style.drawing("plate", colors), Vector2(20, 20), Vector2(12, 7), 7))
	%Heart.visible = not p.lost
	(%Life as Label).text = "out" if p.lost else str(int(p.life))
	(%Cards as Label).text = "hand %d   library %d" % [p.hand_size, p.library_size]
	var facts := PackedStringArray()
	if p.poison:
		facts.append("poison %d" % p.poison)
	for kind: String in p.get("counters", {}):
		if kind != "poison":
			facts.append("%s %d" % [kind, p.counters[kind]])
	if commander_damage:
		facts.append("commander damage %d" % commander_damage)
	var mana := ""
	for i in mini(p.mana.size(), MANA.size()):
		mana += "{%s}" % MANA[i] if p.mana[i] == 1 else "%d{%s}" % [p.mana[i], MANA[i]] if p.mana[i] else ""
	if mana:
		facts.append("mana " + Signs.text(mana))
	_show_facts("   ".join(facts))


func add_fact(words: String) -> void:
	_show_facts(((%Facts as Label).text + "   " + words).strip_edges())


func _show_facts(words: String) -> void:
	if (%Facts as Label).text != words:
		(%Facts as Label).text = words
		%Facts.visible = words != ""
		reset_size()


## Hand and library are there only for whoever wants to know.
func show_cards(on: bool) -> void:
	if %Cards.visible != on:
		%Cards.visible = on
		reset_size()
		if on:
			%Cards.modulate.a = 0.0
			create_tween().tween_property(%Cards, "modulate:a", 1.0, 0.12)
