class_name StartScreen
extends CanvasLayer
## Asks who plays with which cards. Everything it offers comes from the look, the packs and the
## engine.

## {setup: for the engine, pack: CardPack3D, sitting: a character's position by seat}
signal begun(wish: Dictionary)
signal look_chosen(index: int)

const OWN := "My own list"
const SURPRISE := "Something different each time"

var engine: RefCounted
var looks: Array[Look] = []
var look: Look
## What was chosen the last time. Changes while the player chooses.
var wish := {"who": 0, "name": "", "opponents": 1, "pack": 0, "deck": "", "theirs": SURPRISE, "format": "sixty_card", "watch": false, "bot": "", "list": ""}

var _packs := CardPack3D.all()
var _panel := PanelContainer.new()
var _problem: Label
var _start: Button


func _ready() -> void:
	var root := Control.new()
	root.theme = Style.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE, Control.PRESET_MODE_MINSIZE, 24)
	_panel.custom_minimum_size.x = 440
	root.add_child(_panel)
	_fill()


func _fill() -> void:
	for old in _panel.get_children():
		old.queue_free()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 7)
	scroll.add_child(column)
	_panel.add_child(scroll)

	column.add_child(Style.label("The card table", 32, Style.GOLD, true))
	column.add_child(_text("Play against bots. The rules engine does the rules, so you never count life or mana yourself.", 14))

	column.add_child(_heading("Who are you?"))
	var people := HFlowContainer.new()
	var who := look.characters()
	wish.who = clampi(wish.who, 0, who.size() - 1)
	for i in who.size():
		var b := Style.button(who[i].name, func() -> void: _change("who", i))
		_mark(b, i == wish.who, who[i].color)
		people.add_child(b)
	column.add_child(people)
	var called := LineEdit.new()
	called.placeholder_text = "Your name (%s)" % who[wish.who].name
	called.text = wish.name
	called.max_length = 30
	called.text_changed.connect(func(text: String) -> void: wish.name = text)
	column.add_child(called)

	column.add_child(_heading("How many opponents?"))
	var count := HBoxContainer.new()
	for i in range(1, mini(4, maxi(who.size(), 2))):
		var b := Style.button(str(i), func() -> void: _change("opponents", i))
		b.custom_minimum_size.x = 54
		_mark(b, i == wish.opponents, Style.GOLD)
		count.add_child(b)
	column.add_child(count)

	column.add_child(_heading("Cards"))
	wish.pack = clampi(wish.pack, 0, _packs.size() - 1)
	var pack := _packs[wish.pack]
	column.add_child(_choice(_packs.map(func(p: CardPack3D) -> String: return p.name), wish.pack, func(i: int) -> void: _change("pack", i)))
	var decks: Array = pack.decks.keys()
	if not wish.deck in decks + [OWN]:
		wish.deck = decks[0]
	if not wish.theirs in decks + [SURPRISE, OWN]:
		wish.theirs = SURPRISE
	column.add_child(_row("Your deck", _choice(decks + [OWN], (decks + [OWN]).find(wish.deck), func(i: int) -> void: _change("deck", (decks + [OWN])[i]))))
	var theirs: Array = [SURPRISE] + decks + [OWN]
	column.add_child(_row("Their decks", _choice(theirs, theirs.find(wish.theirs), func(i: int) -> void: _change("theirs", theirs[i]))))
	if OWN in [wish.deck, wish.theirs]:
		var list := TextEdit.new()
		list.custom_minimum_size.y = 200
		list.placeholder_text = "One card per line:\n24 Forest\n4 Llanowar Elves"
		list.text = wish.list
		list.text_changed.connect(func() -> void: wish.list = list.text)
		column.add_child(list)

	var formats: Array = engine.formats().filter(func(f: Dictionary) -> bool: return f.max_players > wish.opponents)
	var ids := formats.map(func(f: Dictionary) -> String: return f.id)
	if not wish.format in ids:
		wish.format = "open" if "open" in ids else ids[0]
	column.add_child(_row("Deck rules", _choice(formats.map(func(f: Dictionary) -> String: return f.name), ids.find(wish.format), func(i: int) -> void: wish.format = ids[i])))
	var bots := Array(engine.bots())
	if not wish.bot in bots:
		wish.bot = bots[0]
	column.add_child(_row("Bots play by", _choice(bots, bots.find(wish.bot), func(i: int) -> void: wish.bot = bots[i])))
	var watch := CheckBox.new()
	watch.text = "Let a bot play for me, I only watch"
	watch.button_pressed = wish.watch
	watch.toggled.connect(func(on: bool) -> void: wish.watch = on)
	column.add_child(watch)
	if looks.size() > 1:
		column.add_child(_row("Room", _choice(looks.map(func(l: Look) -> String: return l.name), looks.find(look), func(i: int) -> void: look_chosen.emit(i))))

	_problem = _text("", 15)
	_problem.add_theme_color_override("font_color", Color("ff9d85"))
	column.add_child(_problem)
	_start = Style.button("Sit down and play", _begin, true)
	column.add_child(_start)
	column.add_child(_text(pack.credit + ("\n" + look.credit if look.credit else ""), 12))


