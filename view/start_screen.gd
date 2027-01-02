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
## Another deck, or other cards in the player's own list.
signal deck_changed
## Somebody came into the room or left it, or has another name or character now.
signal people_changed

## What the panel is about: a game against bots, the ways to friends, or the room in which they meet.
enum Mode {ALONE, FRIENDS, ROOM}

const GAME_MENU := preload("res://view/game_menu.tscn")
const CARD_FINDER := preload("res://view/card_finder.tscn")
const OWN := "My own list"
const SURPRISE := "Something different each time"
const SAME := "The same as yours"
## For `begins` in `wish`. Otherwise it is a seat: 0 is the player's own.
const BY_CHANCE := -1
## Before the names of the player's saved decks, so that they are never mistaken for ready ones.
const SAVED := "Saved: "
## What stands on the button that begins the game.
const PLAY := "Sit down and play"
## What stands over the panel, except in a room.
const NAME := "Tapped Out Isle"
## For how long no picture may come before the game begins without the others, in milliseconds.
const PATIENCE := 6000
const DECK_PICTURE := Vector2(92, 128)
## What the engine's bots are called here.
const BOTS := {"rules": "play well", "random": "play anything they can"}

## Bots that are programs of their own, see README.md. Tests change it.
static var own_bots := "user://bots"

var engine: RefCounted
## For playing with others over a server.
var online: OnlineClient
## The server that runs here when the player hosts a game.
var home: HomeServer
var looks: Array[Look] = []
var look: Look
## Round pictures of the look's characters, or nothing, see Portraits.
var portraits: Array[Texture2D] = []
## For the pictures of a deck: func(pack: CardPack3D) -> CardFaces. The engine then has its cards.
var faces_of: Callable
var options := {}
## What was chosen the last time. Changes while the player chooses.
var wish := {"who": 0, "name": "", "opponents": 1, "pack": 0, "deck": "", "bot_decks": [], "format": "sixty_card", "watch": false, "begins": BY_CHANCE, "bot": "", "list": "", "deck_name": "", "changing": "", "leader": "", "more": false, "friends": false, "elsewhere": false, "server": ""}

var _packs := CardPack3D.all()
var _book: CardBook
var _faces: CardFaces
var _saved: Array[Dictionary] = []
## What the lists of choices hold now.
var _decks: Array = []
var _formats: Array = []
## The decks that can be played in the format, by name.
var _lists := {}
## The names of those that came with the table.
var _ready_made: Array = []
var _shelf: Array[Dictionary] = []
## For each opponent, what they are called and the choice of their deck.
var _bot_rows: Array[Array] = []
## Above the field for a list of one's own.
var _import: DeckImport
## Finds cards for that list, while it is open.
var _finder: CardFinder
## Playing with friends: the ways into a room, and the room.
var _ways: WaysIn
var _room: OnlineRoom
var _tags := NameTags.new()
## The seat in a game on a server that the player can go back to, see OnlineSeat.
var _kept := {}
## The host of the room looks at its rules.
var _rules_open := false
## The host of a room chooses the format for everybody in it.
var _format_is_fixed := false
## And its server has the cards, as a position in `_packs`. Otherwise -1.
var _pack_of_room := -1
## Goes up with everything that the player changes, so that a game for what was chosen before does not begin.
var _choices := 0
## The player waits for pictures, see `_pictures_first`. Only the last one who began to wait goes on.
var _waits := false
var _waiting := 0

@onready var _bots := Array(engine.bots())
## What the engine says about those of the player, by what a seat calls them.
var _own_bots := {}
@onready var _problem: Label = %Problem
@onready var _start: Button = %Start
@onready var _shown: HBoxContainer = %KeyCards
@onready var _side: PanelContainer = %Side


