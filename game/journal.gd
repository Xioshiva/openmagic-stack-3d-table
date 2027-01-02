class_name Journal
extends RefCounted
## Everything that happened in a game, in words and with the time. The engine tells of each tap and each move by itself;
## what belongs together is one line here, such as all the lands that were tapped for a spell. Only what the player may
## see is in it. A view shows `lines` from where it left off: a new batch of events never changes the lines before it.

## What a line can be about.
const KINDS: Array[String] = ["cards", "fight", "life", "mana", "game", "turn"]

## Each is {at, turn, step, kind, text, cards, seats}:
## at: the second it happened, as Unix time, or 0 if nobody knows any more;
## turn, step: the turn of the table and the engine's step;
## text: "Player 1" stands for the first player, as in the engine's words, and "{G}" for mana;
## cards: {name: the number of the card, see CardBook};
## seats: whom it is about;
## resumes: only there where a saved game goes on.
var lines: Array[Dictionary] = []
## When the engine's events happened: [how many there were, second], at least one for each batch. A saved game keeps this,
## because the engine only repeats the events, all in one batch.
var times: Array = []
## Cards that were only seen, and that no event names: {id: [name, number of the card, seat]}. A hand that went back
## into the library is one. A saved game keeps this as well, or it could only count those cards later.
var seen := {}
## Tells the time, in seconds. Tests have their own.
var clock: Callable = Time.get_unix_time_from_system

## Events after which other life totals count, in a game within the game or in a new one.
const OTHER_GAME := ["subgame_began", "subgame_ended", "game_restarted"]
const PLACES := {"graveyard": "the graveyard", "hand": "the hand", "library": "the library", "command": "the command zone", "battlefield": "the battlefield"}

var _engine: RefCounted
var _book: CardBook
## {id: [name, number of the card, seat of whoever has it]}
var _known := {}
## {id: the zone that a spell was cast from}
var _cast_from := {}
## Objects of which something is told that says already where they go: {id: true}
var _said := {}
var _life := {}
var _step := ""
var _turn := 0
## Whether these events are from before the game was saved.
var _past := false
var _place := 0
## What more of the same can go into: {key, at, names, line}. Empty if the last line is finished.
var _open := {}


## `old_times` and `old_seen` are those of a saved game. The times are null for a new one.
func _init(engine: RefCounted, old_times: Variant = null, old_seen: Variant = null) -> void:
	_engine = engine
	_past = old_times != null
	if _past:
		times = old_times
	if old_seen is Dictionary:
		for id: Variant in old_seen:
			var one: Variant = old_seen[id]
			# Somebody may have written into the file.
			if not (id is int and one is Array and one.size() == 3 and one[0] is String and (one[1] == null or one[1] is int) and one[2] is int):
				continue
			seen[id] = one
			_known[id] = one.duplicate()


## Reads all these events, which come after the first `from`. `turn_of` is called with each of them and returns the turn of
## the table.
func read(events: Array, from: int, view: Dictionary, turn_of: Callable) -> void:
	_learn(events, view)
	if events and not _past:
		times.append([from + events.size(), int(clock.call())])
	# What comes back after a while is told in the same parts as it came at first, so that it says the same.
	var i := 0
	while i < events.size():
		while _place < times.size() and times[_place][0] <= from + i:
			_place += 1
		var is_known := _place < times.size()
		var end: int = mini(events.size(), times[_place][0] - from) if is_known else events.size()
		_read_part(events.slice(i, end), int(times[_place][1]) if is_known else 0, turn_of)
		i = end
	for c: Dictionary in view.get("battlefield", []):
		if _known.has(int(c.id)):
			_known[int(c.id)][2] = int(c.now.controller)
	if _past:
		_past = false
		if times.is_empty() or times[-1][0] < from + events.size():
			times.append([from + events.size(), 0])
		_add(int(clock.call()), "game", "The saved game goes on").resumes = true


## All of it as plain text. `plain` turns "Player 1" into a name.
func as_text(plain: Callable) -> String:
	var out := PackedStringArray()
	var day := ""
	for line in lines:
		var date := day_of(line.at)
		if date and date != day:
			day = date
			out.append(date)
		if line.kind == "turn":
			out.append("")
		out.append("%s  %s" % [time_of(line.at), plain.call(line.text)])
	return "\n".join(out) + "\n"


