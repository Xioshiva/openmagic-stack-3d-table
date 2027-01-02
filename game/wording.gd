class_name Wording
extends RefCounted
## Short words for the buttons, where the view knows more than the engine's own text.


static func title(text: String) -> String:
	text = text.replace("_", " ")
	return text.left(1).to_upper() + text.substr(1)


## What stands on the button for an option, with signs for mana.
static func button(game: TableGame, option: Dictionary) -> String:
	return Signs.text(_button(game, option))


static func _button(game: TableGame, option: Dictionary) -> String:
	var choice := TableGame.parts(option.choice)
	var view: Dictionary = game.state.view
	var kind := TableGame.kind_of(game.state.decision)
	var details := TableGame.details_of(game.state.decision)
	if kind == "instead_of_graveyard":
		return title(instead_of(game.with_names(option.text)))
	match choice[0]:
		"cast", "cast_as":
			var way := way_to_cast(game, option)
			if way:
				var words := game.with_names(option.text)
				# The side that is cast, which is not always the one that lies there.
				if way.get("name") and way.get("face_down") == null and way.name not in words:
					words = "Cast %s" % way.name
				var by: String = " with %s" % way.by if way.by else ""
				return "%s%s: %s" % [words, by if by not in option.text else "", way.price]
		"pass":
			if view.stack:
				return "Let %s resolve" % view.stack[-1].name
			var words: String = {"precombat_main": "Go to combat", "postcombat_main": "End turn"}.get(view.step, "") if view.active == game.whose() else ""
			if not words:
				words = IN_COMBAT[view.step][1] if _fights(view) else "Continue"
			var lost := game.fleeting_mana()
			return "%s, lose %s" % [words, mana(lost)] if lost else words
		"done":
			match kind:
				"declare_attackers", "declare_blockers":
					return fight_button(game)
				"form_bands":
					return "No more bands" if view.combat.any(func(a: Dictionary) -> bool: return a.get("band") != null) else "No band"
				"choose_copy":
					return "Copy nothing"
				"search":
					return "Take nothing"
				"companion":
					return "No companion"
				"conspiracy":
					return "No more" if view.players[game.whose()].command else "No conspiracy"
				"choose_sticker":
					return "No sticker"
				"assist":
					return "Pay alone"
				"change_roll":
					return "Leave the dice"
		"band":
			var with := TableGame.band_of(view, choice[1].with)
			return "%s with %s" % [_name(game, choice[1].creature), " and ".join((with if with else [choice[1].with]).map(func(id: int) -> String: return _name(game, id)))]
		"keep":
			return "Keep this hand"
		"mulligan":
			return "Take a mulligan"
		"yes":
			if details.get("cost") is String:
				return "Pay %s" % details.cost
		"word":
			if kind == "choose_pile":
				var number: int = 0 if "first" in choice[1] else 1
				return "%s (%s)" % [pile_title(number), counted(TableGame.piles_of(game.state.decision)[number].size())]
		"sticker":
			return sticker_offer(choice[1])
	return title(game.with_names(option.text))


## The engine's words for what would happen to a card that does not go to a graveyard, without what the question says already:
## "Rest in Peace: exile it".
static func instead_of(words: String) -> String:
	for part: Array in [["^Apply (.+?)( first)?(?=: |$)", "$1"], [": If .*? would [^,]*, ", ": "], [" instead\\b", ""], ["\\.$", ""]]:
		words = RegEx.create_from_string(part[0]).sub(words, part[1])
	return words


## What the engine says about the way to cast something that this option stands for: {price, name, by, ...}, or nothing.
static func way_to_cast(game: TableGame, option: Dictionary) -> Dictionary:
	var choice := TableGame.parts(option.choice)
	var way: int = choice[1].way if choice[0] == "cast_as" else 0
	for c: Dictionary in game.state.view.get("casting", []):
		if c.object == TableGame.object_of(option) and c.way == way:
			return c
	return {}


## Asked before a commander leaves the command zone: what it costs, and how much of that is for casting it again.
static func cast_commander(game: TableGame, name: String, casts: int, options: Array) -> String:
	var cost: String = way_to_cast(game, options[0]).get("price", "") if options.size() == 1 else ""
	var words := "Cast %s from the command zone%s?" % [name, " for %s" % cost if cost else ""]
	if casts:
		words += "\nIt costs {%d} more because you cast it %s before." % [casts * 2, "once" if casts == 1 else "twice" if casts == 2 else "%d times" % casts]
	return Signs.text(words)


