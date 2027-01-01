class_name DeckSites
## Websites with decks. Some let a program read a deck from its link; from the others, the player copies the list.
## To add a site, add it to ALL.

## `host`: how the address of the site ends.
## `link`: what a link to a deck looks like, with the deck's own number in brackets.
## `file`: where the site gives this deck to programs. Without it, the table loads nothing from there.
## `copy`: how to get the list to paste.
const ALL := {
	"MTGTop8": {
		"host": "mtgtop8.com", "link": "[?&]d=([0-9]+)", "file": "https://mtgtop8.com/mtgo?d=%s",
		"copy": "Open one deck there, so that its link has \"d=\" and a number in it. Or press MTGO below the deck, open the file, and paste what is in it below.",
	},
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
static func list_from(bytes: PackedByteArray) -> String:
	var text := bytes.get_string_from_utf8()
	# MTGTop8 writes Latin-1, where every byte is one letter.
	if text.is_empty() or "\ufffd" in text:
		text = "".join(Array(bytes).map(func(b: int) -> String: return String.chr(b)))
	return text