func _ready() -> void:
	_saved = Saves.list()
	_shelf = SavedDecks.all()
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
	for one: Dictionary in engine.own_bots(ProjectSettings.globalize_path(own_bots)):
		_own_bots[one.id] = one
		_bots.append(one.id)
	_offer(%Bots, _bots.map(_says_bot))
	_offer(%Room, looks.map(func(l: Look) -> String: return l.name))
	(%Room as OptionButton).select(looks.find(look))
	%RoomRow.visible = looks.size() > 1
	for one: Array in [[%GoOn, "play"], [%SavedGames, "saved"], [%Options, "options"], [%Quit, "leave"], [%SideClose, "close"], [%Back, "play"], [%GiveUp, "close"], [%RoomOptions, "options"], [%Leave, "leave"]]:
		Style.sign(one[0], one[1])

	(%GoOn as Button).pressed.connect(func() -> void: resumed.emit(_last()))
	(%YourName as LineEdit).text_changed.connect(func(text: String) -> void: wish.name = text)
	(%Pack as OptionButton).item_selected.connect(func(i: int) -> void: _change("pack", i))
	(%YourDeck as OptionButton).item_selected.connect(func(i: int) -> void: _choose_deck((%YourDeck as OptionButton).get_item_metadata(i)))
	for i in range(TableShape.MOST - 1):
		var row := HBoxContainer.new()
		var who_plays := Style.label("", 15)
		who_plays.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who_plays.size_flags_stretch_ratio = 0.45
		who_plays.clip_text = true
		who_plays.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var plays := deck_choice(i)
		row.add_child(who_plays)
		row.add_child(plays)
		%Theirs.add_child(row)
		_bot_rows.append([who_plays, plays])
	(%DeckName as LineEdit).text_changed.connect(func(text: String) -> void:
		wish.deck_name = text
		_name_keep())
	(%DeckName as LineEdit).text_submitted.connect(func(_text: String) -> void: _keep())
	(%Keep as Button).pressed.connect(_keep)
	(%Keep as Button).mouse_exited.connect(_name_keep)
	(%Keep as Button).focus_exited.connect(_name_keep)
	(%ChangeDeck as Button).pressed.connect(_change_saved)
	(%ChangeDeck as Button).mouse_exited.connect(_name_change)
	(%ChangeDeck as Button).focus_exited.connect(_name_change)
	Style.ask_again(%DeleteDeck, "Sure?", _delete_saved)
	(%OwnList as TextEdit).text_changed.connect(func() -> void:
		wish.list = (%OwnList as TextEdit).text
		_show_deck())
	(%Leader as OptionButton).item_selected.connect(func(i: int) -> void:
		wish.leader = (%Leader as OptionButton).get_item_text(i)
		_show_deck())
	(%More as Button).pressed.connect(func() -> void: _change("more", not wish.more))
	(%Rules as OptionButton).item_selected.connect(func(i: int) -> void:
		_take_format(_formats[i])
		changed.emit())
	(%Bots as OptionButton).item_selected.connect(func(i: int) -> void: wish.bot = _bots[i])
	(%Begins as OptionButton).item_selected.connect(func(i: int) -> void: wish.begins = i - 1)
	(%Room as OptionButton).item_selected.connect(look_chosen.emit)
	(%Watch as CheckBox).toggled.connect(func(on: bool) -> void: wish.watch = on)
	# A link or what was read belongs right above the list.
	_import = DeckImport.new(%OwnList, engine)
	%OwnList.add_sibling(_import)
	_import.get_parent().move_child(_import, %OwnList.get_index())
	(%Find as Button).pressed.connect(_show_finder)
	_start.pressed.connect(func() -> void:
		# While pictures come, the same button begins without them.
		if _waits:
			_waits = false
		else:
			_begin())
	(%First as Button).pressed.connect(_begin_first)
	(%SavedGames as Button).pressed.connect(_show_saved)
	(%Alone as Button).pressed.connect(func() -> void: _change("friends", false))
	(%Friends as Button).pressed.connect(func() -> void: _change("friends", true))
	(%Back as Button).pressed.connect(_go_back)
	Style.ask_again(%GiveUp, "Sure?", func() -> void:
		OnlineSeat.give_up()
		DiscordNote.forget()
		show_mode())
	(%ChangeRules as Button).pressed.connect(func() -> void:
		_rules_open = not _rules_open
		_show_parts())
	(%Leave as Button).pressed.connect(func() -> void: online.leave())
	for one: Button in [%Options, %RoomOptions]:
		one.pressed.connect(_show_options.bind(one))
	(%Quit as Button).pressed.connect(quit_wanted.emit)
	(%SideClose as Button).pressed.connect(_close_side)
	for one: Control in [$Root, $Root/Panel, _side]:
		one.resized.connect(_place_side)
	_ways = WaysIn.new(self, online)
	%Ways.add_child(_ways)
	_room = OnlineRoom.new(self, online)
	_room.people_changed.connect(people_changed.emit)
	%RoomTop.add_child(_room.top)
	%ClockRow.add_child(_room.clock)
	%RoomTable.add_child(_room.table)
	%RoomFoot.add_child(_room)
	$Root.add_child(_tags)
	$Root.move_child(_tags, 0)
	online.seat_lost.connect(show_mode)
	_fill()
	show_mode()
	# The keyboard and a gamepad start here. The mark shows once they are used.
	(_start if mode_now() == Mode.ALONE else %Friends as Button).grab_focus(true)