## The steps of a combat, where the player can act again and again: what has happened, and what the button goes on to.
const IN_COMBAT := {
	"begin_combat": ["Combat begins, before anybody attacks.", "Go to attackers"],
	"declare_attackers": ["The attackers are set, blocks come next.", "Go to blocks"],
	"declare_blockers": ["The blocks are set, damage comes next.", "Go to damage"],
	"first_strike_damage": ["First strike is over, the other damage comes next.", "Go to damage"],
	"combat_damage": ["The damage is dealt.", "Go to end of combat"],
	"end_combat": ["Combat ends.", "End combat"],
}


## Whether this is a step of a combat in which something attacks, or can attack soon.
static func _fights(view: Dictionary) -> bool:
	# Older servers only tell about attackers that are still there.
	return view.step == "begin_combat" or view.step in IN_COMBAT and (view.get("attacked", false) or not view.combat.is_empty())


## The signs for this much mana, in the order W U B R G C.
static func mana(pool: Array) -> String:
	var out := ""
	for i in mini(pool.size(), MANA.length()):
		out += "{%s}" % MANA[i] if pool[i] == 1 else "%d{%s}" % [pool[i], MANA[i]] if pool[i] > 0 else ""
	return out


const MANA := "WUBRGC"
const WHY_OUT := {
	"life": "no life left", "empty_library": "no cards left to draw", "poison": "poison", "commander_damage": "commander damage",
	"conceded": "gave up", "effect": "a card said so",
}


## "You win!", for the end of the game.
static func result(game: TableGame) -> String:
	var result: Variant = game.state.view.result
	if not result is Dictionary:
		return "The game is a draw."
	return "You win!" if result.won == game.seat and not game.is_bot(game.seat) else "%s wins." % game.state.names[result.won]


## Said when a turn begins that we play, or that is ours. Otherwise nothing.
static func new_turn(game: TableGame, player: int) -> String:
	var by: Variant = game.state.view.players[player].get("controlled_by")
	if player == game.seat:
		return "Your turn" if by == null else "%s plays your turn" % game.state.names[by]
	return "You play %s's turn" % game.state.names[player] if by == game.seat else ""


## What stands on the button that begins a fight.
static func fight_button(game: TableGame) -> String:
	var fighting := fighters(game.state.view, game.whose()) + game.fight.size()
	if TableGame.kind_of(game.state.decision) == "declare_attackers":
		return "Attack with %d" % fighting if fighting else "No attack"
	return "Block with %d" % fighting if fighting else "No blocks"


## Whether this ends a fight without having taken part in it, or leaves the companion or a conspiracy at home.
## That should not happen by accident.
static func gives_up(game: TableGame, option: Dictionary) -> bool:
	if TableGame.kind_of(game.state.decision) in ["companion", "conspiracy"]:
		return TableGame.choice_of(option) == "done"
	return TableGame.choice_of(option) == "done" and TableGame.kind_of(game.state.decision) in FightPlan.KINDS \
		and fighters(game.state.view, game.whose()) + game.fight.size() == 0


static func question(game: TableGame) -> String:
	var whose := game.whose()
	return _question(game, whose) if whose == game.seat else "You decide for %s. %s" % [game.state.names[whose], _question(game, whose)]