## "21:04:09", on the clock of this computer.
static func time_of(at: int) -> String:
	return Time.get_time_string_from_unix_time(_here(at)) if at else "--:--:--"


## "1 January 2027"
static func day_of(at: int) -> String:
	const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	var day := Time.get_date_dict_from_unix_time(_here(at))
	return "%d %s %d" % [day.day, MONTHS[day.month - 1], day.year] if at else ""


static func _here(at: int) -> int:
	return at + int(Time.get_time_zone_from_system().bias) * 60


## Tells what came at once.
func _read_part(events: Array, at: int, turn_of: Callable) -> void:
	_open = {}
	_said = {}
	for e: Dictionary in events:
		var about: Dictionary = e.event
		match about.type:
			"discarded", "milled", "cycled", "drew":
				if about.card != null:
					_said[int(about.card)] = true
			"sacrificed", "destroyed":
				_said[int(about.object)] = true
			"land_played":
				_said[int(about.land)] = true
	var i := 0
	while i < events.size():
		_turn = turn_of.call(events[i])
		if _tell(events[i], events[i + 1].event if i + 1 < events.size() else {"type": ""}, at):
			i += 1
			turn_of.call(events[i])
		i += 1


# ---- Names ----

## Learns the names of everything that these events are about. A card in the hand gets its name from what is played later.
func _learn(events: Array, view: Dictionary) -> void:
	# In a game within the game, everybody has another life total. So nothing is known until that is over or goes on.
	var same := not events.any(func(e: Dictionary) -> bool: return e.event.type in OTHER_GAME)
	for p: Dictionary in view.get("players", []) if same else []:
		_life[int(p.id)] = int(p.life)
	var entered := {}
	var first := {}
	for e: Dictionary in events:
		var about: Dictionary = e.event
		match about.type:
			"moved":
				if about.card != null:
					for id: Variant in [about.old, about.new]:
						if id != null and not _known.has(int(id)):
							_know(id, about.card, about.owner)
				if about.to == "battlefield" and about.new != null:
					entered[int(about.new)] = true
			"control_changed":
				first.get_or_add(int(about.object), int(about.from))
			"token_created":
				_know(about.token, about.card, about.controller)
			"spell_cast":
				_know(about.spell, about.card, about.player)
			# The engine only tells changes, so this finds out how much life everybody had before all this.
			"life_gained" when same:
				_life[int(about.player)] -= int(about.amount)
			"life_lost" when same:
				_life[int(about.player)] += int(about.amount)
	# The engine does not tell that a card came under the control of somebody else than its owner. What it tells about
	# later changes is enough, so the first one is kept for reading all this again.
	for c: Dictionary in view.get("battlefield", []):
		var id := int(c.id)
		var seat: int = first.get(id, int(c.now.controller))
		if entered.has(id) and not seen.has(id) and _known.has(id) and _known[id][2] != seat:
			_known[id][2] = seat
			seen[id] = _known[id].duplicate()
	var cards: Array = view.get("battlefield", []) + view.get("hand", []) + view.get("looking_at", [])
	for p: Dictionary in view.get("players", []):
		cards += p.get("graveyard", []) + p.get("command", [])
	for c: Dictionary in cards:
		if c.get("now") and not _known.has(int(c.id)):
			_known[int(c.id)] = [c.now.name, c.get("card"), int(c.now.get("controller", c.get("owner", -1)))]
			seen[int(c.id)] = _known[int(c.id)].duplicate()


func _know(id: int, card: int, seat: int) -> void:
	if not _book:
		_book = CardBook.new(_engine)
	_known[id] = [_book.definition(card).get("name", ""), card, seat]


## [name, number of the card, seat of whoever has it], or nothing for what nobody saw. The name of a face-down card is empty.
func who(id: int) -> Array:
	return _known.get(id, [])


func _name(id: Variant) -> String:
	if id == null or not _known.has(int(id)):
		return "a card"
	return _known[int(id)][0] if _known[int(id)][0] else "a face-down card"


func _seat(id: Variant) -> int:
	return _known[int(id)][2] if id != null and _known.has(int(id)) else -1


static func _player(seat: int) -> String:
	return "Player %d" % (seat + 1)


## "Player 2's Grizzly Bears"
func _whose(id: Variant) -> String:
	var seat := _seat(id)
	return "%s's %s" % [_player(seat), _name(id)] if seat >= 0 else _name(id)