# ---- Alone, or with friends ----

func mode_now() -> Mode:
	return Mode.ROOM if _room and _room.is_seated() else Mode.FRIENDS if wish.friends else Mode.ALONE


## After something changed in the room, or around it. There, its format and its cards count.
func show_mode() -> void:
	_kept = OnlineSeat.kept()
	if mode_now() == Mode.ROOM:
		# Whoever leaves it is among friends still.
		wish.friends = true
		_play_in(_room.format(), _room.is_host(), CardPack3D.of_server(online.welcome))
	else:
		_rules_open = false
		_play_in("", true)
	_show_parts()


## Only what belongs to what the panel is about now.
func _show_parts() -> void:
	var mode := mode_now()
	var alone := mode == Mode.ALONE
	var room := mode == Mode.ROOM
	(%Title as Label).text = "%s's table" % _room.host_name() if room else NAME
	%GoOn.visible = alone and not _last().is_empty()
	%GoOn.tooltip_text = _last().get("about", "")
	%BackRow.visible = not room and not _kept.is_empty()
	var others: Array = OnlineMessage.list(_kept, "with")
	(%Back as Button).text = "Back to your game with %s" % and_names(others) if others else "Back to your game"
	Style.mark(%Back, Style.GOLD)
	Style.mark(%Alone, Style.GOLD, alone)
	Style.mark(%Friends, Style.GOLD, not alone)
	# The room needs its space for the people in it.
	for one: Control in [%WhoRow, %Who, %How, %Others, %Credits]:
		one.visible = not room
	for one: Control in [%CountRow, %Theirs, %More, %Begin, %DeckWords]:
		one.visible = alone
	%MoreLines.visible = alone and wish.more
	%Ways.visible = mode == Mode.FRIENDS
	%Deck.visible = mode != Mode.FRIENDS
	for one: Control in [%Leave, %RoomOptions, %RoomTop, %DeckHead, %RoomTable, %RoomFoot]:
		one.visible = room
	var rules := alone or room and _rules_open and _room.is_host()
	for one: Control in [%FormatRow, %InFormat]:
		one.visible = rules
	%ClockRow.visible = room and rules
	if room:
		(%DeckTitle as Label).text = "%d  Your deck" % (2 if _room.is_host() else 1)
		(%RulesNow as Label).text = _room.rules_in_words()
		for one: Control in [%RulesNow, %ChangeRules]:
			one.visible = _room.is_host()
		Style.sign(%ChangeRules, "less" if _rules_open else "more", 14)
	if not alone:
		_problem.hide()


## "Ben", "Ben and Mia" or "Ben, Mia and Sky".
static func and_names(names: Array) -> String:
	return " and ".join(PackedStringArray([", ".join(PackedStringArray(names.slice(0, -1))), names[-1]])) if names.size() > 1 else names[0] if names else ""


func _go_back() -> void:
	# What goes wrong stands there.
	_change("friends", true)
	_ways.come_back(OnlineSeat.kept())


## The most that the chosen format and the table have room for.
func most_players() -> int:
	return mini(_format().max_players, TableShape.MOST)


func choose_character(index: int) -> void:
	_change("who", index)


## These people sit at the table now, in the order of `sitting_now`. In a room, their names are over their heads.
func name_people(people: Array[TableCharacter]) -> void:
	var names: Array[String] = []
	_tags.show_names(people, _room.names() if mode_now() == Mode.ROOM else names)


# ---- What is chosen ----


