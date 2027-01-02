class_name DiscordButton
extends Button
## Shows the host's Discord bot the room, so that the characters move their mouths when somebody talks there. Only the host
## sees it. After that it copies the key for a bot on another computer.

const SHOW := "Show who talks on Discord"
const SHOWN := "Type /listen in Discord"
## For how long the button says what it did, in seconds.
const THANKS := 6.0

var _client: OnlineClient


func _init(client: OnlineClient) -> void:
	_client = client
	focus_mode = Control.FOCUS_NONE
	pressed.connect(_go_on)


func _ready() -> void:
	_client.room_changed.connect(func(_room: Dictionary) -> void: _show())
	_show()


func _show() -> void:
	visible = _client.room.get("host", -1) == _client.seat
	if disabled:
		return
	var shown := visible and DiscordNote.key_for(_client) != ""
	text = SHOWN if shown else SHOW
	tooltip_text = "Your Discord bot finds this room by itself when you type /listen there. If the bot runs on another computer, click here to copy the key, and paste it after /listen. Show the key to nobody else" if shown else \
		"The characters move their mouths when somebody talks in your voice channel. This needs the Discord bot from the package for hosts, which is on the download page"


func _go_on() -> void:
	disabled = true
	if text == SHOWN:
		copy(_client)
		text = "Copied. Paste it after /listen"
	elif await DiscordNote.show_room(_client):
		disabled = false
		_show()
		return
	else:
		text = "This did not work"
	await get_tree().create_timer(THANKS).timeout
	disabled = false
	_show()


static func copy(client: OnlineClient) -> void:
	# As the bot reads it, in one line.
	DisplayServer.clipboard_set("Room: %s Key: %s" % [client.room.room, DiscordNote.key_for(client)])
