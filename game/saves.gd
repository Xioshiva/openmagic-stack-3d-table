class_name Saves
extends RefCounted
## Games on the player's disk: the engine's record, and who sat where with which cards.
## A record gives away hidden cards, so it is for the player's own computer.

## Tests change it.
static var folder := "user://records"
## The game that was played last. Written by itself, so that nothing is lost when the program ends.
const LAST := "last"

## The task that writes a game to the disk right now, or -1.
static var _writing := -1


## `wish` is what StartScreen.begun says: {setup, pack, sitting}. `times` and `seen` are those of the Journal, `answers`
## are Answers.all, and `biggest` is that of the Highlights.
static func write(name: String, wish: Dictionary, record: String, about: String, times := [], answers := {}, seen := {}, biggest := {}) -> bool:
	finish()
	return _store(folder.path_join(name + ".json"), _all_of(wish, record, about, times, answers, seen, biggest))


## The same while the game goes on, because a disk can take longer than a picture. Nobody hears whether it went well.
static func write_aside(name: String, wish: Dictionary, record: String, about: String, times := [], answers := {}, seen := {}, biggest := {}) -> void:
	finish()
	# The game changes these in the meantime, and another game with the same players gets a new seed.
	var all := _all_of(wish, record, about, times.duplicate(true), answers.duplicate(true), seen.duplicate(true), biggest.duplicate())
	all.setup = wish.setup.duplicate(true)
	_writing = WorkerThreadPool.add_task(_store.bind(folder.path_join(name + ".json"), all), false, "Save the game")


## Waits until the last game is written.
static func finish() -> void:
	if _writing >= 0:
		WorkerThreadPool.wait_for_task_completion(_writing)
		_writing = -1


static func _all_of(wish: Dictionary, record: String, about: String, times: Array, answers: Dictionary, seen: Dictionary, biggest: Dictionary) -> Dictionary:
	return {"setup": wish.setup, "pack": wish.pack.name, "sitting": Array(wish.sitting), "record": record, "times": times, "answers": answers, "seen": seen, "biggest": biggest, "about": about, "when": Time.get_datetime_string_from_system(false, true)}


static func _store(path: String, all: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	# First beside the old one, so that a crash in between does not take both.
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if not file:
		return false
	var done := file.store_string(JSON.stringify(JSON.from_native(all)))
	file.close()
	return done and DirAccess.rename_absolute(path + ".new", path) == OK


## {name, about, when, setup, pack, sitting, record, times, answers, seen, biggest}, or nothing if it is none of ours.
static func read(name: String) -> Dictionary:
	finish()
	var text := FileAccess.get_file_as_string(folder.path_join(name + ".json"))
	var found: Variant = JSON.parse_string(text) if text else null
	var all: Variant = JSON.to_native(found) if found is Dictionary and found.has("type") else null
	if not all is Dictionary or not (all as Dictionary).has_all(["setup", "pack", "sitting", "record", "about", "when"]):
		return {}
	all.name = name
	# Older ones do not know these.
	all.times = all.get("times", [])
	all.answers = all.get("answers", {})
	all.seen = all.get("seen", {})
	all.biggest = all.get("biggest", {})
	all.sitting = Array(all.sitting, TYPE_INT, "", null)
	return all


## An engine with more cards gives them other numbers, so what the table kept besides the record gets those of now.
static func count_anew(saved: Dictionary, book: CardBook) -> void:
	# Somebody may have written into the file.
	var seen: Variant = saved.get("seen")
	for one: Variant in seen.values() if seen is Dictionary else []:
		if one is Array and one.size() == 3 and one[0] is String and one[1] is int:
			one[1] = book.number_now(one[0], one[1])
	var biggest: Variant = saved.get("biggest")
	if biggest is Dictionary and biggest.get("name") is String and biggest.get("card") is int:
		biggest.card = book.number_now(biggest.name, biggest.card)


## Every saved game, the newest first.
static func list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		if file.ends_with(".json"):
			var one := read(file.get_basename())
			if one:
				out.append(one)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.when) > String(b.when))
	return out


## What to tell the player when the engine refuses a saved game. It plays all the choices again, which only
## works for as long as the rules and the cards are the same.
static func why_not(problem: String) -> String:
	return "This game was saved with an older version of the rules or the cards, and cannot go on with this one. Begin a new game instead.\n(%s)" % problem


static func remove(name: String) -> void:
	finish()
	var path := folder.path_join(name + ".json")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
