class_name StartScreen
extends CanvasLayer
## Asks who plays with which cards. Everything it offers comes from the look, the packs and the
## engine. How it looks is in start_screen.tscn and theme.tres.

## {setup: for the engine, pack: CardPack3D, sitting: a character's position by seat}
signal begun(wish: Dictionary)
signal look_chosen(index: int)
## A game from the disk, see Saves.
signal resumed(saved: Dictionary)
signal options_changed
signal quit_wanted
## The player chose something else in `wish`.
signal changed

const GAME_MENU := preload("res://view/game_menu.tscn")
const OWN := "My own list"
const SURPRISE := "Something different each time"
const DECK_PICTURE := Vector2(92, 128)
## What the engine's bots are called here.
const BOTS := {"rules": "play well", "random": "play anything they can"}

var engine: RefCounted
## For playing with others over a server.
var online: OnlineClient
var looks: Array[Look] = []
var look: Look
## Round pictures of the look's characters, or nothing, see Portraits.
var portraits: Array[Texture2D] = []
## For the pictures of a deck: func(pack: CardPack3D) -> CardFaces. The engine then has its cards.
var faces_of: Callable
var options := {}
## What was chosen the last time. Changes while the player chooses.
var wish := {"who": 0, "name": "", "opponents": 1, "pack": 0, "deck": "", "theirs": SURPRISE, "format": "sixty_card", "watch": false, "bot": "", "list": "", "more": false}

var _packs := CardPack3D.all()
var _book: CardBook
var _faces: CardFaces
var _saved: Array[Dictionary] = []
## What the lists of choices hold now.
var _decks: Array = []
var _formats: Array = []

@onready var _bots := Array(engine.bots())
@onready var _problem: Label = %Problem
@onready var _start: Button = %Start
@onready var _shown: HBoxContainer = %KeyCards
@onready var _side: PanelContainer = %Side


func _ready() -> void:
	_saved = Saves.list()
	var who := look.characters()
	for i in who.size():
		var b := _one_of(who[i].name, "who", i)
		if i < portraits.size() and portraits[i]:
			b.icon = portraits[i]
			b.theme_type_variation = &"PortraitButton"
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			# Four of them have room in a row, also beside a scroll bar.
			b.custom_minimum_size.x = 88
			if who.size() <= 4:
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		%Who.add_child(b)
	for i in range(1, TableShape.MOST):
		var b := _one_of(str(i), "opponents", i)
		b.custom_minimum_size.x = 48
		%Count.add_child(b)
	_offer(%Pack, _packs.map(func(p: CardPack3D) -> String: return p.name))
	_offer(%Bots, _bots.map(func(b: String) -> String: return BOTS.get(b, b)))
	_offer(%Room, looks.map(func(l: Look) -> String: return l.name))
	(%Room as OptionButton).select(looks.find(look))
	%RoomRow.visible = looks.size() > 1
	for one: Array in [[%GoOn, "play"], [%SavedGames, "saved"], [%Options, "options"], [%Quit, "leave"], [%SideClose, "close"]]:
		Style.sign(one[0], one[1])

	(%GoOn as Button).pressed.connect(func() -> void: resumed.emit(_last()))
	(%YourName as LineEdit).text_changed.connect(func(text: String) -> void: wish.name = text)
	(%Pack as OptionButton).item_selected.connect(func(i: int) -> void: _change("pack", i))
	(%YourDeck as OptionButton).item_selected.connect(func(i: int) -> void: _change("deck", (_decks + [OWN])[i]))
	(%Theirs as OptionButton).item_selected.connect(func(i: int) -> void: _change("theirs", ([SURPRISE] + _decks + [OWN])[i]))
	(%OwnList as TextEdit).text_changed.connect(func() -> void:
		wish.list = (%OwnList as TextEdit).text
		if wish.deck == OWN:
			_show_deck())
	(%More as Button).pressed.connect(func() -> void: _change("more", not wish.more))
	(%Rules as OptionButton).item_selected.connect(func(i: int) -> void: wish.format = _formats[i].id)
	(%Bots as OptionButton).item_selected.connect(func(i: int) -> void: wish.bot = _bots[i])
	(%Room as OptionButton).item_selected.connect(look_chosen.emit)
	(%Watch as CheckBox).toggled.connect(func(on: bool) -> void: wish.watch = on)
	_start.pressed.connect(_begin)
	(%SavedGames as Button).pressed.connect(_show_saved)
	(%Online as Button).pressed.connect(show_online)
	(%Options as Button).pressed.connect(_show_options)
	(%Quit as Button).pressed.connect(quit_wanted.emit)
	(%SideClose as Button).pressed.connect(_close_side)
	_fill()
	# The keyboard and a gamepad start here. The mark shows once they are used.
	_start.grab_focus(true)


