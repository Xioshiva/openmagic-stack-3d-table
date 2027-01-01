class_name JournalPage
extends Control
## The journal of the game over the whole screen: when what happened, in which turn and step. One can choose what to read,
## search in it, look at the cards it names, and take it along as text.

signal close_wanted

const KINDS := {"cards": "Cards", "fight": "Combat", "life": "Life", "mana": "Tapping and mana"}
## Where the steps and the words begin, beside the time.
const STEP_AT := 92.0
const WORDS_AT := 200.0
const QUIET := Color("7d7f9e")
## The names of cards.
const LINK := Color("ffe2b0")
## Stands for a name while the rest of the text is made safe. No font uses it.
const MARK := 0xE000

## Where the text files go. Tests change it.
static var folder := "user://journals"
## What is not wanted, until the program ends: {kind or seat: true}
static var _hidden := {}

var game: TableGame
var faces: CardFaces
var colors: Array[Color] = []

## How many lines of the journal were looked at.
var _read := 0
var _day := ""
var _step := ""
var _second := -1
## The heading of a turn of which nothing is shown yet, or nothing.
var _heading := {}
var _card := {}
## For which width the lines are broken.
var _wide := 0.0

@onready var _text: RichTextLabel = %Text


func _ready() -> void:
	add_to_group(GameMenu.GROUP)
	_text.tab_stops = PackedFloat32Array([STEP_AT, WORDS_AT - STEP_AT])
	_text.meta_hover_started.connect(func(number: Variant) -> void: show_card(int(number)))
	_text.meta_clicked.connect(func(number: Variant) -> void: show_card(int(number)))
	(%Search as LineEdit).text_changed.connect(func(_words: String) -> void: read_again())
	(%Back as Button).pressed.connect(close_wanted.emit)
	(%Copy as Button).pressed.connect(copy)
	(%Save as Button).pressed.connect(save)
	for one: Array in [[%Back, "back"], [%Save, "save"], [%Copy, "log"]]:
		Style.sign(one[0], one[1])
	resized.connect(_fit)
	_text.resized.connect(_wrap_again)
	_fit()


func open(of: TableGame, with_faces: CardFaces, of_seats: Array[Color]) -> void:
	game = of
	faces = with_faces
	colors = of_seats
	for kind: String in KINDS:
		_add_box(%Kinds, KINDS[kind], kind)
	for seat in game.state.names.size():
		var box := _add_box(%Players, game.state.names[seat], seat)
		for state: String in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
			box.add_theme_color_override(state, color_of(seat))
	if faces:
		faces.changed.connect(_refresh_card)
	Style.let_focus(self)
	_text.grab_focus(true)
	_wide = _text.size.x
	read_again()


func _add_box(where: Container, words: String, what: Variant) -> CheckBox:
	var box := CheckBox.new()
	box.text = words
	box.button_pressed = not _hidden.has(what)
	box.add_theme_font_size_override("font_size", 18)
	box.toggled.connect(func(on: bool) -> void:
		if on:
			_hidden.erase(what)
		else:
			_hidden[what] = true
		read_again())
	where.add_child(box)
	return box


## Pictures of cards need room that a narrow window does not have.
func _fit() -> void:
	%Card.visible = size.x >= 1200


func color_of(seat: int) -> Color:
	return colors[seat].lightened(0.4) if seat < colors.size() else Style.GOLD


# ---- Text ----

## Lines are broken for one width of the page.
func _wrap_again() -> void:
	if game and absf(_text.size.x - _wide) > 1:
		_wide = _text.size.x
		var bar := _text.get_v_scroll_bar()
		var at := bar.value / maxf(bar.max_value - bar.page, 1)
		read_again()
		if at < 0.99:
			_scroll_to.call_deferred(at)


## From 0 for the beginning to 1 for the end.
func _scroll_to(at: float) -> void:
	var bar := _text.get_v_scroll_bar()
	bar.value = at * (bar.max_value - bar.page)


## Everything from the beginning.
func read_again() -> void:
	_text.clear()
	_read = 0
	_day = ""
	_step = ""
	_second = -1
	_heading = {}
	follow()


## What came since the last time. Whoever reads further up stays there.
func follow() -> void:
	var lines := game.journal.lines
	if _read > lines.size():
		# A server told everything once more.
		read_again()
		return
	var words := (%Search as LineEdit).text.strip_edges().to_lower()
	var all := PackedStringArray()
	for i in range(_read, lines.size()):
		var line := lines[i]
		if line.kind == "turn":
			_heading = line
			if words or not _hidden.is_empty():
				continue
		elif not _is_wanted(line) or words and not words in game.with_names(line.text).to_lower():
			continue
		var day := Journal.day_of(line.at)
		if day and day != _day:
			_day = day
			all.append("[color=#%s]%s[/color]" % [QUIET.to_html(false), day])
		if _heading:
			all.append("[font_size=8] [/font_size]\n" + _in_words(_heading))
			_heading = {}
		if line.kind != "turn":
			all.append(_in_words(line))
	_read = lines.size()
	if all:
		_text.append_text("\n".join(all) + "\n")
	%Hint.visible = _card.is_empty()


