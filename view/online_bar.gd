class_name OnlineBar
extends VBoxContainer
## What a game with other people needs beside the table: a line to write to them, the microphone, the time that is left, and
## a bot for whoever went away.

## For how long the last words of the others stay, in seconds.
const TO_READ := 30.0
## Makes the gold of the time red while a fuse burns, see Fuse.
const HURRY := Color(1.0, 0.62, 0.6)

var game: OnlineGame

## What was said last. A Label takes it for plain text.
var _chat := Style.label("", 15)
var _reading := 0.0
## Whose time runs, and how much there is. A long name is cut, so that the corner keeps its width.
var _clock := HBoxContainer.new()
var _whose := Style.label("", 16, Style.GOLD)
var _time := Style.label("", 16, Style.GOLD)
## Behind both, or nobody could read them in front of a lamp or the moon.
var _note := PanelContainer.new()
var _bots := VBoxContainer.new()


func _init(for_game: OnlineGame, microphone: Microphone) -> void:
	game = for_game
	# No wider than it needs to be, as somebody's cards are below it.
	size_flags_horizontal = Control.SIZE_SHRINK_END
	custom_minimum_size.x = 300
	_note.theme_type_variation = &"NotePanel"
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_note)
	var lines := VBoxContainer.new()
	lines.custom_minimum_size.x = 236
	_note.add_child(lines)
	_whose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_whose.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_whose.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_clock.add_child(_whose)
	_clock.add_child(_time)
	lines.add_child(_clock)
	_chat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(_chat)
	add_child(ChatLine.new(game.client))
	add_child(MicrophoneButton.new(microphone))
	add_child(DiscordButton.new(game.client))
	add_child(_bots)


func _ready() -> void:
	game.client.room_changed.connect(func(_room: Dictionary) -> void: _offer_bots())
	_offer_bots()
	game.client.said.connect(func(_seat: int, _who: String, _text: String) -> void: _show_chat())
	_show_chat()


func _show_chat() -> void:
	_reading = TO_READ
	_chat.text = "\n".join(PackedStringArray(game.client.chat.slice(-2).map(func(line: Dictionary) -> String: return "%s: %s" % [line.who, line.text])))
	_chat.visible = _chat.text != ""


func _process(delta: float) -> void:
	_reading -= delta
	if _reading < 0:
		_chat.hide()
	var clock := game.clock()
	_clock.visible = clock.get("seat", -1) >= 0
	if _clock.visible:
		_whose.text = game.state.names[clock.seat]
		var short := not Fuse.of(clock, game.time_limit()).is_empty()
		for words: Label in [_whose, _time]:
			words.modulate = HURRY if short else Color.WHITE
		_time.text = "%s + %s" % [_in_words(clock.free), _in_words(clock.reserve[clock.seat] if clock.seat < clock.reserve.size() else 0.0)]
	_note.visible = _clock.visible or _chat.visible


static func _in_words(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


func _offer_bots() -> void:
	for old in _bots.get_children():
		old.queue_free()
	var bots := OnlineMessage.list(game.client.welcome, "bots")
	for at: int in game.setup.seats.size():
		var note := game.note_about(at)
		if at == game.seat and note:
			_bots.add_child(Style.button("Play yourself again", func() -> void: game.let_bot_play(at, ""), true))
		elif bots and note == "not connected" and game.client.room.host == game.seat:
			_bots.add_child(Style.button("Let a bot play for %s" % game.state.names[at], func() -> void: game.let_bot_play(at, bots[0])))
