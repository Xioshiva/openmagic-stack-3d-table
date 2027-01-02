class_name TableStory
extends Node
## Tells what happens at the table, with sounds, blows, sparks, faces and words. The TableView has put
## all cards where they belong before that.

var view: TableView

var _over := false
## What trample did in these events: {who tramples: whom it ran over on its way to a player}.
var _run_over := {}
## When each of those hits, and when what was poisoned is covered: {id: seconds from now}.
var _hits := {}
var _poisoned := {}
## Who is out of the game: {seat: true}.
var _out := {}
## The latest blow with lifelink: {seat: who gains the life, from, wait}.
var _gives := {}


func _init(for_view: TableView) -> void:
	view = for_view


## Tells what these events did.
func tell(events: Array) -> void:
	_show_large(events)
	var blows := 0
	var later := {}  # seat: when the last blow hits it
	var last_hit := []
	var eyes := view.attention
	_hits.clear()
	_poisoned.clear()
	_gives.clear()
	_run_over = _trampled(events)
	for e: Dictionary in events:
		var about: Dictionary = e.event
		match about.type:
			"turn_began":
				eyes.notice(eyes.face(about.player), 0.09, 0.9, [about.player], 0.5)
				var words := Wording.new_turn(view.game, about.player)
				if words and not view.game.is_bot(view.game.seat):
					view.hud.announce(words)
					view.sounds.play("turn")
				else:
					view.sounds.play("turn_other", view.life_point(about.player))
			"spell_cast", "land_played", "ability_activated":
				view.people[about.player].reach()
				_watch_play(about)
				if about.type != "land_played":
					var spells: Array = view.game.state.view.stack.filter(func(i: Dictionary) -> bool: return i.id == about.get("spell", about.get("item")))
					var card: Dictionary = view.as_card(spells[0]) if spells else {}
					if about.type == "spell_cast":
						view.sounds.cast(card.now.colors if card else [], view.life_point(about.player))
					else:
						view.sounds.play("ability", _place_of(about.source, about.player))
					if card and view.effects.strong:
						get_tree().call_group("board", "stir", card.now.colors, 1.0 if about.type == "spell_cast" else 0.4)
			"ability_triggered":
				view.sounds.play("trigger", _place_of(about.source, about.player))
			"stack_copied":
				view.sounds.play("ability", view.life_point(about.player))
			"attackers_declared":
				if about.attackers:
					eyes.notice(eyes.card(about.attackers[0]), 0.1, 0.9)
					view.sounds.play("attack", Vector3(0, Look.TABLE_HEIGHT, 0))
					_take_wing(about.attackers)
			"blocked":
				view.sounds.play("block", _place_of(about.blocker, view.game.seat))
			"tapped", "untapped":
				if view.cards.has(about.object):
					view.cards[about.object].bump()
					view.sounds.play("tap" if about.type == "tapped" else "untap", view.cards[about.object].global_position)
			"drew":
				view.sounds.play("draw", view.pile_place(about.player, "library").origin)
			"milled":
				view.sounds.play("discard", view.pile_place(about.player, "graveyard").origin)
			"token_created":
				view.sounds.play("token", _place_of(about.token, about.controller))
			"transformed", "turned_face_up", "turned_face_down":
				if view.cards.has(about.object):
					view.sounds.play("flip", view.cards[about.object].global_position)
			"moved":
				if about.to == "exile" and about.from in ["battlefield", "stack", "graveyard"]:
					view.sounds.play("exile", _place_of(about.old, about.owner))
			"shuffled":
				view.sounds.play("shuffle", view.pile_place(about.player, "library").origin)
			"destroyed", "sacrificed", "countered":
				var card := view.card_of(about.get("object", about.get("item")))
				if card:
					_later(_poisoned.get(about.get("object"), 0.3 if blows else 0.0), _show_end.bind(card.global_position, _color_of(card.data), "counter" if about.type == "countered" else "destroy"))
			"damage":
				var wait := _strike(about, blows)
				blows += 1
				_show_keywords(about, wait)
				if about.to.has("player"):
					later[about.to.player] = maxf(wait, later.get(about.to.player, 0.0))
					# All look at who was hit, who looks at what it was.
					eyes.notice(eyes.face(about.to.player), 0.09, 1.3, [about.to.player], 0.8, wait)
					eyes.turn_to(about.to.player, eyes.card(about.source), 0.08, 0.9, wait)
					view.people[about.to.player].feel("surprised" if about.amount >= 5 else "angry", 2.2)
					var by: Variant = view.find(about.source)
					if by != null and by.now.controller != about.to.player:
						view.people[by.now.controller].feel("happy", 2.2)
					last_hit = [about.to.player, about.amount]
			"life_lost":
				# Damage says so itself.
				if last_hit != [about.player, about.amount]:
					view.people[about.player].feel("sad", 1.6)
					view.sounds.play("loss", view.life_point(about.player))
					view.effects.number("-%d" % about.amount, Color("d98cff"), view.life_point(about.player))
				last_hit = []
			"did":
				if about.word in ["phases out", "phases in"] and view.cards.has(about.object):
					var at: Vector3 = view.cards[about.object].global_position
					view.sounds.play("slide", at, 2, 0.6 if about.word == "phases out" else 1.4)
					view.effects.sparks(at, Color("a9c4ff"), 18, 0.35)
				elif about.get("object") != null and view.cards.has(about.object) and (about.word.ends_with(" Attraction") or about.word.ends_with(" sticker")):
					var at: Vector3 = view.cards[about.object].global_position
					view.cards[about.object].bump()
					view.sounds.play("place", at, 2, 1.4)
					view.effects.sparks(at, Color("ffd76b"), 22, 0.4)
					if about.word == "visits an Attraction":
						view.effects.number("visited", Color("ffe2a0"), at, 0.6)
			"discarded":
				view.sounds.play("discard", view.pile_place(about.player, "graveyard").origin)
				view.effects.number("discards", Color("d8c9ae"), view.hand_point(about.player), 0.5)
			"player_got_counters":
				view.sounds.play("counters", view.life_point(about.player))
			"counters_added":
				if view.cards.has(about.object):
					view.sounds.play("counters", view.cards[about.object].global_position)
					view.effects.number(about.kind if about.count == 1 else "%d × %s" % [about.count, about.kind], Color("9df0a8"), view.cards[about.object].global_position, 0.55)
			"dice_rolled":
				view.sounds.play("dice")
				eyes.notice(eyes.face(about.player), 0.09, 1.0, [about.player])
				view.effects.number(Wording.roll(about), Color("ffe2a0"), view.life_point(about.player), 0.8)
			"coin_flipped":
				view.sounds.play("coin", view.life_point(about.player))
				view.effects.number(Wording.flip(about), Color("ffe2a0"), view.life_point(about.player), 0.6)
			"player_lost":
				if about.player != view.game.seat and view.game.state.view.result == null:
					view.hud.announce("%s is out" % view.game.state.names[about.player])
				_show_out(about.player, later.get(about.player, 0.0))
			"life_gained":
				var wait := 0.0
				if _gives.get("seat") == about.player:
					view.moments.give_life(_gives.from, view.life_point(about.player), about.amount, _gives.wait)
					wait = _gives.wait + KeywordMoments.ARRIVES
					later[about.player] = maxf(wait, later.get(about.player, 0.0))
					_gives.clear()
				_later(wait, _show_gain.bind(about.player, about.amount))
	for p: Dictionary in view.game.state.view.players:
		if later.has(p.id):
			_later(later[p.id], view.show_life.bind(p.id))
		else:
			view.show_life(p.id)
		if p.lost and not _out.has(p.id):
			# That happened before we came.
			_out[p.id] = true
			view.people[p.id].give_up(true, view.effects.strong)
		elif not p.lost and _out.erase(p.id):
			# It was only a game within the game.
			view.people[p.id].take_heart()
	var result: Variant = view.game.state.view.result
	if result != null and not _over:
		_over = true
		_end(result.won if result is Dictionary else -1)