## Shows what is chosen, and offers what goes with it.
func _fill() -> void:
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
	_use(pack)
	_formats = engine.formats()
	if _format().max_players <= wish.opponents:
		wish.format = "open"
	var format := _format()
	wish.format = format.id
	_offer(%Rules, _formats.map(func(f: Dictionary) -> String: return f.name))
	(%Rules as OptionButton).select(_formats.find(format))
	(%InFormat as Label).text = in_words(format)

	(%Pack as OptionButton).select(wish.pack)
	_lists = pack.decks_for(format, engine).duplicate()
	_ready_made = _lists.keys()
	for one in _shelf:
		if _fits(one) or _format_is_fixed:
			_lists[SAVED + one.name] = one.list
	_decks = _lists.keys()
	if not wish.deck in _decks + [OWN]:
		wish.deck = (_decks + [OWN])[0]
	_offer_decks(%YourDeck, [], wish.deck)
	var sitting := _sitting_alone()
	var names := [player_name()]
	for i in _bot_rows.size():
		(_bot_rows[i][0] as Label).get_parent().visible = i < wish.opponents
		if i < wish.opponents:
			names.append(not_taken(look.about(sitting[i + 1]).name, names))
			(_bot_rows[i][0] as Label).text = "%s's deck" % names[-1]
			_offer_decks(_bot_rows[i][1], [SURPRISE, SAME], _deck_of_bot(i))
	_offer(%Begins, ["Somebody by chance", "You"] + names.slice(1))
	if wish.begins > wish.opponents:
		wish.begins = BY_CHANCE
	(%Begins as OptionButton).select(wish.begins + 1)
	%OwnList.visible = wish.deck == OWN
	if (%OwnList as TextEdit).text != wish.list:
		(%OwnList as TextEdit).text = wish.list
	%Find.visible = wish.deck == OWN
	%KeepRow.visible = wish.deck == OWN
	if (%DeckName as LineEdit).text != wish.deck_name:
		(%DeckName as LineEdit).text = wish.deck_name
	_name_keep()
	%SavedRow.visible = String(wish.deck).begins_with(SAVED)
	_name_change()
	%LeaderRow.visible = wish.deck == OWN and format.commander

	if not wish.bot in _bots:
		wish.bot = _bots[0]
	(%More as Button).text = "Fewer choices" if wish.more else "More choices"
	Style.sign(%More, "less" if wish.more else "more")
	for i in _bots.size():
		(%Bots as OptionButton).set_item_disabled(i, why_not(_bots[i]) != "")
		(%Bots as OptionButton).set_item_tooltip(i, why_not(_bots[i]))
	(%Bots as OptionButton).select(_bots.find(bot_now()))
	(%Watch as CheckBox).set_pressed_no_signal(wish.watch)
	(%SavedGames as Button).disabled = _saved.is_empty()
	(%Credits as Label).text = pack.credit + ("\n" + look.credit if look.credit else "")
	_show_parts()
	_show_deck()
	_import.look()


## Why a bot cannot play in the game that is chosen now, or nothing.
func why_not(bot: String) -> String:
	var own: Dictionary = _own_bots.get(bot, {})
	if own.is_empty():
		return ""
	if own.problem:
		return "It can't play: %s." % own.problem
	return "It only plays with up to %d at the table." % own.most_players if wish.opponents >= own.most_players else ""


## The chosen bot, or the best one of the engine where that one cannot play.
func bot_now() -> String:
	return wish.bot if why_not(wish.bot) == "" else _bots[0]


func _says_bot(bot: String) -> String:
	return _own_bots[bot].name if _own_bots.has(bot) else BOTS.get(bot, bot)


## The engine takes these cards. The formats, the ready decks and the pictures come with them.
func _use(pack: CardPack3D) -> void:
	# What is shown goes before the pictures that it shows.
	for old in _shown.get_children():
		old.queue_free()
	if not faces_of:
		pack.load_into(engine)
		return
	var faces: CardFaces = faces_of.call(pack)
	if faces != _faces:
		_faces = faces
		_book = CardBook.new(engine)


func _format() -> Dictionary:
	return format_called(wish.format, _formats[0])


## A format of the engine by its id.
func format_called(id: String, otherwise := {}) -> Dictionary:
	for one: Dictionary in _formats:
		if one.id == id:
			return one
	return otherwise


func _take_format(format: Dictionary) -> void:
	wish.format = format.id
	wish.opponents = clampi(wish.opponents, format.min_players - 1, format.max_players - 1)
	_fill()


## In a room, its format counts, and only the host can change it. Its server says which cards there are, as a position
## in CardPack3D.all(). Without a format, the player's own choice counts.
func _play_in(format: String, may_change: bool, pack := -1) -> void:
	if pack != _pack_of_room:
		_pack_of_room = pack
		wish.pack = pack if pack >= 0 else wish.pack
		_fill()
	var known := format_called(format)
	if _format_is_fixed == not may_change and (known.is_empty() or format == wish.format):
		return
	_format_is_fixed = not may_change
	_take_format(known if known else _format())
	if _finder:
		_finder.take_format(_format())