func _change(key: String, value: Variant) -> void:
	wish[key] = value
	_fill()


func show_problem(text: String) -> void:
	_problem.text = text
	_start.disabled = false


func _begin() -> void:
	_start.disabled = true
	_problem.text = ""
	var pack := _packs[wish.pack]
	pack.load_into(engine)
	var problems := PackedStringArray()
	var mine := _deck(pack, wish.deck, "Your deck", problems)
	var who := look.characters()
	var others: Array = range(who.size()).filter(func(i: int) -> bool: return i != wish.who)
	var sitting: Array[int] = [wish.who]
	var me := {"name": wish.name.strip_edges() if wish.name.strip_edges() else who[wish.who].name, "deck": mine}
	if wish.watch:
		me.bot = wish.bot
	var seats: Array = [me]
	var pile: Array = pack.decks.keys().filter(func(n: String) -> bool: return n != wish.deck)
	pile.shuffle()
	for i: int in wish.opponents:
		var at: int = others[i % others.size()]
		var named: String = who[at].name if who[at].name != me.name else who[at].name + " II"
		var deck: String = pile[i % pile.size()] if wish.theirs == SURPRISE else wish.theirs
		seats.append({"name": named, "deck": _deck(pack, deck, "%s's deck" % named, problems), "bot": wish.bot})
		sitting.append(at)
	if problems:
		show_problem("\n".join(problems))
		return
	begun.emit({"setup": {"format": wish.format, "seed": randi(), "seats": seats}, "pack": pack, "sitting": sitting})


func _deck(pack: CardPack3D, chosen: String, owner: String, problems: PackedStringArray) -> Dictionary:
	var deck: Dictionary = engine.parse_deck(wish.list if chosen == OWN else pack.decks[chosen])
	if engine.problem:
		problems.append("%s: %s" % [owner, engine.problem])
		return deck
	# Lists from other programs name both faces of a card, or only the first half.
	var names := {}
	for full: String in engine.card_names():
		names.get_or_add(full.get_slice(" // ", 0), full)
	for full: String in engine.card_names():
		names[full] = full
	var known := func(card: String) -> String: return names.get(card, names.get(card.get_slice(" // ", 0), card))
	for part: String in ["main", "sideboard"]:
		deck[part] = deck.get(part, []).map(func(line: Array) -> Array: return [known.call(line[0]), line[1]])
	deck.commanders = deck.get("commanders", []).map(known)
	for p: Dictionary in engine.check_deck(wish.format, deck):
		problems.append("%s: %s" % [owner, p.message])
	return deck


# ---- Pieces ----

func _heading(text: String) -> Label:
	return Style.label(text, 17, Style.MINT, true)


func _text(text: String, font_size: int) -> Label:
	var out := Style.label(text, font_size, Style.CREAM.darkened(0.15))
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.custom_minimum_size.x = 380
	return out


func _choice(names: Array, selected: int, picked: Callable) -> OptionButton:
	var out := OptionButton.new()
	out.focus_mode = Control.FOCUS_NONE
	out.clip_text = true
	for text: String in names:
		out.add_item(text)
	out.selected = selected
	out.item_selected.connect(picked)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return out


func _row(text: String, what: Control) -> HBoxContainer:
	var out := HBoxContainer.new()
	var words := Style.label(text, 15)
	words.custom_minimum_size.x = 110
	out.add_child(words)
	out.add_child(what)
	return out


func _mark(b: Button, on: bool, color: Color) -> void:
	if on:
		b.add_theme_stylebox_override("normal", Style.box(color.darkened(0.45), 8, color.lightened(0.2), 10))
		b.add_theme_stylebox_override("hover", Style.box(color.darkened(0.35), 8, color.lightened(0.3), 10))