## Somebody is out, after the blow that did it: their fire goes out, their cards sink on the table and so do they, and the
## others look at them for a moment. The game does not wait for any of it.
func _show_out(seat: int, wait: float) -> void:
	if _out.has(seat):
		return
	_out[seat] = true
	var eyes := view.attention
	_later(wait, view.people[seat].give_up.bind(false, view.effects.strong))
	eyes.notice(eyes.face(seat), 0.09, 2.6, [seat], 1.0, wait + 0.4)
	eyes.turn_to(seat, eyes.before(seat), 0.2, 4.0, wait + 0.6)
	# The flames need a moment to go out.
	_later(wait + 0.9, func() -> void: view.effects.smoke(view.life_point(seat) - Vector3(0, 0.03, 0)))
	if view.game.state.view.result == null:
		_later(wait + 0.3, func() -> void: view.sounds.play("loss", view.life_point(seat), 0.0, 0.8))


## The others look at the card while it flies, and then often at whoever played it.
func _watch_play(about: Dictionary) -> void:
	var eyes := view.attention
	var from: int = about.player
	if about.type == "land_played":
		eyes.notice(eyes.card(about.land), 0.08, 1.1, [from], 0.75)
	else:
		eyes.notice(eyes.face(from), 0.09, 1.0, [from], 0.8)
	eyes.turn_to(from, eyes.card(about.land) if about.type == "land_played" else eyes.point(Vector3(0, Look.TABLE_HEIGHT, 0)), 0.08, 0.8)


