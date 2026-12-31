class_name StartScreen
extends CanvasLayer
## Asks who plays with which cards. Everything it offers comes from the look, the packs and the
## engine.

## {setup: for the engine, pack: CardPack3D, sitting: a character's position by seat}
signal begun(wish: Dictionary)
signal look_chosen(index: int)
## A game from the disk, see Saves.
signal resumed(saved: Dictionary)
signal options_changed
signal quit_wanted
## The player chose something else in `wish`.
signal changed

const OWN := "My own list"
const SURPRISE := "Something different each time"
## What the engine's bots are called here.
const BOTS := {"rules": "play well", "random": "play anything they can"}

var engine: RefCounted
var looks: Array[Look] = []
var look: Look
## For the pictures of a deck: func(pack: CardPack3D) -> CardFaces. The engine then has its cards.
var faces_of: Callable
var options := {}
## What was chosen the last time. Changes while the player chooses.
var wish := {"who": 0, "name": "", "opponents": 1, "pack": 0, "deck": "", "theirs": SURPRISE, "format": "sixty_card", "watch": false, "bot": "", "list": "", "more": false}

var _packs := CardPack3D.all()
var _panel := PanelContainer.new()
var _problem: Label
var _start: Button
var _shown := HBoxContainer.new()
var _about: Label
var _book: CardBook
var _faces: CardFaces
var _side := PanelContainer.new()
var _saved: Array[Dictionary] = []


func _ready() -> void:
	var root := Control.new()
	root.theme = Style.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE, Control.PRESET_MODE_MINSIZE, 24)
	_panel.custom_minimum_size.x = 440
	root.add_child(_panel)
	_side.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	_side.offset_left += 456
	_side.grow_vertical = Control.GROW_DIRECTION_BOTH
	_side.hide()
	root.add_child(_side)
	_saved = Saves.list()
	_fill()