static func _question(game: TableGame, me: int) -> String:
	var view: Dictionary = game.state.view
	var decision: Dictionary = game.state.decision
	var your := "your" if me == game.seat else "their"
	match TableGame.kind_of(decision):
		"priority":
			if view.stack and view.stack[-1].controller != me:
				return "%s is using %s. %sRespond?" % [game.state.names[view.stack[-1].controller], view.stack[-1].name, outlook(game, me)]
			var turn: String = "%s's turn. " % game.state.names[view.active] if view.active != me else "Your move. " if me == game.seat else ""
			var lost := game.fleeting_mana()
			if lost:
				return turn + Signs.text("%s %s floating. What you don't use is lost after this step." % ["You have" if me == game.seat else "They have", mana(lost)])
			# At a stop, or with full control.
			if decision.options.all(func(o: Dictionary) -> bool: return TableGame.choice_of(o) == "pass"):
				if view.active == me and me == game.seat and view.step == "postcombat_main":
					return "You can use nothing now. End your turn when you are ready."
				var step: String = Stops.NAMES.get(Stops.SHARES.get(view.step, view.step), view.step).to_lower()
				return "%s turn, %s. You can use nothing now." % ["Your" if view.active == me and me == game.seat else "%s's" % game.state.names[view.active], step]
			var moment: String = IN_COMBAT[view.step][0] + " " if _fights(view) and not view.stack else ""
			return turn + moment + outlook(game, me) + "Click or drag a glowing card to use it."
		"declare_attackers":
			return _attack_question(game, your)
		"declare_blockers":
			return _block_question(game, me)
		"form_bands":
			return "Do some attack as a band? Whoever blocks one of them blocks them all. Click a creature, or drag it onto another one."
		"mulligan", "to_bottom" when game.mulligan.is_on():
			return mulligan_question(game.mulligan)
		"mulligan":
			var cost := game.mulligan.need
			if not cost and game.mulligan.next_is_free:
				return "Keep this hand? Your first mulligan is free."
			return "Keep this hand? %s." % ("One of its cards then goes to the bottom of %s library" % your if cost == 1 else "%s of its cards then go to the bottom of %s library" % [counted_word(cost), your]) if cost else "Keep this hand?"
		"choose":
			var card := game.permanent(TableGame.details_of(decision).get("source", -1))
			if card and "battle" in card.now.types and card.get("protector") == null:
				return "Who protects %s? Everyone else can attack it." % card.now.name
		"may", "may_pay":
			# What the ability says, if the engine only names the card. It usually tells what would happen: "Healer: gain 1 life?"
			var one := game.asks_again()
			var asked := game.with_names(decision.question).trim_prefix("For %s: " % game.state.names[me])
			if one.get("text") and not asked.begins_with("%s: " % one.name):
				return Signs.text("%s\n%s" % [asked, game.with_names(one.text)])
		"to_bottom", "to_graveyard", "order_top" when game.order.is_on():
			return "%s. %s" % [order_title(game.order), order_hint(game.order)]
		"choose_pile":
			# The engine names all the cards, but they are on the screen.
			return game.with_names(decision.question).get_slice(": ", 0).trim_suffix("?") + "?"
	return Signs.text(game.with_names(decision.question).trim_prefix("For %s: " % game.state.names[me]))


static func mulligan_question(plan: MulliganPlan) -> String:
	if plan.need == 1:
		return "Click the card that goes to the bottom of your library." if plan.chosen.is_empty() else "Click the card again to take it back, or another one instead."
	var lowest := " The last one ends up lowest."
	return "%d of %d cards for the bottom of your library. Click a card to choose it, and again to take it back.%s" % [plan.chosen.size(), plan.need, lowest]


## "Two", for the beginning of a sentence.
static func counted_word(number: int) -> String:
	return ["None", "One", "Two", "Three", "Four", "Five", "Six", "Seven"][number] if number < 8 else str(number)


## What the player does who puts cards back, in few words.
static func order_title(plan: OrderPlan) -> String:
	match plan.kind:
		"to_bottom":
			return "Scry %d" % plan.size()
		"to_graveyard":
			return "Surveil %d" % plan.size()
	return "Put them on the bottom in any order" if plan.to_the_bottom else "Put them back in any order"


static func order_hint(plan: OrderPlan) -> String:
	if not plan.has_two_sides():
		return "Drag the cards into the order you want, or click one to put it first."
	var where := "to the bottom" if plan.kind == "to_bottom" else "into the graveyard"
	if plan.size() == 1:
		return "Leave the card on top, or click it to put it %s." % where
	return "Drag the cards into the order you want. Click one to put it %s, or back." % where


## The names of the places where cards can go. `whose` is whoever owns them, or "" for the player.
static func order_sides(plan: OrderPlan, whose: String) -> PackedStringArray:
	var of := "your" if whose == "" else whose + "'s"
	var out := PackedStringArray([("Bottom of %s library" if plan.to_the_bottom else "Top of %s library") % of])
	if plan.kind == "to_bottom":
		out.append("Bottom of %s library" % of)
	elif plan.kind == "to_graveyard":
		out.append("Your graveyard" if whose == "" else of + " graveyard")
	return out


