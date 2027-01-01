class_name DeckBuilder
## Changes decks in the shape of the engine: {main: [[name, count]], commanders: [name], sideboard: ...}.

## What the parts of a deck are called, for people and in the engine.
const PARTS := [["Commander", "commanders"], ["Deck", "main"], ["Sideboard", "sideboard"], ["Attractions", "attractions"], ["Stickers", "stickers"]]


## How often a card is in the deck itself, as a commander or not.
static func count(deck: Dictionary, name: String) -> int:
	var out := int(name in deck.commanders)
	for line: Array in deck.main:
		out += int(line[1]) if line[0] == name else 0
	return out


static func size(deck: Dictionary) -> int:
	return deck.main.reduce(func(sum: int, line: Array) -> int: return sum + int(line[1]), deck.commanders.size())


static func add(deck: Dictionary, name: String) -> void:
	for line: Array in deck.main:
		if line[0] == name:
			line[1] += 1
			return
	deck.main.append([name, 1])


## One less of it. The commander is the last to go.
static func take(deck: Dictionary, name: String) -> void:
	for line: Array in deck.main:
		if line[0] == name:
			line[1] -= 1
			if line[1] <= 0:
				deck.main.erase(line)
			return
	deck.commanders.erase(name)


## This card leads the deck now. Who did so before is an ordinary card of it.
static func lead(deck: Dictionary, name: String) -> void:
	if name in deck.commanders:
		return
	for other: String in deck.commanders.duplicate():
		deck.commanders.erase(other)
		add(deck, other)
	if count(deck, name):
		take(deck, name)
	deck.commanders.append(name)