func _fill() -> void:
	for old in _panel.get_children():
		old.queue_free()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	scroll.add_child(column)
	_panel.add_child(scroll)

	column.add_child(Style.label("The card table", 32, Style.GOLD, true))
	var last := _saved.filter(func(one: Dictionary) -> bool: return one.name == Saves.LAST)
	if last:
		var go_on := Style.button("Go on with the last game", func() -> void: resumed.emit(last[0]))
		go_on.tooltip_text = last[0].about
		column.add_child(go_on)

	column.add_child(_heading("Who are you?"))
	var people := HFlowContainer.new()
	var who := look.characters()
	wish.who = clampi(wish.who, 0, who.size() - 1)
	for i in who.size():
		var b := Style.button(who[i].name, func() -> void: _change("who", i))
		if i == wish.who:
			Style.mark(b, who[i].color)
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
		if i == wish.opponents:
			Style.mark(b, Style.GOLD)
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
	_shown = HBoxContainer.new()
	_shown.add_theme_constant_override("separation", 6)
	column.add_child(_shown)
	_about = _text("", 13)
	column.add_child(_about)
	var theirs: Array = [SURPRISE] + decks + [OWN]
	column.add_child(_row("Their decks", _choice(theirs, theirs.find(wish.theirs), func(i: int) -> void: _change("theirs", theirs[i]))))
	if OWN in [wish.deck, wish.theirs]:
		var list := TextEdit.new()
		list.custom_minimum_size.y = 160
		list.placeholder_text = "One card per line:\n24 Forest\n4 Llanowar Elves"
		list.text = wish.list
		list.text_changed.connect(func() -> void:
			wish.list = list.text
			if wish.deck == OWN:
				_show_deck())
		column.add_child(list)

	var formats: Array = engine.formats().filter(func(f: Dictionary) -> bool: return f.max_players > wish.opponents)
	var ids := formats.map(func(f: Dictionary) -> String: return f.id)
	if not wish.format in ids:
		wish.format = "open" if "open" in ids else ids[0]
	var bots := Array(engine.bots())
	if not wish.bot in bots:
		wish.bot = bots[0]
	column.add_child(Style.button("Fewer choices" if wish.more else "More choices", func() -> void: _change("more", not wish.more)))
	if wish.more:
		column.add_child(_row("Deck rules", _choice(formats.map(func(f: Dictionary) -> String: return f.name), ids.find(wish.format), func(i: int) -> void: wish.format = ids[i])))
		column.add_child(_row("Opponents", _choice(bots.map(func(b: String) -> String: return BOTS.get(b, b)), bots.find(wish.bot), func(i: int) -> void: wish.bot = bots[i])))
		if looks.size() > 1:
			column.add_child(_row("Room", _choice(looks.map(func(l: Look) -> String: return l.name), looks.find(look), func(i: int) -> void: look_chosen.emit(i))))
		var watch := CheckBox.new()
		watch.text = "Let a bot play for me, I only watch"
		watch.button_pressed = wish.watch
		watch.toggled.connect(func(on: bool) -> void: wish.watch = on)
		column.add_child(watch)

	_problem = _text("", 15)
	_problem.add_theme_color_override("font_color", Color("ff9d85"))
	_problem.hide()
	column.add_child(_problem)
	_start = Style.button("Sit down and play", _begin, true)
	column.add_child(_start)
	var others := HBoxContainer.new()
	others.add_theme_constant_override("separation", 7)
	for one: Array in [["Saved games", _show_saved], ["Options", _show_options], ["Quit", func() -> void: quit_wanted.emit()]]:
		var b := Style.button(one[0], one[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = one[0] == "Saved games" and _saved.is_empty()
		others.add_child(b)
	column.add_child(others)
	column.add_child(_text(pack.credit + ("\n" + look.credit if look.credit else ""), 12))
	_show_deck()


# ---- What is in a deck ----

## The cards that a deck is about, and how much of what is in it.
func _show_deck() -> void:
	for old in _shown.get_children():
		old.queue_free()
	_about.text = ""
	if not faces_of:
		return
	var pack := _packs[wish.pack]
	var faces: CardFaces = faces_of.call(pack)
	if faces != _faces:
		_faces = faces
		_book = CardBook.new(engine)
	var deck := _deck(pack, wish.deck, "", PackedStringArray(), false)
	var kinds := {"creature": 0, "land": 0, "": 0}
	var best: Array[Dictionary] = []
	for line: Array in deck.get("main", []) + deck.get("commanders", []).map(func(name: String) -> Array: return [name, 1]):
		var number := _book.find(line[0])
		if number < 0:
			continue
		var printed := _book.definition(number)
		var types: Array = printed.types
		kinds["creature" if "creature" in types else "land" if "land" in types else ""] += int(line[1])
		if not "land" in types:
			var special := 20 if line[0] in deck.get("commanders", []) else 3 if "legendary" in printed.supertypes or "planeswalker" in types else 0
			best.append({"worth": CardBook.worth(printed.cost) + special, "card": CardBook.as_card(printed, number)})
	if kinds.values().max() == 0:
		return
	_about.text = "%d creatures, %d other spells, %d lands" % [kinds.creature, kinds[""], kinds.land]
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.worth > b.worth)
	for one in best.slice(0, 4):
		var face := Style.card_picture(Vector2(96, 134))
		face.mouse_filter = Control.MOUSE_FILTER_STOP
		face.texture = faces.picture(one.card)
		face.tooltip_text = Signs.text("%s\n%s" % [one.card.now.name, one.card.text])
		var key := CardFaces.key_of(one.card)
		var update := func(changed: String) -> void:
			if changed == key:
				face.texture = faces.picture(one.card)
		faces.changed.connect(update)
		face.tree_exiting.connect(func() -> void: faces.changed.disconnect(update))
		_shown.add_child(face)


# ---- Beside the panel ----

func _open_side(title: String, what: Control) -> void:
	var again: bool = _side.visible and _side.get_meta("title", "") == title
	for old in _side.get_children():
		_side.remove_child(old)
		old.queue_free()
	_side.visible = not again
	if again:
		what.queue_free()
		return
	_side.set_meta("title", title)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	var head := HBoxContainer.new()
	var words := Style.label(title, 22, Style.GOLD, true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(words)
	head.add_child(Style.button("Close", func() -> void: _side.hide()))
	column.add_child(head)
	column.add_child(what)
	_side.add_child(column)
	_side.reset_size()


func _show_options() -> void:
	var list := OptionList.new(options)
	list.changed.connect(func() -> void: options_changed.emit())
	_open_side("Options", list)


func _show_saved() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(520, minf(500, _saved.size() * 72))
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for one in _saved:
		var row := HBoxContainer.new()
		var open := Style.button("%s\n%s" % [one.about, String(one.when).left(16)], func() -> void: resumed.emit(one))
		open.alignment = HORIZONTAL_ALIGNMENT_LEFT
		open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(open)
		row.add_child(Style.careful_button("Delete", "Sure?", func() -> void:
			Saves.remove(one.name)
			_saved.erase(one)
			_side.hide()
			_fill()))
		list.add_child(row)
	scroll.add_child(list)
	_open_side("Saved games", scroll)


func _change(key: String, value: Variant) -> void:
	wish[key] = value
	_fill()
	changed.emit()


func show_problem(text: String) -> void:
	_problem.text = text
	_problem.show()
	_start.disabled = false


func _begin() -> void:
	_start.disabled = true
	_problem.hide()
	var pack := _packs[wish.pack]
	pack.load_into(engine)
	var problems := PackedStringArray()
	var mine := _deck(pack, wish.deck, "Your deck", problems)
	var who := look.characters()
	var sitting := sitting_now()
	var me := {"name": wish.name.strip_edges() if wish.name.strip_edges() else who[wish.who].name, "deck": mine}
	if wish.watch:
		me.bot = wish.bot
	var seats: Array = [me]
	var pile: Array = pack.decks.keys().filter(func(n: String) -> bool: return n != wish.deck)
	pile.shuffle()
	for i: int in wish.opponents:
		var at := sitting[i + 1]
		var named: String = who[at].name if who[at].name != me.name else who[at].name + " II"
		var deck: String = pile[i % pile.size()] if wish.theirs == SURPRISE else wish.theirs
		seats.append({"name": named, "deck": _deck(pack, deck, "%s's deck" % named, problems), "bot": wish.bot})
	if problems:
		show_problem("\n".join(problems))
		return
	begun.emit({"setup": {"format": wish.format, "seed": randi(), "seats": seats}, "pack": pack, "sitting": sitting})


## Who plays, as positions in the look's characters: the player first.
func sitting_now() -> Array[int]:
	var count := look.characters().size()
	var others: Array = range(count).filter(func(i: int) -> bool: return i != wish.who)
	var out: Array[int] = [wish.who]
	for i: int in wish.opponents:
		out.append(others[i % others.size()] if others else wish.who)
	return out


func _deck(pack: CardPack3D, chosen: String, owner: String, problems: PackedStringArray, check := true) -> Dictionary:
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
	for p: Dictionary in engine.check_deck(wish.format, deck) if check else []:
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
