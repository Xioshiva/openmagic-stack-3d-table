class_name Keywords
extends RefCounted
## What the short words on cards mean, for players who do not know them yet. All of it is in our own words.

## What a card can have. The engine explains all that are not here, see `learn`.
const ABILITIES := {
	"flying": "Only creatures with flying or reach can block it.",
	"reach": "It can block creatures with flying.",
	"first_strike": "It deals its combat damage first. What dies from that deals none back.",
	"double_strike": "It deals its combat damage twice: once first, and once together with everybody else.",
	"trample": "When it is blocked, the damage that its blockers don't need goes on to whom it attacks.",
	"vigilance": "It doesn't tap when it attacks, so it can block in the next turn of the others.",
	"haste": "It can attack and use its tap abilities in the turn it comes.",
	"deathtouch": "Any damage it deals to a creature kills that creature.",
	"lifelink": "You gain as much life as it deals damage.",
	"menace": "One creature alone can't block it. It takes two or more.",
	"defender": "It can't attack.",
	"flash": "You can cast it whenever you could cast an instant, also in the turns of the others.",
	"hexproof": "Opponents can't choose it as a target.",
	"hexproof_from": "Opponents can't choose it as a target of some spells and abilities.",
	"shroud": "Nobody can choose it as a target, not even you.",
	"indestructible": "Damage and effects that say \"destroy\" don't kill it. It can still be sacrificed or exiled.",
	"prowess": "Each time you cast a spell that is no creature, it gets +1/+1 until the turn ends.",
	"protection": "What it is protected from can't damage it, block it, target it or be attached to it.",
	"ward": "An opponent who targets it has to pay this, or their spell or ability is countered.",
	"equip": "Pay this to put it on one of your creatures. Only in your main phase, while nothing waits to happen.",
	"cycling": "Pay this and throw the card away to draw another one.",
	"wither": "Its damage to creatures stays on them as -1/-1 counters.",
	"infect": "Creatures get its damage as -1/-1 counters, and players as poison. Ten poison lose the game.",
	"toxic": "A player it hits also gets this much poison. Ten poison lose the game.",
	"morph": "You can cast it face down as a 2/2 for three mana, and turn it up later for this cost.",
	"megamorph": "You can cast it face down as a 2/2 for three mana. Turning it up for this cost also gives it a +1/+1 counter.",
	"disguise": "You can cast it face down as a 2/2 with ward {2} for three mana, and turn it up later for this cost.",
	"crew": "Tap your creatures with this much power together, and it is a creature until the turn ends.",
	"saddle": "Tap your other creatures with this much power together, and it is saddled until the turn ends.",
	"convoke": "Your creatures can help to pay for it: each one you tap pays for one mana.",
	"improvise": "Your artifacts can help to pay for it: each one you tap pays {1}.",
	"delve": "Each card you exile from your graveyard pays {1} of its cost.",
	"daybound": "It turns over when it becomes night, and back when it becomes day.",
	"nightbound": "It turns over when it becomes day.",
	"ascend": "Once you have ten permanents, you have the city's blessing for the rest of the game.",
	"banding": "It can attack together with others as a band. Whoever blocks one of them blocks them all.",
}
## What a card tells somebody to do. These only stand in its text.
const ACTIONS := {
	"scry": "Look at that many cards on top of your library. Put any of them on the bottom, and the rest back in any order.",
	"surveil": "Look at that many cards on top of your library. Put any of them into your graveyard, and the rest back in any order.",
	"mill": "Put that many cards from the top of a library into the graveyard.",
	"mills": "Puts that many cards from the top of their library into their graveyard.",
	"fight": "Two creatures deal damage to each other, as much as their power.",
	"fights": "Two creatures deal damage to each other, as much as their power.",
	"exile": "Put it aside, out of the game. It doesn't come back unless a card says so.",
	"sacrifice": "Put one of your own permanents into the graveyard. Nothing can save it from that.",
	"proliferate": "Choose any players and permanents that have counters. Each gets one more of each kind.",
	"goad": "It has to attack in its next combat, and somebody else than you if it can.",
	"goaded": "It has to attack in its next combat, and somebody else than whoever goaded it if it can.",
}
## The same words for things that a card mentions: what it makes.
const THINGS := {
	"Treasure": "An artifact that you can tap and sacrifice for one mana of any colour.",
	"Food": "An artifact: pay {2}, tap and sacrifice it to gain 3 life.",
	"Clue": "An artifact: pay {2} and sacrifice it to draw a card.",
	"Blood": "An artifact: pay {1}, tap it, throw a card away and sacrifice it to draw a card.",
}
## More would push the card itself from the screen.
const MOST := 4

## What the engine says about its keywords: {name: text}
static var _more := {}


## Takes over the explanations of the engine. An older library has none.
static func learn(engine: Object) -> void:
	if engine and engine.has_method("keywords"):
		_more = engine.call("keywords")


## What the words on this card mean: [[the word, what it means]], first those for what it can do.
static func of(card: Dictionary) -> Array:
	var out := []
	for one: Variant in card.now.get("keywords", []):
		var name := TableGame.choice_of({"choice": one})
		var text: String = ABILITIES.get(name, _more.get(name, ""))
		if text and not out.any(func(other: Array) -> bool: return other[0] == _title(name)):
			out.append([_title(name), text])
	var words: String = card.get("text", "") if card.get("text") else ""
	for list: Dictionary in [ABILITIES, ACTIONS, THINGS]:
		for name: String in list:
			var title := _title(name)
			if not out.any(func(other: Array) -> bool: return other[0] == title) and _says(words, name.replace("_", " ")):
				out.append([title, list[name]])
	return out.slice(0, MOST)


## The same as lines to read.
static func lines(card: Dictionary) -> PackedStringArray:
	return PackedStringArray(of(card).map(func(one: Array) -> String: return Signs.text("%s: %s" % one)))


static func _title(name: String) -> String:
	return name.replace("_", " ").left(1).to_upper() + name.replace("_", " ").substr(1)


## Whether the text has this word, and not only as a part of another one.
static func _says(text: String, word: String) -> bool:
	var at := text.findn(word)
	while at >= 0:
		var before := text.substr(at - 1, 1) if at > 0 else " "
		var after := text.substr(at + word.length(), 1)
		if not _is_letter(before) and not _is_letter(after):
			return true
		at = text.findn(word, at + 1)
	return false


static func _is_letter(one: String) -> bool:
	return one.to_lower() != one.to_upper() or one == "-" or one == "'"
