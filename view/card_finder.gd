class_name CardFinder
extends Control
## Finds cards by their words, colours and types, and puts them into a list of one's own. It covers the start screen.
## The engine does the searching, see its `docs/FORMATS.md`.

signal close_wanted
## What the list says after a card was added or taken out.
signal list_changed(list: String)

## The cards are at least as wide as this, and as many as there is room for.
const NARROWEST := 168.0
const GAP := 8.0
const COLORS := {"W": "White", "U": "Blue", "B": "Black", "R": "Red", "G": "Green", "": "Colourless"}
const MATCHES := {"any": "Any of these colours", "all": "All of these colours", "only": "No other colours", "exactly": "Exactly these colours"}
const TYPES := ["Any type", "Creature", "Instant", "Sorcery", "Artifact", "Enchantment", "Planeswalker", "Land", "Legendary"]
## The last one is for all that cost this much or more.
const MOST_MANA := 7
## For how long in each picture the engine may read cards before the first search, in milliseconds.
const READS := 5
## So long after the last letter it searches, in seconds.
const WAITS := 0.15

var engine: RefCounted
var faces: CardFaces
var book: CardBook
## The format that the deck is for, as the engine describes it.
var format := {}
var deck := {}
## What the list says the deck is called, or "".
var named := ""

var _found := {"total": 0, "cards": []}
## How many cards of the result come before the page that is shown.
var _skip := 0
var _per_page := 1
var _across := 1
var _colors := {}
var _ready_to_search := false
var _wait := -1.0
var _card := {}

@onready var _room: Control = %Room
@onready var _words: LineEdit = %Words


func _ready() -> void:
	(%Back as Button).pressed.connect(close_wanted.emit)
	Style.sign(%Back, "back")
	_words.text_changed.connect(func(_text: String) -> void: _wait = WAITS)
	_words.text_submitted.connect(func(_text: String) -> void:
		_find()
		# One card left, or its whole name: that is the one.
		if _found.cards and (_found.total == 1 or String(_found.cards[0].name).nocasecmp_to(_words.text.strip_edges()) == 0):
			_use(_found.cards[0].name))
	for kind in TYPES:
		(%Type as OptionButton).add_item(kind)
	for way: String in MATCHES:
		(%Match as OptionButton).add_item(MATCHES[way])
	(%Mana as OptionButton).add_item("Any cost")
	for cost in MOST_MANA + 1:
		(%Mana as OptionButton).add_item("%d mana" % cost if cost < MOST_MANA else "%d mana or more" % cost)
	for list: OptionButton in [%Type, %Match, %Mana]:
		list.item_selected.connect(func(_i: int) -> void: _find())
	for color: String in COLORS:
		var b := Style.button(Signs.text("{%s}" % (color if color else "C")), _choose_color.bind(color))
		b.tooltip_text = COLORS[color]
		b.set_meta("color", color)
		%Colors.add_child(b)
	for box: CheckBox in [%Allowed, %Fits, %Leads]:
		box.toggled.connect(func(_on: bool) -> void: _find())
	(%Before as Button).pressed.connect(_turn.bind(-1))
	(%After as Button).pressed.connect(_turn.bind(1))
	_room.resized.connect(_measure)
	_room.gui_input.connect(_on_wheel)


## `list` is what the player has so far.
func open(with: RefCounted, with_faces: CardFaces, for_format: Dictionary, list: String, called := "") -> void:
	engine = with
	faces = with_faces
	named = called
	book = CardBook.new(engine)
	deck = engine.import_deck(list).deck
	for part: String in ["main", "commanders"]:
		deck.get_or_add(part, [])
	(%Fits as CheckBox).set_pressed_no_signal(true)
	take_format(for_format)
	_point_at({})
	_mark_colors()
	(%Told as Label).text = "Getting the cards ready …"
	Style.let_focus(self)
	_words.grab_focus()


## The host of a room can change the format while somebody else builds a deck.
func take_format(new: Dictionary) -> void:
	format = new
	%Allowed.visible = format.id != "open"
	(%Allowed as CheckBox).text = "Allowed in %s" % format.name
	(%Allowed as CheckBox).set_pressed_no_signal(format.id != "open")
	%Leads.visible = format.commander
	(%Leads as CheckBox).set_pressed_no_signal(false)
	_show_deck()
	_find()


func _process(delta: float) -> void:
	if not engine:
		return
	if not _ready_to_search:
		var since := Time.get_ticks_msec()
		while Time.get_ticks_msec() - since < READS:
			if engine.read_cards(50) == 0:
				_ready_to_search = true
				_measure()
				_find()
				return
	elif _wait >= 0:
		_wait -= delta
		if _wait < 0:
			_find()


