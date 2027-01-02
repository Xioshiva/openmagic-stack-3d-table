class_name Invitation
extends RefCounted
## One line that leads friends to a room, such as http://192.168.1.20:7777/#room=KXP7QD: where the server is, and which room.
## In a browser it opens the page of that server, and the table reads it in the field for joining a friend.

const MARK := "#room="
## For how long another computer may not answer, in milliseconds.
const PATIENCE := 1500
## Networks that exist only inside of a computer, for other systems that run there. Nobody else is in them.
const INSIDE: Array[String] = ["vethernet", "virtual", "vmware", "vbox", "docker", "wsl", "hyper-v", "br-", "virbr"]


## `address` as the client has it, such as "ws://192.168.1.20:7777/play".
static func make(address: String, room: String) -> String:
	return address.trim_suffix("/play").replace("wss://", "https://").replace("ws://", "http://") + "/" + MARK + room


## Finds the invitation in what somebody pasted: {server, room}. Other words around it do not matter. The address and the
## code with a space in between are fine too. Without one of both, that one is missing.
static func read(text: String) -> Dictionary:
	var line := RegEx.create_from_string("(?i)((?:(?:https?|wss?)://)?[a-z0-9.\\-_\\[\\]:]+(?:/[^\\s#]*)?)" + MARK + "([a-z0-9]+)").search(text)
	if line:
		return {"server": line.get_string(1), "room": line.get_string(2).to_upper()}
	var out := {}
	var words := text.strip_edges().split(" ", false)
	if words.size() > 2:
		return out
	var code := RegEx.create_from_string("^[A-Za-z0-9]{4,12}$")
	for word in words:
		if "." in word or ":" in word or word.to_lower() == "localhost":
			out.server = word
		elif code.search(word):
			out.room = word.to_upper()
	return out


## "192.168.1.20:7777" from an address of the client, without what belongs only to computers.
static func plain(address: String) -> String:
	return address.get_slice("://", address.get_slice_count("://") - 1).trim_suffix("/play")


## Whether this address means the computer itself, whoever uses it.
static func is_here(address: String) -> bool:
	var at := plain(address)
	return at.begins_with("localhost") or at.begins_with("127.") or at.begins_with("[::1]")


static func port_of(address: String) -> int:
	var at := plain(address).get_slice("/", 0)
	var port := at.get_slice(":", at.get_slice_count(":") - 1)
	return port.to_int() if port.is_valid_int() else OnlineClient.PORT


## Under which addresses others may find this computer, the likeliest first: [{address, name}].
static func addresses(interfaces := IP.get_local_interfaces()) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for one: Dictionary in interfaces:
		var name: String = one.friendly if one.get("friendly") else one.name
		for address: String in one.addresses:
			var worth := _worth(address)
			if worth >= 0:
				var inside := INSIDE.any(func(word: String) -> bool: return word in name.to_lower())
				out.append({"address": address, "name": name, "worth": worth + (10 if inside else 0)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.worth < b.worth or a.worth == b.worth and a.address < b.address)
	return out


## The addresses of home networks, and after them those that programs such as Tailscale give. Others are none to give away.
static func _worth(address: String) -> int:
	var parts := Array(address.split(".")).map(func(part: String) -> int: return part.to_int())
	if parts.size() != 4 or ":" in address:
		return -1
	if parts[0] == 192 and parts[1] == 168:
		return 0
	if parts[0] == 10:
		return 1
	if parts[0] == 172 and parts[1] >= 16 and parts[1] < 32:
		return 2
	return 3 if parts[0] == 100 and parts[1] >= 64 and parts[1] < 128 else -1


## Whether a server on this computer lets in others at this address. If not, it listens only to the computer itself.
static func answers(address: String, port: int) -> bool:
	var line := StreamPeerTCP.new()
	if line.connect_to_host(address, port) != OK:
		return false
	var end := Time.get_ticks_msec() + PATIENCE
	while Time.get_ticks_msec() < end:
		line.poll()
		if line.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			line.disconnect_from_host()
			return true
		if line.get_status() != StreamPeerTCP.STATUS_CONNECTING:
			return false
		await (Engine.get_main_loop() as SceneTree).process_frame
	return false
