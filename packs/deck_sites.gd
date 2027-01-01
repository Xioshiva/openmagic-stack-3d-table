class_name DeckSites
## Websites with decks. Some let a program read a deck from its link; from the others, the player copies the list.
## To add a site, add it to ALL.

const EXPORT := "Export the deck there, copy the list, and paste it below."

## `host`: how the address of the site ends.
## `link`: what a link to a deck looks like, with the deck's own number in brackets.
## `file`: where the site gives this deck to programs. Without it, the table loads nothing from there.
## `copy`: how to get the list to paste.
const ALL := {
	"MTGTop8": {
		"host": "mtgtop8.com", "link": "[?&]d=([0-9]+)", "file": "https://mtgtop8.com/mtgo?d=%s",
		"copy": "Open one deck there, so that its link has \"d=\" and a number in it. Or press MTGO below the deck, open the file, and paste what is in it below.",
	},
	# What a deck's address gives to programs is open to everybody, says the site: https://archidekt.com/forum/thread/40353
	"Archidekt": {
		"host": "archidekt.com", "link": "/decks/([0-9]+)", "file": "https://archidekt.com/api/decks/%s/",
		"copy": "Is the deck private, or is that not the link to one deck? You can also export the list there and paste it below.",
	},
	# Moxfield keeps programs out, TappedOut's terms of use forbid them, and AetherHub says nothing about them.
	"Moxfield": {"host": "moxfield.com", "copy": EXPORT},
	"TappedOut": {"host": "tappedout.net", "copy": EXPORT},
	"AetherHub": {"host": "aetherhub.com", "copy": EXPORT},
	"MTGGoldfish": {
		"host": "mtggoldfish.com",
		"copy": "Press Download there, then Text File, and paste what is in the file below.",
	},
}


## {name, file, copy} for a link, or nothing if it is no link. `name` is empty for a site that is not in ALL, and
## `file` is empty if the table cannot load this deck.
static func of(text: String) -> Dictionary:
	var link := text.strip_edges()
	var parts := RegEx.create_from_string("^(?:https?://)?([A-Za-z0-9.-]+\\.[a-z]{2,})(/\\S*)?$").search(link)
	if not parts:
		return {}
	var host := parts.get_string(1).to_lower()
	for name: String in ALL:
		var site: Dictionary = ALL[name]
		if host == site.host or host.ends_with("." + site.host):
			var deck := RegEx.create_from_string(site.link).search(parts.get_string(2)) if site.has("file") else null
			return {"name": name, "file": site.file % deck.get_string(1) if deck else "", "copy": site.copy}
	return {"name": "", "file": "", "copy": "Copy the list there and paste it below."}


## What a site answered, as a list for the engine's `import_deck`.
static func list_from(bytes: PackedByteArray, site := "") -> String:
	if site == "Archidekt":
		var json := JSON.new()
		return _from_archidekt(json.data) if json.parse(bytes.get_string_from_utf8()) == OK else ""
	var text := bytes.get_string_from_utf8()
	# MTGTop8 writes Latin-1, where every byte is one letter.
	if text.is_empty() or "\ufffd" in text:
		text = "".join(Array(bytes).map(func(b: int) -> String: return String.chr(b)))
	return text


## The first category of a card is the one that counts there. A category can be for the commander ("isPremier"), or not
## belong to the deck at all, as the maybeboard.
static func _from_archidekt(deck: Variant) -> String:
	var kinds := {}
	for one: Variant in _in(deck, ["categories"], []):
		kinds[_in(one, ["name"], "")] = one
	var parts := {"Commander": [], "Deck": [], "Sideboard": []}
	for one: Variant in _in(deck, ["cards"], []):
		var first: Array = _in(one, ["categories"], [])
		var kind: String = str(first[0]) if first else ""
		var named: String = _in(one, ["card", "oracleCard", "name"], "")
		var part := "Deck"
		if kind == "Sideboard" or _in(one, ["companion"], false):
			part = "Sideboard"
		elif not _in(kinds.get(kind), ["includedInDeck"], kind != "Maybeboard"):
			continue
		elif _in(kinds.get(kind), ["isPremier"], kind == "Commander"):
			part = "Commander"
		if named:
			parts[part].append("%d %s" % [_in(one, ["quantity"], 1.0), named])
	var out := PackedStringArray(["About", "Name " + _in(deck, ["name"], "?").replace("\n", " ")])
	for part: String in parts:
		if parts[part]:
			out.append_array(["", part] + parts[part])
	return "\n".join(out) if out.size() > 2 else ""


## What lies at the end of a path through an answer, if it is of the same type as `otherwise`.
static func _in(value: Variant, path: Array, otherwise: Variant) -> Variant:
	for key: String in path:
		value = value.get(key) if value is Dictionary else null
	return value if typeof(value) == typeof(otherwise) else otherwise
