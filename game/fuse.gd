class_name Fuse
extends RefCounted
## Whose time runs short in a game with a time limit, and how much of it is left. At the table that is a fuse, see TurnRope.
## Whoever plays on never sees one: only the end of the time for one decision burns, and after it their spare time for the
## whole game.

## How many seconds of the time for one decision burn at most, and how much of it.
const LAST := 20.0
const PART := 0.5
## From here on the seconds are counted.
const COUNTED := 10


## {seat, left: from 1 to 0, spare: whether it is the spare time, seconds}, or nothing. `clock` is what TableGame.clock says,
## and `limit` is TableGame.time_limit.
static func of(clock: Dictionary, limit: Dictionary) -> Dictionary:
	var seat: int = clock.get("seat", -1)
	if seat < 0 or not limit:
		return {}
	if clock.free > 0:
		var burns := minf(LAST, limit.free * PART)
		return {"seat": seat, "left": clock.free / burns, "spare": false, "seconds": clock.free} if clock.free <= burns else {}
	var spare: float = clock.reserve[seat] if seat < clock.reserve.size() else 0.0
	return {"seat": seat, "left": clampf(spare / limit.reserve, 0, 1) if limit.reserve > 0 else 0.0, "spare": true, "seconds": spare}


## A time limit in words, or that there is none.
static func words(limit: Dictionary) -> String:
	if not limit:
		return "No time limit"
	var spare := ", and %s to spare for the game" % _in_words(limit.reserve) if limit.reserve > 0 else ""
	return "%s for a decision%s" % [_in_words(limit.free), spare]


static func _in_words(seconds: float) -> String:
	return "%d seconds" % roundi(seconds) if seconds < 120 or fmod(seconds, 60) > 0 else "%d minutes" % roundi(seconds / 60)