# ---- Searching ----

## What the engine should look for.
func wanted() -> Dictionary:
	var out := {"words": _words.text.strip_edges(), "skip": _skip, "limit": _per_page}
	var kind := (%Type as OptionButton).selected
	if kind > 0:
		out.types = [TYPES[kind].to_lower()]
	if _colors:
		out.colors = _colors.keys().filter(func(one: String) -> bool: return one != "")
		out.color_match = MATCHES.keys()[(%Match as OptionButton).selected]
	var cost := (%Mana as OptionButton).selected - 1
	if cost >= 0:
		out.min_mana_value = cost
		if cost < MOST_MANA:
			out.max_mana_value = cost
	if (%Allowed as CheckBox).button_pressed:
		out.format = format.id
	if format.commander:
		if (%Leads as CheckBox).button_pressed:
			out.leader = true
		elif deck.commanders and (%Fits as CheckBox).button_pressed:
			out.identity = colors_of_leaders()
	return out


## The colours that a deck with these commanders may have. An Oathbreaker's spell has no say in it.
func colors_of_leaders() -> Array:
	var out := []
	for leader: String in deck.commanders:
		for card: Dictionary in engine.find_cards({"name": leader, "limit": 1}).get("cards", []):
			if card.name == leader and not ("Instant" in card.types or "Sorcery" in card.types):
				out.append_array(card.identity)
	return out


func _find(again := true) -> void:
	_wait = -1.0
	if not _ready_to_search:
		return
	if again:
		_skip = 0
	%Fits.visible = format.commander and not deck.commanders.is_empty() and not (%Leads as CheckBox).button_pressed
	%Match.visible = not _colors.is_empty() and not _colors.has("")
	_found = engine.find_cards(wanted())
	if not _found.has("cards"):
		_found = {"total": 0, "cards": []}
	_show_found()


## To the next page, or the one before.
func _turn(by: int) -> void:
	var to := _skip + by * _per_page
	if to >= 0 and to < _found.total:
		_skip = to
		_find(false)


func _choose_color(color: String) -> void:
	# A card has colours or none.
	var on := not _colors.has(color)
	if color == "" or _colors.has(""):
		_colors.clear()
	if on:
		_colors[color] = true
	else:
		_colors.erase(color)
	_mark_colors()
	_find()


func _mark_colors() -> void:
	for b: Button in %Colors.get_children():
		Style.mark(b, Style.GOLD, _colors.has(b.get_meta("color")))


func _on_wheel(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_turn(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		_room.accept_event()


# ---- The cards that were found ----

## How many cards have room, and how large they are then.
static func lay_out(room: Vector2) -> Dictionary:
	var across := maxi(1, int((room.x + GAP) / (NARROWEST + GAP)))
	var wide := (room.x + GAP) / across - GAP
	var size := Vector2(wide, roundf(wide * CardList.CARD.y / CardList.CARD.x))
	var down := maxi(1, int((room.y + GAP) / (size.y + GAP)))
	# A little smaller, if another line has room then.
	var high := (room.y + GAP) / (down + 1) - GAP
	if high > size.y * 0.8:
		down += 1
		size = Vector2(roundf(high * CardList.CARD.x / CardList.CARD.y), high)
		across = maxi(1, int((room.x + GAP) / (size.x + GAP)))
	return {"across": across, "down": down, "size": size}


func _measure() -> void:
	var plan := lay_out(_room.size)
	_across = plan.across
	if _per_page != plan.across * plan.down:
		_per_page = plan.across * plan.down
		_skip -= _skip % _per_page
		if _ready_to_search:
			_find(false)
			return
	_place()


func _place() -> void:
	var size: Vector2 = lay_out(_room.size).size
	for i in _room.get_child_count():
		var b: Control = _room.get_child(i)
		b.size = size
		b.position = Vector2(i % _across, i / _across) * (size + Vector2(GAP, GAP))


func _show_found() -> void:
	for old in _room.get_children():
		_room.remove_child(old)
		old.queue_free()
	for one: Dictionary in _found.cards:
		_room.add_child(_button(one.name))
	_place()
	_count_all()
	var last: int = _skip + _found.cards.size()
	(%Told as Label).text = "Nothing was found" if not _found.total else "%d to %d of %d" % [_skip + 1, last, _found.total] if _found.total > 1 else "One card"
	(%Before as Button).disabled = _skip == 0
	(%After as Button).disabled = last >= _found.total


func card_called(name: String) -> Dictionary:
	var number := book.find(name)
	return CardBook.as_card(book.definition(number), number) if number >= 0 else {}


func _button(name: String) -> Button:
	var out := CardList.button(false)
	out.focus_mode = Control.FOCUS_ALL
	out.set_meta("name", name)
	var card := card_called(name)
	if faces and card:
		Style.follow(out.get_child(0), card, faces)
	out.pressed.connect(_use.bind(name))
	out.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_take(name)
			out.accept_event())
	out.mouse_entered.connect(_point_at.bind(card))
	out.focus_entered.connect(_point_at.bind(card))
	return out


## Writes on the cards how many of them are in the deck.
func _count_all() -> void:
	for b: Control in _room.get_children():
		if b.has_meta("plate"):
			(b.get_meta("plate") as Node).free()
			b.remove_meta("plate")
		var count := DeckBuilder.count(deck, b.get_meta("name"))
		if count:
			var plate := Style.plate("×%d" % count, 22)
			b.add_child(plate)
			b.set_meta("plate", plate)
			plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
			plate.grow_vertical = Control.GROW_DIRECTION_BOTH
			plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER)


