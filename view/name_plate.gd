class_name NamePlate
extends PanelContainer
## What is to be known about a player, above or beside their character. It is only there for whoever asks, or if it
## shows something that can be seen nowhere else.

signal picked


## Whether it is to be seen. It fades in and out.
var wanted := false
## Whether this player is speaking now. Then the name is there as well.
var speaking := false
## Whether one's own cards lie over its place now. Then it is not there, so that one can read them.
var covered := false
## Whether what it says about the cards is in one line, also if it is only so wide.
var low := false:
	set(now):
		if low != now:
			low = now
			_write_cards()
			reset_size()
## Only so wide, with more lines instead, or 0 for as wide as its words are.
var width := 0.0:
	set(now):
		if width == now:
			return
		width = now
		custom_minimum_size.x = now
		for words: Label in [%Who, %Cards, %Facts]:
			words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if now else TextServer.OVERRUN_NO_TRIMMING
		(%Facts as Label).autowrap_mode = TextServer.AUTOWRAP_WORD if now else TextServer.AUTOWRAP_OFF
		_write_cards()
		reset_size()
var _cards: PackedStringArray = []
var _own := false
var _color := Color.WHITE
var _edge: Variant  # the color of its frame now
var _lost := false
var _fading: Tween
var _mourning: Tween


func _ready() -> void:
	hide()
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	(%Life as Label).add_theme_font_override("font", Style.numbers())
	gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			picked.emit())


## The `portrait` shows at one's `own` name, because one's own character is not on the screen.
func belongs_to(who: String, color: Color, portrait: Texture2D = null, own := false) -> void:
	_color = color
	_own = own
	(%Portrait as TextureRect).texture = portrait
	_show_face()
	(%Who as Label).text = who
	(%Who as Label).add_theme_color_override("font_color", color.lightened(0.4))


## `marked` when the player can be chosen or is attacked, `active` when it is their turn.
func show_player(p: Dictionary, commander_damage: int, marked: bool, active: bool) -> void:
	var edge := Style.GOLD if marked else _color if active else _color.darkened(0.45)
	if edge != _edge:
		_edge = edge
		var colors := {"#ffe9b0": edge.lightened(0.55), "#c98f45": edge, "#7d4a22": edge.darkened(0.45)}
		if marked or active:
			colors["#1d2250"] = edge.darkened(0.62)
		add_theme_stylebox_override("panel", Style.frame(Style.drawing("plate", colors), Vector2(20, 20), Vector2(12, 7), 7))
	if p.lost != _lost:
		_lost = p.lost
		_mourn(_lost)
	(%Life as Label).text = "out" if p.lost else str(int(p.life))
	_cards = ["hand %d" % p.hand_size, "library %d" % p.library_size]
	if p.get("attractions_left"):
		_cards.append("Attractions %d" % p.attractions_left)
	var stickers: Array = p.get("stickers", [])
	if stickers:
		_cards.append("stickers %d" % stickers.size())
	_write_cards()
	tooltip_text = "Stickers that are left:\n" + "\n".join(PackedStringArray(stickers.map(Wording.sticker_offer))) if stickers else ""
	var facts := PackedStringArray()
	if p.poison:
		facts.append("poison %d" % p.poison)
	for kind: String in p.get("counters", {}):
		if kind != "poison":
			facts.append("%s %d" % [kind, p.counters[kind]])
	if commander_damage:
		facts.append("commander damage %d" % commander_damage)
	_show_facts("   ".join(facts))


func _write_cards() -> void:
	(%Cards as Label).text = ("\n" if width and not low else "   ").join(_cards)


## When we are out of the game, we hang our head here as well.
func _mourn(now: bool) -> void:
	if _mourning:
		_mourning.kill()
	%Portrait.material = null
	if now:
		_mourning = Sorrow.mourn(%Portrait)
	_show_face()


func _show_face() -> void:
	%Portrait.visible = %Portrait.texture and _own
	reset_size()


func add_fact(words: String) -> void:
	_show_facts(((%Facts as Label).text + "   " + words).strip_edges())


func _show_facts(words: String) -> void:
	if (%Facts as Label).text != words:
		(%Facts as Label).text = words
		%Facts.visible = words != ""
		reset_size()


## `asked` is for whoever points at the player: it shows the cards in hand and library. The life is on the fire in front
## of the player, so it is here only while that is `unseen`. `named` is for a player who can be chosen.
func tell(asked: bool, unseen := false, named := false) -> void:
	var on: bool = not covered and (asked or unseen or named or speaking or %Facts.text != "")
	if on and (%Cards.visible != asked or %Life.visible != unseen):
		%Cards.visible = asked
		%Life.visible = unseen
		%Heart.visible = unseen and not _lost
		reset_size()
	if on == wanted:
		return
	wanted = on
	if _fading:
		_fading.kill()
	if on and not visible:
		modulate.a = 0.0
		show()
	_fading = create_tween()
	_fading.tween_property(self, "modulate:a", 1.0 if on else 0.0, 0.12)
	if not on:
		_fading.tween_callback(hide)