## Does it a moment later, unless this view is gone by then.
func _later(seconds: float, what: Callable) -> void:
	if seconds <= 0:
		what.call()
	else:
		create_tween().tween_callback(what).set_delay(seconds)


func _show_gain(seat: int, amount: int) -> void:
	view.people[seat].feel("relaxed", 2.0)
	view.sounds.play("heal", view.life_point(seat))
	view.effects.number("+%d" % amount, Color("9df0a8"), view.life_point(seat))
	view.effects.sparks(view.life_point(seat), Color("7fe59a"), 14, 0.4)


# ---- Keywords ----

## Who of them flies takes off, one after the other.
func _take_wing(attackers: Array) -> void:
	var before := 0
	for id: int in attackers:
		var card := view.card_of(id)
		if card and card.powers & CardPowers.FLYING and before < KeywordMoments.MOST:
			view.moments.take_wing(card, before * 0.09)
			before += 1


## Creatures with trample that hit a player and somebody who stood in their way: {who: whom}.
func _trampled(events: Array) -> Dictionary:
	var blocked := {}
	var through := {}
	for e: Dictionary in events:
		var about: Dictionary = e.event
		if about.type == "damage" and about.combat:
			if about.to.has("player"):
				through[about.source] = true
			else:
				blocked[about.source] = about.to.object
	var out := {}
	for id: int in blocked:
		var card := view.card_of(id)
		if through.has(id) and card and card.powers & CardPowers.TRAMPLE and view.card_of(blocked[id]):
			out[id] = blocked[id]
	return out


## What the keywords of whoever deals this damage add to it. It hits after `wait`.
func _show_keywords(about: Dictionary, wait: float) -> void:
	var by := view.card_of(about.source)
	if not by or not by.powers:
		return
	var target := view.card_of(about.to.object) if about.to.has("object") else null
	if by.powers & CardPowers.DEATHTOUCH and target and target.data and "creature" in target.data.now.types and view.effects.strong:
		view.moments.poison(target, wait)
		_poisoned[about.to.object] = wait + KeywordMoments.POISONED
		# It lies there until the poison has covered it.
		target.hold(wait + KeywordMoments.POISONED + 0.15)
	if by.powers & CardPowers.LIFELINK and by.data and view.effects.strong:
		_gives = {"seat": by.data.now.controller, "from": target.global_position if target else view.life_point(about.to.player), "wait": wait}
	if by.signs and view.effects.strong:
		by.signs.stir(maxf(wait - 0.2, 0))
		if by.powers & CardPowers.FLYING:
			by.signs.open_wings(maxf(wait - 0.25, 0), 0.2)


## Damage: a creature that fights strikes, everything else hits from where it is. Returns when it hits.
func _strike(about: Dictionary, before: int) -> float:
	var target := view.card_of(about.to.object) if about.to.has("object") else null
	if not target and not about.to.has("player"):
		return 0.0
	var at := target.global_position if target else view.life_point(about.to.player)
	var by := view.card_of(about.source)
	var wait := minf(before * 0.09, 0.6)
	if by and about.combat and view.effects.strong and not by.is_queued_for_deletion():
		if _run_over.has(about.source):
			# One blow, at whoever stands in the way. The ground tears on the way there, and from there as far as the player.
			if not _hits.has(about.source):
				var over := view.card_of(_run_over[about.source]).global_position
				_hits[about.source] = by.strike(over, wait)
				view.moments.tear(by.goal.origin, over, maxf(_hits[about.source] - 0.14, 0), [], 0.14)
			wait = _hits[about.source]
			if not target:
				var from := view.card_of(_run_over[about.source]).global_position
				view.moments.tear(from, at, wait, view.cards.values())
				wait += KeywordMoments.TEARS
		else:
			wait = by.strike(at, wait)
		if target:
			# It is still there when it is hit, also if it dies of this.
			target.hold(wait + 0.12)
	_later(wait, _hit.bind(at, about.amount, target, about.to.has("player"), about.combat))
	return wait