## Shows what is chosen, and offers what goes with it.
func _fill() -> void:
	%GoOn.visible = not _last().is_empty()
	%GoOn.tooltip_text = _last().get("about", "")
	var who := look.characters()
	wish.who = clampi(wish.who, 0, who.size() - 1)
	for i in who.size():
		Style.mark(%Who.get_child(i), who[i].color, i == wish.who)
	(%YourName as LineEdit).placeholder_text = "Your name (%s)" % who[wish.who].name
	if (%YourName as LineEdit).text != wish.name:
		(%YourName as LineEdit).text = wish.name
	for i in %Count.get_child_count():
		Style.mark(%Count.get_child(i), Style.GOLD, i + 1 == wish.opponents)

	wish.pack = clampi(wish.pack, 0, _packs.size() - 1)
	var pack := _packs[wish.pack]
	(%Pack as OptionButton).select(wish.pack)
	_decks = pack.decks.keys()
	if not wish.deck in _decks + [OWN]:
		wish.deck = _decks[0]
	if not wish.theirs in _decks + [SURPRISE, OWN]:
		wish.theirs = SURPRISE
	_offer(%YourDeck, _decks + [OWN], wish.deck)
	_offer(%Theirs, [SURPRISE] + _decks + [OWN], wish.theirs)
	%OwnList.visible = OWN in [wish.deck, wish.theirs]
	if (%OwnList as TextEdit).text != wish.list:
		(%OwnList as TextEdit).text = wish.list

	_formats = engine.formats().filter(func(f: Dictionary) -> bool: return f.max_players > wish.opponents)
	var ids := _formats.map(func(f: Dictionary) -> String: return f.id)
	if not wish.format in ids:
		wish.format = "open" if "open" in ids else ids[0]
	if not wish.bot in _bots:
		wish.bot = _bots[0]
	(%More as Button).text = "Fewer choices" if wish.more else "More choices"
	Style.sign(%More, "less" if wish.more else "more")
	%MoreLines.visible = wish.more
	_offer(%Rules, _formats.map(func(f: Dictionary) -> String: return f.name))
	(%Rules as OptionButton).select(ids.find(wish.format))
	(%Bots as OptionButton).select(_bots.find(wish.bot))
	(%Watch as CheckBox).set_pressed_no_signal(wish.watch)
	(%SavedGames as Button).disabled = _saved.is_empty()
	(%Credits as Label).text = pack.credit + ("\n" + look.credit if look.credit else "")
	_show_deck()


## The game that was not over when the program ended, or nothing.
func _last() -> Dictionary:
	for one in _saved:
		if one.name == Saves.LAST:
			return one
	return {}


## A button that chooses this value for something in `wish`.
func _one_of(text: String, key: String, value: Variant) -> Button:
	var out := Button.new()
	out.text = text
	out.pressed.connect(func() -> void: _change(key, value))
	return out


func _offer(list: OptionButton, names: Array, chosen: Variant = null) -> void:
	list.clear()
	# Long names are cut there. They must not make the whole panel wider.
	list.fit_to_longest_item = false
	for text: String in names:
		list.add_item(text)
	if chosen != null:
		list.select(names.find(chosen))


# ---- What is in a deck ----

## The cards that a deck is about, and how much of what is in it.
func _show_deck() -> void:
	for old in _shown.get_children():
		old.queue_free()
	(%InDeck as Label).text = ""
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
	(%InDeck as Label).text = "%d creatures, %d other spells, %d lands" % [kinds.creature, kinds[""], kinds.land]
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.worth > b.worth)
	for one in best.slice(0, 4):
		var face := Style.card_picture(DECK_PICTURE)
		face.mouse_filter = Control.MOUSE_FILTER_STOP
		face.tooltip_text = Signs.text("%s\n%s" % [one.card.now.name, one.card.text])
		Style.follow(face, one.card, faces)
		_shown.add_child(face)


# ---- Beside the panel ----

func _open_side(title: String, what: Control, from: Button) -> void:
	var again: bool = _side.visible and (%SideTitle as Label).text == title
	_close_side()
	if again:
		what.queue_free()
		return
	(%SideTitle as Label).text = title
	%SideClose.get_parent().get_parent().add_child(what)
	_side.set_meta("shows", what)
	_side.set_meta("from", from)
	_side.show()
	_side.reset_size()
	# The panel gets wider with a scroll bar.
	var panel: Control = $Root/Panel
	_side.position.x = maxf(minf(panel.position.x + panel.size.x + 16, ($Root as Control).size.x - _side.size.x - 16), 0)
	Polish.appear(_side)
	Style.let_focus(what)
	(%SideClose as Button).grab_focus(true)