## A target, or what somebody attacks.
func _aim(at: Dictionary) -> String:
	return _player(at.player) if at.has("player") else _whose(at.get("object"))


func _aims(all: Array) -> String:
	return " targeting " + ", ".join(all.map(_aim)) if all else ""


# ---- Lines ----

## `about` are ids of objects and, as {"player": seat}, players.
func _add(at: int, kind: String, text: String, about := []) -> Dictionary:
	var line := {"at": at, "turn": _turn, "step": _step, "kind": kind, "text": text[0].to_upper() + text.substr(1), "cards": {}, "seats": []}
	for one: Variant in about:
		_involve(line, one)
	lines.append(line)
	_open = {}
	return line


func _involve(line: Dictionary, one: Variant) -> void:
	var seat := -1
	if one is Dictionary:
		if one.has("object"):
			_involve(line, one.object)
			return
		seat = int(one.get("player", -1))
	elif one != null and _known.has(int(one)):
		var known: Array = _known[int(one)]
		seat = known[2]
		if known[0] and known[1] != null:
			line.cards[known[0]] = known[1]
	if seat >= 0 and seat not in line.seats:
		line.seats.append(seat)


## One line for everything of this kind that happens one after the other. `say` gets the names and how many they are.
func _together(at: int, kind: String, key: Array, id: Variant, seat: int, say: Callable) -> void:
	if _open.get("key") != key or _open.at != at:
		var line := _add(at, kind, say.call(_name(id), 1), [{"player": seat}, id])
		_open = {"key": key, "at": at, "names": [_name(id)], "line": line}
		return
	_open.names.append(_name(id))
	var text: String = say.call(_counted(_open.names), _open.names.size())
	_open.line.text = text[0].to_upper() + text.substr(1)
	_involve(_open.line, id)


## "2 Forest, Island and a card"
static func _counted(names: Array) -> String:
	var parts := PackedStringArray()
	var told := {}
	for name: String in names:
		if told.has(name):
			continue
		told[name] = true
		var many := names.count(name)
		if many == 1:
			parts.append(name)
		elif name in ["a card", "a face-down card"]:
			parts.append("%d %ss" % [many, name.substr(2)])
		else:
			parts.append("%d %s" % [many, name])
	return parts[0] if parts.size() == 1 else ", ".join(parts.slice(0, -1)) + " and " + parts[-1]