## What a format asks for, such as "100 cards with the commander, one of each, 40 life, 2 to 6 players".
static func in_words(format: Dictionary) -> String:
	var out := PackedStringArray()
	if format.get("min_main"):
		var cards := "%d cards" % format.min_main
		var led := "" if not format.get("commander") else " with a planeswalker and its spell" if format.leaders == "oathbreaker" else " with the commander"
		out.append((cards if format.get("max_main") == format.min_main else "At least " + cards) + led)
	else:
		out.append("Any deck")
	if format.get("max_copies"):
		out.append("one of each" if format.max_copies == 1 else "up to %d of each" % format.max_copies)
	var more: Variant = format.config.get("multiplayer_life")
	out.append("%d life" % format.config.starting_life + (", or %d with more than two players" % more if more else ""))
	out.append("%d players" % format.max_players if format.max_players == format.min_players else "%d to %d players" % [format.min_players, format.max_players])
	return ", ".join(out)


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


# ---- The choice of decks ----

## Offers these, then the ready decks and the saved ones. For the player also those of other formats, and a list of their own.
func _offer_decks(where: OptionButton, first: Array, chosen: String) -> void:
	where.clear()
	# Long names are cut there. They must not make the whole panel wider.
	where.fit_to_longest_item = false
	var add := func(text: String, key: String) -> void:
		where.add_item(text)
		where.set_item_metadata(where.item_count - 1, key)
		if key == chosen:
			where.select(where.item_count - 1)
	for key: String in first + _ready_made:
		add.call(key, key)
	var saved := _decks.slice(_ready_made.size())
	var others := _shelf.filter(func(one: Dictionary) -> bool: return not SAVED + one.name in saved) if first.is_empty() else []
	if saved or others:
		where.add_separator("Your saved decks")
	for key: String in saved:
		add.call(key.trim_prefix(SAVED), key)
	for one: Dictionary in others:
		add.call("%s (%s)" % [one.name, format_called(one.format, {"name": one.pack}).name], SAVED + one.name)
	if first.is_empty():
		where.add_separator()
		add.call(OWN, OWN)


## The choice of a deck for one of the opponents, counted from 0. They play bots, so a list of their own has to be saved first.
func deck_choice(opponent: int) -> OptionButton:
	var out := OptionButton.new()
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.clip_text = true
	out.item_selected.connect(func(i: int) -> void:
		while wish.bot_decks.size() <= opponent:
			wish.bot_decks.append(SURPRISE)
		wish.bot_decks[opponent] = out.get_item_metadata(i)
		_fill()
		changed.emit())
	_offer_decks(out, [SURPRISE, SAME], _deck_of_bot(opponent))
	return out


func _deck_of_bot(opponent: int) -> String:
	var chosen: String = wish.bot_decks[opponent] if opponent < wish.bot_decks.size() else SURPRISE
	return chosen if chosen in _decks + [SAME] else SURPRISE


## Whether this saved deck belongs to the format and the cards that are chosen. Without a format, a deck fits everywhere.
func _fits(one: Dictionary) -> bool:
	var format_fits: bool = one.format == wish.format or wish.format == "open" or format_called(one.format).is_empty()
	return format_fits and (one.pack == _packs[wish.pack].name or _pack_called(one.pack) < 0)


func _pack_called(name: String) -> int:
	return _packs.find_custom(func(p: CardPack3D) -> bool: return p.name == name)


## A saved deck of another format brings its format along.
func _choose_deck(key: String) -> void:
	wish.deck = key
	if key == OWN:
		wish.changing = ""
		wish.deck_name = ""
	for one in _shelf:
		if SAVED + one.name == key and not _fits(one) and not _format_is_fixed:
			var pack := _pack_called(one.pack)
			wish.pack = pack if pack >= 0 and _pack_of_room < 0 else wish.pack
			wish.format = one.format if one.format else wish.format
			_fill()
			_take_format(_format())
	_fill()
	changed.emit()


# ---- Saved decks ----

const REPLACE := "Replace the old one?"
const DROP := "Your unsaved list goes. Sure?"


func _name_keep() -> void:
	(%Keep as Button).text = "Save changes" if wish.changing else "Save deck"
	(%DeckName as LineEdit).placeholder_text = "Name (%s)" % _free_deck_name()


func _name_change() -> void:
	(%ChangeDeck as Button).text = "Change or rename"


## What a deck is called if the player does not say so.
func _free_deck_name() -> String:
	if wish.changing:
		return wish.changing
	var leader: String = (%Leader as OptionButton).text if %LeaderRow.visible and not (%Leader as OptionButton).disabled else ""
	# Some lists from other programs say what the deck is called.
	var said: Variant = engine.import_deck(wish.list).get("name")
	var named: String = said if said else leader if leader else "My deck"
	return SavedDecks.free_name(named.left(SavedDecks.LONGEST_NAME - 4), _shelf.map(func(one: Dictionary) -> String: return one.name))