func _close_side() -> void:
	if not _side.visible:
		return
	_side.hide()
	(_side.get_meta("shows") as Node).queue_free()
	(_side.get_meta("from") as Button).grab_focus(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close_side()


func _show_options() -> void:
	_close_side()
	var menu: GameMenu = GAME_MENU.instantiate()
	menu.settings_changed.connect(options_changed.emit)
	menu.close_wanted.connect(func() -> void:
		menu.queue_free()
		(%Options as Button).grab_focus(true))
	$Root.add_child(menu)
	menu.open(options, true, false)
	Polish.appear(menu)


func _show_saved() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size = Vector2(520, minf(500, _saved.size() * 72))
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for one in _saved:
		var row := HBoxContainer.new()
		var open := Style.button("%s\n%s" % [one.about, String(one.when).left(16)], func() -> void: resumed.emit(one))
		open.alignment = HORIZONTAL_ALIGNMENT_LEFT
		open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(open)
		var delete := Button.new()
		delete.text = "Delete"
		Style.sign(delete, "close", 16)
		Style.ask_again(delete, "Sure?", func() -> void:
			Saves.remove(one.name)
			_saved.erase(one)
			_close_side()
			_fill())
		row.add_child(delete)
		list.add_child(row)
	scroll.add_child(list)
	_open_side("Saved games", scroll, %SavedGames)


func show_online() -> void:
	_open_side("Play with others", OnlinePanel.new(self, online), %Online)


## What the other players get to know: the name and the character, and the decks as texts.
func player_name() -> String:
	return wish.name.strip_edges() if wish.name.strip_edges() else look.about(wish.who).name


func figure() -> String:
	return String(look.characters()[wish.who].id).left(40)


func own_deck() -> String:
	return wish.list if wish.deck == OWN else _packs[wish.pack].decks[wish.deck]


func deck_of_others() -> String:
	return wish.list if wish.theirs == OWN else _packs[wish.pack].decks[_decks.pick_random() if wish.theirs == SURPRISE else wish.theirs]


func _change(key: String, value: Variant) -> void:
	wish[key] = value
	_fill()
	changed.emit()


func show_problem(text: String) -> void:
	_problem.text = text
	_problem.show()
	_start.disabled = false
	# It is among the choices, which may be longer than the screen is high.
	await get_tree().process_frame
	(%Scroll as ScrollContainer).scroll_vertical = int(_problem.position.y)


func _begin() -> void:
	_start.disabled = true
	_problem.hide()
	var pack := _packs[wish.pack]
	pack.load_into(engine)
	var problems := PackedStringArray()
	var mine := _deck(pack, wish.deck, "Your deck", problems)
	var sitting := sitting_now()
	var me := {"name": wish.name.strip_edges() if wish.name.strip_edges() else look.about(wish.who).name, "deck": mine}
	if wish.watch:
		me.bot = wish.bot
	var seats: Array = [me]
	var pile: Array = pack.decks.keys().filter(func(n: String) -> bool: return n != wish.deck)
	pile.shuffle()
	for i: int in wish.opponents:
		var named := not_taken(look.about(sitting[i + 1]).name, seats.map(func(one: Dictionary) -> String: return one.name))
		var deck: String = pile[i % pile.size()] if wish.theirs == SURPRISE else wish.theirs
		seats.append({"name": named, "deck": _deck(pack, deck, "%s's deck" % named, problems), "bot": wish.bot})
	if problems:
		show_problem("\n".join(problems))
		return
	begun.emit({"setup": {"format": wish.format, "seed": randi(), "seats": seats}, "pack": pack, "sitting": sitting})


## This name, or the same with a number if somebody has it already.
static func not_taken(named: String, taken: Array) -> String:
	for number: String in ["", " II", " III", " IV", " V"]:
		if named + number not in taken:
			return named + number
	return named + " VI"


## Who plays, as positions in the look's characters: the player first. If there are not enough of them, some are there
## again in other colours, beginning with the player's own, whom one does not see during a game. See Look.AGAIN.
func sitting_now() -> Array[int]:
	var count := look.characters().size()
	var all: Array = range(count).filter(func(i: int) -> bool: return i != wish.who) + [wish.who]
	var out: Array[int] = [wish.who]
	for i: int in wish.opponents:
		out.append(all[i % count] + Look.AGAIN * maxi(i - count + 2, 0))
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