## What stands under the card at this place of a side with so many cards.
static func order_place(plan: OrderPlan, at: int, count: int, goes_away: bool, own: bool) -> String:
	if goes_away:
		return "Lowest" if plan.kind == "to_bottom" and count > 1 and at == count - 1 else ""
	if not plan.to_the_bottom:
		return "1st" if at == 0 and count > 5 else ("You draw it first" if own else "Drawn first") if at == 0 else {1: "2nd", 2: "3rd"}.get(at, "%dth" % (at + 1))
	return "" if count < 2 else "Highest" if at == 0 else "Lowest" if at == count - 1 else ""


## What comes of several spells that answer each other, for the lowest one of this player, or for the first one.
static func outlook(game: TableGame, me: int) -> String:
	var stack: Array = game.state.view.stack
	if stack.size() < 2 or not Forecast.matters(game.state.view):
		return ""
	var mine: Array = stack.filter(func(i: Dictionary) -> bool: return i.controller == me)
	var item: Dictionary = mine[0] if mine else stack[0]
	var what: String = {Forecast.RESOLVES: "resolves", Forecast.COUNTERED: "is countered", Forecast.NO_TARGET: "has no target any more"}.get(Forecast.of(game.state.view).get(item.id), "")
	return "If nobody answers, %s %s %s. " % ["your" if mine else game.state.names[item.controller] + "'s", item.name, what] if what else ""


static func _attack_question(game: TableGame, your: String) -> String:
	var plan := game.fight
	if plan.note:
		return plan.note
	if plan.picked:
		var where := "a player" if plan.targets().all(func(t: Dictionary) -> bool: return t.has("player")) else "a player, or a card that glows"
		if not plan.may_end and plan.size() == 0 and plan.rest().is_empty() and plan.picked.size() == 1:
			return "%s has to attack. Click %s." % [_name(game, plan.picked[0]), where]
		return "Whom %s attack? Click %s." % ["does " + _name(game, plan.picked[0]) if plan.picked.size() == 1 else "do these %d" % plan.picked.size(), where]
	if plan.size():
		return "%s\nClick a creature to change it." % "\n".join(attacks_told(game) + foreseen(game))
	var must := "" if plan.may_end else "Somebody has to attack this time. "
	if plan.everybody().size() > 1:
		return must + "Click one or more of %s creatures, and then whom they attack." % your
	return must + "Click %s creatures to attack." % your


static func _block_question(game: TableGame, me: int) -> String:
	var plan := game.fight
	if plan.note:
		return plan.note
	if plan.picked:
		return "Which attacker %s block?" % ("does " + _name(game, plan.picked[0]) if plan.picked.size() == 1 else "do these %d" % plan.picked.size())
	var after := "Click a creature to change it." if plan.size() else "Click a creature to block with."
	return "%s\n%s" % ["\n".join(attacks_told(game, me) + foreseen(game)), after]


## Who is attacked now or by the plan: {target: [how many attack it, their damage, how many of them are blocked]}.
## Those that are blocked do no damage here.
static func attacks(game: TableGame) -> Dictionary:
	var by := {}
	for a: Dictionary in game.fight.combat(game.state.view.combat):
		var sum: Array = by.get_or_add(a.defender, [0, 0, 0])
		sum[0] += 1
		if a.blockers or a.get("blocked", false):
			sum[2] += 1
			continue
		var now: Dictionary = game.permanent(a.attacker).get("now", {})
		if now.get("power") != null:
			sum[1] += maxi(0, now.power) * (2 if "double_strike" in now.get("keywords", []) else 1)
	return by


## What stands above somebody who is attacked, for what `attacks` says about them.
static func coming(sum: Array) -> String:
	var how := _creatures(sum[0]) if sum[2] == 0 else "%d of %d blocked" % [sum[2], sum[0]]
	return "%d damage\n%s" % [sum[1], how]


## What stands above everybody who is attacked, and above whoever gains or loses life in the fight: {target: words}. Where the
## engine has foreseen the fight, it is what becomes of them.
static func over_players(game: TableGame) -> Dictionary:
	var out := {}
	var by := attacks(game)
	for target: Dictionary in by:
		var after := foreseen_for(game, target)
		out[target] = coming(by[target]) if after.is_empty() else ending(after, game.state.view.players[target.player])
	for after: Dictionary in game.outcome.get("players", []):
		if not out.has({"player": after.player}):
			out[{"player": after.player}] = ending(after, game.state.view.players[after.player])
	return out