func _keep() -> void:
	_problem.hide()
	var deck := _read(wish.list)
	if not deck.get("main") and not deck.commanders:
		show_problem("There are no cards in your list yet.")
		return
	var named: String = wish.deck_name.strip_edges() if wish.deck_name.strip_edges() else _free_deck_name()
	var taken: bool = named.nocasecmp_to(wish.changing) != 0 and not SavedDecks.find(named).is_empty()
	if taken and (%Keep as Button).text != REPLACE:
		(%Keep as Button).text = REPLACE
		return
	if not SavedDecks.write(named, wish.format, _packs[wish.pack].name, own_deck(), wish.changing):
		show_problem("The deck could not be saved. Is there room on the disk?")
		return
	# Bots keep a deck that has another name now.
	for i: int in wish.bot_decks.size():
		if wish.changing and wish.bot_decks[i] == SAVED + wish.changing:
			wish.bot_decks[i] = SAVED + named
	_shelf = SavedDecks.all()
	wish.merge({"list": "", "leader": "", "changing": "", "deck_name": ""}, true)
	_change("deck", SAVED + named)


func _change_saved() -> void:
	var own := String(wish.list).strip_edges()
	if own and not _shelf.any(func(one: Dictionary) -> bool: return one.list == own) and (%ChangeDeck as Button).text != DROP:
		(%ChangeDeck as Button).text = DROP
		return
	var named := String(wish.deck).trim_prefix(SAVED)
	wish.merge({"list": _lists[wish.deck], "leader": "", "changing": named, "deck_name": named}, true)
	_change("deck", OWN)


func _delete_saved() -> void:
	SavedDecks.remove(String(wish.deck).trim_prefix(SAVED))
	_shelf = SavedDecks.all()
	_change("deck", "")


# ---- What is in a deck ----

## The cards that a deck is about, and how much of what is in it.
func _show_deck() -> void:
	for old in _shown.get_children():
		old.queue_free()
	(%InDeck as Label).text = ""
	_choices += 1
	deck_changed.emit()
	if not _faces:
		return
	var deck := _read(_list_of(wish.deck, wish.list))
	if wish.deck == OWN and _format().commander:
		var ways := _leaders(deck)
		(%Leader as OptionButton).disabled = ways.is_empty()
		var chosen: String = wish.leader if wish.leader in ways else "" if ways.is_empty() else ways.keys()[0]
		_offer(%Leader, ways.keys() if ways else ["No card in your list can be one"], chosen if ways else null)
		deck = ways[chosen].deck if ways else deck
	_name_keep()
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
			best.append({"worth": CardBook.worth(printed.get("cost")) + special, "card": CardBook.as_card(printed, number)})
	if kinds.values().max() == 0:
		return
	var counted := PackedStringArray()
	for kind: Array in [["creature", "creature"], ["", "other spell"], ["land", "land"]]:
		counted.append("%d %s%s" % [kinds[kind[0]], kind[1], "" if kinds[kind[0]] == 1 else "s"])
	(%InDeck as Label).text = ", ".join(counted)
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.worth > b.worth)
	for one in best.slice(0, 4):
		var face := Style.card_picture(DECK_PICTURE)
		face.mouse_filter = Control.MOUSE_FILTER_STOP
		face.tooltip_text = Signs.text("%s\n%s" % [one.card.now.name, one.card.text])
		Style.follow(face, one.card, _faces)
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
	_place_side()
	Polish.appear(_side)
	Style.let_focus(what)
	(%SideClose as Button).grab_focus(true)


## Beside the panel, which gets wider with a scroll bar. Without a height of its own, the side is always as high as what is
## in it now. Lines that wrap ask for far too much until they know how wide they are, so no earlier height may stay.
func _place_side() -> void:
	var panel: Control = $Root/Panel
	var left := maxf(minf(panel.position.x + panel.size.x + 16, ($Root as Control).size.x - _side.get_combined_minimum_size().x - 16), 0)
	_side.offset_left = left
	_side.offset_right = left
	_side.offset_top = 0
	_side.offset_bottom = 0


