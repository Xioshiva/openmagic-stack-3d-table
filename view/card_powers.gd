class_name CardPowers
extends RefCounted
## The keyword abilities that the table shows on cards and in fights, as one number for each card. What has which
## keyword is only read from what the engine says: `now.keywords` of a card holds "flying", or {"ward": cost}.

## One bit for each, in the order in which their signs stand on a card. KeywordSigns has the drawing for each.
enum {FLYING = 1, TRAMPLE = 2, DEATHTOUCH = 4, LIFELINK = 8}

const BITS := {"flying": FLYING, "trample": TRAMPLE, "deathtouch": DEATHTOUCH, "lifelink": LIFELINK}
## These mean nothing on a permanent that is no creature now, such as a Vehicle without a crew.
const OF_CREATURES := FLYING | TRAMPLE | DEATHTOUCH | LIFELINK


static func of(card: Dictionary) -> int:
	var all: Array = card.now.get("keywords", [])
	if all.is_empty():
		return 0
	var out := 0
	for one: Variant in all:
		out |= BITS.get(one if one is String else one.keys()[0], 0)
	return out if "creature" in card.now.types else out & ~OF_CREATURES