## Puts an event into words. Returns whether that says also what the next one tells.
func _tell(e: Dictionary, next: Dictionary, at: int) -> bool:
	var about: Dictionary = e.event
	var seat := int(about.get("player", -1)) if about.get("player") != null else -1
	var who := _player(seat)
	var me := {"player": seat}
	var object: Variant = about.get("object")
	if about.type == "control_changed" and _known.has(int(object)):
		_known[int(object)][2] = int(about.to) if about.to != null else -1
	match about.type:
		"step_began":
			_step = about.step
			_open = {}
		"turn_began":
			_step = ""
			_add(at, "turn", "Turn %d: %s" % [_turn, who], [me])
		"game_started":
			_add(at, "game", "%s goes first" % _player(about.first), [{"player": about.first}])
		"subgame_began", "subgame_ended", "game_restarted":
			_life = {}
			_add(at, "game", e.text, [{"player": about.get("winner") if about.get("winner") != null else about.get("by", -1)}])

		# ---- Cards ----
		"drew":
			_together(at, "cards", ["drew", seat], about.card, seat, func(what: String, _n: int) -> String: return "%s draws %s" % [who, what])
		"land_played":
			_add(at, "cards", "%s plays %s%s" % [who, _name(about.land), _out_of(about.from)], [me, about.land])
		"spell_cast":
			var from: String = _cast_from.get(int(about.spell), "hand")
			_add(at, "cards", "%s casts %s%s%s" % [who, _name(about.spell), _out_of(from), _aims(about.targets)], [me, about.spell] + about.targets)
		"ability_activated", "ability_triggered":
			_known[int(about.item)] = [_name(about.source), _known.get(int(about.source), ["", null])[1], seat]
			_cast_from[int(about.item)] = ""
			var does := "%s uses %s%s" if about.type == "ability_activated" else "%s's %s triggers%s"
			_add(at, "cards", does % [who, _name(about.source), _aims(about.targets)], [me, about.source] + about.targets)
		"resolved":
			if _cast_from.get(int(about.item)) == "":
				_add(at, "cards", "The ability of %s resolves" % _whose(about.item), [about.item])
			else:
				var line := _add(at, "cards", "%s resolves" % _whose(about.item), [about.item])
				_open = {"key": ["resolves", int(about.item)], "at": at, "line": line}
		"did_not_resolve":
			_add(at, "cards", "%s does nothing: its targets are gone, or its condition is not met" % _whose(about.item), [about.item])
		"countered":
			_add(at, "cards", "%s is countered" % _whose(about.item), [about.item])
		"token_created":
			var maker := _player(about.controller)
			_together(at, "cards", ["token", about.controller], about.token, about.controller, func(what: String, n: int) -> String: return "%s creates %s%s" % [maker, "a token: " if n == 1 else "tokens: ", what])
		"moved":
			_moved(about, next, at)
		"discarded", "milled", "cycled":
			var does: String = {"discarded": "discards", "milled": "mills", "cycled": "cycles"}[about.type]
			_together(at, "cards", [does, seat], about.card, seat, func(what: String, _n: int) -> String: return "%s %s %s" % [who, does, what])
		"sacrificed":
			_together(at, "cards", ["sacrificed", seat], object, seat, func(what: String, _n: int) -> String: return "%s sacrifices %s" % [who, what])
		"destroyed":
			_objects_do(at, "cards", "destroyed", object, "is destroyed", "are destroyed")
		"shuffled":
			_add(at, "cards", "%s shuffles" % who, [me])
		"scried":
			_add(at, "cards", "%s %s" % [who, "surveils" if about.surveil else "scries"], [me])
		"searched":
			_add(at, "cards", "%s searches %s library" % [who, "their" if about.whose == about.player else _player(about.whose) + "'s"], [me, {"player": about.whose}])
		"voted":
			_add(at, "cards", "%s votes" % who, [me])
		"action_taken_back":
			_add(at, "game", "%s takes back what they just did" % who, [me])
		"transformed", "turned_face_up", "became_copy":
			var before := _whose(object)
			_know(object, about.card, _seat(object))
			var turns: String = {"transformed": "turns into", "turned_face_up": "is turned face up:", "became_copy": "becomes a copy of"}[about.type]
			_add(at, "cards", "%s %s %s" % [before, turns, _name(object)], [object])
		"counters_added", "counters_removed":
			var added: bool = about.type == "counters_added"
			_add(at, "cards", "%s %s %s" % [_counters(about), ("is" if about.count == 1 else "are") + (" put on" if added else " removed from"), _whose(object)], [object])
		"attached":
			_add(at, "cards", "%s is attached to %s" % [_whose(object), _whose(about.to)], [object, about.to])
		"unattached":
			_add(at, "cards", "%s is no longer attached to %s" % [_whose(object), _whose(about.from)], [object, about.from])

		# ---- Combat ----
		"attacked":
			var of := _seat(about.attacker)
			var whom := _aim(about.defender)
			_together(at, "fight", ["attacked", of, whom], about.attacker, of, func(what: String, _n: int) -> String: return "%s attacks %s with %s" % [_player(of), whom, what] if of >= 0 else "%s attacks %s" % [what, whom])
			_involve(lines[-1], about.defender)
		"blocked":
			_add(at, "fight", "%s blocks %s" % [_whose(about.blocker), _whose(about.attacker)], [about.blocker, about.attacker])
		"not_blocked":
			_objects_do(at, "fight", "not_blocked", about.attacker, "is not blocked", "are not blocked")
		"damage":
			_add(at, "fight" if about.combat else "cards", "%s deals %d damage to %s" % [_whose(about.source), about.amount, _aim(about.to)], [about.source, about.to])

		# ---- Life ----
		"life_lost", "life_gained":
			var more: bool = about.type == "life_gained"
			var line := _add(at, "life", "%s %s %d life" % [who, "gains" if more else "loses", about.amount], [me])
			if _life.has(seat):
				var was: int = _life[seat]
				_life[seat] = was + int(about.amount) * (1 if more else -1)
				line.text += ": %d → %d" % [was, _life[seat]]
		"player_got_counters", "player_lost_counters":
			_add(at, "life", "%s %s %s" % [who, "gets" if about.type == "player_got_counters" else "loses", _counters(about)], [me])
		"player_lost":
			_add(at, "game", "%s is out: %s" % [who, Wording.WHY_OUT.get(about.reason, "")], [me])

		# ---- Mana ----
		"tapped":
			var of := _seat(object)
			if next.type == "mana_added" and next.source == object:
				_tap_for(at, object, of, next.mana)
				return true
			_together(at, "mana", ["tapped", of], object, of, func(what: String, _n: int) -> String: return "%s taps %s" % [_player(of), what] if of >= 0 else what + " taps")
		"untapped":
			var of := _seat(object)
			_together(at, "mana", ["untapped", of], object, of, func(what: String, _n: int) -> String: return "%s untaps %s" % [_player(of), what] if of >= 0 else what + " untaps")
		"mana_added":
			_add(at, "mana", "%s gets %s from %s" % [who, Wording.mana(about.mana), _name(about.source)], [me, about.source])

		_:
			# Without words of the engine, others tell it already.
			if e.text:
				var line := _add(at, "game" if about.type in ["hand_kept", "mulligan", "game_over"] else "cards", e.text, [me, object, about.get("to"), about.get("bearer"), about.get("dungeon")])
				for i: int in _life:
					if _player(i) in line.text:
						_involve(line, {"player": i})
	return false