## What the engine foresees for this player: {player, damage, life, poison, lost}. Nothing for a permanent, or if it does not say.
static func foreseen_for(game: TableGame, target: Dictionary) -> Dictionary:
	if not target.has("player") or game.outcome.is_empty():
		return {}
	for one: Dictionary in game.outcome.players:
		if one.player == target.player:
			return one
	var now: Dictionary = game.state.view.players[target.player]
	return {"player": target.player, "damage": 0, "life": now.life, "poison": now.get("poison", 0), "lost": false}


## What becomes of a player in a fight, in two short lines.
static func ending(after: Dictionary, now: Dictionary) -> String:
	var lines := PackedStringArray()
	if after.damage or after.life == now.life:
		lines.append("%d damage" % after.damage if after.damage else "no damage")
	if after.lost:
		lines.append("loses the game")
	elif after.poison != now.get("poison", 0):
		lines.append("%d → %d poison" % [now.get("poison", 0), after.poison])
	elif after.life != now.life:
		lines.append("%d → %d life" % [now.life, after.life])
	return "\n".join(lines)


## What the engine foresees for the creatures in a fight, in a sentence for each who loses some.
static func foreseen(game: TableGame) -> PackedStringArray:
	var out := PackedStringArray()
	if game.outcome.is_empty():
		return out
	var gone := {}  # seat: names
	for id: int in game.outcome.gone:
		var card := game.permanent(id)
		if card:
			gone.get_or_add(card.now.controller, []).append_array(_names(game, [id]))
	for seat: int in gone:
		out.append("%s %s." % ["You lose" if seat == game.seat else "%s loses" % game.state.names[seat], _some(gone[seat])])
	if game.outcome.may_go:
		out.append("%s may die." % _some(_names(game, game.outcome.may_go)))
	if game.outcome.at_risk:
		out.append("If blocked, %s could die." % _some(_names(game, game.outcome.at_risk)))
	if game.outcome.unsure:
		out.append("A trigger may still change this.")
	return out


static func _names(game: TableGame, ids: Array) -> Array:
	return ids.map(func(id: int) -> String: return _name(game, id) if _name(game, id) else "a face-down card")


## Two names, or how often there is the same one, or only how many they are.
static func _some(names: Array) -> String:
	if names.size() > 1 and names.count(names[0]) == names.size():
		return "%d × %s" % [names.size(), names[0]]
	return " and ".join(PackedStringArray(names)) if names.size() < 3 else "%d creatures" % names.size()


## The same for one card, while somebody reads it, or "".
static func doom(game: TableGame, id: int) -> String:
	if id in game.outcome.get("gone", []):
		return "As it stands, it does not survive this fight."
	if id in game.outcome.get("may_go", []):
		return "As it stands, it may die in this fight."
	return "Somebody could block and kill it." if id in game.outcome.get("at_risk", []) else ""


## Who attacks whom with how much, a sentence for each who is attacked, or only for `one` of the players and what
## they protect. What is blocked does not count.
static func attacks_told(game: TableGame, one := -1) -> PackedStringArray:
	var out := PackedStringArray()
	var view: Dictionary = game.state.view
	var by := attacks(game)
	for target: Dictionary in by:
		var card := game.permanent(target.object) if target.has("object") else {}
		if one >= 0 and target != {"player": one} and (card.is_empty() or TableLayout.side_of(card) != one):
			continue
		var whom: String = "you" if target == {"player": game.seat} else game.name_of(target)
		var sum: Array = by[target]
		var damage := "%d damage" % foreseen_for(game, target).get("damage", sum[1])
		if one < 0:
			out.append("%s: %s, %s" % [whom, _creatures(sum[0]), damage])
		elif sum[2]:
			out.append("%s hits %s with %s, %d of %d blocked" % [game.state.names[view.active], whom, damage, sum[2], sum[0]])
		else:
			out.append("%s attacks %s: %s, %s" % [game.state.names[view.active], whom, _creatures(sum[0]), damage])
	return out


static func _creatures(count: int) -> String:
	return "1 creature" if count == 1 else "%d creatures" % count


static func needs_more(game: TableGame, attacker: int) -> String:
	for a: Dictionary in game.state.view.combat:
		if a.attacker == attacker and a.get("min_blockers", 1) > 1:
			return "%s can only be blocked by %d or more creatures together." % [_name(game, attacker), a.min_blockers]
	return "%s can only be blocked by more creatures together." % _name(game, attacker)


