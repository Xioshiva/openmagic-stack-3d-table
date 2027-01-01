class_name CardPack3D
extends RefCounted
## A set of cards to play with, and ready decks for it. To add your own, extend this class
## and put it into `all`.

var name := ""
var credit := "Unofficial fan project, not affiliated with Wizards of the Coast."
## Deck lists by name, one card per line.
var decks := {}
## The same for formats where every deck has a commander.
var commander_decks := {}
## Whether pictures of these cards can be looked up while playing, see pictures.gd.
var has_pictures := false
## Which printing to show where the usual one looks out of place: a set code by card name.
var printings := {}


## Tells the engine which cards to use.
func load_into(_engine: RefCounted) -> void:
	pass


## The ready decks for a format of the engine.
func decks_for(format: Dictionary) -> Dictionary:
	return commander_decks if format.get("commander", false) else decks


static func all() -> Array[CardPack3D]:
	return [RealPack.new(), StarterPack.new()]


## The engine's own cards.
class StarterPack extends CardPack3D:
	func _init() -> void:
		name = "Starter set (original cards, no pictures)"
		decks = Decks.STARTER
		commander_decks = Decks.STARTER_COMMANDER

	func load_into(engine: RefCounted) -> void:
		engine.use_starter_cards()


## Real Magic cards. The project holds only names and rules for the engine; the player's
## computer gets the pictures from Scryfall.
class RealPack extends CardPack3D:
	func _init() -> void:
		name = "Real Magic cards, with pictures"
		credit = "Card names and pictures belong to Wizards of the Coast. Pictures come from Scryfall. This is an unofficial fan project, not approved by either."
		decks = Decks.REAL
		commander_decks = Decks.REAL_COMMANDER
		has_pictures = true
		printings = Decks.PRINTINGS

	func load_into(engine: RefCounted) -> void:
		engine.use_real_cards()
