class_name SavedDecks
extends RefCounted
## The player's own decks on the disk, one text file each. They are in the player's folder, so a newer version of the
## table keeps them. Lists from other programs can be put there as well.

## Tests change it.
static var folder := "user://decks"
const LONGEST_NAME := 40
## What stands at the top of a file, and the key it has here.
const ABOUT := {"// Name: ": "name", "// Format: ": "format", "// Cards: ": "pack"}


## Every saved deck by name: {name, format, pack, list, file}. `format` is the engine's id, `pack` the name of the CardPack3D.
## Both are empty if the file does not say so.
static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		if file.ends_with(".txt"):
			out.append(_read(file))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.name).naturalnocasecmp_to(b.name) < 0)
	# Two files can have the same name in them.
	var names := []
	for one in out:
		one.name = free_name(one.name, names)
		names.append(one.name)
	return out


static func _read(file: String) -> Dictionary:
	var out := {"name": file.get_basename().left(LONGEST_NAME), "format": "", "pack": "", "file": file}
	var lines := FileAccess.get_file_as_string(folder.path_join(file)).replace("\r", "").split("\n")
	while lines:
		var start: String = lines[0].left(lines[0].find(": ") + 2)
		if not ABOUT.has(start):
			break
		out[ABOUT[start]] = lines[0].trim_prefix(start).strip_edges().left(200)
		lines.remove_at(0)
	out.name = String(out.name).left(LONGEST_NAME) if out.name else "?"
	out.list = "\n".join(lines).strip_edges()
	return out


## The saved deck with this name, or nothing. Capitals do not matter, because they don't in the names of files on Windows.
static func find(name: String) -> Dictionary:
	for one in all():
		if String(one.name).nocasecmp_to(name) == 0:
			return one
	return {}


## Writes the deck. It takes the place of one with the same name, and of the one that was called `before`.
static func write(name: String, format: String, pack: String, list: String, before := "") -> bool:
	DirAccess.make_dir_recursive_absolute(folder)
	var same := find(name)
	var old := find(before) if before else {}
	var file: String = same.file if same else _free_file(name)
	var path := folder.path_join(file)
	# First beside the old one, so that a crash in between does not take both.
	var out := FileAccess.open(path + ".new", FileAccess.WRITE)
	if not out:
		return false
	var done := out.store_string("// Name: %s\n// Format: %s\n// Cards: %s\n%s\n" % [name, format, pack, list.strip_edges()])
	out.close()
	if not done or DirAccess.rename_absolute(path + ".new", path) != OK:
		return false
	if old and old.file != file:
		DirAccess.remove_absolute(folder.path_join(old.file))
	return true


static func remove(name: String) -> void:
	var one := find(name)
	if one:
		DirAccess.remove_absolute(folder.path_join(one.file))


## This name, or the same with a number if it is taken.
static func free_name(name: String, taken: Array) -> String:
	var low := taken.map(func(one: String) -> String: return one.to_lower())
	var out := name
	var number := 2
	while out.to_lower() in low:
		out = "%s %d" % [name, number]
		number += 1
	return out


## A name for a new file. It begins with a word of its own, because Windows does not allow files that are called "con" or "aux".
static func _free_file(name: String) -> String:
	var taken := Array(DirAccess.get_files_at(folder)).map(func(one: String) -> String: return one.get_basename())
	return free_name("Deck " + name.validate_filename().rstrip(". "), taken) + ".txt"
