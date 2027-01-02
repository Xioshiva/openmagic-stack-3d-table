class_name BoardPage
extends Control
## A closer look at one player: their cards over the whole screen, flat, upright and as large as there is room for, so that
## nobody has to lean over the table to read them. Cards that can be used or chosen now can be clicked here as well. Those of
## others stand before them, such as who attacks while we block, and the question with its buttons is below.
## A fight needs the creatures of both sides, so it has a page of its own, with the player's below those of the others.

signal close_wanted
signal card_picked(id: int)
## Creatures that are picked fight this one.
signal foe_picked(id: int)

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
## Instead of somebody's seat: the creatures of everybody in the fight.
const FIGHT := -1

## Whose cards these are, or FIGHT, and which of their piles, or "" for everything that lies on the table.
var seat := 0
var pile := ""

## The cards that the current question is about: {id: true}
var _usable := {}
## Whom the creatures that are picked can fight, in the same way.
var _foes := {}
## The buttons of the question, and the one among them that the space bar presses, or null.
var _main: Button
## What is shown now: [[title, [[card, count, notes, pile]]]], and the parts that begin in a line of their own.
var _parts: Array = []
var _below: Array = []
## The pictures of cards, by what they show: {key: [[TextureRect, card]]}
var _pictures := {}
var _card := {}
var _tabs: Array[Button] = []
var _fight := Style.button("Both sides", func() -> void: show_player(FIGHT))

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
	_fight.focus_mode = Control.FOCUS_NONE
	_fight.custom_minimum_size.y = 46
	_fight.tooltip_text = "The creatures of everybody in the fight"
	_fight.set_meta("seat", FIGHT)
	%Players.add_child(_fight)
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


## The same buttons as beside the table: [the button there, whether the space bar presses it].
func offer(ways: Array) -> void:
	_main = null
	for old in %Ways.get_children():
		%Ways.remove_child(old)
		old.queue_free()
	for one: Array in ways:
		var there: Button = one[0]
		var b: Button = there.duplicate(0)
		b.pressed.connect(func() -> void:
			if is_instance_valid(there):
				there.pressed.emit())
		%Ways.add_child(b)
		if one[1]:
			_main = b


## Shows how things are now.
func follow(usable: Dictionary) -> void:
	_usable = usable
	_foes = {}
	for target: Dictionary in game.fight.targets():
		if target.has("object"):
			_foes[target.object] = true
	var view: Dictionary = game.state.view
	var sides := sides_of(game)
	_fight.visible = not sides.is_empty()
	if seat == FIGHT and not sides:
		seat = game.seat
	Style.mark(_fight, Style.GOLD, seat == FIGHT)
	for tab in _tabs:
		var who: int = tab.get_meta("seat")
		var of: Dictionary = view.players[who]
		tab.text = "%s   %s" % [game.state.names[who], "out" if of.lost else str(int(of.life))]
		Style.mark(tab, colors[who] if who < colors.size() else Style.GOLD, who == seat)
	(%Told as Label).text = told(game, seat) if seat != FIGHT else without_cards(game, sides)
	(%Asks as Label).text = Wording.question(game) if game.my_turn_to_choose() else ""
	%Asks.visible = (%Asks as Label).text != ""
	_below = []
	if seat == FIGHT:
		_parts = fight_of(game, sides)
		_parts.append_array(also_asked(game, FIGHT, usable, _parts))
		_below = range(_parts.size())
	elif pile:
		_parts = [["%s of %s" % [PILES[pile], game.state.names[seat]], pile_of(view, view.players[seat], pile).map(func(c: Dictionary) -> Array: return [c, 1, [], ""])]]
	else:
		_parts = also_asked(game, seat, usable) + parts_of(game, seat)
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


## Which of these seats `fight_of` has nothing of, because they are in the fight without any creature.
static func without_cards(of: TableGame, sides: Array[int]) -> String:
	var bare := sides.filter(func(who: int) -> bool: return fight_of(of, [who]).is_empty())
	# If there is nobody else, the page says so itself.
	if bare.size() == sides.size():
		return ""
	return "   ·   ".join(bare.map(func(who: int) -> String: return "%s has no creatures" % of.state.names[who]))


## The cards on the table that the question is also about, but that lie before somebody else, in the same words as `parts_of`:
## who attacks while this player blocks, and whatever else can be chosen. On the page of a fight, `there` are its parts.
static func also_asked(of: TableGame, whose: int, usable: Dictionary, there := []) -> Array:
	if not of.my_turn_to_choose() or TableGame.kind_of(of.state.decision) == "priority":
		return []
	var foes := of.fight.everybody().filter(func(target: Dictionary) -> bool: return target.has("object")).map(func(target: Dictionary) -> int: return target.object)
	var titles: Array = ["Can attack", "Can be attacked"] if of.fight.attacks() else ["Can block", "Attackers"] if of.fight.is_on() else ["Others that can be chosen", ""]
	var out: Array = [[titles[0], []], [titles[1], []]]
	var notes := _in_fight(of)
	var seen := {}
	for part: Array in there:
		for one: Array in part[1]:
			seen[one[0].id] = true
	for c: Dictionary in of.state.view.battlefield:
		if TableLayout.side_of(c) != whose and not seen.has(c.id) and (c.id in foes or usable.has(c.id)):
			out[int(c.id in foes)][1].append([c, 1, notes.get(c.id, []), ""])
	return out.filter(func(part: Array) -> bool: return not part[1].is_empty())