## "Ann's Forest and Bear are destroyed"
func _objects_do(at: int, kind: String, what: String, id: Variant, one: String, more: String) -> void:
	var seat := _seat(id)
	_together(at, kind, [what, seat], id, seat, func(names: String, n: int) -> String: return "%s's %s %s" % [_player(seat), names, one if n == 1 else more] if seat >= 0 else "%s %s" % [names, one if n == 1 else more])


## Everything that is tapped for mana one after the other is one line.
func _tap_for(at: int, id: Variant, seat: int, mana: Array) -> void:
	var pool: Array = _open.get("pool", [0, 0, 0, 0, 0, 0]) if _open.get("key") == ["for_mana", seat] and _open.at == at else [0, 0, 0, 0, 0, 0]
	pool = range(pool.size()).map(func(i: int) -> int: return pool[i] + int(mana[i]))
	_together(at, "mana", ["for_mana", seat], id, seat, func(what: String, _n: int) -> String: return "%s taps %s for %s" % [_player(seat), what, Wording.mana(pool)])
	_open.pool = pool


func _moved(about: Dictionary, next: Dictionary, at: int) -> void:
	var from: String = about.from
	var to: String = about.to
	var id: Variant = about.new if about.new != null else about.old
	var seat := int(about.owner)
	if to == "stack":
		_cast_from[int(about.new)] = from
		return
	# A spell that becomes a permanent is both at once.
	if from == "stack" and to == "battlefield" and about.old != null and _open.get("key") == ["resolves", int(about.old)]:
		_open.line.text = "%s enters the battlefield" % _whose(about.old)
		_open = {}
		return
	if from == "stack" and to == "graveyard" or about.card == null and next.type == "drew":
		return
	if to in ["graveyard", "hand"] or to == "battlefield" and next.type == "land_played":
		if about.old != null and _said.has(int(about.old)) or about.new != null and _said.has(int(about.new)):
			return
	var goes := func(what: String, n: int) -> String:
		if to == "battlefield":
			return "%s's %s %s the battlefield%s" % [_player(seat), what, "enters" if n == 1 else "enter", _out_of(from)]
		return "%s's %s %s%s to %s" % [_player(seat), what, "goes" if n == 1 else "go", "" if from == "battlefield" else _out_of(from, true), PLACES.get(to, to)]
	if about.card == null:
		goes = func(what: String, _n: int) -> String: return "%s puts %s from %s into %s" % [_player(seat), what, PLACES.get(from, from), PLACES.get(to, to)]
		id = null
	_together(at, "cards", ["moved", from, to, seat], id, seat, goes)


## " from the graveyard", and nothing for the hand or the stack, where cards usually come from.
static func _out_of(zone: String, also_hand := false) -> String:
	return "" if zone == "stack" or zone == "hand" and not also_hand else " from " + PLACES.get(zone, zone)


static func _counters(about: Dictionary) -> String:
	var kind: String = about.kind
	if about.count == 1:
		return "%s %s counter" % ["an" if kind.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a", kind]
	return "%d %s counters" % [about.count, kind]
