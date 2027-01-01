class_name Saves
extends RefCounted
## Games on the player's disk: the engine's record, and who sat where with which cards.
## A record gives away hidden cards, so it is for the player's own computer.

## Tests change it.
static var folder := "user://records"
## The game that was played last. Written by itself, so that nothing is lost when the program ends.
const LAST := "last"


## `wish` is what StartScreen.begun says: {setup, pack, sitting}. `times` and `seen` are those of the Journal, `answers`
## are Answers.all.
static func write(name: String, wish: Dictionary, record: String, about: String, times := [], answers := {}, seen := {}) -> bool:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join(name + ".json")
	# First beside the old one, so that a crash in between does not take both.
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if not file:
		return false
	var all := {"setup": wish.setup, "pack": wish.pack.name, "sitting": Array(wish.sitting), "record": record, "times": times, "answers": answers, "seen": seen, "about": about, "when": Time.get_datetime_string_from_system(false, true)}
	var done := file.store_string(JSON.stringify(JSON.from_native(all)))
	file.close()
	return done and DirAccess.rename_absolute(path + ".new", path) == OK


## {name, about, when, setup, pack, sitting, record, times, answers, seen}, or nothing if it is none of ours.
static func read(name: String) -> Dictionary:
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
	all.sitting = Array(all.sitting, TYPE_INT, "", null)
	return all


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
	var path := folder.path_join(name + ".json")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
