class_name TableStory
extends Node
## Tells what happens at the table, with sounds, blows, sparks, faces and words. The TableView has put
## all cards where they belong before that.

## The usual pause after everything that can be seen, in seconds: TableGame.settings.delay at first.
const USUAL := 0.55
## How high the sound of each of Emotes is. Sad ones are low.
const TONES := {"hello": 1.5, "nice": 1.68, "wow": 2.0, "thanks": 1.26, "good_game": 1.5, "sorry": 0.84, "oops": 0.94, "thinking": 1.12}

var view: TableView

var _reactions := Reactions.new()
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
## Who has shown in these events that it is indestructible.
var _lasted := {}
## The step of the turn, as far as the events have told.
var _step := ""
## Who was aimed at by what, until that is over, and which ward is meant for which spell: {creature: spell}, {spell: creature}.
var _aimed := {}
var _warded := {}
## For which choice of a target the table has already shown who cannot be chosen.
var _told_for := -1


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
	_lasted.clear()
	_run_over = _trampled(events)
	view.spectacle.tell(events)
	_poisoned.merge(view.spectacle.swept)
	_react(events)
	for e: Dictionary in events:
		var about: Dictionary = e.event
		match about.type:
			"step_began":
				_step = about.step
			"turn_began":
				_aimed.clear()
				_warded.clear()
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
						get_tree().call_group("board", "stir", card.now.colors, 0.75 if about.type == "spell_cast" else 0.4)
			"ability_triggered":
				view.sounds.play("trigger", _place_of(about.source, about.player))
				_warn(about)
			"became_target":
				if about.target.has("object"):
					_aimed[about.target.object] = {"by": about.by, "item": about.item}
			"resolved", "did_not_resolve":
				_warded.erase(about.item)
			"stack_copied":
				view.sounds.play("ability", view.life_point(about.player))
			"attackers_declared":
				if about.attackers:
					eyes.notice(eyes.card(about.attackers[0]), 0.1, 0.9)
					view.sounds.play("attack", Vector3(0, Look.TABLE_HEIGHT, 0))
					_set_out(about.attackers)
			"blocked":
				view.sounds.play("block", _place_of(about.blocker, view.game.seat))
				_stop(about)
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
				_arrive(about.token)
			"transformed", "turned_face_up", "turned_face_down":
				if view.cards.has(about.object):
					view.sounds.play("flip", view.cards[about.object].global_position)
			"moved":
				if about.to == "exile" and about.from in ["battlefield", "stack", "graveyard"]:
					view.sounds.play("exile", _place_of(about.old, about.owner))
				elif about.to == "battlefield" and about.new != null:
					_arrive(about.new)
			"shuffled":
				view.sounds.play("shuffle", view.pile_place(about.player, "library").origin)
			"destroyed", "sacrificed", "countered":
				var card := view.card_of(about.get("object", about.get("item")))
				if about.type == "countered" and _warded.has(about.item):
					var from := view.card_of(_warded[about.item])
					if from and card:
						view.moments.refuse(from.global_position, card.global_position)
					_warded.erase(about.item)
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
	_show_who_is_safe()
	_show_what_matters()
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
	_later(wait, func() -> void:
		# Who cannot be seen does not move either. When we see them again, all this is long over.
		view.people[seat].give_up(not view.people[seat].is_visible_in_tree(), view.effects.strong)
		if view.effects.strong:
			view.hud.mourn(seat, view.mourned_at.bind(seat)))
	eyes.notice(eyes.face(seat), 0.09, 2.6, [seat], 1.0, wait + 0.4)
	eyes.turn_to(seat, eyes.before(seat), 0.2, 4.0, wait + 0.6)
	# The flames need a moment to go out.
	_later(wait + 0.9, func() -> void:
		if not view.plain:
			view.effects.smoke(view.life_point(seat) - Vector3(0, 0.03, 0)))
	if view.game.state.view.result == null:
		_later(wait + 0.3, func() -> void: view.sounds.play("loss", view.life_point(seat), 0.0, 0.8))


## Somebody shows one of Emotes: their character plays it, and the others look at them.
func show_emote(seat: int, what: String) -> void:
	var eyes := view.attention
	view.people[seat].emote(what)
	view.hud.show_emote(seat, what, view.head_of.bind(seat))
	view.sounds.play("pluck", view.life_point(seat), -4.0, TONES.get(what, 1.0))
	eyes.notice(eyes.face(seat), 0.09, 1.8, [seat], 0.9, 0.2)
	# Whoever thinks looks at nobody.
	if seat != view.game.seat and what != "thinking":
		eyes.turn_to(seat, eyes.face(view.game.seat), 0.15, 2.4)


## The others look at the card while it flies, and then often at whoever played it.
func _watch_play(about: Dictionary) -> void:
	var eyes := view.attention
	var from: int = about.player
	if about.type == "land_played":
		eyes.notice(eyes.card(about.land), 0.08, 1.1, [from], 0.75)
	else:
		eyes.notice(eyes.face(from), 0.09, 1.0, [from], 0.8)
	eyes.turn_to(from, eyes.card(about.land) if about.type == "land_played" else eyes.point(Vector3(0, Look.TABLE_HEIGHT, 0)), 0.08, 0.8)