## What each card does in a fight, also as it is only planned: {id: [words]}.
static func _in_fight(of: TableGame) -> Dictionary:
	var out := {}
	var names := {}
	for c: Dictionary in of.state.view.battlefield:
		names[c.id] = c.now.name
	for a: Dictionary in of.fight.combat(of.state.view.combat):
		out.get_or_add(a.attacker, []).append("Attacks %s" % Wording.target(of, a.defender))
		if a.defender.has("object"):
			out[a.defender.object] = ["Attacked"]
		for b: int in a.blockers:
			out.get_or_add(b, []).append("Blocks %s" % names.get(a.attacker, "?"))
	for id in of.fight.picked:
		out.get_or_add(id, []).append("Picked")
	return out


## Whether anybody attacks or is about to.
static func in_fight(of: TableGame) -> bool:
	return of.fight.is_on() or not of.state.view.combat.is_empty()


## Whose cards the key for this page shows while the mouse is at the place of `seat_there`, or at nobody's with -1. Of a fight, one
## side alone says too little.
static func whom(of: TableGame, seat_there: int) -> int:
	return FIGHT if in_fight(of) and seat_there in sides_of(of) else seat_there


## The seats of everybody in the fight, or of all whom the player can attack now, the player's own one at the end. In a
## fight of the player's own, others who fight each other are left out. Without a fight, these are the only two players, or
## nobody.
static func sides_of(of: TableGame) -> Array[int]:
	var view: Dictionary = of.state.view
	var fights := []
	for a: Dictionary in of.fight.combat(view.combat):
		fights.append([_side(of, {"object": a.attacker}), _side(of, a.defender)])
	if not fights and of.fight.attacks():
		for target: Dictionary in of.fight.everybody():
			fights.append([of.seat, _side(of, target)])
	if fights.any(func(one: Array) -> bool: return of.seat in one):
		fights = fights.filter(func(one: Array) -> bool: return of.seat in one)
	var out: Array[int] = []
	for one: Array in fights:
		for who: int in one:
			if who >= 0 and who not in out:
				out.append(who)
	if not out:
		var left: Array = range(view.players.size()).filter(func(i: int) -> bool: return not view.players[i].lost)
		if left.size() == 2:
			out.assign(left)
	if out.has(of.seat):
		out.erase(of.seat)
		out.append(of.seat)
	return out


## Whose side this one is on that somebody attacks or attacks with.
static func _side(of: TableGame, one: Dictionary) -> int:
	if one.has("player"):
		return one.player
	var card := of.permanent(one.get("object", -1))
	return TableLayout.side_of(card) if card else -1


## Who fights, for each of these seats: its creatures and whatever else is attacked, those in the fight first.
static func fight_of(of: TableGame, sides: Array[int]) -> Array:
	var out := []
	for who in sides:
		var row := []
		for part: Array in parts_of(of, who):
			if part[0] in ["Creatures", "Other cards"]:
				# What is attached stays with its card.
				var with := []
				for one: Array in part[1]:
					if one[2] and one[2][0].begins_with("On "):
						with[-1].append(one)
					else:
						with.append([one])
				row.append_array(with.filter(func(few: Array) -> bool: return part[0] == "Creatures" or few[0][2]))
		var fighting := row.filter(func(few: Array) -> bool: return not few[0][2].is_empty())
		var cards := []
		for few: Array in fighting + row.filter(func(few: Array) -> bool: return few[0][2].is_empty()):
			cards.append_array(few)
		if cards:
			out.append([of.state.names[who], cards])
	return out