func _close_side() -> void:
	if not _side.visible:
		return
	_side.hide()
	(_side.get_meta("shows") as Control).queue_free()
	(_side.get_meta("from") as Button).grab_focus(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_close_side()


func _show_options(from: Button) -> void:
	_close_side()
	var menu: GameMenu = GAME_MENU.instantiate()
	menu.settings_changed.connect(options_changed.emit)
	menu.close_wanted.connect(func() -> void:
		menu.queue_free()
		from.grab_focus(true))
	$Root.add_child(menu)
	menu.open(options, true, false)
	Polish.appear(menu)


## Over everything else, to put cards into the player's own list.
func _show_finder() -> void:
	_close_side()
	_finder = CARD_FINDER.instantiate()
	_finder.list_changed.connect(func(list: String) -> void:
		wish.list = list
		# The list names the commander now.
		wish.leader = "")
	_finder.close_wanted.connect(_close_finder)
	$Root.add_child(_finder)
	var said: Variant = engine.import_deck(wish.list).get("name")
	_finder.open(engine, _faces, _format(), own_deck(), said if said else "")
	Polish.appear(_finder)


func _close_finder() -> void:
	_finder.queue_free()
	_finder = null
	_fill()
	changed.emit()
	(%Find as Button).grab_focus(true)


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


## What the other players get to know: the name and the character, and the decks as texts.
func player_name() -> String:
	return wish.name.strip_edges() if wish.name.strip_edges() else look.about(wish.who).name


func figure() -> String:
	return String(look.characters()[wish.who].id).left(40)


func own_deck() -> String:
	return _with_leader(wish.list, wish.leader) if wish.deck == OWN else _ready_list(wish.deck)


## A deck from the menu. A list that somebody put among the saved decks can be from another program.
func _ready_list(named: String) -> String:
	return _with_leader(_lists[named], "") if named.begins_with(SAVED) else String(_lists[named])


## What the others get to know about it. A list that has no name yet gets one from its commander.
func deck_name() -> String:
	if wish.deck != OWN:
		return String(wish.deck).trim_prefix(SAVED)
	return wish.deck_name.strip_edges() if wish.deck_name.strip_edges() else _free_deck_name()


## The list for one of the opponents, counted from 0. `pile` are the ready decks for those who play something different each time.
func deck_of(opponent: int, pile := _mixed()) -> String:
	return named_deck_of(opponent, pile).list


## The same with what it is called: {name, list}.
func named_deck_of(opponent: int, pile := _mixed()) -> Dictionary:
	var chosen := _deck_of_bot(opponent)
	if chosen == SURPRISE and pile:
		chosen = pile[opponent % pile.size()]
	if chosen in [SURPRISE, SAME]:
		return {"name": deck_name(), "list": own_deck()}
	return {"name": chosen.trim_prefix(SAVED), "list": _ready_list(chosen)}


func _mixed() -> Array:
	var out := _ready_made.filter(func(n: String) -> bool: return n != wish.deck)
	out.shuffle()
	return out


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
	var mine := _deck(own_deck(), "Your deck", problems)
	var sitting := _sitting_alone()
	var me := {"name": wish.name.strip_edges() if wish.name.strip_edges() else look.about(wish.who).name, "deck": mine}
	if wish.watch:
		me.bot = bot_now()
	var seats: Array = [me]
	var pile := _mixed()
	for i: int in wish.opponents:
		var named := not_taken(look.about(sitting[i + 1]).name, seats.map(func(one: Dictionary) -> String: return one.name))
		seats.append({"name": named, "deck": _deck(deck_of(i, pile), "%s's deck" % named, problems), "bot": bot_now()})
	if problems:
		show_problem("\n".join(problems))
		return
	if not await _pictures_first(seats.map(func(one: Dictionary) -> Dictionary: return one.deck)):
		return
	var setup := {"format": wish.format, "seed": randi(), "seats": seats}
	if wish.begins != BY_CHANCE:
		setup.first_player = wish.begins
	begun.emit({"setup": setup, "pack": pack, "sitting": sitting})


## Waits until there are pictures of all cards in these decks, so that none has to come while playing. It goes on without
## them if the player says so or if none come. Returns false if the player chose something else meanwhile.
func _pictures_first(decks: Array) -> bool:
	var pictures := _faces.pictures if _faces else null
	if not pictures:
		return true
	pictures.expect(_book.all_in(decks))
	var chosen := _choices
	var all := pictures.left()
	var left := all
	var since := Time.get_ticks_msec()
	_waits = all > 0
	_waiting += 1
	var me := _waiting
	_start.disabled = false
	while _waits and me == _waiting and pictures.left() and not pictures.troubled and Time.get_ticks_msec() - since < PATIENCE and _choices == chosen:
		if pictures.left() != left:
			left = pictures.left()
			since = Time.get_ticks_msec()
		_start.text = "Getting card pictures, %d of %d. Play now" % [all - left, all]
		await get_tree().process_frame
		# In the meantime, a game over the network can have begun.
		if not is_inside_tree():
			return false
	if me != _waiting:
		return false
	_waits = false
	_start.text = PLAY
	_start.disabled = _choices == chosen
	return _choices == chosen


## Gets the pictures of the player's own deck without waiting for them.
func expect_own_deck() -> void:
	if _faces and _faces.pictures:
		_faces.pictures.expect(_book.all_in([_read(own_deck())]))


## A game with hints against one player, whatever else is chosen here.
func _begin_first() -> void:
	(%First as Button).disabled = true
	_choices += 1
	var pack := CardPack3D.RealPack.new()
	_use(pack)
	var other := 1 if wish.who == 0 and look.characters().size() > 1 else 0
	if other == wish.who:
		other = Look.AGAIN
	var sitting: Array[int] = [wish.who, other]
	var mine: String = wish.name.strip_edges() if wish.name.strip_edges() else look.about(wish.who).name
	var seats: Array = [{"name": mine, "deck": engine.parse_deck(Decks.FIRST[0])},
		{"name": not_taken(look.about(other).name, [mine]), "deck": engine.parse_deck(Decks.FIRST[1]), "bot": _bots[0]}]
	if not await _pictures_first(seats.map(func(one: Dictionary) -> Dictionary: return one.deck)):
		(%First as Button).disabled = false
		return
	var setup := {"format": "sixty_card", "seed": randi(), "seats": seats}
	setup.seed = good_start(engine, setup)
	begun.emit({"setup": setup, "pack": pack, "sitting": sitting, "guide": true})


## The first number from the one in `setup` on with which the player in seat 0 begins, with three lands and a creature
## that they can cast in their second turn.
static func good_start(with: RefCounted, setup: Dictionary) -> int:
	for number: int in range(setup.seed, setup.seed + 100):
		if not with.start(setup.merged({"seed": number}, true)):
			break
		var view: Dictionary = with.handle(0, {"type": "look", "seen": 0}).get("view", {})
		if view.get("active") == 0 and view.hand.filter(func(c: Dictionary) -> bool: return "land" in c.now.types).size() == 3 \
				and view.hand.any(func(c: Dictionary) -> bool: return "creature" in c.now.types and c.now.mana_value <= 2):
			return number
	return setup.seed


## This name, or the same with a number if somebody has it already.
static func not_taken(named: String, taken: Array) -> String:
	for number: String in ["", " II", " III", " IV", " V"]:
		if named + number not in taken:
			return named + number
	return named + " VI"


## Who is at the table while the player chooses, as positions in the look's characters: the player first.
func sitting_now() -> Array[int]:
	match mode_now():
		Mode.ROOM:
			return _room.sitting()
		Mode.FRIENDS:
			return [wish.who]
	return _sitting_alone()


## Who plays against bots. If there are not enough of them, some are there
## again in other colours, beginning with the player's own, whom one does not see during a game. See Look.AGAIN.
func _sitting_alone() -> Array[int]:
	var count := look.characters().size()
	var all: Array = range(count).filter(func(i: int) -> bool: return i != wish.who) + [wish.who]
	var out: Array[int] = [wish.who]
	for i: int in wish.opponents:
		out.append(all[i % count] + Look.AGAIN * maxi(i - count + 2, 0))
	return out


func _list_of(chosen: String, own: String) -> String:
	return own if chosen == OWN else _lists[chosen]


## What a list says, also one from another program, with the names that the engine knows.
func _read(list: String) -> Dictionary:
	var deck: Dictionary = engine.import_deck(list).deck
	for part: String in ["commanders", "sideboard"]:
		deck.get_or_add(part, [])
	return deck


## The same, and everything that is wrong with it in this format.
func _deck(list: String, owner: String, problems: PackedStringArray) -> Dictionary:
	var deck := _read(list)
	for p: Dictionary in engine.check_deck(wish.format, deck):
		problems.append("%s: %s" % [owner, p.message])
	return deck


# ---- The commander of a list ----

## The deck with each of its cards that can lead it: {deck, list} by their names. What the list itself says comes first,
## and otherwise the one that the other cards fit best.
func _leaders(deck: Dictionary) -> Dictionary:
	var out := {}
	for led: Dictionary in engine.with_leaders(wish.format, deck):
		out.get_or_add(" and ".join(led.deck.commanders), led)
	return out


## The list as a text that says who leads the deck, if the format wants to know.
func _with_leader(list: String, leader: String) -> String:
	var ways := _leaders(_read(list)) if _format().commander else {}
	return (engine.import_deck(list) if ways.is_empty() else ways.get(leader, ways.values()[0])).list.strip_edges()