## Everybody's lines come also if only one of them is hidden.
func _is_wanted(line: Dictionary) -> bool:
	return not _hidden.has(line.kind) and (line.seats.is_empty() or line.seats.any(func(seat: int) -> bool: return not _hidden.has(seat)))


func _in_words(line: Dictionary) -> String:
	var time := Journal.time_of(line.at)
	if line.kind == "turn":
		_step = ""
		_second = line.at
		return "[color=#%s]%s[/color]\t[font_size=23]%s[/font_size]" % [QUIET.to_html(false), time, _dressed(line)]
	# The same time or step again is there, but does not catch the eye.
	var quiet := QUIET.lerp(Style.NIGHT, 0.4)
	var step: String = step_name(line.step)
	var out := "[color=#%s]%s[/color]\t[color=#%s]%s[/color]\t" % [(quiet if line.at == _second else QUIET).to_html(false), time, QUIET.to_html(false), step if step != _step else ""]
	_second = line.at
	_step = step
	if line.kind == "mana":
		return out + "[color=#b3aec0]%s[/color]" % _dressed(line)
	return out + _dressed(line)


static func step_name(step: String) -> String:
	for one: Array in Hud.PHASES:
		if one[1] == Stops.SHARES.get(step, step):
			return one[0]
	return "End" if step == "cleanup" else ""


## With everybody's name in their colour, and cards that one can point at.
func _dressed(line: Dictionary) -> String:
	var text: String = line.text
	var instead := {}
	var names: Array = line.cards.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	for name: String in names:
		var mark := String.chr(MARK + instead.size())
		instead[mark] = "[url=%d][color=#%s]%s[/color][/url]" % [line.cards[name], LINK.to_html(false), _safe(name)]
		text = text.replace(name, mark)
	var long := {}
	for i in names.size():
		long[String.chr(MARK + i)] = names[i]
	for seat in range(game.state.names.size() - 1, -1, -1):
		var mark := String.chr(MARK + instead.size())
		long[mark] = game.state.names[seat]
		instead[mark] = "[b][color=#%s]%s[/color][/b]" % [color_of(seat).to_html(false), _safe(game.state.names[seat])]
		text = text.replace("Player %d" % (seat + 1), mark)
	text = Signs.text(_safe(_broken(game.with_names(text), long)))
	for mark: String in instead:
		text = text.replace(mark, instead[mark])
	return text


## The same text with new lines that begin below the first one, and not below the time. `long` are the words that stand
## for longer ones.
func _broken(text: String, long: Dictionary) -> String:
	var font := _text.get_theme_font("normal_font")
	var high := _text.get_theme_font_size("normal_font_size")
	# Room for the bar at the side, and for letters that are bold.
	var room := (_text.size.x - WORDS_AT - 24) * 0.96
	var out := ""
	var used := 0.0
	for word in text.split(" "):
		var whole := word
		for mark: String in long:
			whole = whole.replace(mark, long[mark])
		var wide := font.get_string_size(whole + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
		if out and room > 100 and used + wide > room:
			out += "\n\t\t"
			used = 0
		elif out:
			out += " "
		out += word
		used += wide
	return out


static func _safe(text: String) -> String:
	return text.replace("[", "[lb]")


# ---- Cards ----

func show_card(number: int) -> void:
	if not faces or _card.get("card") == number:
		return
	_card = CardBook.as_card(faces.definition.call(number), number)
	_refresh_card(CardFaces.key_of(_card))


func _refresh_card(key: String) -> void:
	if _card and key == CardFaces.key_of(_card):
		(%Picture as TextureRect).texture = faces.large_picture(_card)
		%Hint.hide()


# ---- Taking it along ----

func copy() -> void:
	DisplayServer.clipboard_set(game.journal.as_text(game.with_names))
	(%Note as Label).text = "Copied."


func save() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join("%s.txt" % Time.get_datetime_string_from_system().replace(":", "-"))
	var file := FileAccess.open(path, FileAccess.WRITE)
	var done := file != null and file.store_string(game.journal.as_text(game.with_names))
	(%Note as Label).text = "Saved as %s" % ProjectSettings.globalize_path(path) if done else "The file could not be written."


## No key means the table while this is before it.
func _shortcut_input(event: InputEvent) -> void:
	if event.is_action("full_screen"):
		return
	if event.is_action_pressed("table_back") or event.is_action_pressed("journal"):
		close_wanted.emit()
	get_viewport().set_input_as_handled()
