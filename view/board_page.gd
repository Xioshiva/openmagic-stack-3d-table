class_name BoardPage
extends Control
## The cards of one player over the whole screen, flat, upright and as large as there is room for, so that nobody has to
## lean over the table to read them. Cards that can be used or chosen now can be clicked here as well.

signal close_wanted
signal card_picked(id: int)

## How high a card is. Smaller ones cannot be read, so the page scrolls instead.
const HIGHEST := 380.0
const LOWEST := 200.0
const GAP := Vector2(10, 8)
## Over each line of cards, for the names of the parts that begin in it.
const TITLE := 26.0
## Between two parts in the same line.
const APART := 30.0
const PILES := {"command": "Command zone", "graveyard": "Graveyard", "exile": "Exile"}

var game: TableGame
var faces: CardFaces
var colors: Array[Color] = []
var portraits: Array[Texture2D] = []
## Whose cards these are, and which of their piles, or "" for everything that lies on the table.
var seat := 0
var pile := ""

## The cards that the current question is about: {id: true}
var _usable := {}
## What is shown now: [[title, [[card, count, notes, pile]]]]
var _parts: Array = []
## The pictures of cards, by what they show: {key: [[TextureRect, card]]}
var _pictures := {}
var _card := {}
var _tabs: Array[Button] = []

@onready var _scroll: ScrollContainer = %Scroll
@onready var _room: Control = %Room


func _ready() -> void:
	add_to_group(GameMenu.GROUP)
	(%Back as Button).pressed.connect(back)
	Style.sign(%Back, "back")
	_scroll.resized.connect(_lay_out)


func open(of: TableGame, whose: int, with_faces: CardFaces, of_seats: Array[Color], of_portraits: Array[Texture2D], usable: Dictionary) -> void:
	game = of
	faces = with_faces
	colors = of_seats
	portraits = of_portraits
	for i in game.state.names.size():
		var who := posmod(game.seat + i, game.state.names.size())
		var tab := Style.button("", show_player.bind(who))
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size.y = 46
		if who < portraits.size() and portraits[who]:
			tab.icon = portraits[who]
			tab.add_theme_constant_override("icon_max_width", 34)
			tab.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tab.set_meta("seat", who)
		%Players.add_child(tab)
		_tabs.append(tab)
	if faces:
		faces.changed.connect(_refresh_pictures)
	_usable = usable
	show_player(whose)
	Style.let_focus(self)


func show_player(whose: int) -> void:
	seat = whose
	pile = ""
	_scroll.scroll_vertical = 0
	follow(_usable)


func show_pile(which: String) -> void:
	pile = which
	_scroll.scroll_vertical = 0
	follow(_usable)


## From a pile to everything else, and from there to the table.
func back() -> void:
	if pile:
		show_pile("")
	else:
		close_wanted.emit()


## Shows how things are now.
func follow(usable: Dictionary) -> void:
	_usable = usable
	var view: Dictionary = game.state.view
	for tab in _tabs:
		var who: int = tab.get_meta("seat")
		var of: Dictionary = view.players[who]
		tab.text = "%s   %s" % [game.state.names[who], "out" if of.lost else str(int(of.life))]
		Style.mark(tab, colors[who] if who < colors.size() else Style.GOLD, who == seat)
	var p: Dictionary = view.players[seat]
	(%Told as Label).text = told(game, seat)
	(%Asks as Label).text = Wording.question(game) if game.my_turn_to_choose() else ""
	%Asks.visible = (%Asks as Label).text != ""
	_parts = parts_of(game, seat) if not pile else [["%s of %s" % [PILES[pile], game.state.names[seat]], pile_of(view, p, pile).map(func(c: Dictionary) -> Array: return [c, 1, [], ""])]]
	if pile and _parts[0][1].is_empty():
		show_pile("")
		return
	_show_parts()


## What is known of a player besides their cards on the table.
static func told(of: TableGame, whose: int) -> String:
	var p: Dictionary = of.state.view.players[whose]
	var out := PackedStringArray(["%s in hand" % Wording.counted(p.hand_size), "%s in the library" % Wording.counted(p.library_size)])
	if p.get("poison"):
		out.append("%d poison" % p.poison)
	for kind: String in p.get("counters", {}):
		if kind != "poison":
			out.append("%d %s" % [p.counters[kind], kind])
	return "   ·   ".join(out)


static func pile_of(view: Dictionary, p: Dictionary, which: String) -> Array:
	match which:
		"exile":
			return view.exile.filter(func(c: Dictionary) -> bool: return c.owner == p.id)
		"command":
			return p.command + ([p.companion] if p.get("companion") != null else [])
	return p[which]