## Everybody shows what they think of it.
func _react(events: Array) -> void:
	var card_of := func(id: Variant) -> Variant:
		var card := view.card_of(id) if id != null else null
		return card.data if card else null
	var all := _reactions.to(events, view.game.state.view, card_of, Time.get_ticks_msec())
	for seat: int in all:
		_later(all[seat].wait, view.react.bind(seat, all[seat].what, all[seat].power))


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

## They go to fight, one after the other: who flies takes off, who came this turn rushes, who stays awake opens an eye,
## and who cannot be stopped by one alone shows teeth.
func _set_out(attackers: Array) -> void:
	var before := 0
	for id: int in attackers:
		var card := view.card_of(id)
		if not card or not card.data or before >= KeywordMoments.MOST:
			continue
		var wait := before * 0.09
		if card.powers & CardPowers.FLYING:
			view.moments.take_wing(card, wait)
		if card.powers & CardPowers.HASTE and card.data.sick:
			view.moments.rush(card, wait)
			_stir(card, CardPowers.HASTE, wait)
		if card.powers & CardPowers.VIGILANCE and not card.data.tapped:
			view.moments.watch(card, wait + 0.3)
			_stir(card, CardPowers.VIGILANCE, wait + 0.3)
		if card.powers & CardPowers.MENACE:
			view.moments.threaten(card, wait + 0.15)
			_stir(card, CardPowers.MENACE, wait + 0.4)
		if card.powers:
			before += 1


## The signs of these keywords of a card light up for a moment.
func _stir(card: Card3D, powers: int, wait := 0.0) -> void:
	if card.signs and view.effects.strong:
		card.signs.stir(powers, wait)


## The step of the turn and what goes on decide which signs the cards show.
func _show_what_matters() -> void:
	var now: Dictionary = view.game.state.view
	var in_danger := {}
	for item: Dictionary in now.stack:
		for target: Dictionary in item.targets:
			if target.has("object"):
				in_danger[target.object] = true
	for attack: Dictionary in now.combat:
		in_danger[attack.attacker] = true
		for id: int in attack.blockers:
			in_danger[id] = true
	for card: Card3D in view.cards.values():
		if card.signs and card.data:
			card.signs.allow(CardPowers.that_matter(card.data, now.step, now.active, in_danger.has(card.id) or card.data.damage > 0))


## What has haste says so when it comes, because it can attack at once.
func _arrive(id: int) -> void:
	var card := view.card_of(id)
	if card and card.powers & CardPowers.HASTE:
		_stir(card, CardPowers.HASTE, 0.45)


## Something that flies is caught from the ground, or a wall stands in the way.
func _stop(about: Dictionary) -> void:
	var by := view.card_of(about.blocker)
	var whom := view.card_of(about.attacker)
	if not by or not whom:
		return
	if by.powers & CardPowers.REACH and whom.powers & CardPowers.FLYING and not by.powers & CardPowers.FLYING:
		view.moments.catch(whom, by.goal.origin, 0.3)
		_stir(by, CardPowers.REACH, 0.25)
	if by.powers & CardPowers.DEFENDER:
		view.moments.wall(by, 0.25)
		_stir(by, CardPowers.DEFENDER, 0.25)


## Somebody else aims at a creature with ward, and that is what its ability is about.
func _warn(about: Dictionary) -> void:
	var card := view.card_of(about.source)
	var aimed: Dictionary = _aimed.get(about.source, {})
	if not card or not card.powers & CardPowers.WARD or aimed.is_empty() or aimed.by == about.player:
		return
	_aimed.erase(about.source)
	_warded[aimed.item] = about.source
	view.moments.warn(card)
	_stir(card, CardPowers.WARD)


## When you begin to choose a target: what belongs to others and is safe from you because of hexproof shows its shield.
func _show_who_is_safe() -> void:
	var game := view.game
	if not game.my_turn_to_choose() or TableGame.kind_of(game.state.decision) != "choose_target":
		_told_for = -1
		return
	var source: int = TableGame.details_of(game.state.decision).get("source", -1)
	if source == _told_for:
		return
	_told_for = source
	var before := 0
	for id: int in view.cards:
		if is_safe(id):
			view.moments.guard(view.cards[id], view.life_point(game.seat), before * 0.07)
			_stir(view.cards[id], CardPowers.HEXPROOF, before * 0.07)
			before += 1


## Whether it is hexproof that keeps you from choosing this now: something else of its kind can be chosen, and what you
## play may aim at what others control.
func is_safe(id: int) -> bool:
	var game := view.game
	var card: Card3D = view.cards.get(id)
	if not card or not card.data or not card.powers & CardPowers.HEXPROOF or card.data.now.controller == game.seat or view.can_use(id):
		return false
	if not game.my_turn_to_choose() or TableGame.kind_of(game.state.decision) != "choose_target":
		return false
	var at_others := _can_aim_at_others()
	return game.state.decision.options.any(func(o: Dictionary) -> bool:
		var other: Variant = view.find(TableGame.aim_of(o).get("object", -1))
		return other != null and (at_others or other.now.controller != game.seat) and other.now.types.any(func(type: String) -> bool: return type in card.data.now.types))


