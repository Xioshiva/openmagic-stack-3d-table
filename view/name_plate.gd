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


func belongs_to(who: String, color: Color) -> void:
	_color = color
	(%Who as Label).text = who
	(%Who as Label).add_theme_color_override("font_color", color.lightened(0.4))


## `marked` when the player can be chosen or is attacked, `active` when it is their turn.
func show_player(p: Dictionary, commander_damage: int, marked: bool, active: bool) -> void:
	var edge := Style.GOLD if marked else _color if active else _color.darkened(0.55)
	var box := Style.box(Style.PANEL, 10, edge, 8)
	box.set_border_width_all(3 if marked else 2)
	add_theme_stylebox_override("panel", box)
	(%Life as Label).text = "out" if p.lost else "♥ %d" % p.life
	var facts := PackedStringArray(["hand %d" % p.hand_size, "library %d" % p.library_size])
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
	(%Facts as Label).text = "   ".join(facts)


func add_fact(words: String) -> void:
	(%Facts as Label).text += "   " + words