func _hit(at: Vector3, amount: int, target: Card3D, is_player: bool, in_combat: bool) -> void:
	var heavy := is_player and amount >= 5
	view.sounds.play("big_hit" if heavy else "hit" if in_combat else "burn", at, 0.0 if is_player else -3.0)
	view.effects.number("-%d" % amount, Color("ff7a5c"), at, 1.35 if heavy else 1.0)
	view.effects.sparks(at, Color("ff9a4d"), mini(10 + amount * 4, 44), 0.5 + minf(amount, 10) * 0.05)
	if is_instance_valid(target):
		target.bump()
	if is_player and view.effects.strong:
		view.rig.shake(minf(0.12 + amount * 0.06, 0.75))


func _show_end(at: Vector3, color: Color, sound: String) -> void:
	view.sounds.play(sound, at)
	view.effects.sparks(at, color, 26, 0.45, 0.014)


## Where this card is, or else the fire of a player.
func _place_of(id: Variant, seat: int) -> Vector3:
	var card := view.card_of(id) if id != null else null
	return card.global_position if card else view.life_point(seat)


static func _color_of(card: Dictionary) -> Color:
	const COLORS := {"W": "fff1c9", "U": "5fb4ff", "B": "a78bd0", "R": "ff7a45", "G": "7fd46b"}
	var colors: Array = card.now.colors if card else []
	return Color(COLORS.get(colors[0], "d8c9ae")) if colors else Color("d8c9ae")


func _end(winner: int) -> void:
	for seat in view.people.size():
		if seat == winner:
			view.people[seat].feel("happy", 1000)
		elif winner >= 0:
			# Also whoever did not lose before somebody else won.
			_show_out(seat, 0.0)
		elif not _out.has(seat):
			view.people[seat].feel("sad", 1000)
	if winner >= 0:
		var color: Color = view.color_of(winner)
		for i in 5:
			_later(0.3 + i * 0.35, func() -> void:
				var at := view.people[winner].global_position.lerp(Vector3.ZERO, 0.3) + Vector3(randf_range(-0.4, 0.4), 1.0 + randf() * 0.4, randf_range(-0.2, 0.2))
				view.effects.sparks(at, [color, Color("ffd76b"), Color("fff4d0")][i % 3], 46, 0.95, 0.018))
	if not view.game.is_bot(view.game.seat):
		view.sounds.play("win" if winner == view.game.seat else "lose")


# ---- What the others do ----

## Shows spells and abilities of the others large, and gives time to read them.
func _show_large(events: Array) -> void:
	for e: Dictionary in events:
		var about: Dictionary = e.event
		if about.type not in ["spell_cast", "ability_activated", "ability_triggered", "stack_copied"] or about.player == view.game.seat:
			continue
		var number: int = about.get("spell", about.get("item", -1))
		var items: Array = view.game.state.view.stack.filter(func(i: Dictionary) -> bool: return i.id == number)
		var item: Dictionary = items[0] if items else {}
		var source: Variant = view.find(about.get("source", -1))
		if item.is_empty() and source == null:
			continue
		var card: Dictionary = view.as_card(item) if item else source
		var words := view.game.with_names(e.text) if e.text else "%s: %s" % [view.game.state.names[about.player], card.now.name]
		var at := PackedStringArray((about.get("targets", []) as Array).map(_name_of))
		if at and not "target" in words:
			words += "\nat " + ", ".join(at)
		var spell: bool = about.type == "spell_cast"
		view.hud.showcase(card, words, 1.9 if spell else 1.3)
		view.game.hold = maxf(view.game.hold, 2.4 if spell else 1.4)


func _name_of(target: Dictionary) -> String:
	if target.has("player"):
		return "you" if target.player == view.game.seat else view.game.state.names[target.player]
	var card: Variant = view.find(target.object)
	return card.now.name if card != null and card.now.name else "a card"