## Everything that lies before a player: [[title, [[card, how many of it, notes, pile]]]]. Equal cards are together, and what
## is attached to a card comes right after it. For a pile, which is named then, there is only its newest card.
static func parts_of(of: TableGame, whose: int) -> Array:
	var view: Dictionary = of.state.view
	var there := {}
	for c: Dictionary in view.battlefield:
		there[c.id] = c
	var attached := {}
	var fights := _in_fight(of)
	for c: Dictionary in view.battlefield:
		if c.attached_to != null and there.has(c.attached_to):
			attached.get_or_add(c.attached_to, []).append(c)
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
			row.append([c, 1, fights.get(c.id, []), "", alone])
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
## They are as large as `room` allows. The parts in `below` begin in a line of their own.
## Returns {size: of one card, places: for each part those of its cards, high: of all lines}.
static func lay_out(counts: Array, room: Vector2, below := []) -> Dictionary:
	var high := HIGHEST
	while true:
		var size := Vector2(roundf(high * CardList.CARD.x / CardList.CARD.y), high)
		var at := Vector2(0, TITLE)
		var places := []
		for number in counts.size():
			var part := []
			if at.x > 0:
				at = Vector2(0, at.y + size.y + GAP.y + TITLE) if number in below else at + Vector2(APART - GAP.x, 0)
			for i: int in counts[number]:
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
		_room.add_child(Style.label("%s has no cards on the table." % game.state.names[seat] if seat != FIGHT else "There are no creatures on either side.", 20))
	_lay_out()
	var still := _parts.any(func(part: Array) -> bool: return part[1].any(func(one: Array) -> bool: return _card and one[0].id == _card.id))
	if not still:
		_point_at({})


func _lay_out() -> void:
	if _parts.is_empty() or _scroll.size.x < CardList.CARD.x:
		return
	# Without the bar at the side, and with the frame around the cards.
	var plan := lay_out(_parts.map(func(part: Array) -> int: return part[1].size()), _scroll.size - Vector2(14, 6), _below)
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
			# Long words get smaller instead of lying on the next card.
			var words: Control = b.get_meta("words")
			var wide := words.get_combined_minimum_size()
			words.pivot_offset = wide / 2
			words.scale = Vector2.ONE * minf(1, (plan.size.x - 10) / maxf(wide.x, 1))
			at += 1


func _button(one: Array) -> Button:
	var card: Dictionary = one[0]
	var which: String = one[3]
	var foe: bool = _foes.has(card.id) and not which
	var can: bool = foe or _usable.has(card.id) and not which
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
		# Whoever fights says so.
		if not one[2]:
			notes.append("Tapped")
		face.modulate = Color(0.75, 0.75, 0.82)
	notes.append_array(one[2])
	if not which and not pile:
		notes.append_array(Wording.notes(card))
		notes.append_array(Gained.few(Gained.words(card, _printed(card))))
		# That does not keep anybody from blocking.
		if Wording.has_summoning_sickness(card) and TableGame.kind_of(game.state.decision) != "declare_blockers":
			notes.append("Summoning sickness")
	_write_on(out, notes, Wording.strength(card) if not which and not pile else "")
	out.pressed.connect(func() -> void:
		if which:
			show_pile(which)
		elif foe:
			foe_picked.emit(card.id)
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
	b.set_meta("words", middle)
	for note in notes:
		middle.add_child(Style.plate(note, 16))
	# They grow from a point to the size of their words, which is another one before they are in the window.
	middle.set_anchors_preset(Control.PRESET_CENTER)
	middle.grow_horizontal = Control.GROW_DIRECTION_BOTH
	middle.grow_vertical = Control.GROW_DIRECTION_BOTH
	if strength:
		var corner := Style.plate(strength, 24)
		b.add_child(corner)
		corner.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			corner.set_offset(side, -6)
		corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		corner.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _refresh_pictures(key: String) -> void:
	for one: Array in _pictures.get(key, []):
		(one[0] as TextureRect).texture = faces.large_picture(one[1])
	if _card and key == CardFaces.key_of(_card):
		_point_at(_card)


func _printed(card: Dictionary) -> Dictionary:
	return faces.printed(card) if faces else {}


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
	(%Words as Label).text = Wording.all_about(game, card, game.seat, _printed(card))
	if game.settings.get("explain", true):
		(%Explained as Label).text = "\n".join(Keywords.lines(card))


func _go_to(by: int) -> void:
	var all: Array[Button] = _tabs.duplicate()
	if _fight.visible:
		all.push_front(_fight)
	var at := all.find_custom(func(tab: Button) -> bool: return tab.get_meta("seat") == seat)
	show_player(all[posmod(at + by, all.size())].get_meta("seat"))


## No key means the table while this is before it, but the space bar answers the question here as well.
func _shortcut_input(event: InputEvent) -> void:
	if event.is_action("full_screen"):
		return
	if event.is_action_pressed("table_back"):
		back()
	elif event.is_action_pressed("cards_large") or event.is_action_pressed("view_essential"):
		close_wanted.emit()
	elif event.is_action_pressed("table_main") and _main and not _main.disabled:
		_main.pressed.emit()
	elif event.is_action_pressed("table_next", false, true):
		_go_to(1)
	elif event.is_action_pressed("table_previous", false, true):
		_go_to(-1)
	elif event.is_action_pressed("view_home"):
		show_player(game.seat)
	else:
		for i in range(1, _tabs.size()):
			if event.is_action_pressed("cards_of_%d" % i):
				show_player(_tabs[i].get_meta("seat"))
	get_viewport().set_input_as_handled()
