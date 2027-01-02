class_name Emotes
extends RefCounted
## The feelings that players show each other without typing. What figures do with them is in TableCharacter.EMOTES, and
## their little faces are `emote_….svg` in view/ui. Somebody with another program may know more of them: those are left out.

const WORDS := {
	"hello": "Hello!", "nice": "Nice!", "wow": "Wow!", "thanks": "Thank you", "good_game": "Good game",
	"sorry": "Sorry", "oops": "Oops", "thinking": "Thinking…",
}
## How many can be shown at once, and how many more a second later. A game server has the same limit.
const AT_ONCE := 3.0
const A_SECOND := 0.25
## What a bot may answer. To the rest it says nothing.
const ANSWERS := {"hello": ["hello"], "nice": ["thanks"], "thanks": ["nice", "hello"], "good_game": ["good_game"], "oops": ["sorry", "wow"], "wow": ["thanks"]}
## How often a bot answers.
const ANSWERED := 0.7

var _left := AT_ONCE
var _at := 0


static func answer_to(what: String) -> String:
	return ANSWERS[what].pick_random() if ANSWERS.has(what) and randf() < ANSWERED else ""


## Whether there is one left now.
func is_ready(now := Time.get_ticks_msec()) -> bool:
	_left = minf(_left + (now - _at) / 1000.0 * A_SECOND, AT_ONCE)
	_at = now
	return _left >= 1


## Takes one, if there is one left.
func take(now := Time.get_ticks_msec()) -> bool:
	if not is_ready(now):
		return false
	_left -= 1
	return true