## Everything that lies before a player: [[title, [[card, how many of it, notes, pile]]]]. Equal cards are together, and what
## is attached to a card comes right after it. For a pile, which is named then, there is only its newest card.
static func parts_of(of: TableGame, whose: int) -> Array:
	var view: Dictionary = of.state.view
	var there := {}
	for c: Dictionary in view.battlefield:
		there[c.id] = c
	var attached := {}
	var fights := {}
	for c: Dictionary in view.battlefield:
		if c.attached_to != null and there.has(c.attached_to):
			attached.get_or_add(c.attached_to, []).append(c)
	for a: Dictionary in view.combat:
		fights[a.attacker] = "Attacks %s" % Wording.target(of, a.defender)
		for b: int in a.blockers:
			fights[b] = "Blocks %s" % there.get(a.attacker, {"now": {"name": "?"}}).now.name
	var creatures: Array = []
	var others: Array = []
	var lands: Array = []
	for c: Dictionary in view.battlefield:
		if TableLayout.side_of(c) != whose or (c.attached_to != null and there.has(c.attached_to)):
			continue
		var types: Array = c.now.types
		var row: Array = creatures if "creature" in types else lands if "land" in types else others
		var alone: bool = attached.has(c.id) or fights.has(c.id)
		var same := row.filter(func(one: Array) -> bool: return not alone and not one[4] and TableLayout._alike(one[0], c))
		if same:
			same[0][1] += 1
		else:
			row.append([c, 1, [fights[c.id]] if fights.has(c.id) else [], "", alone])
	var out := []
	for part: Array in [["Creatures", creatures], ["Other cards", others], ["Lands", lands]]:
		part[1].sort_custom(func(a: Array, b: Array) -> bool: return String(a[0].now.name) < String(b[0].now.name) if a[0].now.name != b[0].now.name else a[0].id < b[0].id)
		var row := []
		for one: Array in part[1]:
			row.append(one.slice(0, 4))
			for c: Dictionary in attached.get(one[0].id, []):
				row.append([c, 1, ["On %s" % one[0].now.name], ""])
		if row:
			out.append([part[0], row])
	for which: String in PILES:
		var cards := pile_of(view, view.players[whose], which)
		if which == "command" and cards:
			out.append([PILES[which], cards.map(func(c: Dictionary) -> Array: return [c, 1, [], ""])])
		elif cards:
			out.append([PILES[which], [[cards[-1], cards.size(), [], which]]])
	return out


## Where the cards go: one part after the other, in lines from the left to the right. `counts` are the cards of each part.
## They are as large as `room` allows. Returns {size: of one card, places: for each part those of its cards, high: of all lines}.
static func lay_out(counts: Array, room: Vector2) -> Dictionary:
	var high := HIGHEST
	while true:
		var size := Vector2(roundf(high * CardList.CARD.x / CardList.CARD.y), high)
		var at := Vector2(0, TITLE)
		var places := []
		for count: int in counts:
			var part := []
			if at.x > 0:
				at.x += APART - GAP.x
			for i in count:
				if at.x > 0 and at.x + size.x > room.x:
					at = Vector2(0, at.y + size.y + GAP.y + TITLE)
				part.append(at)
				at.x += size.x + GAP.x
			places.append(part)
		if at.y + size.y <= room.y or high <= LOWEST:
			return {"size": size, "places": places, "high": at.y + size.y}
		high = maxf(high - 6, LOWEST)
	return {}


func _show_parts() -> void:
	for old in _room.get_children():
		_room.remove_child(old)
		old.queue_free()
	_pictures = {}
	for part: Array in _parts:
		var title := Style.label(part[0], 17, Style.GOLD)
		title.set_meta("title", true)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_room.add_child(title)
		for one: Array in part[1]:
			_room.add_child(_button(one))
	if _parts.is_empty():
		_room.add_child(Style.label("%s has no cards on the table." % game.state.names[seat], 20))
	_lay_out()
	var still := _parts.any(func(part: Array) -> bool: return part[1].any(func(one: Array) -> bool: return _card and one[0].id == _card.id))
	if not still:
		_point_at({})


func _lay_out() -> void:
	if _parts.is_empty() or _scroll.size.x < CardList.CARD.x:
		return
	# Without the bar at the side, and with the frame around the cards.
	var plan := lay_out(_parts.map(func(part: Array) -> int: return part[1].size()), _scroll.size - Vector2(14, 6))
	_room.custom_minimum_size.y = plan.high + 4
	var at := 0
	for i in _parts.size():
		var title: Label = _room.get_child(at)
		title.position = plan.places[i][0] - Vector2(-4, TITLE)
		at += 1
		for place: Vector2 in plan.places[i]:
			var b: Button = _room.get_child(at)
			b.position = place
			b.size = plan.size
			at += 1