## Why a fight cannot begin as it was planned: some cannot join it, some can do more, or somebody has to do more.
static func unfinished(game: TableGame, left_out: Array[int], again: Array) -> String:
	var plan := game.fight
	var verb := "attack" if plan.attacks() else "block"
	var called := func(ids: Array) -> String: return " and ".join(PackedStringArray(ids.map(func(id: int) -> String: return _name(game, id))))
	if left_out:
		return "%s cannot %s like this together with the others." % [called.call(left_out), verb]
	if again and plan.may_end:
		return "%s can %s one more, if you like." % [called.call(again), verb]
	var whom := plan.everybody()
	if not plan.attacks() and whom.size() == 1:
		for a: Dictionary in game.state.view.combat:
			if {"object": a.attacker} == whom[0] and a.blockers:
				return needs_more(game, a.attacker)
	return "%s has to %s if possible." % [called.call(plan.rest() + plan.picked).replace(" and ", " or "), verb]


## What stands on the button for somebody or something to attack.
static func target(game: TableGame, target: Dictionary) -> String:
	var card := game.permanent(target.get("object", -1))
	if not card:
		return game.name_of(target)
	var words := "%s %s" % [card.now.name, strength(card)]
	return words if game.state.names.size() == 2 else "%s (%s)" % [words, game.state.names[TableLayout.side_of(card)]]


static func _name(game: TableGame, id: int) -> String:
	return game.permanent(id).get("now", {}).get("name", "?")


## The names of the others in its band.
static func mates(game: TableGame, id: int) -> Array:
	return TableGame.band_of(game.state.view, id).filter(func(other: int) -> bool: return other != id).map(func(other: int) -> String: return _name(game, other))


## What a player rolled. The planar die has no numbers.
static func roll(about: Dictionary) -> String:
	if about.get("planar"):
		return "rolls the planar die"
	return ("rolls %d to visit" if about.get("visit") else "rolls %d") % about.result


## How a coin fell. Some are only about heads and tails.
static func flip(about: Dictionary) -> String:
	if about.get("uncalled"):
		return "heads" if about.won else "tails"
	return "wins the flip" if about.won else "loses the flip"


## Where a card comes from that one may play although it is not in the own hand, in short words for the card.
static func comes_from(game: TableGame, card: Dictionary) -> String:
	var zone: String = {"library": "Library", "hand": "Hand", "outside": "Sideboard"}.get(card.get("zone"), "Elsewhere")
	return zone if card.owner == game.whose() else "%s's\n%s" % [game.state.names[card.owner], zone.to_lower()]


## What these cards have in common that somebody may look at.
static func shown(game: TableGame, seen: Array) -> String:
	var owner: int = seen[0].get("owner", -1)
	var zone: String = seen[0].get("zone", "")
	if seen.any(func(c: Dictionary) -> bool: return c.get("owner", -1) != owner or c.get("zone", "") != zone) or zone not in ["library", "hand"]:
		return "Shown to you"
	var whose: String = "your" if owner == game.seat else "%s's" % game.state.names[owner]
	return "On top of %s library" % whose if zone == "library" and seen.size() == 1 else "From %s %s" % [whose, zone]


static func pile_title(number: int) -> String:
	return ["First pile", "Second pile"][number]


## "1:05 min" or "52 seconds"
static func time(seconds: int) -> String:
	return "%d:%02d min" % [seconds / 60, seconds % 60] if seconds >= 60 else "1 second" if seconds == 1 else "%d seconds" % seconds


static func counted(cards: int) -> String:
	return "1 card" if cards == 1 else "%d cards" % cards


## The name of the creature that this one is paired with, or "".
static func partner(game: TableGame, card: Dictionary) -> String:
	var other: Variant = card.get("paired_with")
	return _name(game, other) if other != null else ""


## "2, 4 or 6", the numbers that are lit up on an Attraction.
static func lights(card: Dictionary, last := " or ") -> String:
	var all := PackedStringArray((card.get("lights", []) as Array).map(func(n: int) -> String: return str(n)))
	return all[0] if all.size() == 1 else ", ".join(all.slice(0, -1)) + last + all[-1] if all else ""


## What a sticker is, without what it costs.
static func sticker_words(sticker: Dictionary) -> String:
	match sticker.kind:
		"name":
			return "the word “%s”" % sticker.text
		"art":
			return "picture %d of %s" % [sticker.number + 1, sticker.sheet]
	return sticker.text