## The card that is read at the side. The last one stays there.
func _point_at(card: Dictionary) -> void:
	_card = card
	%Hint.visible = card.is_empty()
	%Picture.visible = not card.is_empty()
	(%Reads as Label).text = Wording.all_about(null, card, 0) if card else ""
	(%Explained as Label).text = "\n".join(Keywords.lines(card)) if card else ""
	if card and faces:
		(%Picture as TextureRect).texture = faces.large_picture(card)


# ---- The deck ----

## Adds a card, or makes it the commander if the player looks for one.
func _use(name: String) -> void:
	if %Leads.visible and (%Leads as CheckBox).button_pressed:
		DeckBuilder.lead(deck, name)
		# The next ones are for the deck.
		(%Leads as CheckBox).button_pressed = false
	else:
		DeckBuilder.add(deck, name)
	_changed()


func _take(name: String) -> void:
	var led: int = deck.commanders.size()
	DeckBuilder.take(deck, name)
	_changed()
	if deck.commanders.size() != led:
		_find()


func _changed() -> void:
	_show_deck()
	_count_all()
	list_changed.emit(("About\nName %s\n\n" % named if named else "") + engine.write_deck(deck).strip_edges())


func _show_deck() -> void:
	for old in %Lines.get_children():
		%Lines.remove_child(old)
		old.queue_free()
	for part: Array in DeckBuilder.PARTS:
		var lines: Array = deck.get(part[1], [])
		if lines.is_empty():
			continue
		%Lines.add_child(Style.label(part[0], 16, Style.GOLD))
		for line: Variant in lines:
			%Lines.add_child(_line(line[0], int(line[1]), part[1]) if line is Array else _line(line, 1, part[1]))
	var size := DeckBuilder.size(deck)
	(%Size as Label).text = "Your deck: %s" % Wording.counted(size) if size else "Your deck is empty"
	var wrong: Array = engine.check_deck(format.id, deck) if size else []
	(%Wrong as Label).text = "\n".join(PackedStringArray(wrong.slice(0, 3).map(func(one: Dictionary) -> String: return one.message) + (["and %d more" % (wrong.size() - 3)] if wrong.size() > 3 else [])))
	%Wrong.visible = (%Wrong as Label).text != ""


func _line(name: String, count: int, part: String) -> Control:
	var out := HBoxContainer.new()
	out.add_theme_constant_override("separation", 4)
	var words := Style.label("%d  %s" % [count, name], 15)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.clip_text = true
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	words.mouse_entered.connect(func() -> void: _point_at(card_called(name)))
	out.add_child(words)
	# The other parts are for those who know what they do. They stay as they are in the list.
	if part in ["main", "commanders"]:
		for way: Array in [["–", _take], ["+", _add]] if part == "main" else [["–", _take]]:
			var b := Style.button(way[0], (way[1] as Callable).bind(name))
			b.custom_minimum_size = Vector2(34, 0)
			b.add_theme_font_size_override("font_size", 14)
			out.add_child(b)
	return out


func _add(name: String) -> void:
	DeckBuilder.add(deck, name)
	_changed()


func _shortcut_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close_wanted.emit()
	elif event.is_action_pressed("ui_page_down", true):
		_turn(1)
	elif event.is_action_pressed("ui_page_up", true):
		_turn(-1)
	else:
		return
	get_viewport().set_input_as_handled()
