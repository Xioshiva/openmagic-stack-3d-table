class_name FightSigns
extends Node3D
## Marks on the cards what the engine foresees for a fight, see TableGame.outcome: a skull on whatever is gone after it, and
## an empty one on what could be.

enum {NONE, RISK, DIES}

const DRAWINGS := {RISK: "mark_risk", DIES: "mark_dies"}
## As high and wide as this part of a card's width.
const SIZES := {RISK: 0.46, DIES: 0.64}
const DOTS := 128

var _signs := {}  # id: [Sprite3D, one of the above]


## {id: one of the above}
static func of(outcome: Dictionary) -> Dictionary:
	var out := {}
	for id: int in outcome.get("at_risk", []) + outcome.get("may_go", []):
		out[id] = RISK
	for id: int in outcome.get("gone", []):
		out[id] = DIES
	return out


## `cards` has the card for every id.
func show_for(outcome: Dictionary, cards: Dictionary) -> void:
	var now := of(outcome)
	for id: int in _signs.keys():
		if now.get(id) != _signs[id][1] or not cards.has(id):
			_signs[id][0].queue_free()
			_signs.erase(id)
	for id: int in now:
		if cards.has(id) and not _signs.has(id):
			_signs[id] = [_new_sign(now[id]), now[id]]
			cards[id].add_child(_signs[id][0])


static func _new_sign(which: int) -> Sprite3D:
	var out := Sprite3D.new()
	out.texture = Style.drawing(DRAWINGS[which], {}, DOTS)
	out.pixel_size = Card3D.WIDTH * SIZES[which] / DOTS
	out.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	out.position.y = Card3D.THICKNESS + 0.002
	out.no_depth_test = true
	out.shaded = false
	out.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Above the darkness of Veil and the arrows, like the numbers.
	out.render_priority = Veil.PRIORITY + 1
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out
