class_name VoiceKeyButton
extends Button
## Copies what the host gives to the Discord bot with /listen, so that the characters show who is talking there. Only the
## host sees it. Each press makes a new key, and a bot with the old one has to go.

const TEXT := "Copy the key for Discord"
## For how long the button says that it worked, in seconds.
const THANKS := 6.0

var _client: OnlineClient


func _init(client: OnlineClient) -> void:
	_client = client
	text = TEXT
	focus_mode = Control.FOCUS_NONE
	tooltip_text = "For the host's Discord bot, which sees who is talking. In Discord, type /listen and paste it there. Show it to nobody else. Whoever copies a new one has to use /listen again"
	pressed.connect(_copy)


func _ready() -> void:
	_client.room_changed.connect(func(_room: Dictionary) -> void: _show())
	_show()


func _show() -> void:
	visible = _client.room.get("host", -1) == _client.seat


func _copy() -> void:
	disabled = true
	text = "Copied. Paste it after /listen" if await copy(_client) else "This did not work"
	disabled = false
	await get_tree().create_timer(THANKS).timeout
	text = TEXT


## Without a button, because that can be gone when the key comes: the list of the room is made anew with every change.
static func copy(client: OnlineClient) -> bool:
	var key := await client.voice_key()
	if key:
		# As the bot reads it, in one line.
		DisplayServer.clipboard_set("Room: %s Key: %s" % [client.room.room, key])
	return key != ""