## Whether the words of what you play let this target belong to somebody else. Without words, or with several modes, it is
## not known.
func _can_aim_at_others() -> bool:
	var played: Variant = view.game.state.view.get("announcing")
	var about := TableGame.details_of(view.game.state.decision)
	if played == null or played.source != about.get("source"):
		return false
	var words: String = played.own_text if played.get("own_text") else played.text
	if "•" in words:
		return false
	# One piece for each target, in the order in which they are chosen
	var targets := words.to_lower().split("target ").slice(1)
	var which: int = about.get("index", 0)
	return which < targets.size() and not "you control" in targets[which].get_slice(".", 0)


## Somebody tried to choose it anyway: shows once more why that does not work.
func refuse(id: int) -> bool:
	if not is_safe(id):
		return false
	view.moments.guard(view.cards[id], view.life_point(view.game.seat))
	_stir(view.cards[id], CardPowers.HEXPROOF)
	return true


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
	var target := view.card_of(about.to.object) if about.to.has("object") else null
	if target and target.powers & CardPowers.INDESTRUCTIBLE and not _lasted.has(target.id) and _outlasts(target, by):
		_lasted[target.id] = true
		# First the poison covers it, and then it turns out that this is not enough.
		var later := KeywordMoments.POISONED if by and by.powers & CardPowers.DEATHTOUCH else 0.0
		view.moments.withstand(target, by.goal.origin if by else target.goal.origin + Vector3.FORWARD, wait + later)
		_stir(target, CardPowers.INDESTRUCTIBLE, wait + later)
	# What was hit can be gone already, and then there is no place for any of this.
	if not by or not by.powers or not target and not about.to.has("player"):
		return
	if by.powers & CardPowers.DEATHTOUCH and target and target.data and "creature" in target.data.now.types and view.effects.strong:
		view.moments.poison(target, wait)
		_poisoned[about.to.object] = wait + KeywordMoments.POISONED
		# It lies there until the poison has covered it.
		target.hold(wait + KeywordMoments.POISONED + 0.15)
	if by.powers & CardPowers.LIFELINK and by.data and view.effects.strong:
		_gives = {"seat": by.data.now.controller, "from": target.global_position if target else view.life_point(about.to.player), "wait": wait}
	if about.combat and _strikes_now(by):
		var at := target.global_position if target else view.life_point(about.to.player)
		view.moments.cut(at, maxf(wait - KeywordMoments.CUTS, 0), _step != "first_strike_damage", target.goal.basis.x.length() if target else 1.0)
	if by.signs and view.effects.strong:
		var adds := CardPowers.DEATHTOUCH | CardPowers.LIFELINK
		if about.combat:
			adds |= CardPowers.FLYING | CardPowers.TRAMPLE
		if about.combat and _strikes_now(by):
			adds |= CardPowers.FIRST_STRIKE | CardPowers.DOUBLE_STRIKE
		by.signs.stir(adds, maxf(wait - 0.2, 0))
		if by.powers & CardPowers.FLYING:
			by.signs.open_wings(maxf(wait - 0.25, 0), 0.2)


## Whether it strikes now because of first strike or double strike: before the others, or for the second time.
func _strikes_now(by: Card3D) -> bool:
	return by.powers & CardPowers.DOUBLE_STRIKE or (by.powers & CardPowers.FIRST_STRIKE and _step == "first_strike_damage")


## Whether this damage would have destroyed it, and it is still there.
func _outlasts(target: Card3D, by: Card3D) -> bool:
	var now: Variant = view.find(target.id)
	return now != null and "creature" in now.now.types and (now.damage >= now.now.toughness or (by != null and by.powers & CardPowers.DEATHTOUCH))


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

## Shows spells and abilities of the others large, and gives time to read them. The same ability that triggers several
## times is there once.
func _show_large(events: Array) -> void:
	var plays: Array[Dictionary] = []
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
		if plays and plays[-1].words == words and not spell:
			plays[-1].times += 1
			plays[-1].text = "%s\n%d times" % [words, plays[-1].times]
			continue
		plays.append({"card": card, "text": words, "words": words, "times": 1, "seconds": 1.9 if spell else 1.3, "color": view.color_of(about.player)})
	if plays:
		view.hud.showcase(plays)
		var seconds: float = plays.slice(-Hud.WAITING).reduce(func(sum: float, one: Dictionary) -> float: return sum + one.seconds, 0.0)
		view.game.hold = maxf(view.game.hold, seconds / USUAL - 1)


func _name_of(target: Dictionary) -> String:
	if target.has("player"):
		return "you" if target.player == view.game.seat else view.game.state.names[target.player]
	var card: Variant = view.find(target.object)
	return card.now.name if card != null and card.now.name else "a card"
