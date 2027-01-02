class_name CardPowers
extends RefCounted
## The keyword abilities that the table shows on cards and in fights, as one number for each card. What has which
## keyword is only read from what the engine says: `now.keywords` of a card holds "flying", or {"ward": cost}.

## One bit for each, in the order in which their signs stand on a card. KeywordSigns has the drawing for each.
enum {
	FLYING = 1, TRAMPLE = 2, DEATHTOUCH = 4, LIFELINK = 8, FIRST_STRIKE = 16, DOUBLE_STRIKE = 32, HASTE = 64, VIGILANCE = 128,
	HEXPROOF = 256, WARD = 512, INDESTRUCTIBLE = 1024, MENACE = 2048, REACH = 4096, DEFENDER = 8192,
}

const BITS := {
	"flying": FLYING, "trample": TRAMPLE, "deathtouch": DEATHTOUCH, "lifelink": LIFELINK,
	"first_strike": FIRST_STRIKE, "double_strike": DOUBLE_STRIKE, "haste": HASTE, "vigilance": VIGILANCE,
	"hexproof": HEXPROOF, "ward": WARD, "indestructible": INDESTRUCTIBLE, "menace": MENACE, "reach": REACH, "defender": DEFENDER,
}
## The others are about fights, and mean nothing on a permanent that is no creature now, such as a Vehicle without a crew.
const OF_ALL := HEXPROOF | WARD | INDESTRUCTIBLE

## These two always show, because they say what cannot be aimed at. All others wait until they matter.
const ALWAYS := HEXPROOF | WARD
const FOR_FIGHTS := FLYING | TRAMPLE | DEATHTOUCH | LIFELINK | FIRST_STRIKE | DOUBLE_STRIKE | VIGILANCE | MENACE | REACH | DEFENDER
const FIGHTS: Array[String] = ["begin_combat", "declare_attackers", "declare_blockers", "first_strike_damage", "combat_damage", "end_combat"]
## Until then a creature that came this turn can still go to attack.
const BEFORE_ATTACKS: Array[String] = ["upkeep", "draw", "precombat_main", "begin_combat", "declare_attackers"]


static func of(card: Dictionary) -> int:
	var all: Array = card.now.get("keywords", [])
	if all.is_empty():
		return 0
	var out := 0
	for one: Variant in all:
		out |= BITS.get(one if one is String else one.keys()[0], 0)
	# Whoever strikes twice also strikes first, so one sign says both.
	if out & DOUBLE_STRIKE:
		out &= ~FIRST_STRIKE
	return out if "creature" in card.now.types else out & OF_ALL


## Which keywords of this card matter in this step of the turn of `active`. `in_danger` is whether something aims at it, it
## fights, or it is damaged.
static func that_matter(card: Dictionary, step: String, active: int, in_danger: bool) -> int:
	var out := ALWAYS
	if step in FIGHTS:
		out |= FOR_FIGHTS
	if card.sick and card.now.controller == active and step in BEFORE_ATTACKS:
		out |= HASTE
	if in_danger:
		out |= INDESTRUCTIBLE
	return out