## The same with its price.
static func sticker_offer(sticker: Dictionary) -> String:
	var price := " (1 ticket)" if sticker.cost == 1 else " (%d tickets)" % sticker.cost if sticker.cost else ""
	return title(sticker_words(sticker)) + price


## What is special about a permanent now, beyond its own words. `me` is the seat that reads it, `band` holds
## the names of those it attacks with, and `partner_name` that of the creature it is paired with. `lies` if it is on the
## battlefield: the engine calls cards in a hand sick too.
static func about(card: Dictionary, names: Array, me: int, band := [], partner_name := "", lies := false) -> PackedStringArray:
	var out := PackedStringArray()
	if lies and has_summoning_sickness(card):
		out.append("Summoning sickness: it came this turn, so it cannot attack or tap for its own abilities yet.")
	if band:
		out.append("In a band with %s: whoever blocks one of them blocks them all." % " and ".join(band))
	if partner_name:
		out.append("Paired with %s, for as long as both stay with the same player." % partner_name)
	if card.get("lights"):
		out.append("Visited when the die shows %s." % lights(card))
	if card.get("stickers"):
		out.append("Stickers: %s" % ", ".join(PackedStringArray((card.stickers as Array).map(sticker_words))))
	if card.has("phased_out"):
		out.append("Phased out: for now it is as if it were not there.")
	var protector: Variant = card.get("protector")
	if protector != null:
		out.append("You protect it. The others can attack it." if protector == me else "%s protects it. You can attack it." % names[protector])
		if "Siege" in card.now.get("subtypes", []):
			var whose: int = card.now.controller
			out.append("Once its defense is gone, %s may cast its other side." % ("you" if whose == me else names[whose]))
	return out


## Everything to be known about a card, for reading it beside its picture. `game` can be null if nobody plays yet. With
## its definition, `printed`, this also says what it gained and lost.
static func all_about(game: TableGame, card: Dictionary, me: int, printed := {}) -> String:
	var lines := PackedStringArray()
	var now: Dictionary = card.now
	var lies: bool = game != null and card in game.state.view.battlefield
	if now.name == "" and card.get("known_as"):
		lines.append(card.known_as)
	else:
		lines.append(now.name if now.name else "A face-down card")
		var strong := strength(card)
		lines.append(card.kind if card.has("says") else type_line(now, card.token) + ("   " + strong if strong else ""))
		if lies and card.damage and "creature" in now.types:
			lines.append("%d damage on it so far. Its toughness is %s." % [card.damage, now.toughness])
		lines.append_array(about(card, game.state.names if game else [], me, mates(game, card.get("id", -1)) if game else [], partner(game, card) if game else "", lies))
		if lies and doom(game, card.id):
			lines.append(doom(game, card.id))
		# What an ability does is all that its picture says.
		if card.text and not card.has("says"):
			lines.append(rules(card.text))
	var gained := Gained.words(card, printed)
	if gained:
		lines.append("Now: " + ", ".join(gained))
	var lost := Gained.lost(card, printed) if lies else PackedStringArray()
	if lost:
		lines.append("Now without: " + ", ".join(lost))
	for kind: String in card.counters:
		if kind not in ["loyalty", "defense"]:  # they stand behind the types
			lines.append("%d × %s counter" % [card.counters[kind], kind])
	return Signs.text("\n".join(lines))


## The same in a few words, for writing them on the card.
static func notes(card: Dictionary, with_damage := true) -> PackedStringArray:
	var out := PackedStringArray()
	if card.damage and with_damage:
		out.append("%d damage" % card.damage)
	for kind: String in card.counters:
		if kind not in ["loyalty", "defense"]:
			out.append("%d × %s" % [card.counters[kind], kind])
	if card.get("lights"):
		out.append("Visit on\n" + lights(card, ", "))
	if card.get("stickers"):
		out.append("1 sticker" if card.stickers.size() == 1 else "%d stickers" % card.stickers.size())
	return out


## How many creatures of this seat attack or block.
static func fighters(view: Dictionary, seat: int) -> int:
	var count := 0
	for c: Dictionary in view.battlefield:
		if c.now.controller != seat:
			continue
		for a: Dictionary in view.combat:
			if a.attacker == c.id or c.id in a.blockers:
				count += 1
				break
	return count


## The two sides or halves of a card have lines of their own.
static func rules(text: String) -> String:
	return text.replace(" // ", "\n")