func _button(one: Array) -> Button:
	var card: Dictionary = one[0]
	var which: String = one[3]
	var can: bool = _usable.has(card.id) and not which
	var out := CardList.button(can)
	var face: TextureRect = out.get_child(0)
	if faces:
		_pictures.get_or_add(CardFaces.key_of(card), []).append([face, card])
		face.texture = faces.large_picture(card)
	var notes := PackedStringArray()
	if which:
		notes.append("All %d" % one[1] if one[1] > 1 else "Look at it")
	elif one[1] > 1:
		notes.append("×%d" % one[1])
	if card.get("tapped") and not pile:
		notes.append("Tapped")
		face.modulate = Color(0.75, 0.75, 0.82)
	notes.append_array(one[2])
	if not which and not pile:
		notes.append_array(Wording.notes(card))
		if Wording.has_summoning_sickness(card):
			notes.append("Summoning sickness")
	_write_on(out, notes, Wording.strength(card) if not which and not pile else "")
	out.pressed.connect(func() -> void:
		if which:
			show_pile(which)
		elif can:
			card_picked.emit(card.id))
	out.mouse_entered.connect(_point_at.bind(card))
	return out


## Plates over the picture: what is special about the card in its middle, and how strong it is in its corner.
func _write_on(b: Button, notes: PackedStringArray, strength: String) -> void:
	var middle := VBoxContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_theme_constant_override("separation", 3)
	b.add_child(middle)
	for note in notes:
		middle.add_child(_plate(note, 16))
	# They grow from a point to the size of their words, which is another one before they are in the window.
	middle.set_anchors_preset(Control.PRESET_CENTER)
	middle.grow_horizontal = Control.GROW_DIRECTION_BOTH
	middle.grow_vertical = Control.GROW_DIRECTION_BOTH
	if strength:
		var corner := _plate(strength, 24)
		b.add_child(corner)
		corner.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			corner.set_offset(side, -6)
		corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		corner.grow_vertical = Control.GROW_DIRECTION_BEGIN


static func _plate(words: String, high: int) -> PanelContainer:
	var out := PanelContainer.new()
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var back := StyleBoxFlat.new()
	back.bg_color = Color(Style.NIGHT, 0.9)
	back.set_corner_radius_all(6)
	back.content_margin_left = 8
	back.content_margin_right = 8
	back.content_margin_top = 1
	back.content_margin_bottom = 1
	out.add_theme_stylebox_override("panel", back)
	var text := Style.label(words, high)
	text.add_theme_font_override("font", Style.numbers())
	out.add_child(text)
	return out


func _refresh_pictures(key: String) -> void:
	for one: Array in _pictures.get(key, []):
		(one[0] as TextureRect).texture = faces.large_picture(one[1])
	if _card and key == CardFaces.key_of(_card):
		_point_at(_card)


## The card that is read at the side. The last one stays there.
func _point_at(card: Dictionary) -> void:
	_card = card
	%Hint.visible = card.is_empty()
	%Picture.visible = not card.is_empty()
	(%Words as Label).text = ""
	(%Explained as Label).text = ""
	if card.is_empty():
		return
	if faces:
		(%Picture as TextureRect).texture = faces.large_picture(card)
	(%Words as Label).text = Wording.all_about(game, card, game.seat)
	if game.settings.get("explain", true):
		(%Explained as Label).text = "\n".join(Keywords.lines(card))


func _go_to(by: int) -> void:
	var at := _tabs.find_custom(func(tab: Button) -> bool: return tab.get_meta("seat") == seat)
	show_player(_tabs[posmod(at + by, _tabs.size())].get_meta("seat"))


## No key means the table while this is before it. Those that go to the seats of the others show their cards here.
func _shortcut_input(event: InputEvent) -> void:
	if event.is_action("full_screen"):
		return
	if event.is_action_pressed("table_back"):
		back()
	elif event.is_action_pressed("cards_large"):
		close_wanted.emit()
	elif event.is_action_pressed("table_next", false, true):
		_go_to(1)
	elif event.is_action_pressed("table_previous", false, true):
		_go_to(-1)
	elif event.is_action_pressed("view_home"):
		show_player(game.seat)
	else:
		for i in range(1, _tabs.size()):
			if event.is_action_pressed("view_seat_%d" % i):
				show_player(_tabs[i].get_meta("seat"))
	get_viewport().set_input_as_handled()
