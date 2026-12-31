class_name CardBook
extends RefCounted
## The engine's definitions of the cards, by the numbers that its messages use.

var _engine: RefCounted
var _names: PackedStringArray
var _known := {}


func _init(engine: RefCounted) -> void:
	_engine = engine
	_names = engine.card_names()


## The highest bits say which face is up: 0 is the card itself, 1 the first of its `faces`.
func definition(number: int) -> Dictionary:
	var at := number & 0xfffffff
	# The last sixteen numbers stand for face-down cards.
	if at >= 0xffffff0 or at >= _names.size():
		return {"name": "", "types": ["creature"], "power": 2, "toughness": 2, "text": "Face down."}
	if not _known.has(at):
		_known[at] = _engine.card(_names[at])
	var card: Dictionary = _known[at]
	var faces: Variant = card.get("faces")
	var side := number >> 28
	return faces[side - 1] if side > 0 and faces and side <= faces.size() else card