## What one ability does, without the rest of its card. `played` is on the stack or being announced, and `printed` is the
## definition of its card. Of several modes there are only those that were chosen, or all with their numbers while the
## player is `choosing`.
static func ability(played: Dictionary, printed: Dictionary, choosing := false) -> String:
	if not played.get("own_text"):
		return rules(played.get("text", ""))
	var words: String = played.own_text
	var chosen := _modes_of(played, printed)
	var found := RegEx.create_from_string("(?i)\\bchoose [^:.]*: ").search(words) if chosen or choosing else null
	if not found:
		return words
	# The engine says "choose 1: this; or that."
	var modes := words.substr(found.get_end()).trim_suffix(".").split("; or ")
	if choosing:
		return words.left(found.get_end() - 1) + "".join(PackedStringArray(range(modes.size()).map(func(i: int) -> String: return "\n%d. %s." % [i + 1, modes[i]])))
	if chosen.max() >= modes.size():
		return words
	var start := words.left(found.get_start())
	if chosen.size() == 1:
		return start + modes[chosen[0]] + "."
	return start.strip_edges() + "".join(PackedStringArray(chosen.map(func(i: int) -> String: return "\n• %s." % modes[i])))


## Which of its modes were chosen, by their numbers, or nothing if it has none or that is not known.
static func _modes_of(played: Dictionary, printed: Dictionary) -> Array:
	if played.has("modes"):
		return played.modes
	# On the stack there is only what they do.
	for one: Dictionary in printed.get("abilities", []):
		var body: Dictionary = one.get("triggered", one.get("activated", {})).get("do", {})
		var modes: Array = body.get("modes", []).map(func(mode: Dictionary) -> Array: return mode.effects)
		var out: Array = played.get("parts", []).map(func(part: Dictionary) -> int: return modes.find(part.effects))
		# What happens with every mode comes first.
		if out and out[0] == -1:
			out.pop_front()
		if out and not -1 in out:
			return out
	return []


static func type_line(now: Dictionary, token := false) -> String:
	var left: Array = (now.get("supertypes", []) + now.get("types", [])).map(title)
	var line := ("Token " if token else "") + " ".join(PackedStringArray(left))
	var right: Array = now.get("subtypes", [])
	return line + (" – " + " ".join(PackedStringArray(right)) if right else "")


static func has_summoning_sickness(card: Dictionary) -> bool:
	return card.sick and "creature" in card.now.types and "haste" not in card.now.keywords


static func strength(card: Dictionary) -> String:
	var now: Dictionary = card.now
	var out := PackedStringArray()
	if "creature" in now.types:
		out.append("%s/%s" % [now.power, now.toughness])
	if "planeswalker" in now.types and card.counters.has("loyalty"):
		out.append("♦%s" % card.counters.loyalty)
	if "battle" in now.types and card.counters.has("defense"):
		out.append("▼%s" % card.counters.defense)
	return " ".join(out)


## The strength as it stands on a card on the table: what is left after damage, in one or two parts with another color each,
## as [words, 1 if that is more than what is printed on it, or -1 if it is less, or 0].
static func shown_strength(card: Dictionary, printed: String) -> Array:
	var whole := strength(card)
	if not whole:
		return []
	var now: Dictionary = card.now
	if "creature" not in now.types or now.power == null:
		return [[whole, 0 if whole == printed else 1]]
	var usual := printed.get_slice(" ", 0).split("/")
	var left: int = now.toughness - card.damage
	# Nothing can be said about "*".
	var power := signi(now.power - usual[0].to_int()) if usual.size() == 2 and usual[0].is_valid_int() else 0
	var toughness := -1 if card.damage else signi(left - usual[1].to_int()) if usual.size() == 2 and usual[1].is_valid_int() else 0
	var rest := whole.trim_prefix("%s/%s" % [now.power, now.toughness])
	if power == toughness:
		return [["%s/%s%s" % [now.power, left, rest], power]]
	return [["%s/" % now.power, power], ["%s%s" % [left, rest], toughness]]


## The same for a card that is not in play, from the engine's definition of it.
static func printed_strength(printed: Dictionary) -> String:
	if printed.get("power") != null:
		return "%s/%s" % [printed.power, printed.toughness]
	if printed.get("loyalty") != null:
		return "♦%s" % printed.loyalty
	return "▼%s" % printed.defense if printed.get("defense") != null else ""
