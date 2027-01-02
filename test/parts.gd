extends SceneTree
## Checks the parts that decide something on their own, without a picture:
## godot --headless --path . --script res://test/parts.gd

var _checks := 0
var _failed := false
var _errors := preload("res://test/script_errors.gd").watch()


## Stands in for the engine: answers everything with the same state.
class Still extends RefCounted:
	var problem := ""
	var state := {}
	var asked := 0
	## The option that it takes for the player, and the settings that it was told last.
	var automatic: Variant = null
	var prefs := {}
	## What it would tap for each option, and with -1 for what is being cast. `priced` are the options that it was asked about.
	var payments := {}
	var priced := []

	func handle(_seat: int, request: Dictionary) -> Dictionary:
		if request.type == "automatic":
			prefs = request.prefs
			return {"type": "automatic", "revision": state.revision, "option": automatic}
		if request.type == "payment":
			priced.append(request.get("option", -1))
			return {"type": "payment", "revision": state.revision, "payment": payments.get(priced[-1])}
		asked += int(request.type == "choose")
		return state

	func waiting_for() -> int:
		return 0


## Stands in for the engine while somebody scries: it asks for one card after the other, as the real one does.
class Scrying extends RefCounted:
	var problem := ""
	var state := {}
	var library: Array[int] = []
	var bottom: Array[int] = []
	## What it still asks for, and what it heard for that.
	var left: Array[int] = []
	var heard: Array[int] = []
	## Something else is asked between the two questions.
	var interrupts := false

	func begin(kind: Variant, ids: Array[int]) -> void:
		left = ids.duplicate()
		heard.clear()
		_ask(kind)

	func _ask(kind: Variant) -> void:
		var choices: Array = left.map(func(id: int) -> Variant: return {"object": id})
		if TableGame.parts(kind)[0] != "order_top":
			choices.append("done")
		state = {
			"type": "update", "seen": 0, "revision": state.get("revision", 0) + 1, "events": [], "can_take_back": false, "names": ["Ann", "Bo"],
			"view": {"turn": 3, "step": "upkeep", "active": 0, "viewer": 0, "stack": [], "combat": [], "battlefield": [], "result": null,
				"looking_at": left.map(func(id: int) -> Dictionary: return {"id": id, "zone": "library", "owner": 0})},
			"decision": null if kind == null else {"kind": kind, "question": "?", "options": range(choices.size()).map(func(i: int) -> Dictionary: return {"index": i, "text": "", "choice": choices[i]})},
		}

	func handle(_seat: int, request: Dictionary) -> Dictionary:
		if request.type == "automatic":
			return {"type": "automatic", "revision": state.revision, "option": null}
		if request.type != "choose":
			return state
		if request.revision != state.revision:
			return {"type": "error", "message": "too late"}
		var kind := TableGame.kind_of(state.decision)
		var choice: Variant = state.decision.options[request.option].choice
		if choice is Dictionary and kind != "something":
			left.erase(choice.object)
			heard.append(choice.object)
		if kind == "to_bottom":
			if choice is String or left.is_empty():
				bottom.append_array(heard)
				heard.clear()
				if interrupts:
					_ask("something")
				elif left.size() > 1:
					_ask({"order_top": {"bottom": false}})
				else:
					_end()
			else:
				_ask(state.decision.kind)
		elif kind == "something":
			_ask({"order_top": {"bottom": false}})
		elif left.size() == 1:
			heard.append(left.pop_back())
			_end()
		else:
			_ask(state.decision.kind)
		return state

	func _end() -> void:
		heard.reverse()
		library.assign(heard + left)
		left.clear()
		_ask(null)

	func waiting_for() -> int:
		return 0 if state.decision != null else -1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	Pictures.allowed = false
	_test_layout()
	_test_shapes()
	_test_quarters()
	_test_from_above()
	_test_room_for_stack()
	_test_small_screens()
	_test_island()
	_test_wide_table()
	_test_library()
	_test_tapped()
	_test_attackers()
	_test_names()
	_test_free_room()
	await _test_picture_beside()
	_test_own_places()
	_test_hand()
	await _test_choices()
	_test_foreseen()
	await _test_order()
	await _test_mulligan()
	await _test_stops()
	await _test_mana()
	_test_interface()
	_test_sickness()
	_test_glow()
	_test_calm()
	await _test_result()
	_test_highlights()
	_test_emotes()
	_test_reactions()
	await _test_large_spells()
	await _test_growth()
	_test_fuse()
	await _test_powers()
	await _test_bursts()
	_test_card_words()
	await _test_resting()
	_test_turns()
	_test_stack()
	_test_journal()
	_test_board_page()
	_test_blocks_on_the_page()
	_test_keywords()
	_test_gained()
	_test_guide()
	_test_cut_off()
	_test_volumes()
	_test_signs()
	await _test_mana_symbols()
	_test_saves()
	_test_keys()
	await _test_screens()
	await _test_sounds()
	await _test_told()
	await _test_out()
	await _test_room_to_start()
	_test_messages()
	await _test_formats()
	await _test_card_finder()
	_test_idle()
	_test_few_characters()
	_test_unseen()
	_test_sorrow()
	_test_bodies()
	_test_arms()
	await _test_seats()
	await _test_opening()
	await _test_picking()
	await _test_views()
	await _test_pictures()
	await _test_abilities()
	await _test_saved_decks()
	await _test_deck_import()
	_check(_errors.count() == 0, "%d errors in scripts, which are told above" % _errors.count())
	print("failed" if _failed else "ok: %d checks" % _checks)
	quit(1 if _failed else 0)


func _check(good: bool, what: String) -> void:
	_checks += 1
	if not good:
		_failed = true
		printerr("FAILED: ", what)


# ---- Decks from elsewhere ----

## Answers like a website, without asking one.
class FromMemory extends DeckImport:
	var asked := ""
	var answer: PackedByteArray = []
	func _get_file(address: String) -> PackedByteArray:
		asked = address
		await get_tree().process_frame
		return answer


func _test_deck_import() -> void:
	for one: Array in [["https://www.mtgtop8.com/event?e=11068&d=263013&f=EDH", "MTGTop8", "https://mtgtop8.com/mtgo?d=263013"],
		["mtgtop8.com/event?e=11068&f=EDH", "MTGTop8", ""], ["https://www.mtggoldfish.com/deck/12345", "MTGGoldfish", ""],
		["https://archidekt.com/decks/7031486/buffs_by_hans", "Archidekt", "https://archidekt.com/api/decks/7031486/"], ["https://archidekt.com/search/decks", "Archidekt", ""],
		["https://www.moxfield.com/decks/aB3-d_9", "Moxfield", ""], ["https://tappedout.net/mtg-decks/mine/", "TappedOut", ""],
		["https://example.com/deck?d=12", "", ""], ["https://notmtgtop8.com/event?d=12", "", ""]]:
		var site := DeckSites.of(one[0])
		_check(site.name == one[1] and site.file == one[2] and site.copy, "knows what to do with %s: %s" % [one[0], site])
	for text: String in ["", "4 Shock", "4 Shock\n20 Mountain", "Mountain", "Mr. Foxglove"]:
		_check(DeckSites.of(text).is_empty(), "%s is no link" % text)
	_check(DeckSites.list_from("1 J\u00f6tun Grunt".to_utf8_buffer()) == "1 J\u00f6tun Grunt" and DeckSites.list_from(PackedByteArray([0x4a, 0xf6, 0x74])) == "J\u00f6t", "reads accents in both ways")

	var engine: RefCounted = ClassDB.instantiate("RulesEngine")
	engine.use_real_cards()
	var box := VBoxContainer.new()
	root.add_child(box)
	var list := TextEdit.new()
	var field := FromMemory.new(list, engine)
	box.add_child(field)
	box.add_child(list)
	field.answer = "1 [A] Lim-D\u00fbl's Vault\r\n98 [A] Island\r\nSideboard\r\n1 [KTK] Oona, Queen of the Fae\r\n".to_utf8_buffer()
	# A link in the field for the list is as good.
	list.text = "https://mtgtop8.com/event?e=1&d=7&f=EDH"
	list.text_changed.emit()
	for i in 4:
		await process_frame
	_check(field.asked == "https://mtgtop8.com/mtgo?d=7" and list.text == "Commander\n1 Oona, Queen of the Fae\n\nDeck\n1 Lim-D\u00fbl's Vault\n98 Island\n", "gets a deck by its link: %s" % list.text)
	_check(field._told.text.begins_with("100 cards, led by Oona, Queen of the Fae."), "says what it got: %s" % field._told.text)
	_check(field._told.text.ends_with("From MTGTop8."), "says where it is from")

	# Archidekt gives its decks in its own form.
	var card := func(name: String, many: int, kind: Variant, more := {}) -> Dictionary: return {"card": {"oracleCard": {"name": name}}, "quantity": many, "categories": kind}.merged(more)
	var deck := {"name": "Goblin\nparty", "categories": [{"name": "Leader", "isPremier": true, "includedInDeck": true}, {"name": "Maybeboard", "isPremier": false, "includedInDeck": false}, {"name": "Later", "isPremier": false, "includedInDeck": false}],
		"cards": [card.call("Krenko, Mob Boss", 1, ["Leader"]), card.call("Mountain", 90, null), card.call("Shock", 1, ["Removal", "Maybeboard"]), card.call("Abrade", 1, ["Maybeboard", "Removal"]), card.call("Opt", 1, ["Later"]),
			card.call("Fire // Ice", 1, ["Sideboard"]), card.call("Lurrus of the Dream-Den", 1, [], {"companion": true})]}
	_check(DeckSites.list_from(JSON.stringify(deck).to_utf8_buffer(), "Archidekt") == "About\nName Goblin party\n\nCommander\n1 Krenko, Mob Boss\n\nDeck\n90 Mountain\n1 Shock\n\nSideboard\n1 Fire // Ice\n1 Lurrus of the Dream-Den", "reads a deck of Archidekt: %s" % DeckSites.list_from(JSON.stringify(deck).to_utf8_buffer(), "Archidekt"))
	for broken: String in ["", "<html>", "[]", "{\"error\":\"Deck not found.\"}", "{\"cards\":[1,null,{\"card\":[],\"categories\":[null]}],\"categories\":{},\"name\":5}"]:
		_check(DeckSites.list_from(broken.to_utf8_buffer(), "Archidekt") == "", "reads nothing in %s" % broken)
	field.answer = JSON.stringify(deck).to_utf8_buffer()
	field._link.text = "archidekt.com/decks/7/goblin_party"
	field.read_link()
	for i in 4:
		await process_frame
	_check(field.asked == "https://archidekt.com/api/decks/7/" and list.text.begins_with("About\nName Goblin party\n\nCommander\n1 Krenko, Mob Boss\n") and engine.import_deck(list.text).name == "Goblin party", "keeps the name of the deck: %s" % list.text)
	list.text = "Commander\n1 Oona, Queen of the Fae"
	field.answer = []
	field.read_link()
	for i in 4:
		await process_frame
	_check("did not give this deck" in field._told.text and list.text.begins_with("Commander") and not field._load.disabled, "says that it got nothing, and keeps the list")
	list.text = "4 Shock (M21) 159 *F*\n1 No Such Card"
	list.text_changed.emit()
	_check(field._told.text == "5 cards.\nNot known here: No Such Card.", "says what is in a list: %s" % field._told.text)
	box.free()

	# The start screen gives the engine and the server the names and headings that they know.
	var start: StartScreen = load("res://view/start_screen.tscn").instantiate()
	start.engine = engine
	start.look = Look.new()
	start.looks = [start.look]
	start.online = OnlineClient.new()
	start.add_child(start.online)
	start.options = OPTIONS.duplicate()
	start.wish.merge({"deck": StartScreen.OWN, "list": "4x Shock (M21) 159 *F*\n56 mountain [Land]"}, true)
	root.add_child(start)
	_check(start.own_deck() == "4 Shock\n56 Mountain", "hands on a clean list: %s" % start.own_deck())
	_check(start._import.visible, "offers links for a list of one's own")
	start._change("deck", start._ready_made[0])
	_check(not start._import.visible, "offers no links for a ready deck")
	start.free()


# ---- Where to look from ----

## The menu for the views, and the camera that follows it.
func _test_views() -> void:
	var rig := _new_rig()
	_check(rig.usual == CameraRig.ESSENTIAL and rig.usual_place() == rig.essential(), "a game does not begin with the essential view")
	var menu := ViewMenu.new()
	root.add_child(menu)
	rig.view_changed.connect(menu.mark)
	var words := func() -> Array: return menu._list.get_children().map(func(b: Button) -> String: return b.text)
	_check(words.call() == ["Essential", "From above", "From my seat"], "the menu offers other views: %s" % [words.call()])
	var marked := func() -> Array: return menu._rows.keys().filter(func(v: String) -> bool: return menu._rows[v].theme_type_variation == &"StepNow")
	rig.usual = CameraRig.ABOVE
	rig.go_usual(true)
	_check(rig.view == CameraRig.ABOVE and marked.call() == [CameraRig.ABOVE] and menu._head.text == "From above", "the view from above is not marked")
	_check(rig.camera.global_basis.z.y > 0.99, "from above, the camera does not look down")
	rig.usual = CameraRig.HOME
	rig.go_usual(true)
	_check(marked.call() == [CameraRig.HOME] and rig._at_home, "the own seat is not marked")
	rig.usual = CameraRig.ESSENTIAL
	rig.go_usual(true)
	_check(marked.call() == [CameraRig.ESSENTIAL] and menu._head.text == "Essential" and rig.camera.global_basis.z.y > 0.97, "the essential view is not marked, or does not look down")
	rig.go_home(true)
	rig._move(Vector2(0.1, 0))
	_check(marked.call().is_empty() and menu._head.text == ViewMenu.OWN, "a view is marked that the player left")
	# Folded, only the button takes room.
	await process_frame
	var folded := menu.size.y
	_check(not menu._fold.visible and folded < 50, "the folded menu is %d high" % folded)
	menu._head.pressed.emit()
	await create_timer(ViewMenu.FOLDS * 2).timeout
	_check(menu.is_open and menu.get_combined_minimum_size().y > folded + 3 * 28, "it does not fold open")
	var asked := []
	menu.wanted.connect(func(view: String) -> void: asked.append(view))
	for b: Button in menu._list.get_children():
		b.pressed.emit()
	_check(asked == [CameraRig.ESSENTIAL, CameraRig.ABOVE, CameraRig.HOME] and menu.is_open, "the buttons ask for other views: %s" % [asked])
	menu._head.pressed.emit()
	await create_timer(ViewMenu.FOLDS * 2).timeout
	_check(not menu.is_open and is_equal_approx(menu.get_combined_minimum_size().y, folded), "it does not fold shut")
	# It does not stay above the cards once the mouse has gone.
	menu.position = menu.get_global_mouse_position() - Vector2.ONE * 4
	menu._head.pressed.emit()
	menu._process(ViewMenu.WAITS * 3)
	_check(menu.is_open, "it folds while the mouse is on it")
	menu.position += Vector2.ONE * 200
	menu._process(ViewMenu.WAITS * 0.6)
	_check(menu.is_open, "it folds as soon as the mouse is beside it")
	menu._process(ViewMenu.WAITS * 0.6)
	_check(not menu.is_open and not menu.is_processing(), "it stays open without the mouse")
	menu.free()

	# Q and E turn the view for as long as they are held, and nobody turns while they write.
	_check(not InputMap.get_actions().any(func(action: String) -> bool: return not action.begins_with("ui_") and InputMap.action_get_events(action).any(func(e: InputEvent) -> bool: return e is InputEventKey and e.physical_keycode in [KEY_Q, KEY_E])), "Q and E do something else too")
	rig.go_home(true)
	var turned := func(key: Key) -> float:
		var before: float = rig._to.turn
		_hold(key, true)
		for i in 10:
			rig._process(0.05)
		_hold(key, false)
		rig._process(0.05)
		return rig._to.turn - before
	_check(is_equal_approx(turned.call(KEY_E), 0.5 * CameraRig.TURNS) and rig.view == "", "E does not turn the view to the right")
	_check(is_equal_approx(turned.call(KEY_Q), -0.5 * CameraRig.TURNS), "Q does not turn it to the left")
	var line := LineEdit.new()
	root.add_child(line)
	line.grab_focus()
	_check(turned.call(KEY_E) == 0.0, "the view turns while somebody writes")
	line.free()

	# From above, the camera stays over the board: it does not turn or tilt, only goes closer to the mouse and back.
	var told := [0]
	rig.not_turned.connect(func() -> void: told[0] += 1)
	var times := 0
	for view: String in [CameraRig.ABOVE, CameraRig.ESSENTIAL]:
		times += 1
		rig.usual = view
		rig.go_usual(true)
		_check(turned.call(KEY_E) == 0.0 and rig.view == view, "the %s view turns" % view)
		_check(told == [times], "whoever wants to turn it is told %d times that it stays" % told[0])
		var lean := deg_to_rad(Quarters.LEAN) if view == CameraRig.ESSENTIAL else 0.0
		_check(rig.camera.global_basis.is_equal_approx(Basis(Vector3.RIGHT, lean - PI / 2)), "%s: the camera does not look down" % view)
		var screen := rig.get_viewport().get_visible_rect().size
		var board := Quarters.new(4, screen)
		var above := FromAbove.new(rig.shape.players, screen)
		for cell in board.cells:
			for point: Vector2 in [cell.position, cell.end, cell.get_center()]:
				var at: Vector2 = board.at(point) if view == CameraRig.ESSENTIAL else above.at(point)
				var wanted: Vector2 = board.seen(point) if view == CameraRig.ESSENTIAL else point
				var there := rig.camera.unproject_position(Vector3(at.x, Look.TABLE_HEIGHT, at.y))
				_check(there.distance_to(wanted) < 0.5, "%s: a place on the table is somewhere else on the screen: %s, %s" % [view, there, wanted])
				_check(above.on_screen(above.at(point)).distance_to(point) < 0.01, "from above, a point of the screen is not where it was: %s" % point)
		var mouse := screen * Vector2(0.75, 0.3)
		var ground := Plane(Vector3.UP, Look.TABLE_HEIGHT)
		var below := func() -> Vector3: return ground.intersects_ray(rig.camera.project_ray_origin(mouse), rig.camera.project_ray_normal(mouse))
		var settle := func() -> void:
			for i in 60:
				rig._process(0.1)
		var point: Vector3 = below.call()
		var was: Transform3D = rig.camera.transform
		rig._go_closer(0.7, mouse)
		settle.call()
		_check(rig.camera.position.y < was.origin.y - 0.3 and point.distance_to(below.call()) < 0.01 and rig.view == view, "the wheel does not go closer to what is under the mouse: %s, %s" % [point, below.call()])
		for i in 9:
			rig._go_closer(1.2, Vector2.ZERO)
		rig._move(Vector2(3, 3))
		settle.call()
		_check(rig.camera.transform.is_equal_approx(was), "the whole board does not come back: %s, %s" % [rig.camera.transform, was])
	rig.free()


static func _hold(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


static func _new_rig() -> CameraRig:
	var rig := CameraRig.new()
	var camera := Camera3D.new()
	camera.name = "Camera"
	rig.add_child(camera)
	(Engine.get_main_loop() as SceneTree).root.add_child(rig)
	return rig


# ---- What is heard ----

## Writes down what it would ask, and gets no answers.
class Unanswered extends Pictures:
	var asked: PackedStringArray = []
	func _ask(address: String, body := "") -> Dictionary:
		asked.append(address.trim_prefix(API).uri_decode() + body)
		return {}


## Answers by itself. It knows all cards but one.
class Answering extends Pictures:
	var addresses: PackedStringArray = []
	var silent := false
	var held := false
	func _request(address: String, body := "") -> Array:
		addresses.append(address)
		await get_tree().process_frame
		while held:
			await get_tree().process_frame
		troubled = silent
		if silent:
			return [0, PackedByteArray()]
		if address.begins_with("picture"):
			return [200, Image.create_empty(20, 28, false, Image.FORMAT_RGB8).save_jpg_to_buffer()]
		var data := []
		for one: Dictionary in JSON.parse_string(body).identifiers if body else [{"name": address.uri_decode().get_slice("\"", 1)}]:
			if one.name != "Shock":
				data.append({"name": one.name, "image_uris": {"normal": "picture of " + one.name}})
		return [200, JSON.stringify({"data": data}).to_utf8_buffer()]


## Writes down which pictures the table looks for.
class Noting extends Pictures:
	var files := {}
	func want(_key: String, card: Dictionary, token: bool) -> bool:
		files[file_of(card, token)] = card.name
		return true


func _test_pictures() -> void:
	var usual := Pictures.folder
	Pictures.folder = "user://test-pictures"
	for file in DirAccess.get_files_at(Pictures.folder) if DirAccess.dir_exists_absolute(Pictures.folder) else PackedStringArray():
		DirAccess.remove_absolute(Pictures.folder.path_join(file))
	# A whole deck before the game. The cards that are seen then are there.
	var engine: RefCounted = ClassDB.instantiate("RulesEngine")
	engine.use_real_cards()
	var book := CardBook.new(engine)
	_check(book.definition(CardBook.BUILT_IN).types == ["creature"] and book.definition(CardBook.BUILT_IN + 2).power == 2, "a face-down card is a 2/2")
	_check(not book.definition(CardBook.BUILT_IN + 3).types and not book.definition(0xfffffff).has("power"), "an emblem or the monarch is no creature")
	# What a saved game kept, from an engine with other cards before these.
	var shock := book.find("Shock")
	var delver := book.find("Delver of Secrets")
	var kept := {"seen": {5: ["Shock", shock - 3, 0], 6: ["Shock", shock, 1], 7: ["Delver of Secrets", delver + 2, 0], 8: ["", null, 1], 9: ["No such card", 4, 0], 10: "x", 11: [3]}, "biggest": {"name": "Delver of Secrets", "card": delver - 1}}
	Saves.count_anew(kept, book)
	_check(kept == {"seen": {5: ["Shock", shock, 0], 6: ["Shock", shock, 1], 7: ["Delver of Secrets", delver, 0], 8: ["", null, 1], 9: ["No such card", 4, 0], 10: "x", 11: [3]}, "biggest": {"name": "Delver of Secrets", "card": delver}}, "takes other cards for those of a saved game: %s" % [kept])
	for nothing: Dictionary in [{}, {"seen": null, "biggest": 3}, {"seen": {}, "biggest": {}}]:
		var as_it_was := nothing.duplicate(true)
		Saves.count_anew(nothing, book)
		_check(nothing == as_it_was, "makes something of nothing: %s" % [nothing])
	var deck: Dictionary = engine.parse_deck("4 Krenko, Mob Boss\n4 Shock\n4 Delver of Secrets\n48 Mountain")
	var all := book.all_in([deck, deck])
	_check(all.map(func(one: Array) -> Array: return [one[0].name, one[1]]) == [["Krenko, Mob Boss", false], ["Shock", false], ["Delver of Secrets", false], ["Insectile Aberration", false], ["Mountain", false], ["Goblin", true]], "the cards, their other sides and their tokens: %s" % [all.map(func(one: Array) -> String: return one[0].name)])
	var coming := Answering.new()
	root.add_child(coming)
	coming.expect(all)
	_check(coming.left() == 6, "six pictures are on their way: %d" % coming.left())
	while coming.left():
		await process_frame
	_check(DirAccess.get_files_at(Pictures.folder).size() == 5, "all but one came")
	var asked := coming.addresses.size()
	coming.expect(all)
	_check(coming.left() == 0 and coming.addresses.size() == asked, "nobody asks twice")
	var shown := []
	coming.found.connect(func(key: String, _picture: Texture2D) -> void: shown.append(key))
	coming.broken.connect(func(key: String) -> void: shown.append("broken " + key))
	_check(coming.want("a", all[0][0], false) and coming.want("b", all[5][0], true) and not coming.want("c", all[1][0], false), "two are there, and the third one will not come")
	FileAccess.open(Pictures.file_of(all[4][0], false), FileAccess.WRITE).store_string("no picture")
	coming.want("d", all[4][0], false)
	var until := Time.get_ticks_msec() + 5000
	while shown.size() < 3 and Time.get_ticks_msec() < until:
		await process_frame
	shown.sort()
	_check(shown == ["a", "b", "broken d"] and not FileAccess.file_exists(Pictures.file_of(all[4][0], false)), "a broken one goes: %s" % [shown])
	# Without a connection it stays with text cards, until the next game.
	coming.silent = true
	coming.expect(all)
	while coming.left():
		await process_frame
	_check(coming.troubled and coming.want("d", all[4][0], false) == false, "nothing came")
	coming.silent = false
	coming.expect(all)
	while coming.left():
		await process_frame
	_check(not coming.troubled and FileAccess.file_exists(Pictures.file_of(all[4][0], false)), "it tries again with the next game")
	coming.free()
	await _test_waiting_for_pictures()
	for file in DirAccess.get_files_at(Pictures.folder):
		DirAccess.remove_absolute(Pictures.folder.path_join(file))

	# What the table looks for in a game was there before.
	var noting := Noting.new()
	var faces := CardFaces.new()
	faces.definition = book.definition
	faces.pictures = noting
	faces.add_child(noting)
	root.add_child(faces)
	var ready: Dictionary = engine.ready_decks("commander")
	var decks: Array = ready.values().slice(0, 2).map(func(list: String) -> Dictionary: return engine.parse_deck(list))
	_check(engine.start({"format": "commander", "seed": 5, "seats": decks.map(func(one: Dictionary) -> Dictionary: return {"name": "A", "deck": one, "bot": "rules"})}), engine.problem)
	for i in 250:
		engine.run_bots(8)
		var view: Dictionary = engine.handle(0, {"type": "look"}).view
		for c: Dictionary in view.battlefield + view.exile + view.players[0].graveyard + view.players[1].graveyard + view.players[0].command:
			if c.now.name:
				faces.front(c)
	var before := {}
	for one: Array in book.all_in(decks):
		before[Pictures.file_of(one[0], one[1])] = true
	var late := noting.files.keys().filter(func(file: String) -> bool: return not before.has(file)).map(func(file: String) -> String: return noting.files[file])
	_check(noting.files.size() > 20 and late.is_empty(), "%d pictures, and these were not expected: %s" % [noting.files.size(), late])
	# A creature that became a copy of another card has the picture of that card, whatever its colours are.
	faces.called = book.called
	var copy := CardBook.as_card(book.called("Shock"), book.find("Shock"))
	copy.now.merge({"name": "Krenko, Mob Boss", "colors": []}, true)
	noting.files.clear()
	faces.front(copy)
	_check(noting.files.keys() == [Pictures.file_of(all[0][0], false)], "a copy asks for a picture of its own: %s" % noting.files)
	faces.free()

	var pictures := Unanswered.new()
	root.add_child(pictures)
	pictures.want("a", {"name": "Goblin", "colors": ["R"], "power": 1, "toughness": 1}, true)
	pictures.want("b", {"name": "Treasure", "colors": [], "power": null, "toughness": null}, true)
	# The colours of a real card come from its cost, also when a token is a copy of it.
	pictures.want("c", {"name": "Grizzly Bears", "colors": null, "power": 2, "toughness": 2}, true)
	pictures.want("d", {"name": "Forest", "colors": null}, false)
	for i in 3:
		await process_frame
	_check(Array(pictures.asked) == ["/collection{\"identifiers\":[{\"name\":\"Grizzly Bears\"},{\"name\":\"Forest\"}]}",
		"/search?q=include:extras layout:token !\"Goblin\" c=R pow=1 tou=1", "/search?q=include:extras layout:token !\"Treasure\" c=c"], "asks for pictures in another way: %s" % pictures.asked)
	pictures.free()
	DirAccess.remove_absolute(Pictures.folder)
	Pictures.folder = usual


## An ability is on a card of its own, with the picture of its card and no other words than its own.
func _test_abilities() -> void:
	var engine: RefCounted = ClassDB.instantiate("RulesEngine")
	engine.use_real_cards()
	var book := CardBook.new(engine)
	var prince := book.called("Charming Prince")
	var modes: Array = prince.abilities[0].triggered.do.modes
	var played := {"id": 9, "source": 4, "controller": 0, "name": "Charming Prince", "text": prince.text, "own_text": prince.text, "triggered": true}
	var said := func(more: Dictionary, choosing := false) -> String: return Wording.ability(played.merged(more, true), prince, choosing)
	_check(said.call({"modes": []}, true).begins_with("When this enters: choose 1:\n1. scry 2.\n2. gain 3 life.\n3. exile target"), "the modes have no numbers: " + said.call({"modes": []}, true))
	_check(said.call({"modes": [1]}) == "When this enters: gain 3 life.", "more than the chosen mode: " + said.call({"modes": [1]}))
	_check(said.call({"modes": [0, 1]}) == "When this enters:\n• scry 2.\n• gain 3 life.", "two modes: " + said.call({"modes": [0, 1]}))
	_check(said.call({"parts": [{"effects": modes[1].effects}]}) == "When this enters: gain 3 life.", "the chosen mode on the stack: " + said.call({"parts": [{"effects": modes[1].effects}]}))
	_check(said.call({"parts": [{"effects": []}, {"effects": modes[0].effects}]}) == "When this enters: scry 2.", "what comes with every mode counts as one")
	_check(said.call({"parts": [{"effects": [{"draw": 5}]}]}) == prince.text, "something else than the card says")
	var guardian := {"text": "Flying. {1}{W}: choose a color, then do this: that.", "own_text": "{1}{W}: choose a color, then do this: that.", "modes": []}
	_check(Wording.ability(guardian, {}) == guardian.own_text, "a choice while it resolves is no mode")
	_check(Wording.ability({"text": "One: this. // Two: that.", "modes": []}, {}) == "One: this.\nTwo: that.", "without words of its own, it is not the whole card")

	var faces := CardFaces.new()
	var noting := Noting.new()
	faces.definition = book.definition
	faces.called = book.called
	faces.pictures = noting
	faces.add_child(noting)
	var number := book.find("Invasion of Gobakhan")
	var source := CardBook.as_card(book.definition(number), number)
	var ability := CardBook.as_ability(CardBook.as_card(book.definition(number), number, {"id": 9}), source, {"name": source.now.name, "kind": "triggered"}, "Do this.")
	_check(TableLayout.is_wide(source) and not TableLayout.is_wide(ability), "the ability of a battle lies on its side")
	_check(Wording.all_about(null, ability, 0) == "Invasion of Gobakhan\nTriggered ability", "beside an ability stands again what it does: " + Wording.all_about(null, ability, 0))
	_check(ability.kind == "Triggered ability" and ability.text == "Do this." and ability.id == 9, "the card of an ability: %s" % ability)
	var front := faces.front(ability)
	_check(noting.files.values() == ["Invasion of Gobakhan"] and front != faces.front(source) and front == faces.front(ability.duplicate(true)), "looks for the picture of its card: %s" % noting.files)
	_check(faces._to_draw.is_empty(), "it is drawn before there is anything to see of its card")
	var key := CardFaces.key_of(source)
	var image := Image.create(488, 680, true, Image.FORMAT_RGBA8)
	faces._show(key, image)
	_check(faces._to_draw.size() == 1 and faces._art_of(faces._to_draw[0].whole).is_empty(), "without a picture it is drawn like other cards without one")
	faces._show(CardFaces.key_of(ability), image)
	faces._drawn.erase(key)
	faces._paint(key, ImageTexture.create_from_image(image))
	var art := faces._art_of(faces._to_draw[-1].whole)
	_check(faces._to_draw.size() == 2 and art.art.get_size() == Vector2(680, 488) and Rect2(Vector2.ZERO, art.art.get_size()).encloses(art.region), "it is not drawn again with the picture of its card: %s" % art)
	var painted: Texture2D = faces._materials[key].albedo_texture
	faces._show(key, image)
	_check(faces._materials[key].albedo_texture == painted, "a drawn card takes the place of a picture")
	var before: Texture2D = front.albedo_texture
	faces._show(CardFaces.key_of(ability), image)
	_check(front.albedo_texture != before, "an ability keeps its first look")

	# What died before its ability was seen has no picture, and its name does not get a wrong one.
	var gone := CardBook.as_ability(CardBook.as_card(book.called("Shock"), -1), null, {"name": "Shock"}, "Do that.")
	faces.front(gone)
	_check(not faces._materials.has(CardFaces.key_of(CardBook.as_card(book.called("Shock"), book.find("Shock")))) and faces._to_draw[-1].key == CardFaces.key_of(gone) and faces._art_of(faces._to_draw[-1].whole).is_empty(), "an ability without its card")

	# It stands at the right as long as the player chooses, whatever the others did before.
	var hud: Hud = load("res://view/hud.tscn").instantiate()
	hud.faces = faces
	root.add_child(hud)
	hud.add_child(faces)
	await process_frame
	hud.showcase([{"card": source, "text": "Bo casts it", "seconds": 60.0, "color": Color.RED}])
	hud.show_ability(ability)
	hud.fade_showcase(false, 0.1)
	_check(hud._showcase.visible and hud._showcase_card.texture == front.albedo_texture and not hud._showcase_text.is_visible_in_tree(), "the ability is not shown while you choose")
	hud.preview(source, true)
	hud.fade_showcase(false, 0.1)
	_check(hud._showcase.visible, "a target at the left hides the ability")
	hud.preview(source, false, 300)
	hud.show_ability({})
	hud.show_ability(ability)
	_check(not hud._preview.visible and hud._preview_box.offset_bottom < -300, "the words about a card in the hand go away from it")
	hud.preview(source)
	hud.preview({})
	hud.show_ability({})
	hud.fade_showcase(false, 0.1)
	_check(hud._showcase.visible and hud._showcase_card.texture != front.albedo_texture and hud._showcase_text.is_visible_in_tree(), "the play of somebody else does not come back")
	hud._showcase_until = 0
	hud.fade_showcase(false, 1)
	_check(not hud._showcase.visible, "it stays for ever")
	# Each of several plays is seen, and none of them hides because the player looks at a card at the left.
	var seen := []
	var plays: Array[Dictionary] = []
	for i in Hud.WAITING + 2:
		plays.append({"card": source, "text": "%d" % i, "seconds": 60.0, "color": Color.RED})
	hud.preview(source, true)
	hud.showcase(plays)
	for i in Hud.WAITING + 2:
		hud.fade_showcase(false, 0.01)
		hud.fade_showcase(false, 0.01)
		if hud._showcase.visible:
			seen.append(hud._showcase_text.text)
		hud._showcase_until = 0
	_check(seen == ["2", "3", "4", "5"], "these plays were seen: %s" % [seen])
	hud._showcase_since = Time.get_ticks_msec()
	hud._showcase_until = hud._showcase_since + 60000
	hud.showcase([plays[0]])
	_check(hud._showcase_until == hud._showcase_since + int(Hud.SEEN * 1000), "a play waits for a minute until another one is over")
	hud.preview({})
	for top: float in [64, 200, 330]:
		var from := Hud.grows_from(top, 430, 700)
		var begins := top + from * (1 - Hud.CLOSE)
		_check(begins >= 7.9 and (begins + 430 * Hud.CLOSE <= 700.1 or is_equal_approx(begins, 8) or from == 430), "what comes close at %d goes over the edge: from %f to %f" % [top, begins, begins + 430 * Hud.CLOSE])
	_check(Hud.grows_to(Vector2(200, 400), Vector2(220, 480)) == 1.1, "what comes close is larger than its room")
	_check(Hud.grows_to(Vector2(200, 400), Vector2(220, 390)) == 1.0, "what comes close gets smaller")
	_check(Hud.grows_to(Hud.SHOWCASE) == Hud.CLOSE, "what others play does not come close")
	hud.queue_free()
	await process_frame
	var places: Array[Vector2] = [Vector2(1300, 64), Vector2(178, 64)]
	_check(Hud.clear_of([Vector2(800, 300)], places, Hud.SHOWCASE) == places[0], "it goes away from its place without need")
	_check(Hud.clear_of([Vector2(800, 300), Vector2(1400, 300)], places, Hud.SHOWCASE) == places[1], "it covers a target")
	_check(Hud.clear_of([Vector2(300, 300), Vector2(1400, 300)], places, Hud.SHOWCASE) == places[0], "it moves for nothing")


## Before a game, the start screen waits for the pictures. The player can begin without them.
func _test_waiting_for_pictures() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	main.remember = false
	root.add_child(main)
	while not main.start:
		await process_frame
	var start: StartScreen = main.start
	var slow := Answering.new()
	slow.held = true
	start._faces.pictures = slow
	start._faces.add_child(slow)
	var began := []
	start.begun.disconnect(main.begin)
	start.begun.connect(func(wish: Dictionary) -> void: began.append(wish))
	start.wish.merge({"opponents": 1, "format": "sixty_card", "deck": ""}, true)
	start._fill()
	start._begin()
	for i in 5:
		await process_frame
	_check(began.is_empty() and start._start.text.begins_with("Getting card pictures, 0 of ") and not start._start.disabled, "it waits for pictures: %s" % start._start.text)
	start._start.pressed.emit()
	for i in 3:
		await process_frame
	_check(began.size() == 1 and start._start.text == StartScreen.PLAY, "pressing again begins without them")
	# Whoever changes something while waiting does not want that game any more.
	start._begin()
	await process_frame
	start._fill()
	for i in 3:
		await process_frame
	_check(began.size() == 1 and start._start.text == StartScreen.PLAY and not start._start.disabled, "another choice ends the waiting")
	# A first game takes over, and begins once.
	start._begin()
	await process_frame
	start._begin_first()
	for i in 3:
		await process_frame
	_check(began.size() == 1 and start._waits, "the first game waits instead")
	slow.held = false
	var until := Time.get_ticks_msec() + 20000
	while began.size() == 1 and Time.get_ticks_msec() < until:
		await process_frame
	_check(began.size() == 2 and began[1].get("guide") and slow.left() == 0, "it begins with all of its pictures: %d left" % slow.left())
	# Nobody waits without a connection.
	slow.silent = true
	start.wish.deck = start._ready_made[-1]
	start._fill()
	start._begin()
	until = Time.get_ticks_msec() + 3000
	while began.size() == 2 and Time.get_ticks_msec() < until:
		await process_frame
	_check(began.size() == 3, "without a connection the game begins at once")
	main.free()


func _test_sounds() -> void:
	var all := Sounds.files()
	var played := {}
	var called := RegEx.create_from_string("(?:sounds\\.play|\\bplay|sounded\\.emit)\\(\"([a-zA-Z_]*[a-zA-Z])\"")
	for folder: String in ["res://", "res://view", "res://looks", "res://realms"]:
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() == "gd":
				var code := FileAccess.get_file_as_string(folder.path_join(file))
				for name: String in all:
					if "\"%s\"" % name in code.to_lower():
						played[name] = true
				for found in called.search_all(code):
					var name := found.get_string(1).to_lower()
					_check(all.has(name), "%s plays %s, and there is a file for it" % [file, name])
	played.merge({"cast_w": true, "cast_u": true, "cast_b": true, "cast_r": true, "cast_g": true, "fire": true, "pluck": true, "pad": true})
	for name: String in all:
		_check(played.has(name), "the sound %s is played somewhere" % name)
		for path: String in all[name]:
			var one: AudioStream = load(path)
			_check(one != null and one.get_length() > 0.01, "%s can be read" % path)
			if one is AudioStreamWAV:
				_check((one.loop_mode != AudioStreamWAV.LOOP_DISABLED) == (name == "fire"), "only the fire goes on and on: %s" % path)
	for name: String in Sounds.TUNED + Sounds.IN_LINE.keys() + Sounds.HUSHED.keys():
		_check(all.has(name), "there is a sound called %s" % name)

	var sounds := Sounds.new()
	root.add_child(sounds)
	for i in 200:
		if sounds._ours.size() == all.size():
			break
		await process_frame
	_check(sounds._ours.size() == all.size(), "all sounds are read at the start")
	var heard: Array[String] = []
	sounds.began.connect(func(name: String) -> void: heard.append(name))
	for i in 12:
		sounds.play("untap", Vector3(i * 0.1, 0.8, 0))
		sounds.play("cast_W", Vector3.ZERO)
	_check(heard == ["untap", "cast_w"], "the first of many cards is heard at once, and a spell only once")
	await create_timer(Sounds.IN_LINE.untap * (Sounds.LONGEST + 2) / 1000.0).timeout
	_check(heard.count("untap") == Sounds.LONGEST and heard.count("cast_w") == 1, "the others follow, but not for long")
	heard.clear()
	sounds.play("no such sound")
	_check(heard.is_empty(), "a sound that is not there does no harm")

	sounds.play("big_hit")
	await create_timer(0.25).timeout
	_check(sounds._music._player.volume_db < -6, "the music steps back for a heavy blow")

	var own := AudioStreamWAV.new()
	sounds.use({"cast": own, "cast_R": sounds._ours.hit, "tap": own})
	_check(sounds._stream("cast_g") == own and sounds._stream("cast_r") == sounds._ours.hit and sounds._stream("untap") == own, "a look brings its own sounds")
	_check(sounds._stream("place") == sounds._ours.place, "and leaves the others alone")
	sounds.use({})
	_check(sounds._stream("cast_g") == sounds._ours.cast_g, "the next look does not get them")

	heard.clear()
	var button := Button.new()
	var box := CheckBox.new()
	root.add_child(button)
	root.add_child(box)
	button.pressed.emit()
	box.button_pressed = true
	box.pressed.emit()
	button.mouse_entered.emit()
	button.disabled = true
	button.mouse_entered.emit()
	_check(heard == ["click", "on", "hover"], "buttons sound like what they do: %s" % [heard])
	button.free()
	box.free()
	heard.clear()
	var slider := HSlider.new()
	slider.value = 3
	root.add_child(slider)
	_check(heard.is_empty(), "a slider is silent until somebody moves it")
	# By the same clock as the sounds: a timer may end early after a slow picture.
	var later := Time.get_ticks_msec() + Sounds.APART + 20
	while Time.get_ticks_msec() < later:
		await process_frame
	slider.value = 4
	_check(heard == ["hover"], "then it ticks: %s" % [heard])
	slider.free()

	sounds.set_volumes({"sound": 0.0, "room": 0.5, "music": 1.0})
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Table")) and is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Room")), 0.25), "volumes go to their buses")
	sounds.set_volumes({"sound": 1.0, "room": 1.0, "music": 1.0})
	var places: Array[Vector3] = [Vector3.ZERO, Vector3.ONE]
	sounds.burn(places)
	_check(sounds._fires.size() == 2 and sounds._fires.all(func(one: AudioStreamPlayer3D) -> bool: return one.playing), "every fire crackles")
	sounds.free()


## Every kind of event has its own sound.
func _test_told() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	main.remember = false
	root.add_child(main)
	while not main.start:
		await process_frame
	_check(root.title == main.NAME and main.start.get_node("%Title").text == main.NAME, "the window and the start screen have the same name: %s" % root.title)
	_check(ProjectSettings.get_setting("application/config/name") == "Card Table 3D", "another name here would hide everybody's saved games")
	main.start.wish.opponents = 1
	main._settings.delay = 0.0
	main.start._begin()
	for i in 600:
		if main.view and main.game.my_turn_to_choose() and main._sounds._ours.size() == Sounds.files().size():
			break
		await process_frame
	var view: TableView = main.view
	var me: int = main.game.seat
	var other := 1 - me
	var card: int = view.cards.keys()[0]
	var heard: Array[String] = []
	main._sounds.began.connect(func(name: String) -> void: heard.append(name))
	for one: Array in [
		["turn", {"type": "turn_began", "player": me}],
		["turn_other", {"type": "turn_began", "player": other}],
		["cast", {"type": "spell_cast", "player": me, "spell": -1}],
		["ability", {"type": "ability_activated", "player": me, "source": card, "item": -1}],
		["ability", {"type": "stack_copied", "player": me, "item": -1, "of": -1}],
		["trigger", {"type": "ability_triggered", "player": me, "source": card, "item": -1, "targets": []}],
		["attack", {"type": "attackers_declared", "player": me, "attackers": [card]}],
		["", {"type": "attackers_declared", "player": me, "attackers": []}],
		["block", {"type": "blocked", "blocker": card, "attacker": card}],
		["tap", {"type": "tapped", "object": card}],
		["untap", {"type": "untapped", "object": card}],
		["draw", {"type": "drew", "player": other, "card": -1}],
		["discard", {"type": "milled", "player": me, "card": card}],
		["discard", {"type": "discarded", "player": me, "card": card}],
		["token", {"type": "token_created", "token": card, "card": 0, "controller": me}],
		["flip", {"type": "transformed", "object": card, "card": 0}],
		["flip", {"type": "turned_face_up", "object": card, "card": 0}],
		["flip", {"type": "turned_face_down", "object": card}],
		["exile", {"type": "moved", "old": card, "new": null, "card": 0, "owner": me, "from": "battlefield", "to": "exile"}],
		["", {"type": "moved", "old": card, "new": null, "card": 0, "owner": me, "from": "library", "to": "hand"}],
		["shuffle", {"type": "shuffled", "player": me}],
		["destroy", {"type": "destroyed", "object": card}],
		["destroy", {"type": "sacrificed", "player": me, "object": card}],
		["counter", {"type": "countered", "item": card}],
		["counters", {"type": "counters_added", "object": card, "kind": "+1/+1", "count": 1, "by": me}],
		["counters", {"type": "player_got_counters", "player": me, "kind": "poison", "count": 1}],
		["coin", {"type": "coin_flipped", "player": me, "won": true}],
		["dice", {"type": "dice_rolled", "player": me, "sides": 20, "natural": 7, "result": 7}],
		["heal", {"type": "life_gained", "player": me, "amount": 2}],
		["loss", {"type": "life_lost", "player": me, "amount": 2}],
		["hit", {"type": "damage", "source": -1, "to": {"player": other}, "amount": 2, "combat": true}],
		["burn", {"type": "damage", "source": -1, "to": {"player": other}, "amount": 2, "combat": false}],
		["big_hit", {"type": "damage", "source": -1, "to": {"player": other}, "amount": 6, "combat": true}],
	]:
		main._sounds._free.clear()
		heard.clear()
		view._story.tell([{"event": one[1], "text": ""}])
		_check(heard == ([one[0]] if one[0] else []), "%s sounds like %s: %s" % [one[1].type, one[0], heard])
	for winner: int in [me, other]:
		main._sounds._free.clear()
		heard.clear()
		view._story._end(winner)
		_check(heard == ["win" if winner == me else "lose"], "the end of the game is heard: %s" % [heard])
	await _test_keyword_moments(view, me, heard)
	main.leave()
	for i in 3:
		await process_frame
	main.free()


## One creature with four keywords fights: what matters for each is seen, and nothing is told twice or too early.
func _test_keyword_moments(view: TableView, me: int, heard: Array[String]) -> void:
	var story := view._story
	var ids := view.cards.keys().slice(0, 2)
	var by: Card3D = view.cards[ids[0]]
	var target: Card3D = view.cards[ids[1]]
	var about := _permanent(ids[0], me, "creature")
	about.now.keywords = ["flying", "trample", "deathtouch", "lifelink"]
	by.write(about, true, "1/1")
	target.write(_permanent(ids[1], 1 - me, "creature"), true, "1/1")
	_check(view.card_of(-7) == null, "a card that nobody knows is no card")
	_check((await _begins(view, [{"type": "damage", "source": ids[0], "to": {"object": -7}, "amount": 1, "combat": true}]))[0] == 0 and not story._gives, "something is shown where what was hit is gone")
	var fight := [
		{"type": "damage", "source": ids[0], "to": {"object": ids[1]}, "amount": 1, "combat": true}, {"type": "damage", "source": ids[0], "to": {"player": 1 - me}, "amount": 3, "combat": true},
		{"type": "life_lost", "player": 1 - me, "amount": 3}, {"type": "life_gained", "player": me, "amount": 4},
	].map(func(e: Dictionary) -> Dictionary: return {"event": e, "text": ""})
	for strong: bool in [true, false]:
		view.game.settings.effects = strong
		view.use_settings()
		heard.clear()
		story.tell(fight)
		_check(story._run_over == {ids[0]: ids[1]}, "who tramples over a blocker is known: %s" % story._run_over)
		_check(view.moments.get_child_count() == (3 if strong else 0), "the ground tears on both parts of the way and life streams only with effects: %d" % view.moments.get_child_count())
		_check(story._poisoned.has(ids[1]) == strong, "and only then is there poison")
		_check(not strong or story._poisoned[ids[1]] > story._hits[ids[0]], "the poison comes after the blow")
		if strong:
			_check(not "heal" in heard, "life is gained when it arrives")
		for i in 60:
			if "heal" in heard:
				break
			await create_timer(0.05).timeout
		_check(heard.count("heal") == 1, "and it is heard once: %s" % [heard])
		for i in 60:
			if view.moments.get_child_count() == 0:
				break
			await create_timer(0.05).timeout
		_check(view.moments.get_child_count() == 0, "nothing of it stays")
	view.game.settings.effects = true
	view.use_settings()
	await _test_more_moments(view, ids, me)
	await _test_spectacle(view, me)


## What these events begin: how many moments on the table, and how many on the two cards. All of it is gone afterwards.
func _begins(view: TableView, events: Array) -> Array:
	view._story.tell(events.map(func(e: Dictionary) -> Dictionary: return {"event": e, "text": ""}))
	var of_cards := func() -> int:
		return view.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool:
			return m.get_parent() is Card3D and m.material_override in KeywordMoments._paints.values() and not m.is_queued_for_deletion()).size()
	var out := [view.moments.get_child_count(), of_cards.call()]
	for i in 100:
		if view.moments.get_child_count() == 0 and of_cards.call() == 0:
			break
		await create_timer(0.05).timeout
	_check(view.moments.get_child_count() == 0 and of_cards.call() == 0, "nothing of it stays")
	return out


## A commander comes, a large spell is cast, waits and happens, at the real table, with and without what the player wants to see.
func _test_spectacle(view: TableView, me: int) -> void:
	var game := view.game
	var board: Board = view.get_tree().get_nodes_in_group("board").filter(func(one: Board) -> bool: return one.is_visible_in_tree())[0]
	var creature: Card3D = view.cards.values().filter(func(card: Card3D) -> bool: return "creature" in card.data.now.types and card.data.get("zone", "battlefield") == "battlefield")[0]
	var tell := func(events: Array) -> void: view.spectacle.tell(events.map(func(e: Dictionary) -> Dictionary: return {"event": e, "text": ""}))
	# Whatever lies on the table, somebody has a land.
	var land := _permanent(9002, me, "land")
	land.now.subtypes = ["Forest"]
	game.state.view.battlefield.append(land)
	for on: bool in [true, false]:
		for key: String in ["large_spells", "entrances", "lands_grow"]:
			game.settings[key] = on
		view.use_settings()
		_check(view.spectacle.large_spells == on and view.spectacle.entrances == on, "the options say what is shown")
		_check(board.growth._shown.any(func(one: Dictionary) -> bool: return not one.is_empty()) == on, "something grows only if it is wanted: %s" % on)
		game.hold = 0.0
		view.spectacle._spells[9001] = {"colors": ["R"], "power": 0.8, "commander": false}
		tell.call([{"type": "resolved", "item": 9001}])
		_check((board.surge._wave != null and board.surge._wave.visible) == on and (game.hold > 0) == on, "a wave runs only if it is wanted: %s" % on)
		view.spectacle.stop()
		creature.data.commander = true
		tell.call([{"type": "moved", "old": null, "new": creature.data.id, "card": 0, "owner": me, "from": "stack", "to": "battlefield"}])
		_check((view.spectacle.entrance.get_child_count() > 0) == on, "a commander has an entrance only if it is wanted: %s" % on)
		creature.data.erase("commander")
		view.spectacle.stop()
		await process_frame
	game.state.view.battlefield.erase(land)
	for key: String in ["large_spells", "entrances", "lands_grow"]:
		game.settings[key] = true
	view.use_settings()
	for on: bool in [true, false]:
		game.settings.reactions = on
		var them := view.people[1 - me]
		them.idle.habit = ""
		view.react(1 - me, "amazed", 0.9)
		_check((them.idle.habit == "gasp" if them.is_visible_in_tree() else view.hud._moods.has(1 - me)) == on, "somebody reacts only if that is wanted: %s" % on)
		view.hud._moods.clear()
	game.settings.reactions = true


func _test_more_moments(view: TableView, ids: Array, me: int) -> void:
	var a: Card3D = view.cards[ids[0]]
	var b: Card3D = view.cards[ids[1]]
	var have := func(mine: Array, theirs: Array, mine_too := {}, theirs_too := {}) -> void:
		var one := _permanent(ids[0], me, "creature").merged(mine_too, true)
		var other := _permanent(ids[1], 1 - me, "creature").merged(theirs_too, true)
		one.now.merge({"keywords": mine, "colors": []})
		other.now.merge({"keywords": theirs, "colors": []})
		a.write(one, true, "1/1")
		b.write(other, true, "1/1")
	var attack := [{"type": "attackers_declared", "player": me, "attackers": [ids[0]]}]
	var hit := {"type": "damage", "source": ids[0], "to": {"object": ids[1]}, "amount": 1, "combat": true}
	var back := {"type": "damage", "source": ids[1], "to": {"object": ids[0]}, "amount": 1, "combat": true}
	var first := {"type": "step_began", "step": "first_strike_damage"}
	var then := {"type": "step_began", "step": "combat_damage"}
	have.call(["haste"], [], {"sick": true})
	_check(await _begins(view, attack) == [1, 0], "who attacks on the turn it came rushes")
	have.call(["haste"], [])
	_check(await _begins(view, attack) == [0, 0], "but not later")
	have.call(["vigilance", "menace"], [])
	_check(await _begins(view, attack) == [1, 1], "an eye opens, and jaws close")
	have.call(["vigilance"], [], {"tapped": true})
	_check(await _begins(view, attack) == [0, 0], "no eye opens on a tapped card")
	have.call(["first_strike"], [])
	_check(await _begins(view, [first, hit]) == [1, 0], "a cut before the others strike")
	_check(await _begins(view, [then, hit]) == [0, 0], "and none together with them")
	have.call(["double_strike"], [])
	_check(await _begins(view, [first, hit, then, hit, back]) == [2, 0], "two cuts for who strikes twice")
	have.call([], ["reach", "defender"])
	_check(await _begins(view, [{"type": "blocked", "blocker": ids[1], "attacker": ids[0], "first": true}]) == [1, 0], "a wall, and no threads for what walks")
	have.call(["flying"], ["reach"])
	_check(await _begins(view, [{"type": "blocked", "blocker": ids[1], "attacker": ids[0], "first": true}]) == [1, 1], "threads and a net for what flies")
	have.call([], ["ward"])
	var aimed := {"type": "became_target", "target": {"object": ids[1]}, "item": ids[0], "by": me}
	var wards := {"type": "ability_triggered", "player": 1 - me, "source": ids[1], "item": -5, "targets": []}
	_check(await _begins(view, [wards]) == [0, 0], "another ability of a creature with ward is no ward")
	_check(await _begins(view, [aimed, wards]) == [0, 1], "letters rise when somebody aims at it")
	_check(await _begins(view, [{"type": "countered", "item": ids[0]}]) == [1, 0], "and a bolt hits whoever did not pay")
	_check(await _begins(view, [{"type": "countered", "item": ids[0]}]) == [0, 0], "once")
	_check(await _begins(view, [aimed, wards, {"type": "resolved", "item": ids[0]}, {"type": "countered", "item": ids[0]}]) == [0, 1], "but not whoever paid")
	# What lies on the battlefield is what the engine says, so these two lie there now.
	var state: Dictionary = view.game.state
	var was: Array = state.view.battlefield
	var decision: Variant = state.decision
	have.call([], ["indestructible", "hexproof"], {}, {"damage": 1})
	state.view.battlefield = [a.data, b.data]
	_check(await _begins(view, [then, hit]) == [0, 1], "what others die from turns it to steel")
	_check(await _begins(view, [then, hit, hit]) == [0, 1], "once, however many hit it")
	b.data.damage = 0
	_check(await _begins(view, [then, hit]) == [0, 0], "and a scratch does not")
	a.data.now.keywords = ["deathtouch"]
	a.write(a.data, true, "1/1")
	_check(await _begins(view, [then, hit]) == [0, 2], "but poison does, after it covered it")
	state.decision = {"player": me, "kind": {"choose_target": {"source": 7, "index": 0}}, "options": [{"choice": {"target": {"object": ids[0]}}, "text": ""}]}
	var announced: Variant = state.view.get("announcing")
	if view.game.my_turn_to_choose():
		state.view.announcing = {"source": 7, "card": null, "name": "", "text": "Target creature you control fights target creature you don't control.", "controller": me}
		_check(not view._story.is_safe(ids[1]), "no shield if only own creatures are wanted")
		state.decision.kind.choose_target.index = 1
		_check(view._story.is_safe(ids[1]), "but for the second target, which is somebody else's")
		state.decision.kind.choose_target.index = 0
		state.view.announcing.text = "Target creature gets +3/+3 until end of turn."
		_check(await _begins(view, []) == [0, 1], "a shield stands over what cannot be chosen")
		_check(await _begins(view, []) == [0, 0], "only when you begin to choose")
		_check(view._story.refuse(ids[1]) and not view._story.refuse(ids[0]), "and again if you try it")
		state.decision.options = [{"choice": {"target": {"player": me}}, "text": ""}]
		_check(not view._story.is_safe(ids[1]), "but not if no creature can be chosen")
	else:
		_check(false, "it is my turn to choose in this test")
	state.view.announcing = announced
	state.decision = decision
	state.view.battlefield = was
	await _begins(view, [])


## Two of four give up at once: they put their cards down and weep, and the game goes on without them.
func _test_out() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	main.remember = false
	root.add_child(main)
	while not main.start:
		await process_frame
	main.start.wish.merge({"opponents": 3, "format": "open", "deck": ""}, true)
	main.start._fill()
	main._settings.delay = 0.0
	main._settings.begins_with = CameraRig.HOME
	main.start._begin()
	for i in 1200:
		if main.view and main.game.my_turn_to_choose() and not main.view._undealt and main._sounds._ours.size() == Sounds.files().size():
			break
		await process_frame
	var view: TableView = main.view
	var game: TableGame = main.game
	var me := game.seat
	_check(view.people.size() == 4 and me == 0, "four play")
	var heard: Array[String] = []
	main._sounds.began.connect(func(name: String) -> void: heard.append(name))
	for i in 60:
		if view._hands[1] and view._hands[2] and view._hands[3]:
			break
		await create_timer(0.1).timeout
	var held: Array = [1, 2, 3].map(func(seat: int) -> int: return view._hands[seat].size())
	_check(held.min() > 0, "the others hold cards: %s" % [held])
	for seat: int in [1, 2]:
		_check(game.engine.handle(seat, {"type": "concede", "seen": 0}).type == "update", "anybody can give up at any time")
	game.ask({"type": "look"})
	_check(game.state.view.result == null and game.state.view.players[1].lost and game.state.view.players[2].lost, "two are out, two play on")
	var words: Array = view.hud._announced
	_check(words.size() == 2 and not words[0].get_rect().grow(-9).intersects(words[1].get_rect().grow(-9)), "both names can be read: %s" % [words.map(func(one: Label) -> Rect2: return one.get_rect())])
	await create_timer(1.4).timeout
	_check(view.people.map(func(one: TableCharacter) -> bool: return one.beaten) == [false, true, true, false], "only those who are out give up")
	_check(view.mourned_at(1) == null and view.mourned_at(0) is Vector2, "only whoever is not to be seen has a large picture")
	_check(not view.hud._root.get_children().any(func(one: Node) -> bool: return one is Sorrow), "so there is none for these two")
	_check(heard.count("loss") in [1, 2], "that is heard: %s" % [heard])
	_check(view.effects._kept.has("smoke"), "smoke rises from their fire")
	_check(game.is_over() or game.my_turn_to_choose() or game.running, "the game does not wait for them")
	for seat: int in [1, 2]:
		_check(view._hands[seat].size() == held[seat - 1] and view.people[seat].holding == 0, "they let go of their cards, which still lie there")
		for card: Card3D in view._hands[seat]:
			var at := card.goal.origin
			_check(at.y < Look.TABLE_HEIGHT + 0.06 and card.goal.basis.y.normalized().y < -0.95, "face down, on the table: %s" % at)
	_check(view._hands[3].size() == held[2] and view.people[3].holding == held[2], "the last one still holds them")
	await create_timer(TableView.LIES + 1.0).timeout
	_check(view.hud._announced.is_empty(), "the words have faded")
	_check(view._hands[1].is_empty() and view._hands[2].is_empty() and view._clearing.is_empty(), "later they are gone")
	# Somebody who was only out of a game within the game sits up again, and nobody gives up twice.
	game.state.view.players[1].lost = false
	view._story.tell([])
	_check(not view.people[1].beaten and view.people[2].beaten, "back in the game around it nobody is sad")
	game.state.view.players[1].lost = true
	view._story.tell([])
	_check(view.people[1].beaten and view.people[1].idle.habit == "", "what happened before we came is not told")
	view.people[1]._process(0.02)
	_check(view.people[1].slump > 0.7, "but seen")
	# Whoever falls in a fight gives up when the blow arrives, not before. From above nobody is there to see it, and after
	# that it is over.
	main.rig.go_above(true)
	for i in 30:
		if view.plain:
			break
		await process_frame
	view.effects._kept.erase("smoke")
	game.state.view.players[3].lost = true
	view._story.tell([{"type": "damage", "source": view.cards.keys()[0], "to": {"player": 3}, "amount": 40, "combat": true}, {"type": "player_lost", "player": 3, "reason": "life"}].map(func(e: Dictionary) -> Dictionary: return {"event": e, "text": ""}))
	_check(not view.people[3].beaten, "the blow is still on its way")
	await create_timer(1.0).timeout
	_check(view.plain and view.people[3].beaten, "and then it has hit")
	var faces: Array = view.hud._root.get_children().filter(func(one: Node) -> bool: return one is Sorrow)
	_check(faces.size() == 1 and view.hud._root.get_global_rect().encloses(faces[0].get_global_rect()), "their picture weeps over their part of the table: %s" % [faces])
	_check([0, 1, 2, 3].all(func(seat: int) -> bool: return view.hud._plates[seat].get_node("%Portrait").visible == (seat == 0)), "a name has a picture that is not our own")
	_check(not view.effects._kept.has("smoke"), "a plain board has no fire, so there is no smoke")
	main.rig.go_home(true)
	await create_timer(0.3).timeout
	_check(not view.hud._root.get_children().any(func(one: Node) -> bool: return one is Sorrow) and not view.hud._plates[1].get_node("%Portrait").visible, "from a seat there are the characters themselves")
	_check(not view.plain and view.people[3].slump > 0.7 and view.people[3].fright == 0 and view.people[3].idle.habit == "", "whoever fell while we looked from above sits there sadly")
	# The end: one wins, and who was out stays as they are.
	game.engine.handle(3, {"type": "concede", "seen": 0})
	game.ask({"type": "look"})
	_check(game.is_over(), "the last one is left")
	await create_timer(0.3).timeout
	_check(view.people[3].beaten and not view.people[0].beaten and view.people[0].feeling == "happy", "one is happy")
	view._story._show_out(0, 0.0)
	_check(view.hud._root.get_children().any(func(one: Node) -> bool: return one is Sorrow), "one's own picture weeps, because one does not see oneself")
	main.leave()
	for i in 3:
		await process_frame
	main.free()


# ---- Where cards lie ----

func _permanent(id: int, seat: int, type: String, tapped := false) -> Dictionary:
	return {
		"id": id, "card": id, "owner": seat, "tapped": tapped, "sick": false, "damage": 0, "counters": {}, "token": false, "attached_to": null,
		"now": {"name": "Card %d" % id, "controller": seat, "types": [type], "power": 1, "toughness": 1},
	}


## The corners of a card, seen from above.
static func _corners(place: Transform3D) -> PackedVector2Array:
	var out := PackedVector2Array()
	for corner: Vector3 in [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5)]:
		var at := place * (corner * Vector3(Card3D.WIDTH, 1, Card3D.HEIGHT))
		out.append(Vector2(at.x, at.z))
	return out


## Whether two parts of the table have more in common than their edge.
static func _meet(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	return Geometry2D.intersect_polygons(a, b).any(func(both: PackedVector2Array) -> bool:
		var size := Rect2(both[0], Vector2.ZERO)
		for p in both:
			size = size.expand(p)
		return minf(size.size.x, size.size.y) > 0.005)


## Whether all of these points lie on the cloth, at least so far from its edge.
static func _is_on(shape: TableShape, points: PackedVector2Array, far := 0.0) -> bool:
	return Array(points).all(func(p: Vector2) -> bool: return shape.beside(p) < -far)


func _test_layout() -> void:
	for players in range(2, TableShape.MOST + 1):
		for facing: bool in [true, false]:
			for each: int in [1, 4, 9, 25]:
				var layout := TableLayout.new(players, 0)
				layout.facing = facing
				var view := {"battlefield": [], "combat": []}
				for seat: int in players:
					for i in each:
						view.battlefield.append(_permanent(seat * 1000 + i, seat, "creature", i % 3 == 0))
						view.battlefield.append(_permanent(seat * 1000 + 500 + i, seat, "land", i % 2 == 0))
				var places := layout.battlefield(view)
				var about := "%d players, %d cards each, facing %s" % [players, each * 2, facing]
				_check(places.size() == view.battlefield.size(), "a card has no place: " + about)
				var areas: Array[PackedVector2Array] = []
				for seat: int in players:
					var all := PackedVector2Array()
					for c: Dictionary in view.battlefield:
						if c.now.controller == seat:
							all.append_array(_corners(places[c.id].place))
					_check(_is_on(layout.shape, all), "cards of seat %d hang over the edge: %s" % [seat, about])
					areas.append(Geometry2D.convex_hull(all))
				for seat: int in players:
					for other: int in seat:
						_check(not _meet(areas[seat], areas[other]), "seats %d and %d share a place: %s" % [other, seat, about])
					for which: String in ["library", "graveyard", "exile", "command"]:
						var pile := _corners(layout.pile(seat, which))
						_check(_is_on(layout.shape, pile, 0.0), "the %s of seat %d hangs over the edge with %d players" % [which, seat, players])
						for c: Dictionary in view.battlefield:
							_check(not _meet(_corners(places[c.id].place), pile), "a card of seat %d lies on the %s of seat %d: %s" % [c.now.controller, which, seat, about])
					var life := layout.life(seat)
					_check(view.battlefield.all(func(c: Dictionary) -> bool: return not _meet(_corners(places[c.id].place), _around(life, 0.05))), "a card lies on the life total of seat %d: %s" % [seat, about])
				if each <= 4:
					_check(places[0].place.basis.get_scale().x >= layout.shape.least * 0.999, "cards are too small: " + about)
	_test_room()
	_test_battles()
	# Equal cards lie on one pile, and only the top one says how many there are.
	var same: Array = range(5).map(func(i: int) -> Dictionary:
		var one := _permanent(i, 0, "land")
		one.now.name = "Forest"
		return one)
	var counts: Array = TableLayout.new(2, 0).battlefield({"battlefield": same, "combat": []}).values().map(func(p: Dictionary) -> int: return p.count)
	counts.sort()
	_check(counts == [0, 0, 0, 0, 5], "a pile of equal cards is counted wrong: %s" % [counts])


## The corners of a square around a point of the table.
static func _around(at: Vector3, far: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(at.x - far, at.z - far), Vector2(at.x + far, at.z - far), Vector2(at.x + far, at.z + far), Vector2(at.x - far, at.z + far)])


## From one's own seat, the cards use the field of their player: what there is of each kind decides how large they are.
func _test_room() -> void:
	var laid := func(players: int, creatures: int, lands: int, piles: Array = Quarters.PILES) -> Dictionary:
		var layout := TableLayout.new(players, 0)
		layout.facing = true
		layout.piles.assign(piles)
		var view := {"battlefield": [], "combat": []}
		for seat: int in players:
			for i in creatures:
				view.battlefield.append(_permanent(seat * 1000 + i, seat, "creature"))
			for i in lands:
				view.battlefield.append(_permanent(seat * 1000 + 500 + i, seat, "land"))
		return layout.battlefield(view)
	var size := func(of: Dictionary, id: int) -> float: return of[id].place.basis.get_scale().x
	var depth := func(of: Dictionary, id: int) -> float: return of[id].place.origin.z
	for players in range(2, TableShape.MOST + 1):
		var few: Dictionary = laid.call(players, 2, 2)
		var many: Dictionary = laid.call(players, 12, 8)
		var about := "with %d players" % players
		_check(size.call(few, 0) > size.call(many, 0) * 1.3, "few cards are not larger than many " + about)
		_check(is_equal_approx(size.call(many, 0), size.call(many, 500)), "a player's cards are not equally large " + about)
		_check(depth.call(few, 0) < depth.call(few, 500) - 0.1, "creatures do not lie in front of lands " + about)
		_check(absf(depth.call(many, 0) - depth.call(many, 9)) > 0.1, "many creatures do not lie in two rows " + about)
		# With many lands, those may lie on each other a little. Creatures never do, as long as there is room for them in rows.
		for one: Dictionary in [few, laid.call(players, 5, 8)]:
			var creatures := one.keys().filter(func(id: int) -> bool: return id % 1000 < 500)
			for a: int in creatures:
				for b: int in creatures:
					_check(a <= b or not _meet(_corners(one[a].place), _corners(one[b].place)), "creatures %d and %d lie on each other %s" % [b, a, about])
		# A pile that nobody needs leaves its room to the cards.
		_check(size.call(laid.call(players, 5, 4, ["library", "graveyard"]), 0) >= size.call(laid.call(players, 5, 4), 0) - 0.001, "cards are smaller with fewer piles " + about)
	_check(size.call(laid.call(2, 5, 5), 0) > 2.3, "the table for two is hardly used")


## Every number of players has a table of its own, and everything has its place on it.
func _test_shapes() -> void:
	var names := {}
	for players in range(2, TableShape.MOST + 1):
		var shape := TableShape.of(players)
		names[shape.name] = true
		var about := "on the table for %d" % players
		_check(shape.seats.size() == players and shape.turns[0] == 0 and absf(shape.chair(0).origin.x) < 0.12, "we do not sit at the front " + about)
		_check(shape.starts().size() == maxi(players, 2) + 1, "the edge is not divided among the players " + about)
		for out: float in [-0.08, 0.0, 0.05]:
			var ring := shape.ring(out)
			_check(ring.size() == shape.ring(0).size() and ring[0].is_equal_approx(ring[-1]), "a ring is not closed " + about)
			for i in ring.size() - 1:
				_check(ring[i].cross(ring[i + 1]) > -0.00001, "the outline goes back at %s %s" % [ring[i], about])
				_check(absf(shape.beside(ring[i]) - out) < 0.012, "a ring is not as far out as it should be %s: %s instead of %s at %s" % [about, shape.beside(ring[i]), out, ring[i]])
		for place in players:
			var chair := shape.chair(place)
			_check(shape.beside(Vector2(chair.origin.x, chair.origin.z)) > 0.15, "somebody sits on the table " + about)
			_check(place == 0 or absf(shape.turns[place]) > 0.5, "somebody sits beside us " + about)
			for other in place:
				_check(chair.origin.distance_to(shape.chair(other).origin) > 0.85, "%d and %d sit on each other %s" % [other, place, about])
			_check(_is_on(shape, _rect(shape.seats[place], shape.fields[place])), "a field hangs over the edge " + about)
			for other in place:
				_check(not _meet(_rect(shape.seats[place], shape.fields[place]), _rect(shape.seats[other], shape.fields[other])), "the fields of %d and %d meet %s" % [other, place, about])
			if players > 2:
				_check(_is_on(shape, _rect(shape.seats[place], shape.alone[place])) and shape.alone[place].grow(0.001).encloses(shape.middles[place]), "the place for attackers is wrong " + about)
		# Every pile lies on its own player's side, and none on another one.
		for facing: bool in [true, false]:
			var layout := TableLayout.new(players, 0)
			layout.facing = facing
			var piles := {}
			for seat in players:
				for which in Quarters.PILES:
					piles["%s of %d" % [which, seat]] = _corners(layout.pile(seat, which))
				piles["life of %d" % seat] = _around(layout.life(seat), 0.045)
			for one: String in piles:
				for seat in players:
					_check(one.ends_with(str(seat)) or not _meet(piles[one], _rect(shape.seats[seat], shape.fields[seat])), "the %s lies on the field of %d %s" % [one, seat, about])
				for other: String in piles:
					_check(one == other or not _meet(piles[one], piles[other]), "the %s lies on the %s %s" % [one, other, about])
		_check(shape.worlds.size() == (5 if players == 5 else 4) and shape.order.size() == shape.worlds.size(), "a world is missing " + about)
		for spot in shape.free:
			_check(shape.beside(spot) < -0.03, "the dice fall off " + about)
			for place in players:
				_check(not Geometry2D.is_point_in_polygon(spot, _rect(shape.seats[place], shape.fields[place])) and not Geometry2D.is_point_in_polygon(spot, _rect(shape.seats[place], shape.middles[place])), "a die at %s lies where cards belong %s" % [spot, about])
	_check(names.size() == 5, "two tables have the same shape")


static func _rect(seat: Transform3D, part: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	# Also some points between the corners, for the notches of the edge.
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(1, 0.25), Vector2(1, 0.5), Vector2(1, 0.75), Vector2.ONE, Vector2(0, 1), Vector2(0, 0.75), Vector2(0, 0.5), Vector2(0, 0.25)]:
		var at := part.position + part.size * corner
		var there := seat * Vector3(at.x, 0, at.y)
		out.append(Vector2(there.x, there.z))
	return out


## From above, everybody has an equal part of the screen, the way a table is shared. All that is theirs lies in it, upright
## and large enough to read, however much it is.
func _test_quarters() -> void:
	for screen: Vector2 in [Vector2(1600, 900), Vector2(1600, 1000), Vector2(2150, 900), Vector2(1600, 1200)]:
		for players in range(1, TableShape.MOST + 1):
			var board := Quarters.new(players, screen)
			var about := "with %d players at %s" % [players, screen]
			var room := Rect2(Quarters.LEFT, Quarters.TOP, screen.x - Quarters.LEFT - Quarters.RIGHT, screen.y * (1 - Quarters.HAND) - Quarters.TOP)
			# The camera leans, so the upper corners are a little further in.
			var all := board.all()
			var corners := [all.position, Vector2(all.end.x, all.position.y), all.end, Vector2(all.position.x, all.end.y)].map(board.seen)
			_check(board.cells.size() == players and corners.all(room.grow(0.1).has_point), "somebody has no part of the screen %s: %s in %s" % [about, corners, room])
			_check(players == 1 or corners[2].distance_to(room.end) < 0.1 and corners[3].distance_to(Vector2(room.position.x, room.end.y)) < 0.1 and absf(corners[0].y - room.position.y) < 0.1, "the table is smaller than the screen allows %s: %s in %s" % [about, corners, room])
			_check(corners[0].x - corners[3].x < 0.055 * screen.x, "the table looks crooked %s: %s" % [about, corners])
			if players == 1:
				continue
			var sizes := board.cells.map(func(cell: Rect2) -> float: return cell.get_area())
			_check(sizes.reduce(func(a: float, b: float) -> float: return a + b) > all.get_area() * 0.94, "a part of the table belongs to nobody " + about)
			_check(sizes.max() < sizes.min() * 1.75 and (players % 2 or sizes.max() < sizes.min() * 1.01), "the parts are not equal: %s %s" % [sizes, about])
			_check(is_equal_approx(board.cells[0].position.x, all.position.x) and is_equal_approx(board.cells[0].end.y, all.end.y), "we are not at the bottom left " + about)
			var middle := board.on_screen(board.middle())
			var turns := board.cells.map(func(cell: Rect2) -> float: return fposmod((cell.get_center() - middle).angle() - (board.cells[0].get_center() - middle).angle() + 0.001, TAU))
			for place in range(1, players):
				_check(turns[place] > turns[place - 1], "turns do not go around like a clock: %s %s" % [turns, about])
			var layout := TableLayout.new(players, 1)
			layout.facing = true
			layout.shape = board
			_test_strips(layout, board, about)
			_check(layout.seat_on(Vector3(board.at(Vector2(60, 300)).x, 0, 0)) == -1, "the list of the steps belongs to somebody " + about)
			for many: Array in [[0, 0, 0], [1, 2, 0], [0, 3, 3], [5, 4, 2], [9, 7, 4], [22, 12, 8]]:
				layout.piles.assign(["library", "graveyard"] if many[0] == 5 else Quarters.PILES)
				_test_part(layout, board, many, "%s, %s cards" % [about, many])


## In both views from above, a spell on the stack lies where it hides as little as possible, and it does not move without need.
func _test_room_for_stack() -> void:
	for screen: Vector2 in [Vector2(1600, 900), Vector2(2150, 900), Vector2(1600, 1200)]:
		for players in range(2, TableShape.MOST + 1):
			for which: String in ["essential", "from above"]:
				var about := "%s with %d players at %s" % [which, players, screen]
				var layout := TableLayout.new(players, 0)
				layout.facing = true
				if which == "essential":
					layout.shape = Quarters.new(players, screen)
				else:
					layout.above = FromAbove.new(players, screen)
				var board := layout.seen_from()
				var view := {"battlefield": [], "combat": []}
				for seat in players:
					for i in 4:
						view.battlefield.append(_permanent(seat * 100 + i, seat, "creature"))
						view.battlefield.append(_permanent(seat * 100 + 50 + i, seat, "land"))
				var laid := layout.battlefield(view)
				var high := layout.stack_high * screen.y
				var covered := func(at: Vector2, only := []) -> float:
					var there := Rect2(at, Vector2.ZERO).grow_individual(high * 0.36, high / 2, high * 0.36, high / 2)
					var out := 0.0
					for id: int in only if only else laid:
						out += there.intersection(layout._seen_at(laid[id].place)).get_area()
					return out / there.get_area()
				var usual: Vector2 = board.on_screen(_flat(layout.stack_point()))
				layout.make_room(laid, 1)
				var at := layout._stack_at
				_check(covered.call(at) <= covered.call(usual) + 0.01 and covered.call(at) < (0.02 if players < 4 else 0.05 if which == "from above" else 0.3), "%s: a spell hides the cards: %s of it, %s" % [about, covered.call(at), at])
				_check(range(players).all(func(seat: int) -> bool: return board.on_screen(_flat(layout.life(seat))).distance_to(at) > high * 0.36), "%s: a spell hides a life total" % about)
				layout.make_room(laid, 2)
				at = layout._stack_at
				layout.make_room(laid, 1)
				_check(layout._stack_at.distance_to(at) < high or covered.call(layout._stack_at) < covered.call(at) - 0.01, "%s: the stack wanders about" % about)
				# A target is more important than other cards.
				var aims := [0, 1, 2, 3].map(func(i: int) -> int: return 100 + i)
				layout.make_room(laid, 1, aims)
				_check(covered.call(layout._stack_at, aims) < 0.05, "%s: a spell hides its targets: %s" % [about, covered.call(layout._stack_at, aims)])
				if which == "from above":
					# Many of them have no room beside the table, but they stay on the screen and off the question.
					for count: int in [1, 3, 6, 20]:
						layout.make_room(laid, count)
						var half := Vector2(high * Card3D.WIDTH / Card3D.HEIGHT * (1 + TableLayout.STACK_GAP * layout.stack_seen(count) * (count - 1)), high) / 2
						var there := Rect2(layout._stack_at - half, half * 2)
						_check(Rect2(Vector2.ZERO, screen).encloses(there), "%s: %d on the stack are not on the screen: %s" % [about, count, there])
						_check(not there.intersects(Rect2(screen - FromAbove.QUESTION, FromAbove.QUESTION)), "%s: %d on the stack are under the question: %s" % [about, count, there])


## From above, one sees the table from one's own seat: everything lies where it lies there, only the camera moves. Nothing
## is under anything else on the screen, and the names cover nothing.
func _test_from_above() -> void:
	for screen: Vector2 in [Vector2(1600, 900), Vector2(1600, 1000), Vector2(2150, 900), Vector2(1600, 1200)]:
		for players in range(2, TableShape.MOST + 1):
			var plan := FromAbove.new(players, screen)
			var about := "from above with %d players at %s" % [players, screen]
			var hand := screen.y - HandView.Fan.new(screen, 7).shows
			_check(plan.shape == TableShape.of(players) and plan.table().players == players and plan.table().ring(0) == plan.shape.ring(0), "another table " + about)
			var others := {
				"steps": Rect2(0, screen.y - FromAbove.STEPS.y, FromAbove.STEPS.x, screen.y),
				"buttons": Rect2(screen.x - FromAbove.BUTTONS.x, 0, screen.x, FromAbove.BUTTONS.y),
				"question": Rect2(screen - FromAbove.QUESTION, screen),
				"hand": Rect2(0, hand, screen.x, screen.y),
			}
			var inside := Rect2(Vector2.ZERO, screen)
			var on_screen := func(place: Transform3D) -> PackedVector2Array:
				var out := PackedVector2Array()
				for corner in _corners(place):
					out.append(plan.on_screen(corner))
				return out
			var is_seen := func(shape: PackedVector2Array, what: String) -> void:
				for corner in shape:
					_check(inside.grow(1).has_point(corner), "%s is not on the screen %s: %s" % [what, about, corner])
				for other: String in others:
					_check(not _touch(shape, _edges(others[other])), "%s is under the %s %s: %s" % [what, other, about, shape])
			for facing: bool in [true, false]:
				var seat_view := TableLayout.new(players, 1)
				var layout := TableLayout.new(players, 1)
				layout.above = plan
				for one: TableLayout in [seat_view, layout]:
					one.facing = facing
				for many: Array in [[1, 2, 0], [5, 4, 2], [12, 9, 4]]:
					var view := {"battlefield": [], "combat": []}
					for seat in players:
						var kinds := {"creature": many[0], "land": many[1], "artifact": many[2]}
						for kind: String in kinds:
							for i: int in kinds[kind]:
								view.battlefield.append(_permanent(seat * 1000 + kinds.keys().find(kind) * 300 + i, seat, kind, i % 3 == 0))
					for seat in range(1, players):
						view.combat.append({"attacker": seat * 1000, "defender": {"player": 0}, "blockers": []})
					var from_seat := seat_view.battlefield(view)
					var from_above := layout.battlefield(view)
					_check(from_above.size() == view.battlefield.size() and from_above.keys() == from_seat.keys(), "other cards lie there " + about)
					var least := INF
					for id: int in from_above:
						var place: Transform3D = from_above[id].place
						_check(place == from_seat[id].place, "card %d lies somewhere else than from the seat %s" % [id, about])
						is_seen.call(on_screen.call(place), "card %d" % id)
						least = minf(least, place.basis.get_scale().z * Card3D.HEIGHT / plan.dot)
					_check(least > (64.0 if many[0] < 2 else 47.0 if many[0] < 9 else 38.0), "cards are too small to read %s, %s: %s" % [about, many, least])
				for seat in players:
					var place := layout.place_of(seat)
					_check(layout.life(seat) == seat_view.life(seat), "the life of seat %d lies somewhere else %s" % [seat, about])
					var life := Rect2(plan.on_screen(_flat(layout.life(seat))), Vector2.ZERO).grow_individual(30, 20, 30, 20)
					is_seen.call(_edges(life), "the life of seat %d" % seat)
					for which in layout.piles:
						_check(layout.pile(seat, which) == seat_view.pile(seat, which), "the %s of seat %d lies somewhere else %s" % [which, seat, about])
						is_seen.call(on_screen.call(layout.pile(seat, which)), "the %s of seat %d" % [which, seat])
					if seat == 1:
						continue
					# The name is beside the life total, and lies on nothing.
					var name := plan.names[place]
					is_seen.call(_edges(name), "the name of seat %d" % seat)
					_check(life.get_center().distance_to(life.get_center().clamp(name.position, name.end)) <= FromAbove.NEAR, "the name of seat %d is far from their life %s: %s, %s" % [seat, about, name, life])
					for other in players:
						_check(other == place or not plan.names[other].intersects(name), "the names of %d and %d lie on each other %s" % [place, other, about])
						_check(not Rect2(plan.on_screen(_flat(layout.life(other))), Vector2.ZERO).grow_individual(44, 20, 44, 20).intersects(name), "the name of seat %d lies on the life of seat %d %s" % [seat, other, about])
						for which in layout.piles:
							_check(not _touch(on_screen.call(layout.pile(other, which)), _edges(name)), "the name of seat %d lies on the %s of seat %d %s" % [seat, which, other, about])
						var field := PackedVector2Array()
						for corner in _rect(plan.shape.seats[other], plan.shape.fields[other]):
							field.append(plan.on_screen(corner))
						_check(not _touch(field, _edges(name)), "the name of seat %d lies where cards of place %d belong %s" % [seat, other, about])


static func _edges(there: Rect2) -> PackedVector2Array:
	return [there.position, Vector2(there.end.x, there.position.y), there.end, Vector2(there.position.x, there.end.y)]


## Whether two shapes on the screen have more than a pixel in common.
static func _touch(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	return Geometry2D.intersect_polygons(a, b).any(func(both: PackedVector2Array) -> bool:
		var size := Rect2(both[0], Vector2.ZERO)
		for p in both:
			size = size.expand(p)
		return minf(size.size.x, size.size.y) > 1)


## However small a window is, and without any, both tables are there and every card has a place.
func _test_small_screens() -> void:
	for screen: Vector2 in [Vector2(64, 64), Vector2(0, 0), Vector2(640, 360), Vector2(800, 600), Vector2(1000, 562), Vector2(1024, 600), Vector2(1280, 720), Vector2(600, 1400), Vector2(3600, 500)]:
		for players in range(1, TableShape.MOST + 1):
			var board := Quarters.new(players, screen)
			var above := FromAbove.new(players, screen)
			var about := "with %d players at %s" % [players, screen]
			_check(board.screen.x >= Quarters.SMALLEST.x - 0.1 and board.screen.y >= Quarters.SMALLEST.y - 0.1, "it is planned for a smaller screen %s: %s" % [about, board.screen])
			_check(screen.x < 1 or (board.screen / board.zoom).is_equal_approx(screen), "the screen has another shape %s: %s" % [about, board.screen])
			_check(board.cells.all(func(cell: Rect2) -> bool: return cell.is_finite() and cell.size.x > Quarters.STRIP and cell.size.y > Quarters.LOWEST), "somebody has hardly any room %s: %s" % [about, board.cells])
			_check(range(players).all(func(place: int) -> bool: return board.lines(place, board.largest(), [0, 0], 4) != null), "two lines of cards have no room " + about)
			var seen: Dictionary = above.place()
			_check(seen.target.is_finite() and is_finite(seen.distance) and seen.distance > 1 and seen.distance < 100, "from above, the camera is nowhere %s: %s" % [about, seen])
			_check(above.names.size() == players and above.names.slice(1).all(func(name: Rect2) -> bool: return name.is_finite() and name.has_area()), "from above, a name has no place %s: %s" % [about, above.names])
			for from_above: bool in [false, true]:
				var layout := TableLayout.new(players, 0)
				layout.facing = true
				if from_above:
					layout.above = above
				else:
					layout.shape = board
				var view := {"battlefield": [], "combat": []}
				for seat in players:
					for i in 40:
						view.battlefield.append(_permanent(seat * 100 + i, seat, ["creature", "land", "artifact"][i % 3], i % 5 == 0))
				# A single card with so many others under it that nobody has the room for it
				for i in 40:
					view.battlefield.append(_permanent(900 + i, 0, "artifact").merged({"attached_to": 0}, true))
				var places := layout.battlefield(view)
				_check(places.size() == view.battlefield.size() and places.values().all(func(one: Dictionary) -> bool: return (one.place as Transform3D).is_finite() and absf(one.place.basis.determinant()) > 0), "a card has no place " + about)
				_check(range(players).all(func(seat: int) -> bool: return layout.piles.all(func(which: String) -> bool: return layout.pile(seat, which).is_finite())), "a pile has no place " + about)
				layout.make_room(places, 3)
				_check(layout._stack_at.is_finite() and (screen.x < 1 or Rect2(Vector2.ZERO, layout.seen_from().screen).grow(1).has_point(layout._stack_at)), "the stack has no place %s: %s" % [about, layout._stack_at])


## The name and the life of everybody have their place in their part, and a point there belongs to them.
func _test_strips(layout: TableLayout, board: Quarters, about: String) -> void:
	for seat in layout.players:
		var cell := board.cells[layout.place_of(seat)]
		var wide := Quarters.STRIP / board.shrinks[layout.place_of(seat)]
		var strip: Array[Rect2] = []
		if seat != 1:
			strip.append(board.names[layout.place_of(seat)])
		strip.append(Rect2(board.on_screen(_flat(layout.life(seat))), Vector2.ZERO).grow(30))
		for i in strip.size():
			_check(cell.encloses(strip[i]) and strip[i].end.x <= cell.position.x + wide, "part %d of the strip of seat %d is somewhere else %s: %s" % [i, seat, about, strip[i]])
		_check(strip.size() < 2 or not strip[0].intersects(strip[1]), "the name and the life of seat %d lie on each other %s" % [seat, about])
		for point: Vector2 in [cell.get_center(), cell.position + cell.size * 0.05, cell.end - cell.size * 0.05]:
			var there := board.at(point)
			_check(layout.seat_on(Vector3(there.x, 0, there.y)) == seat, "a point in the part of seat %d is not theirs %s" % [seat, about])


func _test_part(layout: TableLayout, board: Quarters, many: Array, about: String) -> void:
	var view := {"battlefield": [], "combat": []}
	for seat in layout.players:
		for i: int in many[0]:
			view.battlefield.append(_permanent(seat * 1000 + i, seat, "creature", i % 3 == 0))
		for i: int in many[1]:
			view.battlefield.append(_permanent(seat * 1000 + 300 + i, seat, "land", i % 2 == 0))
		for i: int in many[2]:
			view.battlefield.append(_permanent(seat * 1000 + 600 + i, seat, "artifact"))
		if many[0]:
			for i in 2:
				view.battlefield.append(_permanent(seat * 1000 + 900 + i, seat, "enchantment").merged({"attached_to": seat * 1000 + 1 if many[0] > 1 else seat * 1000}, true))
	if many[0]:
		for seat in range(1, layout.players):
			view.combat.append({"attacker": seat * 1000, "defender": {"player": 0}, "blockers": []})
	var places := layout.battlefield(view)
	var large := Vector2(Card3D.WIDTH, Card3D.HEIGHT) * layout.size / board.dot
	# Each of six has less room, and together they have more cards than anybody can read at once.
	var crowded := layout.players > 4
	var enough := (78.0 if crowded else 80.0) if many[0] < 9 else (Quarters.LOWEST if crowded else 64.0) if many[0] < 20 else Quarters.LOWEST
	_check(large.y >= enough, "cards are too small to read %s: %s" % [about, large])
	for seat in layout.players:
		var cell := board.cells[layout.place_of(seat)]
		var all: Array = view.battlefield.filter(func(c: Dictionary) -> bool: return c.now.controller == seat)
		# The name, the life and the piles belong to nobody else, and neither does what lies above them.
		var taken: Array[Rect2] = [Rect2(board.on_screen(_flat(layout.life(seat))), Vector2.ZERO).grow(30)]
		if seat != layout.me:
			taken.append(board.names[layout.place_of(seat)])
		for which in layout.piles:
			var seen: Rect2 = _bounds(board, [layout.pile(seat, which)])
			_check(seen.size.is_equal_approx(large), "the %s of seat %d is not as large as other cards %s: %s" % [which, seat, about, seen.size])
			_check(cell.encloses(seen), "the %s of seat %d is not in their part %s: %s in %s" % [which, seat, about, seen, cell])
			for other in taken:
				_check(not seen.intersects(other), "the %s of seat %d lies on something else %s" % [which, seat, about])
			taken.append(seen)
		var lowest := {"creature": [INF, -INF], "land": [INF, -INF]}
		for c: Dictionary in all:
			var place: Transform3D = places[c.id].place
			var seen := _bounds(board, [place])
			_check(cell.grow(3).encloses(seen), "%s %d of seat %d is not in their part %s: %s in %s" % [c.now.types[0], c.id, seat, about, seen, cell])
			_check(seen.size.is_equal_approx(Vector2(large.y, large.x) if c.tapped else large), "%s %d of seat %d is not as large as other cards %s: %s" % [c.now.types[0], c.id, seat, about, seen.size])
			_check(taken.all(func(other: Rect2) -> bool: return not seen.grow(-3).intersects(other)), "%s %d of seat %d lies on a pile, the life or the name %s" % [c.now.types[0], c.id, seat, about])
			var up := -place.basis.z.normalized()
			_check(up.dot(Vector3.RIGHT if c.tapped else Vector3.FORWARD) > 0.999, "%s %d of seat %d does not lie upright %s" % [c.now.types[0], c.id, seat, about])
			if lowest.has(c.now.types[0]):
				var most: Array = lowest[c.now.types[0]]
				most[0] = minf(most[0], seen.get_center().y)
				most[1] = maxf(most[1], seen.get_center().y)
			# Nobody hides another card, as long as there is room.
			if many[0] <= 9 and c.attached_to == null:
				for other: Dictionary in all:
					if other.id < c.id and other.attached_to == null:
						var both := seen.intersection(_bounds(board, [places[other.id].place]))
						var hidden := both.get_area() / large.x / large.y
						_check(hidden < ((0.37 if crowded else 0.25) if many[0] < 9 else 0.62), "%d and %d of seat %d lie on each other %s: %s" % [other.id, c.id, seat, about, hidden])
		if many[0] and many[1]:
			_check(lowest.creature[1] < lowest.land[0] if board.turns[layout.place_of(seat)] == 0 else lowest.creature[0] > lowest.land[1], "the lands of seat %d are not at the outer edge %s: %s" % [seat, about, lowest])


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


## The part of the screen that these cards cover.
static func _bounds(board: Quarters, places: Array) -> Rect2:
	var out := Rect2(board.on_screen(_corners(places[0])[0]), Vector2.ZERO)
	for place: Transform3D in places:
		for corner in _corners(place):
			out = out.expand(board.on_screen(corner))
	return out


## The island leaves the cloth to the cards and the sides to the players.
func _test_island() -> void:
	for players in range(2, TableShape.MOST + 1):
		var shape := TableShape.of(players)
		var land := Island.new(shape)
		var about := "on the table for %d" % players
		for place in players:
			for i in range(-9, 10):
				var edge: Vector3 = shape.seats[place] * Vector3(i * 0.04, 0, 1.0)
				var at := Vector2(edge.x, edge.z)
				var chair := Vector2.from_angle(at.angle()) * land.reach(at.angle())
				_check(shape.beside(chair) < 0.19, "the island pushes player %d away by %s %s" % [place, shape.beside(chair), about])
				_check(land.height(Vector2.from_angle(at.angle()) * (shape.edge(at.angle()) + 0.03)) < 0.03, "the island is higher than the edge " + about)
		for world in shape.worlds.size():
			var middle := land.corner(world)
			_check(land.reach(middle.angle()) > middle.length() + 0.27, "world %d is larger than the land %s" % [world, about])
			_check(land.shares(middle)[world] > 0.99, "world %d does not own its place %s" % [world, about])
			for i in 24:
				_check(shape.beside(middle + Vector2.from_angle(TAU * i / 24) * Dragon.CIRCLES[world].x) > 0, "the dragon circles over the cloth in world %d %s" % [world, about])
			for at in Dragon.new(land).way_from(world):
				_check(shape.beside(Vector2(at.x, at.z)) > Dragon.THICK or at.y < -Dragon.THICK, "the dragon flies over the cloth " + about)
		var sum := land.shares(Vector2(0.3, -1.2)).reduce(func(a: float, b: float) -> float: return a + b) as float
		_check(is_equal_approx(sum, 1), "the worlds share the land wrongly " + about)
		var around := Around.new(land)
		for i in 72:
			var at := around.way(TAU * i / 72)
			_check(shape.beside(Vector2(at.x, at.z)) > 0.2, "the whale swims over the cloth " + about)
			_check(Vector2(at.x, at.z).length() < 2.35, "the whale swims through the wall " + about)
			for place in players:
				var chair := shape.chair(place).origin
				_check(Vector2(at.x, at.z).distance_to(Vector2(chair.x, chair.z)) > 0.35, "the whale swims through player %d %s: %s" % [place, about, at])
		around.free()


## The table of the essential view is as wide as the screen. Its runes know who sits where, and its worlds lie around it.
func _test_wide_table() -> void:
	for screen: Vector2 in [Vector2(1600, 900), Vector2(1600, 1000), Vector2(2150, 900), Vector2(1600, 1200)]:
		for players in range(2, TableShape.MOST + 1):
			var board := Quarters.new(players, screen)
			var shape := WideShape.new(board)
			var ring := shape.ring(0)
			var starts := shape.starts()
			var about := "with %d players at %s" % [players, screen]
			_check(starts.size() == players + 1, "the edge of the table has %d parts %s" % [starts.size() - 1, about])
			for place in players:
				var cell := board.cells[place]
				for point: Vector2 in [cell.position, cell.end, Vector2(cell.position.x, cell.end.y), Vector2(cell.end.x, cell.position.y)]:
					var at := board.at(point) - board.middle_of_table()
					_check(shape.beside(at) < -0.01, "the cloth is too small for the part of player %d %s" % [place, about])
				# The outer edge of a part has the colour of whoever it belongs to.
				var outer := Vector2(cell.get_center().x, cell.position.y if board.turns[place] else cell.end.y)
				var there := shape.seats[place] * Vector3(0, 0, shape.edge_before(shape.seats[place]))
				_check(absf(there.x + board.middle_of_table().x - board.at(outer).x) < 0.01 and absf(there.z + board.middle_of_table().y - board.at(outer).y) < 0.08, "the stone of player %d is not before them %s: %s" % [place, about, there])
				var far := range(ring.size() - 1).map(func(i: int) -> float: return Geometry2D.get_closest_point_to_segment(Vector2(there.x, there.z), ring[i], ring[i + 1]).distance_to(Vector2(there.x, there.z)))
				var side := far.find(far.min())
				_check(starts[place] <= side and side < starts[place + 1], "the runes before player %d belong to somebody else %s" % [place, about])
			var land := Island.new(shape)
			for world in shape.worlds.size():
				var middle := land.corner(world)
				_check(land.shares(middle)[world] > 0.99, "world %d does not own its place %s" % [world, about])
				_check(shape.beside(middle) > 0.05, "world %d lies on the cloth %s" % [world, about])


## Around the island, nothing comes between the camera and the table, and weak computers get little of it.
func _test_library() -> void:
	# As far as the camera goes, see CameraRig: to the side, behind somebody's chair, and back from there.
	var out := Vector2(1.4, 1.4).length()
	for players in range(2, TableShape.MOST + 1):
		for place in players:
			var chair := TableShape.of(players).chair(place)
			out = maxf(out, Vector2(chair.origin.x, chair.origin.z).length() + 0.525)
	_check(out + 4.6 < Library.FAR, "the camera gets further out than %s: %s" % [Library.FAR, out + 4.6])
	var usual := Quality.now
	Quality.now = Quality.PRESETS.low
	var library := Library.new()
	root.add_child(library)
	for box in library.boxes:
		var closest := Vector2(clampf(0, box.position.x, box.end.x), clampf(0, box.position.z, box.end.z)).length()
		_check(box.end.y < Library.DEEP or closest > Library.FAR, "something is in the way: %s, %s from the middle" % [box, closest])
		_check(box.get_center().length() < 20, "something is lost among the stars: %s" % box)
	var all := library.find_children("*", "GeometryInstance3D", true, false)
	var few := all.filter(func(one: GeometryInstance3D) -> bool: return one.visible)
	_check(all.size() <= 14 and few.size() <= 6, "%d steps to draw it, and %d for weak computers" % [all.size(), few.size()])
	_check(library.find_children("*", "Light3D", true, false).is_empty() and all.all(func(one: GeometryInstance3D) -> bool: return one.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF), "its light is painted on")
	library.free()
	Quality.now = usual
	var room := Look.new().room()
	_check(room.find_children("*", "Light3D", true, false).size() <= 4, "few real lamps")
	room.free()
	# A look from a folder has it only without a room of its own.
	var own := FolderLook.new("user://", {"room": "room.glb"})
	var none := FolderLook.new("user://", {"velvet": "#102030"})
	_check(own.deep() == Opening.DEEP and not own.environment().has_meta(Quality.CRISP), "a room of one's own has a floor and far walls")
	_check(none.deep() > Opening.DEEP and none.environment().has_meta(Quality.CRISP), "and without one, the island comes out of the deep")


## A battle lies in front of whoever protects it, turned so that we can read it.
func _test_battles() -> void:
	for players in range(2, TableShape.MOST + 1):
		var layout := TableLayout.new(players, 0)
		layout.facing = true
		var view := {"battlefield": [], "combat": []}
		for protector: int in players:
			for i in 2:
				var one := _permanent(protector * 10 + i, (protector + 1) % players, "battle")
				one.protector = protector
				view.battlefield.append(one)
			for i in 6:
				view.battlefield.append(_permanent(protector * 10 + 2 + i, protector, "creature"))
		var places := layout.battlefield(view)
		for c: Dictionary in view.battlefield:
			var place: Transform3D = places[c.id].place
			var own := layout.seat_space(TableLayout.side_of(c)).affine_inverse() * place.origin
			_check(layout.area(TableLayout.side_of(c)).has_point(Vector2(own.x, own.z)), "%s %d does not lie at its side of %d players" % [c.now.types[0], c.id, players])
			var up := -place.basis.z.normalized()
			# As upright as the row that it lies in allows
			_check(up.dot(Vector3.RIGHT if "battle" in c.now.types else Vector3.FORWARD) > cos(PI / 4) - 0.001, "%s %d is turned wrongly" % [c.now.types[0], c.id])
			_check(_is_on(layout.shape, _corners(place)), "%s %d hangs over the edge" % [c.now.types[0], c.id])
		for a in players:
			for b in a:
				_check(not _meet(_corners(places[a * 10].place), _corners(places[b * 10].place)), "two battles lie on each other")


## With more than two players, attackers stand in the middle in front of whoever they attack, and hide nobody.
func _test_attackers() -> void:
	for players in range(3, TableShape.MOST + 1):
		for facing: bool in [false, true]:
			var layout := TableLayout.new(players, 0)
			layout.facing = facing
			for fight: Array in [[[1, 2]], [[2, 9]], [[1, 1], [2, 3]], [[1, 2], [players - 1, 2]]]:
				for tapped: bool in [false, true]:
					var view := {"battlefield": [], "combat": []}
					for seat in players:
						for i in 4:
							view.battlefield.append(_permanent(100 * seat + i, seat, "creature"))
					var whom := {}
					for group: Array in fight:
						for i in group[1]:
							var id := 1000 + whom.size()
							whom[id] = group[0]
							view.battlefield.append(_permanent(id, 0, "creature", tapped))
							view.combat.append({"attacker": id, "defender": {"player": group[0]}, "blockers": []})
					var places := layout.battlefield(view)
					for id: int in whom:
						var place: Vector3 = places[id].place.origin
						var there: Vector3 = layout.seat_space(whom[id]).affine_inverse() * place
						_check(layout.shape.alone[whom[id]].has_point(Vector2(there.x, there.z)), "attacker %d of %s does not stand before seat %d but at %s" % [id, fight, whom[id], there])
						for other: int in places:
							if other < 1000:
								_check(not _meet(_corners(places[id].place), _corners(places[other].place)), "an attacker hides somebody: %s with %d players" % [fight, players])
							elif other != id:
								_check(place.distance_to(places[other].place.origin) > 0.05, "attackers hide each other: %s with %d players" % [fight, players])
	for players in range(3, TableShape.MOST + 1):
		var layout := TableLayout.new(players, 1)
		for seat in players:
			var place := layout.place_of(seat)
			for part: Rect2 in [layout.shape.fields[place], layout.shape.middles[place]]:
				for at: Vector2 in [part.get_center(), part.position + part.size * 0.2, part.position + part.size * 0.8]:
					_check(layout.seat_on(layout.seat_space(seat) * Vector3(at.x, 0, at.y)) == seat, "%s does not belong to seat %d of %d" % [at, seat, players])
			for pile: Vector2 in layout.shape.piles[place].values():
				_check(layout.seat_on(layout.seat_space(seat) * Vector3(pile.x, 0, pile.y)) == seat, "a pile does not belong to seat %d of %d" % [seat, players])
		_check(layout.seat_on(Vector3.ZERO) == -1 and layout.seat_on(Vector3(0, 0, 1.4)) == -1, "the middle belongs to somebody, with %d" % players)
	_check(TableLayout.new(2, 0).seat_on(Vector3(0.3, 0, -0.5)) == 1 and TableLayout.new(2, 0).seat_on(Vector3(0, 0, 0)) == -1, "the wrong part of the table for two")


## A tapped card lies on its side, and before nobody it stands on its head.
func _test_tapped() -> void:
	for facing: bool in [true, false]:
		for players in range(2, TableShape.MOST + 1):
			var layout := TableLayout.new(players, 0)
			layout.facing = facing
			var view := {"battlefield": [], "combat": []}
			for seat in players:
				view.battlefield.append(_permanent(seat * 2, seat, "land"))
				view.battlefield.append(_permanent(seat * 2 + 1, seat, "land", true))
			var places := layout.battlefield(view)
			for seat in players:
				var up: Vector3 = -places[seat * 2].place.basis.z.normalized()
				var tapped: Vector3 = -places[seat * 2 + 1].place.basis.z.normalized()
				var away := -layout.seat_space(seat).basis.z
				var who := "seat %d of %d" % [seat, players]
				_check(absf(up.dot(tapped)) < 0.01, "a tapped card of %s does not lie on its side" % who)
				_check(up.dot(Vector3.FORWARD) > cos(PI / 4) - 0.001 if facing else up.is_equal_approx(away), "a card of %s is turned wrongly" % who)
				_check(absf(up.dot(away)) < 0.001 or absf(up.dot(away)) > 0.999, "a card of %s lies crooked in its row" % who)
				if facing and players != 5:
					_check(tapped.dot(away) > -0.01, "a tapped card stands on its head before %s" % who)
				_check(not _meet(_corners(places[seat * 2].place), _corners(places[seat * 2 + 1].place)), "cards of %s lie on each other" % who)


## Names that would cover each other go to the nearest free place.
func _test_names() -> void:
	var free := Rect2(8, 8, 1584, 764)
	var corner: Array[Rect2] = [Rect2(1450, 0, 150, 60), Rect2(0, 0, 200, 66)]
	_check(Hud.free_place(Rect2(700, 20, 120, 50), corner, free) == Vector2(700, 20), "a name moves without a reason")
	for at: Vector2 in [Vector2(1500, 10), Vector2(-90, -40), Vector2(760, 300), Vector2(3000, 3000), Vector2(1400, 30)]:
		var taken := corner.duplicate()
		for i in 3:
			var place := Rect2(Hud.free_place(Rect2(at + Vector2(i * 30, i * 9), Vector2(120, 50)), taken, free), Vector2(120, 50))
			_check(free.encloses(place), "a name at %s leaves the screen" % at)
			_check(not taken.any(func(one: Rect2) -> bool: return one.intersects(place)), "a name at %s covers something" % at)
			taken.append(place.grow(4))
	# A large picture at the right starts below the names there.
	var names: Array[Rect2] = [Rect2(1440, 130, 150, 66), Rect2(1440, 60, 150, 66), Rect2(700, 60, 150, 66)]
	_check(Hud.top_below(names, 1327, 410, 740) == 198, "a large picture covers a name")
	_check(Hud.top_below(names, 1327, 610, 740) == 64, "a large picture covers the question")
	_check(Hud.top_below([], 1327, 410, 740) == 64, "a large picture leaves its place without a reason")
	# The corner is longer when there is a chat.
	var none: Array[Rect2] = []
	var large := Vector2(257, 410)
	_check(Hud.beside_corner(Rect2(1420, 6, 180, 52), none, 1584, large, 740) == Vector2(1327, 64), "a large picture leaves its place without a chat")
	_check(Hud.beside_corner(Rect2(1420, 6, 180, 160), none, 1584, large, 740) == Vector2(1327, 168), "a large picture covers the chat")
	_check(Hud.beside_corner(Rect2(1420, 6, 180, 400), none, 1584, large, 740) == Vector2(1163, 64), "a large picture covers a long chat")


## Something large goes where it covers the least, but not further away than necessary.
func _test_free_room() -> void:
	var room := Rect2(0, 0, 1600, 900)
	var size := Vector2(300, 500)
	_check(FreeRoom.find(size, Vector2(500, 200), room, []) == Vector2(500, 200), "it goes away without a reason")
	_check(FreeRoom.find(size, Vector2(1500, -100), room, []) == Vector2(1300, 0), "it leaves the room")
	var life: Array[Array] = [[Rect2(600, 300, 80, 80), 5.0]]
	var at := FreeRoom.find(size, Vector2(500, 200), room, life)
	_check(not Rect2(at, size).intersects(life[0][0]) and at.distance_to(Vector2(500, 200)) < 260, "it covers what matters, or goes too far: %s" % at)
	# Where everything is taken, what matters less is covered.
	var both: Array[Array] = [[Rect2(0, 0, 800, 900), 5.0], [Rect2(800, 0, 800, 900), 0.7]]
	_check(FreeRoom.find(size, Vector2(100, 200), room, both).x >= 800, "it covers what matters most")
	_check(FreeRoom.find(Vector2(2000, 1000), Vector2(100, 200), room, both) == Vector2.ZERO, "something that is larger than the room does not begin at its corner")


## The large picture is beside the card on the table that one points at, whole, and not over what matters.
func _test_picture_beside() -> void:
	var hud: Hud = load("res://view/hud.tscn").instantiate()
	var noting := Noting.new()
	hud.faces = CardFaces.new()
	hud.faces.pictures = noting
	hud.faces.definition = func(_number: int) -> Dictionary: return {"name": "Card 1"}
	hud.faces.add_child(noting)
	root.add_child(hud)
	hud.add_child(hud.faces)
	var camera := Camera3D.new()
	root.add_child(camera)
	await process_frame
	var screen := hud._root.size
	var card := _permanent(1, 0, "creature")
	card.merge({"text": "Something long that it does, again and again. " .repeat(6), "mana_cost": null})
	card.now.merge({"subtypes": [], "supertypes": [], "colors": [], "keywords": ["flying"], "restrictions": []})
	var people: Array[TableCharacter] = []
	hud._last_lines.text = "Somebody casts something long\nIt enters the battlefield"
	for there: Vector2 in [Vector2(0.2, 0.2), Vector2(0.2, 0.45), Vector2(0.5, 0.5), Vector2(0.9, 0.3), Vector2(0.9, 0.9), Vector2(0.15, 0.8)]:
		var own := Rect2(there * screen - Vector2(40, 56), Vector2(80, 112))
		var keeps: Array[Array] = [[Rect2(own.end.x + 60, own.position.y, 80, 80), 5.0], [Rect2(own.position.x, own.end.y + 30, 80, 112), 4.0]]
		hud.preview_beside(card, own, keeps)
		_check(hud._preview_box.modulate.a == 0, "it jumps")
		for i in 2:
			await process_frame
			hud.place_plates(camera, people, 0)
		var at := hud._preview_box.get_rect()
		_check(hud._preview_box.visible and hud._preview_box.modulate.a == 1 and hud._root.get_rect().encloses(at), "the picture is not whole: %s" % at)
		_check(not at.intersects(own) and at.size.y > Hud.PREVIEW.y + 60, "it lies over the card itself, or has no words: %s, %s" % [at, own])
		_check(keeps.all(func(one: Array) -> bool: return not at.intersects(one[0])), "it covers what matters: %s, %s" % [at, keeps])
		_check(not at.intersects(hud._prompt.get_rect()), "it covers the question: %s, %s" % [at, hud._prompt.get_rect()])
		_check(not at.intersects(hud._last_lines.get_rect()), "it covers what happened last: %s, %s" % [at, hud._last_lines.get_rect()])
	# At the left of a card near the upper edge, it goes under those lines.
	hud.preview_beside(card, Rect2(440, 200, 80, 112), [[Rect2(530, 0, screen.x, screen.y), 4.0]] as Array[Array])
	for i in 2:
		await process_frame
		hud.place_plates(camera, people, 0)
	_check(hud._preview_box.position.x < 440 and not hud._preview_box.get_rect().intersects(hud._last_lines.get_rect()), "it covers what happened last beside an upper card: %s" % hud._preview_box.get_rect())
	# With cards everywhere else it may cover those lines, but they are not written across it.
	hud.preview_beside(card, Rect2(0.2 * screen, Vector2(80, 112)), [[Rect2(0, 120, screen.x, screen.y), 50.0], [Rect2(600, 0, screen.x, screen.y), 50.0]] as Array[Array])
	for i in 2:
		await process_frame
		hud.place_plates(camera, people, 0)
	_check(hud._preview_box.get_rect().intersects(hud._last_lines.get_rect()) and hud._preview_box.z_index > hud._last_lines.z_index, "what happened last is written across the picture: %s" % hud._preview_box.get_rect())
	# Cards in windows have their picture at an edge, as before.
	hud.preview(card, true)
	await process_frame
	hud.place_plates(camera, people, 0)
	_check(hud._preview_box.modulate.a == 1 and hud._preview_box.z_index == 0 and hud._preview_box.get_rect().end.x > screen.x - 40, "the picture of a card in a window is somewhere else: %s" % hud._preview_box.get_rect())
	hud.preview({})
	hud.queue_free()
	camera.free()


## Our own life and our commander lie beside the list of the steps, and not under it. Nor do they lie under the hand.
func _test_own_places() -> void:
	var rig := CameraRig.new()
	var camera := Camera3D.new()
	camera.name = "Camera"
	rig.add_child(camera)
	root.add_child(rig)
	for size: Vector2i in [Vector2i(1600, 900), Vector2i(1600, 1000), Vector2i(1600, 1200), Vector2i(2150, 900)]:
		root.size = size
		for players in range(2, TableShape.MOST + 1):
			var layout := TableLayout.new(players, 0)
			rig.shape = layout.shape
			for view: String in [CameraRig.HOME, CameraRig.ABOVE, CameraRig.ESSENTIAL]:
				layout.above = FromAbove.new(players, root.get_visible_rect().size) if view == CameraRig.ABOVE else null
				if view == CameraRig.ESSENTIAL:
					layout.shape = Quarters.new(players, root.get_visible_rect().size)
				rig.usual = view
				rig.go_usual(true)
				var about := "with %d players at %s, view %s" % [players, size, view]
				var life := layout.life(0)
				var command := layout.pile(0, "command")
				var left := minf(camera.unproject_position(life - camera.global_basis.x * 0.075).x, camera.unproject_position(command * Vector3(-Card3D.WIDTH / 2, 0, Card3D.HEIGHT / 2)).x)
				var screen := camera.get_viewport().get_visible_rect().size
				var hand := screen.y - HandView.Fan.new(screen, 7).shows
				_check(left > (Quarters.LEFT if layout.is_flat() else FromAbove.STEPS.x if layout.above else TableLayout.PLATE - 10), "%s, the steps cover our own life or commander: %d" % [about, left])
				_check(camera.unproject_position(life).y < hand, "%s, the hand covers our own life" % about)
				# Nor does the text that says how much damage is coming, for whoever it is.
				var words := AttackWords._new_label()
				words.text = "24 damage\n12 of 14 blocked"
				var large := AttackWords.size_of(words)
				for seat in players:
					var at := AttackWords.in_sight(camera, AttackWords.beside(camera, layout.life(seat)), large)
					var corner := camera.unproject_position(at - camera.global_basis.x * large.x / 2 + camera.global_basis.y * large.y / 2)
					var other := camera.unproject_position(at + camera.global_basis.x * large.x / 2 - camera.global_basis.y * large.y / 2)
					var seen := camera.get_viewport().get_visible_rect().size
					_check(corner.x > AttackWords.LIST - 1 and corner.y > 0 and other.x < seen.x and other.y < seen.y, "%s, the coming damage of seat %d is covered: %s to %s" % [about, seat, corner, other])
					if CameraRig.looks_down(view):
						var total := camera.unproject_position(layout.life(seat))
						_check(corner.y > total.y + 10 or other.y < total.y - 10, "%s, the coming damage of seat %d covers their life: %d to %d and %d" % [about, seat, corner.y, other.y, total.y])
					if CameraRig.looks_down(view):
						var name: Rect2 = layout.seen_from().names[seat]
						_check(seat == 0 or not Rect2(corner, other - corner).intersects(name), "%s, the coming damage of seat %d covers their name: %s, %s" % [about, seat, Rect2(corner, other - corner), name])
				words.free()
	rig.free()


func _test_hand() -> void:
	for size: Vector2 in [Vector2(1600, 900), Vector2(3440, 1440), Vector2(1600, 1780), Vector2(900, 1000)]:
		for count: int in [1, 7, 15, 40]:
			for large: float in [HandView.LEAST, 1.0, HandView.LARGEST]:
				var about := "a hand of %d, %d %% large, at %s" % [count, large * 100, size]
				var fan := HandView.Fan.new(size, count, large)
				var rest := fan.area(false)
				var up := fan.area(true)
				_check(rest.position.x > TableLayout.PLATE - 9 and up.position.x == rest.position.x, about + " lies under the steps")
				_check(maxf(rest.end.x, up.end.x) < size.x - TableLayout.QUESTION + 9 or size.x < 1200, about + " lies under the question")
				_check(rest.size.y <= size.y * 0.15 and up.size.y <= size.y * 0.65, about + " covers the table: %s, %s" % [rest.size.y, up.size.y])
				_check(fan.pointed >= fan.up and fan.up > fan.rest, about + " does not grow")
				for i in count:
					var at := fan.first + (i + 0.5) * fan.spacing
					_check(fan.at(at) == i, about + " has another card under the mouse: %d" % i)
					# What is under the mouse stays under it when the hand goes up, and when the card itself grows.
					var half := Vector2(HandView.Fan.WIDE, 1) / 2
					for spot: Transform2D in [fan.spot(i, false), fan.spot(i, true), fan.spot(i, true, true)]:
						var wide := spot.get_scale().y * half.x
						_check(at > spot.origin.x - wide and at < spot.origin.x + wide, about + " moves away from the mouse: %d" % i)
					var pointed := fan.spot(i, true, true)
					_check(pointed.origin.y - fan.pointed / 2 > 0 and pointed.origin.y + fan.pointed / 2 <= size.y, about + " shows only a part of the card under the mouse")
	# What the camera sees of a card is just as large, from wherever it looks.
	var camera := Camera3D.new()
	root.add_child(camera)
	root.size = Vector2i(1600, 900)
	for angle: float in [25.0, 42.0, 70.0]:
		camera.fov = angle
		camera.rotation = Vector3(-0.3 * angle / 42, 0.5, 0)
		camera.position = Vector3(angle, 1, 2)
		var spot := HandView.Fan.new(root.size, 7).spot(2, true)
		var place := camera.global_transform * HandView.before(spot, HandView.DISTANCE, root.size, angle)
		var middle := camera.unproject_position(place.origin)
		var top := camera.unproject_position(place * Vector3(0, 0, -Card3D.HEIGHT / 2))
		_check(middle.distance_to(spot.origin) < 0.5 and absf(top.distance_to(middle) - spot.get_scale().y / 2) < 0.5 and top.y < middle.y, "a card in the hand is elsewhere with an angle of %d: %s, %s" % [angle, middle, top])
	camera.free()


## Mana that will be gone is not passed away without a word, and what stays is no reason to ask.
func _test_mana() -> void:
	var tap := func(id: int, kind := 4) -> Dictionary: return {"tap_for_mana": {"object": id, "ability": 0, "mana": range(6).map(func(i: int) -> int: return int(i == kind))}}
	var with := func(step: String, mana: Array, choices := ["pass", {"cast": 5}], stack := []) -> TableGame:
		var game := _game(step, 0, "priority", choices, stack)
		game.state.view.players = range(3).map(func(i: int) -> Dictionary: return {"id": i, "life": 20, "command": [], "mana": [0, 0, 0, 0, 9, 0], "mana_leaves": mana if i == 0 else [9, 0, 0, 0, 0, 0]})
		return game
	var none := [0, 0, 0, 0, 0, 0]
	var green := [0, 0, 0, 0, 2, 0]
	_check(with.call("upkeep", none).fleeting_mana() == [], "only one's own mana counts, and none that stays")
	_check(with.call("upkeep", green).fleeting_mana() == green, "knows what will be lost")
	var floating: TableGame = with.call("upkeep", green)
	_check(Wording.button(floating, floating.state.decision.options[0]) == Signs.text("Continue, lose 2{G}"), "the button says what is lost")
	_check(Signs.text("2{G}") in Wording.question(floating), "and so does the question")
	_check(Wording.mana([1, 0, 0, 3, 0, 1]) == "{W}3{R}{C}", "mana in signs")

	# What is tapped when everything is.
	var all: TableGame = with.call("precombat_main", none, ["pass", tap.call(1), tap.call(2, 0), tap.call(2, 1), tap.call(3), tap.call(4), tap.call(6)])
	all.state.view.battlefield = [[1, ["land"]], [2, ["land"]], [3, ["creature"]], [4, ["artifact"]], [6, ["land"]]].map(func(c: Array) -> Dictionary: return {"id": c[0], "now": {"name": "Card", "types": c[1], "controller": 0}})
	var words := ["", "Tap Forest #1 for {G}", "Tap Coast #2 for {W}", "Tap Coast #2 for {U}", "Tap Elf #3 for {G}", "Use Treasure #4 for {G} ({T}, Sacrifice this)", "Tap Spring #6 for {G} and lose 1 life"]
	for i in words.size():
		all.state.decision.options[i].text = words[i]
	var free := all.free_mana()
	_check(free.keys() == [1, 2] and free[1].size() == 1 and free[2].size() == 2, "only what gives mana for nothing, and no creatures")

	await _test_clicks(all)

	# What is heard of it: what floats and what is lost, but not what is spent, nor what was there when the table opened.
	var pool := ManaPool.new()
	root.add_child(pool)
	var heard := []
	pool.floated.connect(func(count: int) -> void: heard.append(["floats", count]))
	pool.lost.connect(func(count: int) -> void: heard.append(["lost", count]))
	var nowhere := func(_id: int) -> Variant: return null
	for one: Array in [["upkeep", [0, 0, 1, 0, 0, 0]], ["upkeep", [0, 0, 1, 0, 2, 0]], ["upkeep", [0, 0, 0, 0, 1, 0]], ["draw", [0, 0, 0, 0, 1, 0]], ["precombat_main", none]]:
		pool.follow({"turn": 1, "step": one[0], "players": [{"mana": one[1]}]}, 0, [], nowhere, Vector3.ZERO)
	_check(heard == [["floats", 2], ["lost", 1]], "what is heard of mana: %s" % [heard])
	pool.free()


## What a click does: a land with one way to be tapped is tapped at once, and a commander is only cast after a question.
## `lands` has one (1), one with two kinds of mana (2), a creature (3), a Treasure (4) and a land that costs life (6).
func _test_clicks(lands: TableGame) -> void:
	Style.theme()
	var hud: Hud = load("res://view/hud.tscn").instantiate()
	hud.game_settings = OPTIONS.duplicate()
	root.add_child(hud)
	# What was chosen, and the words in the menu that is open.
	var click := func(game: TableGame, id: int) -> Array:
		var view := TableView.new(game, null, null, hud, null, null, [] as Array[TableCharacter])
		view._sort_options()
		var before: int = game.engine.asked
		view.pick(id)
		var words := []
		if hud._menu:
			for one: Control in hud._menu.find_children("*", "", true, false):
				if one is Label or one is Button:
					words.append(one.text)
		hud.close_menu()
		view.free()
		return [game.engine.asked - before, words]
	_check(click.call(lands, 1) == [1, []], "a click on a land does not tap it")
	_check(click.call(lands, 3) == [1, []], "a click on a creature that gives mana does not tap it")
	_check(click.call(lands, 2)[0] == 0 and click.call(lands, 2)[1].size() == 2, "a land with two kinds of mana does not ask")
	for id: int in [4, 6]:
		_check(click.call(lands, id)[0] == 0 and click.call(lands, id)[1].size() == 1, "does not say what the mana costs: %d" % id)

	var chief := _game("precombat_main", 0, "priority", ["pass", {"cast": 8}, {"cast": 9}])
	var in_command := _permanent(8, 0, "creature")
	in_command.now.name = "Chief"
	chief.state.view.merge({"hand": [], "looking_at": [], "exile": [], "casting": [{"object": 8, "way": 0, "price": "{4}{R}", "by": "", "name": "Chief"}]})
	chief.state.view.players = range(3).map(func(i: int) -> Dictionary: return {"id": i, "life": 20, "graveyard": [], "command": [in_command] if i == 0 else [], "commanders": [{"object": 8, "casts": 1}] if i == 0 else []})
	_check(click.call(chief, 9) == [1, []], "a spell from the hand asks first")
	_check(click.call(chief, 8) == [0, [Signs.text("Cast Chief from the command zone for {4}{R}?\nIt costs {2} more because you cast it once before."), "Cast", "Cancel"]], "asks before casting a commander: %s" % [click.call(chief, 8)])
	chief.state.view.players[0].commanders[0].casts = 0
	_check(click.call(chief, 8)[1][0] == Signs.text("Cast Chief from the command zone for {4}{R}?"), "there is no tax the first time")
	chief.state.decision.options.append({"index": 3, "text": "Cast Chief with overload", "choice": {"cast_as": {"object": 8, "way": 1, "name": "Chief", "by": "overload"}}})
	_check(click.call(chief, 8)[1].size() == 4, "two ways to cast a commander, and one to leave it")
	await _test_payment_marks(hud)
	hud.free()


## What will be tapped is marked while the player holds a spell, points at a way to cast one, or still has to choose a target.
func _test_payment_marks(hud: Hud) -> void:
	var game := _game("precombat_main", 0, "priority", ["pass", {"play_land": 4}, {"cast_as": {"object": 5, "way": 1, "name": "", "by": "flashback"}}, {"cast": 5}, {"cast": 6}])
	game.settings.auto_pay = true
	game.engine.payments = {3: {"objects": [1, 2], "cost": "{1}{R}", "life": 0}, 4: {"objects": [2], "cost": "{R}", "life": 0}, -1: {"objects": [3], "cost": "{R}", "life": 0}}
	var view := TableView.new(game, null, null, hud, null, null, [] as Array[TableCharacter])
	view._sort_options()
	var marks := view.payment_marks
	var hold := func(id: int) -> void:
		if is_instance_valid(view._input._pressed):
			view._input._pressed.free()
		view._input._pressed = null
		if id:
			var card := Card3D.new()
			card.id = id
			card.set_meta("hand", [0, 1, 0])
			view._input._pressed = card
		marks.follow()
	_check(marks.ids.is_empty() and game.engine.priced.is_empty(), "marks something while nothing is held")
	hold.call(5)
	_check(marks.ids.keys() == [1, 2] and game.engine.priced == [3], "marks what the usual way to cast it costs: %s %s" % [marks.ids, game.engine.priced])
	_check(view._glow_of({"id": 1}, [], []) == "pays" and view._glow_of({"id": 7}, [], []) == "none", "the cards do not show it")
	marks.follow(0.1)
	_check(game.engine.priced == [3], "asks again although nothing changed")
	hold.call(6)
	_check(marks.ids.keys() == [2], "another spell costs something else")
	hold.call(4)
	marks.follow(1.0)
	_check(marks.ids.is_empty(), "a land costs something")
	hold.call(5)
	hold.call(0)
	_check(marks.ids.size() == 2, "the marks are gone before the game went on")
	marks.follow(1.0)
	_check(marks.ids.is_empty(), "the marks stay without a spell")
	hold.call(5)
	game.state.revision = 2
	hold.call(0)
	_check(marks.ids.is_empty(), "the marks stay after the spell is paid")
	# A target still has to be chosen.
	game.state.view.announcing = {"triggered": false, "source": 5}
	game.state.decision.kind = "choose_target"
	marks.follow()
	_check(marks.ids.keys() == [3], "no marks while the spell asks for a target")
	game.state.view.announcing.triggered = true
	marks.follow(1.0)
	_check(marks.ids.is_empty(), "a trigger costs nothing")
	# A way in a menu.
	game.state.view.announcing = null
	game.state.decision.kind = "priority"
	hud.open_menu(game, [game.state.decision.options[3]], "Cast it?", "Cast")
	marks.follow()
	_check(marks.ids.keys() == [1, 2], "the question before a commander does not show what is tapped")
	hud.close_menu()
	marks.follow(1.0)
	# Whoever pays by hand decides that, and an older engine does not know the question.
	game.settings.auto_pay = false
	hold.call(5)
	_check(marks.ids.is_empty(), "marks what the player pays by hand")
	game.settings.auto_pay = true
	_check(TableGame._payment_in({"type": "error", "code": "bad_request", "message": "?"}) == {}, "an older engine breaks it")
	hold.call(0)
	view.free()


## Stops ask on an empty stack, in the turns that they are for, also on the way to somewhere else.
func _test_stops() -> void:
	var stop_at := {"mine": ["upkeep", "declare_attackers", "combat_damage"], "theirs": ["draw", "end"]}
	var at := func(step: String, active := 0, stack := [], kind: Variant = "priority", choices := ["pass"]) -> TableGame:
		var game := _game(step, active, kind, choices, stack)
		game.settings.merge({"stop_at": stop_at, "end_turn": false}, true)
		return game
	# The engine knows when to ask. It has to hear of all that the player set, in its own words.
	var told: TableGame = at.call("upkeep")
	_check(_taken(told) == "ask", "answers although the engine does not")
	told.engine.automatic = 0
	_check(_taken(told) == "pass", "does not take what the engine says")
	var prefs: Dictionary = told.engine.prefs
	_check(prefs.stop_at.mine == ["upkeep", "declare_attackers", "combat_damage", "first_strike_damage"] and prefs.stop_at.theirs == ["draw", "end", "cleanup"],
		"the engine hears of other stops: %s" % prefs.stop_at)
	_check(prefs.stops == "useful" and prefs.auto_pay and not prefs.full_control and prefs.skip == null, "the engine hears of other settings: %s" % prefs)
	# Before the own turn ends, unless the player said already that it shall.
	told.settings.end_turn = true
	_check(told.prefs().stop_at.mine.has("postcombat_main"), "the own turn can end by itself: %s" % told.prefs().stop_at)
	_check(told.stops() == stop_at and not stop_at.mine.has("postcombat_main"), "waiting before the turn ends changes the stops of the player")
	for skip: Dictionary in [{"turn": 3, "step": ""}, {"turn": 3, "step": "end", "whatever_happens": true}]:
		told.skip = skip
		_check(not told.prefs().stop_at.mine.has("postcombat_main"), "the way to somewhere else ends before the turn does")
		told.settings.merge({"stops": "always", "auto_pay": false}, true)
		_taken(told)
		prefs = told.engine.prefs
		_check(prefs.skip == {"turn": 3, "step": skip.step if skip.step else null, "whatever_happens": skip.has("whatever_happens")}, "the engine hears of another way: %s" % prefs.skip)
		_check(prefs.stops == "always" and not prefs.auto_pay, "the engine does not hear of new settings: %s" % prefs)
	told.set_full_control(true)
	_taken(told)
	_check(told.engine.prefs.full_control and told.engine.prefs.skip == null, "the engine does not hear of full control")

	# A fight ends the way to somewhere else, or a trick after it would be passed.
	var fight := ["done", {"attack": {"attacker": 7, "defender": {"player": 1}}}]
	for one: Array in [["declare_attackers", 0, fight], ["declare_blockers", 1, ["done", {"block": {"blocker": 7, "attacker": 9}}]]]:
		var game: TableGame = at.call(one[0], one[1], [], one[0], one[2])
		game.skip = {"turn": 3, "step": ""}
		game.settings.stop_at = {"mine": ["declare_attackers"], "theirs": []}
		await game.choose(game.state.decision.options[1])
		_check(game.skip.is_empty(), "a creature that fights ends the way to somewhere else: %s" % one[0])
		_check(game.can_skip(), "without a creature that fights one can go on")
		game.state.view.battlefield = [_permanent(7, 0, "creature")]
		game.state.view.combat = [{"attacker": 7 if one[1] == 0 else 9, "defender": {"player": 1 - one[1]}, "blockers": [] if one[1] == 0 else [7]}]
		var before: int = game.engine.asked
		await game.skip_to()
		_check(not game.can_skip() and game.engine.asked == before and game.skip.is_empty(), "chosen creatures are not passed over: %s" % one[0])

	var read: TableGame = at.call("precombat_main", 0, [], {"look": {"source": 1}}, ["done"])
	await read.skip_to()
	_check(read.engine.asked == 1, "who has seen the cards cannot go on to the next turn")
	var game: TableGame = at.call("draw")
	game.skip = {"turn": 3, "step": ""}
	game.set_full_control(true)
	_check(game.skip.is_empty(), "full control ends the way to somewhere else")
	await game.skip_to()
	_check(game.skip.is_empty() and game.engine.asked == 0, "and starts no other one")
	game.set_full_control(false)
	_check(game.engine.asked == 0, "switching it off does not answer the question")

	_check(Wording.question(at.call("first_strike_damage", 1)) == "Bo's turn, combat damage. You can use nothing now.", "the question says where the game is")
	_check(Wording.question(at.call("upkeep")) == "Your turn, upkeep step. You can use nothing now.", "also in one's own turn")
	# In a fight, the question says what has happened and the button what comes next. Without one there is nothing to say.
	var spell := ["pass", {"cast": 1}]
	var goes_on := func(of: TableGame) -> String: return Wording.button(of, of.state.decision.options[0])
	for active: int in [0, 1]:
		var before_blocks: TableGame = at.call("declare_attackers", active, [], "priority", spell)
		before_blocks.state.view.attacked = true
		_check("blocks come next" in Wording.question(before_blocks) and goes_on.call(before_blocks) == "Go to blocks", "does not say that blocks come next: " + Wording.question(before_blocks))
		_check(goes_on.call(at.call("declare_attackers", active, [], "priority", spell)) == "Continue", "nobody attacks, but blocks come next")
		_check(goes_on.call(at.call("begin_combat", active, [], "priority", spell)) == "Go to attackers", "does not say that attackers come next")

	_check(Stops.known(null) == Stops.none(), "no stops at first")
	_check(Stops.known({"mine": ["end", "untap", 7, "upkeep"], "theirs": "draw"}) == {"mine": ["upkeep", "end"], "theirs": []}, "nonsense in the settings is left out")
	for step in TableGame.STEPS:
		_check(step == "untap" or Stops.NAMES.has(Stops.SHARES.get(step, step)), "%s has a mark" % step)

	# The marks on the screen.
	Style.theme()
	var hud: Hud = load("res://view/hud.tscn").instantiate()
	hud.game_settings = OPTIONS.duplicate()
	hud.colors.assign([Color.RED, Color.GREEN, Color.BLUE])
	root.add_child(hud)
	# One button for a whole attack, also if only one creature is left to choose.
	var one_attack := func(who: int, whom: int) -> Dictionary: return {"attack": {"attacker": who, "defender": {"player": whom}}}
	for one: Array in [[[[7, 1]], [], "Attack with all"], [[[7, 1], [8, 1]], [], "Attack with all"], [[[7, 1], [7, 2]], [], ["All attack Bo", "All attack Cy"]], [[[7, 1], [7, 2], [8, 1], [8, 2]], [7], ""],
			[[[7, 1], [8, 1]], [7], "Attack with the others"], [[[7, 1]], [7], ""]]:
		var charge: TableGame = at.call("declare_attackers", 0, [], "declare_attackers", ["done"] + one[0].map(func(a: Array) -> Dictionary: return one_attack.callv(a)))
		charge.state.view.players = [{"lost": false}]
		one[1].map(charge.fight.pick)
		hud._show_question(charge, [], {})
		var offered := hud._buttons.get_children().filter(func(b: Node) -> bool: return not b.is_queued_for_deletion()).map(func(b: Button) -> String: return b.text)
		var wanted: Array = one[2] if one[2] is Array else [one[2]] if one[2] else []
		_check(offered.filter(func(text: String) -> bool: return text.begins_with("All attack ") or text.begins_with("Attack with ") and not text.right(1).is_valid_int()) == wanted, "no button for the whole attack: %s" % [offered])
	game = _game("draw", 0, "priority", ["pass"])
	game.settings.stop_at = {"mine": ["draw"], "theirs": []}
	hud.offer_stops(game)
	var marks: StopMarks = hud.get_children().filter(func(n: Node) -> bool: return n is StopMarks)[0]
	var saved := [0]
	marks.changed.connect(func() -> void: saved[0] += 1)
	_check(marks._marks.size() == Stops.NAMES.size() * 2, "two marks for every step where somebody can act")
	_check(marks._marks.filter(func(m: Button) -> bool: return m.button_pressed).size() == 1, "marks from earlier games are shown")
	marks._marks[0].button_pressed = true
	marks._marks[3].button_pressed = true
	_check(game.settings.stop_at == {"mine": ["draw", "upkeep"], "theirs": ["draw"]}, "a click sets a stop: %s" % game.settings.stop_at)
	marks._marks[0].button_pressed = false
	_check(game.settings.stop_at.mine == ["draw"] and saved[0] == 3, "another one takes it away")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	marks._unhandled_input(key)
	_check(game.full_control and marks.full_control.button_pressed, "a key switches full control on")
	marks.full_control.button_pressed = false
	_check(not game.full_control, "a click switches it off")
	marks.control_step()
	_check(game.full_control and marks._until == [3, "draw"], "full control for one step")
	game.changed.emit([])
	_check(game.full_control, "it stays as long as the step does")
	game.state.view.step = "end"
	game.changed.emit([])
	_check(not game.full_control, "and ends with it")
	marks.control_step()
	marks.keep_control()
	game.state.view.step = "upkeep"
	game.changed.emit([])
	_check(game.full_control, "unless the player wants to keep it")
	marks.full_control.button_pressed = false
	for down: bool in [true, false]:
		var ctrl := InputEventKey.new()
		ctrl.keycode = KEY_CTRL
		ctrl.pressed = down
		marks._unhandled_input(ctrl)
		_check(game.full_control != down, "Control counts when it is let go")
	marks.full_control.button_pressed = false
	hud.free()


## Names show hand and library only to whoever asks, and everybody has a portrait.
func _test_interface() -> void:
	var plate: NamePlate = load("res://view/name_plate.tscn").instantiate()
	root.add_child(plate)
	plate.belongs_to("Ann", Color.CORAL)
	var ann := {"lost": false, "life": 22, "hand_size": 5, "library_size": 50, "poison": 0, "mana": []}
	plate.show_player(ann, 0, false, false)
	var seen := func() -> Array: return ["Cards", "Life", "Heart", "Facts"].filter(func(part: String) -> bool: return plate.get_node("%" + part).visible)
	plate.tell(false)
	_check(not plate.visible and not plate.wanted, "nothing is written about a player whom nobody asks about")
	plate.tell(true)
	_check(plate.visible and seen.call() == ["Cards"] and plate.get_node("%Cards").text == "hand 5   library 50", "pointing at a player shows hand and library, and no second life total")
	plate.tell(false, false, true)
	_check(plate.wanted and seen.call() == [], "a player who can be chosen has a name")
	plate.tell(false, true)
	_check(plate.wanted and seen.call() == ["Life", "Heart"], "the life is there while its fire cannot be seen")
	plate.tell(false)
	_check(not plate.wanted, "and afterwards nothing is")
	ann.poison = 3
	plate.show_player(ann, 0, false, false)
	plate.tell(false)
	_check(plate.wanted and seen.call().has("Facts") and plate.get_node("%Facts").text == "poison 3", "what can end the game is always there")
	plate.free()

	for face: Image in [null, Image.create_empty(40, 40, false, Image.FORMAT_RGB8)]:
		var photo := Portraits.framed(face, Color.CORAL).get_image()
		_check(photo.get_width() == Portraits.SIZE and photo.get_pixel(1, 1).a < 0.05 and photo.get_pixel(Portraits.SIZE / 2, Portraits.SIZE / 2).a > 0.95, "a portrait is round, %s" % ("with a face" if face else "without one"))

	var menu: GameMenu = load("res://view/game_menu.tscn").instantiate()
	root.add_child(menu)
	menu.open(OPTIONS.duplicate(), false)
	_test_graphics(menu.pages.graphics)
	var opens_with: OptionButton = menu.pages.gameplay.opens_with
	_check(opens_with.text == "the essential view", "the options do not say that a game begins with the essential view")
	for one: Array in [[0, CameraRig.ESSENTIAL], [2, CameraRig.HOME]]:
		opens_with.item_selected.emit(one[0])
		_check(menu.pages.gameplay.values.begins_with == one[1], "the options cannot make a game begin with %s" % one[1])
	menu.always_asks(true)
	_check(menu.pages.gameplay.stops.disabled, "with full control there is nothing to choose about when to ask")
	menu.always_asks(false)
	_check(not menu.pages.gameplay.stops.disabled, "without it there is")
	_test_pages(menu)
	menu.free()

	var answers := Answers.new()
	answers.give({"key": "a", "ways": ["yes", "no"], "name": "Healer", "text": "Gain 1 life."}, "no")
	menu = load("res://view/game_menu.tscn").instantiate()
	root.add_child(menu)
	menu.open(OPTIONS.duplicate(), false, true, answers)
	var given: OptionButton = menu.pages.gameplay.find_children("*", "OptionButton", true, false)[-1]
	_check(given.selected == 1 and given.item_count == 3, "the options do not show the answers to triggers")
	given.item_selected.emit(0)
	_check(answers.of("a") == "yes", "an answer cannot be changed in the options")
	given.item_selected.emit(2)
	_check(answers.of("a") == "", "an answer cannot be taken back in the options")
	menu.free()


## The way through the pages of the options, and what is on them.
func _test_pages(menu: GameMenu) -> void:
	var closed := [0]
	menu.close_wanted.connect(func() -> void: closed[0] += 1)
	var seen := func() -> Array: return menu.pages.keys().filter(func(name: String) -> bool: return menu.pages[name].is_visible_in_tree())
	_check(seen.call() == [] and menu.get_node("%Ways").visible, "the options begin with the way to each page")
	for name: String in GameMenu.PAGES:
		(menu.get_node("%" + GameMenu.PAGES[name]) as Button).pressed.emit()
		_check(seen.call() == [name] and menu.get_node("%Title").text == GameMenu.PAGES[name], "a button opens %s" % name)
		menu.back()
		_check(seen.call() == [] and closed[0] == 0, "from there one goes back to the first page")
	menu.back()
	_check(closed[0] == 1, "and from the first page out of the options")

	var values: Dictionary = menu.pages.audio.values
	_check(is_same(values, menu.pages.gameplay.values) and is_same(values, menu.pages.graphics.values), "all pages set the same things")
	var sliders: Array = menu.pages.audio.find_children("*", "HSlider", true, false)
	_check(sliders.size() == OptionList.SOUNDS.size(), "every volume has a slider")
	(sliders[0] as HSlider).value = 0.25
	_check(values.master == 0.25, "the first one is for everything")
	for one: Array in OptionList.KEYS:
		for name: String in one[0] if one else []:
			_check(OptionList.name_of(name) != "", "%s is written on a key" % name)
	var list: OptionList = menu.pages.gameplay
	_check(list.hand.value == 1.0 and list.hand.min_value == HandView.LEAST and list.hand.max_value == HandView.LARGEST, "the hand has its usual size at first")
	list.hand.value = 1.25
	_check(list.values.hand == 1.25, "and another one when the player wants that")
	_check(OptionList.name_of("pass_turn") == "Shift + Enter" and OptionList.name_of("undo") == "Z", "the keys are called by their names")


## The volume of everything together, and silence while another window is used.
func _test_volumes() -> void:
	var sounds := Sounds.new()
	var bus := func(name: StringName) -> int: return AudioServer.get_bus_index(name)
	sounds.set_volumes({"master": 0.5, "sound": 1.0, "room": 0.0, "music": 0.4, "background": false})
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.25) and is_equal_approx(AudioServer.get_bus_volume_linear(bus.call(&"Table")), 1.0), "each volume has its own bus")
	_check(AudioServer.is_bus_mute(bus.call(&"Room")) and not AudioServer.is_bus_mute(0), "nothing is heard of what is on 0")
	sounds.set_volumes({"master": 1.0, "background": false}, true)
	_check(AudioServer.is_bus_mute(0), "the table is silent while another window is used, if the player wants that")
	sounds.set_volumes({"master": 1.0, "background": true}, true)
	_check(not AudioServer.is_bus_mute(0), "and otherwise it is not")
	sounds.free()


## A level sets all parts, and whoever changes a part has graphics of their own.
func _test_graphics(list: OptionList) -> void:
	_check(list.parts.keys() == Quality.PRESETS.low.keys() and Quality.STEPS.keys() == Quality.PRESETS.low.keys(), "every part of the graphics can be set")
	var before := 0
	for i in Quality.LEVELS.size():
		list.level.item_selected.emit(i)
		var steps: Dictionary = Quality.PRESETS[Quality.LEVELS[i]]
		var all := 0
		for part: String in steps:
			_check((list.parts[part] as OptionButton).selected == steps[part], "%s graphics show the %s" % [Quality.LEVELS[i], part])
			all += steps[part]
		_check(all > before, "%s graphics do more" % Quality.LEVELS[i])
		before = all
	list.level.item_selected.emit(0)
	(list.parts.fur as OptionButton).item_selected.emit(1)
	_check(list.values.quality == Quality.OWN and list.level.selected == Quality.LEVELS.size(), "a part that is changed makes graphics of one's own")
	var wanted: Dictionary = Quality.PRESETS.low.duplicate()
	wanted.fur = 1
	_check(Quality.steps(list.values.quality, list.values.graphics) == wanted, "and leaves the other parts alone")
	_check(Quality.steps(Quality.OWN, {"size": 77, "fur": -3, "light": "much"}).values().max() <= 3 and Quality.steps("none") == Quality.PRESETS.low, "settings that make no sense do no harm")
	for window: Vector2 in [Vector2(1280, 720), Vector2(3440, 1440), Vector2(3840, 2160)]:
		for step in Quality.DOTS.size():
			var part := Quality.scale_for(window, step)
			_check(part <= 1.0 and window.x * window.y * part * part <= Quality.DOTS[step] * 1.01, "no window makes the picture larger than was chosen")


## A run that did not end by itself makes the next one start with light graphics.
func _test_cut_off() -> void:
	const FILES: Array[String] = ["user://test-settings.cfg", "user://test-running"]
	for file in FILES:
		DirAccess.remove_absolute(file)
	var start := func() -> Node:
		var main: Node = load("res://main.tscn").instantiate()
		main.settings_file = FILES[0]
		main.running_file = FILES[1]
		main._read_settings()
		main._mark_running()
		return main
	var first: Node = start.call()
	_check(not first._was_cut_off and first._settings.quality == "low", "the first start has light graphics")
	first._settings.quality = "high"
	first._write_settings()
	first.remember = false
	first._exit_tree()
	_check(not FileAccess.file_exists(FILES[1]), "the mark goes away, also if nothing is remembered any more")
	first.free()
	var second: Node = start.call()
	_check(not second._was_cut_off and second._settings.quality == "high", "graphics that were chosen stay after a normal end")
	second.free()
	var third: Node = start.call()
	_check(third._was_cut_off and third._settings.quality == "low", "but not after the computer stopped")
	third._exit_tree()
	third.free()

	# From before there was a volume for everything.
	var old := ConfigFile.new()
	for one: Array in [["sound", 0.35], ["auto_pay", false], ["stops", "always"]]:
		old.set_value("play", one[0], one[1])
	old.save(FILES[0])
	var older: Node = start.call()
	_check(older._settings.sound == 0.35 and not older._settings.auto_pay and older._settings.stops == "always", "settings of an older version stay")
	_check(older._settings.master == 1.0 and older._settings.phases and older._settings.background, "and what is new changes nothing for the player")
	older._exit_tree()
	older.free()
	var fourth: Node = start.call()
	_check(not fourth._was_cut_off and fourth._settings.quality == "low", "and that is forgotten after the next normal end")
	fourth._exit_tree()
	fourth.free()
	for file in FILES:
		DirAccess.remove_absolute(file)


## While the result is open, the same buttons are not at the bottom too.
func _test_result() -> void:
	Style.theme()
	var hud: Hud = load("res://view/hud.tscn").instantiate()
	hud.game_settings = OPTIONS.duplicate()
	root.add_child(hud)
	var game := _game("end", 0, null, [])
	game.state.view.players = range(3).map(func(i: int) -> Dictionary: return {"id": i, "life": 20 - i, "lost": i > 0})
	game.state.view.result = {"won": 0}
	hud.colors.assign([Color.RED, Color.GREEN, Color.BLUE])
	hud.show_summary(game)
	_check(not hud._prompt.visible, "the lower box shows the buttons of the result once more")
	hud.show_summary(game)
	await process_frame
	await process_frame
	_check(not hud._prompt.visible, "the lower box comes back when the result opens again")
	hud.back()
	await process_frame
	await process_frame
	_check(hud._prompt.visible, "the lower box does not come back after the result")
	hud.free()


## What stood out in a game, and what the player can still ask for after it.
func _test_highlights() -> void:
	var all := Highlights.new(3)
	_check(all.hardest_hitter().is_empty() and all.biggest.is_empty() and Highlights.longest_turn([]).is_empty(), "something stood out before anything happened")
	for one: Array in [["Bear", 7, 1, 0, 2], ["Zap", 8, 1, 2, 3], ["Bear", 7, 1, 2, 2], ["Wolf", 9, 2, 0, 5], ["Cave", 6, 0, 0, 40]]:
		all.strike([one[0], one[1], one[2]], one[3], one[4])
	all.strike([], 0, 99)
	_check(all.hardest_hitter() == {"seat": 1, "amount": 7, "name": "Bear", "card": 7, "by_it": 4}, "the most damage: %s" % [all.hardest_hitter()])
	_check(all.dealt[0].all == 0, "whoever hurts themselves dealt something")
	var card := func(name: String, power: Variant, toughness: Variant, types: Array) -> Dictionary:
		return {"card": 5, "now": {"name": name, "power": power, "toughness": toughness, "types": types, "controller": 2}}
	all.look_at([card.call("Bear", 2, 2, ["creature"]), card.call("Ox", 2, 4, ["creature"]), card.call("Cart", 9, 9, ["artifact"]), card.call("Forest", null, null, ["land"])])
	all.look_at([card.call("Wall", 0, 8, ["creature"])])
	_check(all.biggest == {"name": "Ox", "card": 5, "power": 2, "toughness": 4, "seat": 2}, "the biggest creature: %s" % [all.biggest])
	var later := Highlights.new(3)
	for nonsense: Variant in [null, 3, {}, {"name": "Ox"}, all.biggest.merged({"seat": 3}, true), all.biggest.merged({"power": "9"}, true)]:
		later.read(nonsense)
	_check(later.biggest.is_empty(), "nonsense from a file is a creature: %s" % [later.biggest])
	later.look_at([card.call("Bear", 2, 2, ["creature"])])
	later.read(JSON.parse_string(JSON.stringify(all.biggest)))
	_check(later.biggest == all.biggest and later.biggest.power is int, "a saved game forgets the biggest creature")
	var lines: Array[Dictionary] = []
	for one: Array in [[10, "game", -1, 0], [90, "turn", 0, 1], [100, "cards", 0, 1], [130, "turn", 1, 1], [155, "cards", 1, 1], [9000, "game", 1, 1], [9010, "cards", 1, 1], [9020, "turn", 0, 2], [9050, "game", 0, 2]]:
		lines.append({"at": one[0], "kind": one[1], "seats": [one[2]], "turn": one[3]})
	lines[5].resumes = true
	# 25 seconds before the game was saved, and 20 after that.
	_check(Highlights.longest_turn(lines) == {"seat": 1, "turn": 1, "seconds": 45}, "the longest turn: %s" % [Highlights.longest_turn(lines)])
	_check(Wording.time(65) == "1:05 min" and Wording.time(1) == "1 second", "times are written in another way")

	var game := _game("end", 0, null, [])
	_check(LastCards.ways(game).is_empty(), "cards are shown before the end")
	game.state.after = [{"hand": [], "next": [], "left": 2, "shown": false}, {"left": 9, "shown": false}, {"hand": [4], "next": [], "left": 9, "shown": true}]
	var ways := LastCards.ways(game).map(func(way: Array) -> Array: return [way[2], way[3]])
	_check(ways == [["next_card", 0], ["show_hand", 0], ["show_hand", 1]], "other cards can be shown than there are: %s" % [ways])
	game.state.after[0].merge({"left": 0, "shown": true}, true)
	_check(LastCards.ways(game).size() == 1, "an empty library still has cards")


## Every feeling has its words, its face, its sound and something that a character does, and nobody can show too many.
## What everybody does because of what happens in the game.
func _test_reactions() -> void:
	for what: String in TableCharacter.REACTIONS:
		var does: Array = TableCharacter.REACTIONS[what]
		_check(Idle.HABITS.has(does[1]) and (not does[0] or does[0] in TableCharacter.FEELINGS), "no character does anything when it is %s" % what)
		_check(Style.drawing("mood_" + what) != null, "%s has no face" % what)
	for habit: String in ["boast", "flinch", "pound", "scheme", "peer", "wipe", "shrug"]:
		_check(Idle.HABITS[habit][0] == 0, "somebody does %s without a reason" % habit)

	var cards := {}
	for one: Array in [[1, 0, 7], [2, 1, 1], [3, 1, 2], [4, 2, 2], [5, 2, 3], [6, 1, 3], [7, 0, 2]]:
		cards[one[0]] = _permanent(one[0], one[1], "creature")
		cards[one[0]].now.power = one[2]
	cards[7].commander = true
	cards[9] = _permanent(9, 0, "land")
	var view := {"stack": [], "combat": [], "players": [20, 20, 20, 0].map(func(life: int) -> Dictionary: return {"life": life, "lost": life == 0})}
	var judged := func(events: Array, whose := {}) -> Dictionary:
		var all := Reactions.judge(events.map(func(e: Dictionary) -> Dictionary: return {"event": e}), view, func(id: Variant) -> Variant: return cards.get(id), whose)
		_check(all.values().all(func(one: Dictionary) -> bool: return TableCharacter.REACTIONS.has(one.what) and one.power >= Reactions.LEAST and one.power <= 1 and one.wait < Reactions.LASTS), "a reaction that nobody can do: %s" % all)
		_check(not all.has(3), "somebody who is out reacts")
		var out := {}
		for seat: int in all:
			out[seat] = all[seat].what
		return out
	var moved := func(id: int, from: String, to: String) -> Dictionary:
		return {"type": "moved", "old": id, "new": id, "card": id, "owner": 0, "from": from, "to": to}
	_check(judged.call([]) == {} and judged.call([{"type": "drew", "player": 0, "card": null}, moved.call(2, "stack", "battlefield"), moved.call(9, "hand", "battlefield")]) == {}, "everybody jumps up at a small thing")
	_check(judged.call([moved.call(1, "stack", "battlefield")]) == {0: "proud", 1: "amazed", 2: "amazed"}, "a large creature is there")
	_check(judged.call([moved.call(7, "stack", "battlefield")]) == {0: "proud", 1: "curious", 2: "curious"}, "a commander is there")
	_check(judged.call([{"type": "countered", "item": 50}, {"type": "resolved", "item": 51}], {50: 0, 51: 1}) == {0: "foiled", 1: "gleeful"}, "a spell is countered")
	_check(judged.call([{"type": "did_not_resolve", "item": 50}], {50: 2}) == {2: "puzzled"}, "a spell has no target any more")
	_check(judged.call([{"type": "countered", "item": 50}]) == {}, "nobody knows whose spell it was")
	var wiped: Array = [2, 3, 6, 4, 5].map(func(id: int) -> Dictionary: return moved.call(id, "battlefield", "graveyard"))
	_check(judged.call(wiped + [{"type": "resolved", "item": 50}], {50: 0}) == {0: "gleeful", 1: "amazed", 2: "amazed"}, "the battlefield is empty: %s" % judged.call(wiped + [{"type": "resolved", "item": 50}], {50: 0}))
	_check(judged.call([moved.call(1, "battlefield", "graveyard")]) == {0: "cross"} and judged.call([moved.call(2, "battlefield", "graveyard")]) == {}, "only a large creature is missed")
	_check(judged.call([moved.call(1, "battlefield", "graveyard"), {"type": "resolved", "item": 50}], {50: 0}) == {}, "somebody is cross about what they did themselves")
	# What is left is the life after it: the blow was half of what there was.
	view.players[1].life = 7
	var blow := [{"type": "damage", "source": 1, "to": {"player": 1}, "amount": 7, "combat": true}, {"type": "life_lost", "player": 1, "amount": 7}]
	_check(judged.call(blow) == {0: "cheers", 1: "hurt", 2: "amazed"}, "a great blow")
	view.players[1].life = 39
	blow = [{"type": "damage", "source": 1, "to": {"player": 1}, "amount": 1, "combat": true}, {"type": "life_lost", "player": 1, "amount": 1}]
	_check(judged.call(blow) == {}, "a small one")
	_check(judged.call([{"type": "damage", "source": 99, "to": {"player": 2}, "amount": 12, "combat": false}]).get(2) == "hurt", "a blow from something that is gone")
	view.players[1].life = 8
	view.combat = [{"attacker": 1, "defender": {"player": 1}}, {"attacker": 5, "defender": {"player": 2}}, {"attacker": 99, "defender": {"object": 3}}]
	_check(judged.call([{"type": "attackers_declared", "player": 0, "attackers": [1, 5, 99]}]) == {1: "hurt"}, "an attack that nearly ends it")
	_check(judged.call([{"type": "life_gained", "player": 2, "amount": 8}]) == {2: "relieved"}, "much life")
	_check(judged.call([1, 2, 3, 4].map(func(_i: int) -> Dictionary: return {"type": "token_created", "token": 2, "card": 2, "controller": 1})).get(1) == "proud", "a crowd of tokens")
	_check(judged.call([{"type": "player_lost", "player": 3}]) == {0: "amazed", 1: "amazed", 2: "amazed"}, "somebody is out")

	var table := Reactions.new()
	var happens := func(seat: int, power: float, now: int) -> bool:
		return table.calmly({seat: {"what": "proud", "power": power, "wait": 0.5}}, now).has(seat)
	_check(happens.call(0, 0.5, 1000) and not happens.call(0, 0.55, 2000), "somebody starts anew before they are done")
	_check(happens.call(1, 0.5, 2000) and happens.call(0, 0.9, 2100) and not happens.call(0, 0.9, 4000) and happens.call(0, 0.4, 9000), "what matters more has to wait, or nothing does")
	# Whose a spell was is still known after it has left the stack.
	view.stack = [{"id": 50}]
	var card_of := func(_id: Variant) -> Variant: return null
	_check(table.to([{"event": {"type": "spell_cast", "player": 2, "spell": 50, "card": 1, "targets": []}}], view, card_of, 20000) == {}, "a spell alone is nothing")
	view.stack = []
	_check(table.to([{"event": {"type": "countered", "item": 50}}], view, card_of, 21000).get(2, {}).get("what") == "foiled" and table._whose.is_empty(), "whose spell it was is forgotten")

	for name: Rect2 in [Rect2(10, 10, 200, 60), Rect2(1100, 600, 170, 60), Rect2(500, 300, 100, 40)]:
		var at := Rect2(Mood.place(name, Vector2(1280, 720)), Vector2.ONE * Mood.WIDE)
		_check(name.position.x < Mood.WIDE or at.end.x <= name.position.x + Mood.OVER, "the face covers the name: %s, %s" % [name, at])
		_check(Rect2(0, 0, 1280, 720).encloses(at), "the face leaves the screen: %s, %s" % [name, at])


## What is a large spell, and that nothing of its light stays on the cloth.
func _test_large_spells() -> void:
	for one: Array in [["{1}{R}", 0, 0.0], ["{4}{G}", 0, 0.0], ["{8}{R}", 0, 0.9], ["{X}{R}{R}", 2, 0.0], ["{X}{R}{R}", 9, 1.0]]:
		_check(is_equal_approx(Spectacle.size_of({"mana_cost": one[0]}, one[1]), one[2]), "%s with %d is large: %s" % [one[0], one[1], Spectacle.size_of({"mana_cost": one[0]}, one[1])])
	_check(Spectacle.size_of({}) == 0.0 and Spectacle.size_of({"mana_cost": "{4}{U}{U}"}) > 0, "what has no cost is large, or six mana are not")
	var many := func(count: int, event: Dictionary) -> float:
		return Spectacle.impact(range(count).map(func(_i: int) -> Dictionary: return {"event": event}))
	var gone := {"type": "moved", "old": 1, "new": 2, "from": "battlefield", "to": "graveyard"}
	_check(many.call(0, gone) == 0 and many.call(1, gone) < Spectacle.MUCH and many.call(2, gone) < Spectacle.MUCH and many.call(4, gone) > Spectacle.MUCH and many.call(40, gone) == 1, "how many go")
	_check(many.call(1, {"type": "damage", "amount": 9, "combat": false}) > Spectacle.MUCH and many.call(5, {"type": "damage", "amount": 9, "combat": true}) == 0, "a fight is no large spell")
	_check(Surge.arrives(0) == 0 and Surge.arrives(1.0) < Surge.arrives(1.2) and Surge.arrives(99) < Surge.ALL, "the wave comes at the wrong time")

	var surge := Surge.new(TableShape.of(4))
	var entrance := Entrance.new()
	root.add_child(surge)
	root.add_child(entrance)
	surge.scatter()
	surge.leave()
	_check(surge.get_child_count() == 0, "a circle breaks that was never there")
	surge.gather(Vector3.ZERO, ["R", "G"], 1.0)
	entrance.arrive(Transform3D.IDENTITY, Color.RED, 0.0)
	await create_timer(0.1).timeout
	_check(surge._circle.visible and surge._shown > 0 and entrance.get_child_count() == 1, "nothing opens")
	surge.burst(Vector3.ZERO, [], 0.5, true)
	_check(surge._wave.visible and surge._wave.position.y < Look.TABLE_HEIGHT + 0.002, "no wave runs, or it covers the cards")
	surge.stop()
	entrance.stop()
	await process_frame
	_check(not surge._circle.visible and not surge._wave.visible and entrance.get_child_count() == 0, "light stays on the cloth")
	surge.gather(Vector3.ZERO, ["U"], 0.5)
	surge.scatter()
	await create_timer(0.2).timeout
	surge.queue_free()
	entrance.queue_free()
	await process_frame


## What grows on the island for the lands in play.
func _test_growth() -> void:
	var engine: RefCounted = ClassDB.instantiate("RulesEngine")
	engine.use_real_cards()
	var book := CardBook.new(engine)
	for one: Array in [
		["Forest", Growth.FOREST], ["Snow-Covered Mountain", Growth.MOUNTAIN], ["Plains", Growth.PLAINS], ["Swamp", Growth.SWAMP], ["Island", Growth.ISLE],
		["Wastes", Growth.OTHER], ["Library of Alexandria", Growth.OTHER], ["Command Tower", Growth.OTHER],
	]:
		_check(Growth.kind_of(CardBook.as_card(book.definition(book.find(one[0])), 1)) == one[1], "something else grows for %s" % one[0])
	var shared := CardBook.as_card(book.definition(book.find("Temple of Mystery")), 1)
	_check(Growth.kind_of(shared) in [Growth.FOREST, Growth.ISLE] and Growth.kind_of(shared) == Growth.kind_of(shared), "a land for two colors is neither: %s" % shared)

	var lands := [_permanent(1, 0, "land"), _permanent(2, 1, "land"), _permanent(3, 1, "creature"), _permanent(4, 1, "land")]
	for card: Dictionary in lands:
		card.now.subtypes = ["Forest"]
	lands[3].phased_out = true
	_check(Growth.lands_of({"players": [{}, {}, {}], "battlefield": lands}) == [{1: Growth.FOREST}, {2: Growth.FOREST}, {}], "the lands of everybody")

	for players in range(2, TableShape.MOST + 1):
		var board := Board.new(StandardMaterial3D.new(), TableShape.of(players))
		var growth: Growth = board.growth
		root.add_child(board)
		var all: Array[Vector2] = []
		for place in players:
			_check(growth._places[place].size() >= 4, "%d players: only %d plants have room at %d" % [players, growth._places[place].size(), place])
			for spot: Transform3D in growth._places[place]:
				var at := Vector2(spot.origin.x, spot.origin.z)
				_check(board.shape.beside(at) > 0.03, "%d players: something grows on the cloth at %s" % [players, at])
				_check(at.length() < growth.land.reach(at.angle()), "%d players: something grows in the air at %s" % [players, at])
				all.append(at)
		var wanted := []
		for place in players:
			wanted.append({place * 100: Growth.FOREST, place * 100 + 1: Growth.MOUNTAIN})
		growth.show_lands(wanted, true)
		_check(growth.get_child_count() == players * 2, "every land has its plant")
		var first: Node = growth._plants[0][0][2]
		wanted[0].erase(1)
		wanted[1][100] = Growth.SWAMP
		growth.show_lands(wanted, true)
		await process_frame
		_check(growth.get_child_count() == players * 2 - 1 and growth._plants[0][0][2] == first and growth._plants[1][100][0] == Growth.SWAMP, "one is gone, one is another, and the others stay")
		for i in 60:
			wanted[0][1000 + i] = Growth.PLAINS
		growth.show_lands(wanted, true)
		_check(growth._plants[0].size() == growth._places[0].size(), "there are more than have room")
		growth.show_lands([], true)
		await process_frame
		_check(growth.get_child_count() == 0, "and without lands nothing stays")
		board.free()


func _test_emotes() -> void:
	var left := Emotes.new()
	_check([1, 2, 3, 4].map(func(_i: int) -> bool: return left.take(1000000)) == [true, true, true, false], "more or fewer than three emotes at once")
	_check(not left.is_ready(1003000) and left.take(1004000) and not left.take(1004000), "another one does not come after four seconds")
	_check(left.is_ready(9000000) and [1, 2, 3, 4].filter(func(_i: int) -> bool: return left.take(9000000)).size() == 3, "emotes are saved up")
	for what: String in Emotes.WORDS:
		_check(Style.drawing("emote_" + what) != null and TableStory.TONES.has(what), "%s has no face or no sound" % what)
		var does: Array = TableCharacter.EMOTES.get(what, ["", ""])
		_check((does[0] or does[1]) and (not does[0] or does[0] in TableCharacter.FEELINGS) and (not does[1] or Idle.HABITS.has(does[1])), "no character does anything for %s" % what)
	for what: String in Emotes.ANSWERS:
		_check(Emotes.WORDS.has(what) and Emotes.ANSWERS[what].all(func(answer: String) -> bool: return Emotes.WORDS.has(answer)), "a bot answers %s with something unknown" % what)

	var game := _game("end", 0, null, [])
	var seen: Array = []
	game.emoted.connect(func(at: int, what: String) -> void: seen.append([at, what]))
	game.emote("nonsense")
	game.emote("nice")
	game._hear(1, "hello")
	game._hear(1, "nonsense")
	game.mute(1, true)
	game._hear(1, "wow")
	_check(game.is_muted(1) and not game.is_muted(2), "the wrong one is muted")
	game.mute(1, false)
	game._hear(1, "oops")
	_check(seen == [[0, "nice"], [1, "hello"], [1, "oops"]], "other emotes are shown: %s" % [seen])
	game.closed = true


## Only the end of somebody's time burns, and then their spare time.
func _test_fuse() -> void:
	var limit := {"free": 30.0, "reserve": 60.0}
	var clock := func(seat: int, free: float, spare: float) -> Dictionary: return {"seat": seat, "free": free, "reserve": [60.0, spare], "beside": -1.0}
	_check(Fuse.of({}, {}).is_empty() and Fuse.of(clock.call(1, 3.0, 60.0), {}).is_empty() and Fuse.of(clock.call(-1, 0.0, 60.0), limit).is_empty(), "a fuse burns without a limit, or for nobody")
	_check(Fuse.of(clock.call(1, 20.0, 60.0), limit).is_empty(), "the fuse burns from the start")
	_check(Fuse.of(clock.call(1, 7.5, 60.0), limit) == {"seat": 1, "left": 0.5, "spare": false, "seconds": 7.5}, "half of the last time is not half of the fuse")
	_check(Fuse.of(clock.call(1, 0.0, 15.0), limit) == {"seat": 1, "left": 0.25, "spare": true, "seconds": 15.0}, "the spare time does not burn")
	_check(Fuse.of(clock.call(1, 20.0, 60.0), {"free": 600.0, "reserve": 0.0}).left == 1, "a long time burns for more than 20 seconds")
	_check(Fuse.of(clock.call(1, 0.0, 0.0), {"free": 30.0, "reserve": 0.0}).left == 0, "without spare time, something is left of it")
	_check(Fuse.words({}) == "No time limit" and Fuse.words(limit) == "30 seconds for a decision, and 60 seconds to spare for the game" and Fuse.words({"free": 90.0, "reserve": 300.0}).contains("90 seconds") and Fuse.words({"free": 90.0, "reserve": 300.0}).contains("5 minutes"), "the limit has other words")
	var room := {"options": {"clock": {"free_s": 45, "reserve_s": 120}}}
	_check(OnlineGame.limit_of(room) == OnlineRoom.CLOCKS.values()[2] and OnlineGame.limit_of({"options": {"clock": null}}) == OnlineRoom.CLOCKS.values()[0], "the host's choices are not those of the server")


## The scenery gets slow and dark while the player must look, does not flicker in between, and comes back.
func _test_calm() -> void:
	Calm.jump_to(false)
	var lamp := OmniLight3D.new()
	lamp.light_energy = 0.8
	Calm.lamp(lamp)
	root.add_child(lamp)
	var air := Effects.embers()
	root.add_child(air)
	var after := func(seconds: float) -> void:
		for i in roundi(seconds * 20):
			Calm.go_on(0.05, self)
	after.call(1.0)
	_check(Calm.pace == 1 and Calm.light == 1 and is_equal_approx(lamp.light_energy, 0.8), "nobody has to look, and the scenery is calm")
	Calm.want(true)
	after.call(Calm.DOWN + 0.1)
	_check(is_equal_approx(Calm.pace, Calm.PACE) and is_equal_approx(Calm.light, Calm.LIGHT), "the scenery does not get calm")
	_check(is_equal_approx(lamp.light_energy, 0.8 * Calm.LIGHT) and is_equal_approx(air.speed_scale, Calm.PACE), "lamps and particles do not get calm")
	Calm.want(false)
	after.call(Calm.STAYS * 0.5)
	_check(is_equal_approx(Calm.pace, Calm.PACE), "it flickers between two questions")
	after.call(Calm.STAYS + Calm.UP)
	_check(Calm.pace == 1 and is_equal_approx(lamp.light_energy, 0.8) and air.transparency == 0, "it does not come back")
	lamp.free()
	air.free()
	for code: String in [Around.CARD, Around.SPECK, Around.RING, Crystals.CODE, Dragon.BODY, Volcano.FLAME, Island.CODE, Heavens.CLOUDS, Lagoon.WATER]:
		var quiet := Calm.quiet(code)
		_check(not RegEx.create_from_string("\\bTIME\\b").search(quiet), "a shader of the scenery has its own clock")
		_check(quiet.count("*= scenery_light") + quiet.count("scenery_light, 0.5") >= 1 and quiet.count("{") == quiet.count("}"), "a shader of the scenery does not get darker")


## Two sheets make it: light below the card, and a line on its face.
func _test_glow() -> void:
	var card := Card3D.new()
	root.add_child(card)
	card.shine("usable")
	_check(card._glow.visible and card._glow.get_instance_shader_parameter("color") == Card3D.GLOW.usable, "a card that can be used glows")
	var heights := {}
	for at: Vector3 in Card3D._halo_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		heights[at.y] = maxf(heights.get(at.y, 0.0), at.x)
	var sheets := heights.keys()
	sheets.sort()
	_check(sheets.size() == 2 and sheets[0] < 0 and is_equal_approx(heights[sheets[0]], Card3D.WIDTH / 2 + Card3D.HALO), "below it, the light reaches beyond it")
	_check(sheets[1] > Card3D.THICKNESS and sheets[1] < card._badge.position.y - 0.0008, "its edge shines too, under the words: %s" % [sheets])
	_check(is_equal_approx(heights[sheets[1]], Card3D.WIDTH / 2), "and only on itself, not on the card beside it")
	card.shine("none")
	_check(not card._glow.visible, "the others do not")
	card.free()


func _test_sickness() -> void:
	var card := Card3D.new()
	root.add_child(card)
	var says := func(change: Dictionary, on_battlefield := true, count := 1) -> bool:
		var about := _permanent(1, 0, "creature")
		about.now.keywords = change.get("keywords", [])
		about.now.types = change.get("types", ["creature"])
		about.sick = change.get("sick", true)
		card.pointed_at = false
		card.write(about, on_battlefield, "1/1", count)
		var letters: bool = card._zzz != null and card._zzz.visible
		_check("Summoning" not in card._notes.text, "the letters are enough: %s" % change)
		card.pointed_at = true
		_check(letters == ("Summoning" in card._notes.text), "under the mouse it says so in words too: %s" % change)
		Zzz.show_all(false)
		card.pointed_at = false
		card.write(about, on_battlefield, "1/1", count)
		_check(letters == ("Summoning" in card._notes.text), "without letters there are words: %s" % change)
		Zzz.show_all(true)
		_check(Wording.has_summoning_sickness(about) == ("Summoning" in " ".join(Wording.about(about, ["Ann"], 0, [], "", true))), "the large card tells what it means: %s" % change)
		_check(Wording.about(about, ["Ann"], 0).is_empty(), "and not for a card in a hand: %s" % change)
		return letters
	_check(not says.call({"sick": false}), "a creature that was here before is awake")
	_check(says.call({}), "a new creature has summoning sickness")
	_check(not says.call({"keywords": ["haste"]}), "haste wakes it")
	_check(says.call({"types": ["artifact", "creature"]}), "so has a new artifact creature")
	_check(not says.call({"types": ["artifact"]}), "but no other artifact")
	_check(says.call({}, true, 3), "a pile of new creatures shows it once, on top")
	_check(not says.call({}, true, 0), "and not on the cards below")
	says.call({})
	_check(not says.call({}, false), "it ends when the creature leaves the battlefield")
	says.call({})
	_check(not says.call({"sick": false}), "and when it may attack")
	card.free()


## The signs for keywords, and where what flies lies.
func _test_powers() -> void:
	var about := _permanent(1, 0, "creature")
	_check(CardPowers.of(about) == 0, "a card without keywords has none")
	about.now.keywords = ["vigilance", {"ward": {"mana": "{2}"}}, "trample", "flying"]
	_check(CardPowers.of(about) == CardPowers.FLYING | CardPowers.TRAMPLE | CardPowers.VIGILANCE | CardPowers.WARD, "keywords are read, also those with a cost")
	var fast := _permanent(1, 0, "creature")
	fast.now.keywords = ["first_strike", "double_strike", "banding"]
	_check(CardPowers.of(fast) == CardPowers.DOUBLE_STRIKE, "one sign says that it strikes first and twice")
	var all := 0
	for word: String in CardPowers.BITS:
		_check(CardPowers.BITS[word] == 1 << CardPowers.BITS.values().find(CardPowers.BITS[word]) and not all & CardPowers.BITS[word], "%s has a bit of its own, at its place" % word)
		all |= CardPowers.BITS[word]
	var vehicle := about.duplicate(true)
	vehicle.now.types = ["artifact"]
	_check(CardPowers.of(vehicle) == CardPowers.WARD, "what is no creature does not fly, but it can have ward")
	var card := Card3D.new()
	root.add_child(card)
	card.write(_permanent(1, 0, "creature"), true, "1/1")
	_check(card.signs == null, "nothing is made for a card without keywords")
	card.write(about, true, "1/1")
	_check(card.signs != null and card.signs.visible, "a card shows its keywords")
	_check(card.signs.get_instance_shader_parameter("signs") == (10 << 5 | 2 << 10 | 8 << 15), "the highest place is for the wings, and then comes what always shows")
	var nurse := _permanent(1, 0, "creature")
	nurse.now.keywords = ["lifelink", "trample"]
	card.write(nurse, true, "1/1")
	_check(card.signs.get_instance_shader_parameter("signs") == (2 | 4 << 5), "without wings the signs begin there, without gaps")
	var hero := _permanent(1, 0, "creature")
	hero.now.keywords = CardPowers.BITS.keys()
	card.write(hero, true, "1/1")
	var signs: int = card.signs.get_instance_shader_parameter("signs")
	_check(signs >> (5 * KeywordSigns.MOST) == 0 and signs >> (5 * (KeywordSigns.MOST - 1)) > 0, "no more signs than fit on a card: %x" % signs)
	var seen := func() -> int: return card.signs.get_instance_shader_parameter("shown")
	_check(seen.call() == CardPowers.ALWAYS, "hexproof and ward show all the time, and nothing else")
	card.pointed_at = true
	_check(seen.call() == CardPowers.of(hero), "whoever points at a card sees all of its keywords")
	card.pointed_at = false
	card.signs.stir(CardPowers.INDESTRUCTIBLE)
	_check(seen.call() == CardPowers.ALWAYS | CardPowers.INDESTRUCTIBLE, "what matters for a moment shows")
	await create_timer(1.4).timeout
	_check(seen.call() == CardPowers.ALWAYS, "and goes again")
	card.signs.allow(CardPowers.ALWAYS | CardPowers.FOR_FIGHTS)
	card.signs.allow(CardPowers.ALWAYS)
	await create_timer(KeywordSigns.WAITS + 0.2).timeout
	_check(seen.call() == CardPowers.ALWAYS, "steps that pass by at once change nothing")
	card.signs.allow(CardPowers.ALWAYS | CardPowers.FOR_FIGHTS)
	await create_timer(KeywordSigns.WAITS + 0.2).timeout
	_check(seen.call() == (CardPowers.ALWAYS | CardPowers.FOR_FIGHTS) & CardPowers.of(hero), "in a fight, its words show")
	var matter := func(step: String, active := 0, in_danger := false) -> int: return CardPowers.that_matter(hero, step, active, in_danger)
	_check(matter.call("postcombat_main") == CardPowers.ALWAYS, "after the fight all is calm")
	_check(matter.call("declare_blockers") & CardPowers.DEFENDER and not matter.call("precombat_main") & CardPowers.DEFENDER, "defender only matters in a fight")
	_check(matter.call("end", 0, true) & CardPowers.INDESTRUCTIBLE, "in danger it says that it cannot be destroyed")
	_check(not matter.call("precombat_main") & CardPowers.HASTE, "haste does not matter for who has been here for long")
	hero.sick = true
	_check(matter.call("precombat_main") & CardPowers.HASTE and not matter.call("postcombat_main") & CardPowers.HASTE and not matter.call("precombat_main", 1) & CardPowers.HASTE, "but for who came this turn and can still attack")
	card.write(about, true, "1/1", 0)
	_check(not card.signs.visible, "but not below the top of a pile")
	card.write(about, true, "1/1")
	card.write(about, false, "1/1")
	_check(not card.signs.visible and card.powers == CardPowers.of(about), "nor when it has left, though it still strikes as what it was")
	for with: int in [0, CardPowers.FLYING]:
		card.powers = with
		card.strike(Vector3(0, 0, -0.5))
		var lowest := 0.0
		for i in 101:
			card._blow = i / 100.0
			lowest = minf(lowest, card._blown().y)
		_check(lowest == 0.0, "a card that draws back for a blow does not sink into the cloth: %f" % lowest)
	card.free()
	for each: int in [1, 40]:
		var view := {"battlefield": [], "combat": []}
		for i in each * 2:
			view.battlefield.append(_permanent(i, 0, "creature"))
			view.battlefield[i].now.keywords = ["flying"] if i % 2 else []
		var places := TableLayout.new(2, 0).battlefield(view)
		var above: float = places[1].place.origin.y - places[0].place.origin.y
		_check((above > 0.01) == (each == 1), "what flies hovers, unless the cards overlap: %.4f with %d" % [above, each * 2])


## Only so many bursts of sparks fly at once, and each that is over makes room for another one.
func _test_bursts() -> void:
	var effects := Effects.new()
	root.add_child(effects)
	var before := effects.get_child_count()
	for i in Effects.MOST + 3:
		effects.sparks(Vector3.ZERO, Color.WHITE, 4, 0.2)
	_check(effects._bursts == Effects.MOST, "no more than so many at once: %d" % effects._bursts)
	for i in 80:
		if effects._bursts == 0:
			break
		await create_timer(0.05).timeout
	_check(effects._bursts == 0, "bursts come to an end: %d are left" % effects._bursts)
	await process_frame
	_check(effects.get_child_count() == before, "and nothing of them stays: %d" % effects.get_child_count())
	effects.free()


## A card that lies still costs nothing, and everything that moves it wakes it up.
func _test_resting() -> void:
	var card := Card3D.new()
	var other := Card3D.new()
	root.add_child(card)
	root.add_child(other)
	var place := Transform3D(Basis.IDENTITY, Vector3(0.1, Look.TABLE_HEIGHT, 0.1))
	var rests := func() -> bool:
		for i in 400:
			if not card.is_processing():
				return true
			card._process(0.02)
		return false
	card.jump_to(place)
	other.jump_to(place.translated(Vector3(0.05, 0, 0)))
	_check(rests.call(), "a card that lies there rests")
	card.goal = place
	card.raised = 0.0
	_check(not card.is_processing(), "the same place again does not wake it")
	var wakes := {
		"another place": func() -> void: card.goal = place.translated(Vector3(0.2, 0, 0)),
		"the mouse": func() -> void: card.raised = 0.01,
		"a hop": card.bump,
		"a blow": card.strike.bind(Vector3(0, Look.TABLE_HEIGHT, 0), 0.3),
		"a flight that waits": card.fly.bind(0.3),
	}
	for what: String in wakes:
		wakes[what].call()
		_check(card.is_processing(), what + " wakes it")
		var before := card.global_transform
		var moved := false
		for i in 400:
			if card.is_processing():
				card._process(0.02)
				moved = moved or not card.global_transform.is_equal_approx(before)
		_check(not card.is_processing() and (moved or what == "a flight that waits"), "it moves for %s, and rests again" % what)
		_check(card.global_position.is_equal_approx(card.goal.origin + Vector3(0, card.raised, 0)), "it ends at its place after " + what)
	other.set_process(false)
	card._weight = 1.0
	card._thud()
	_check(other.is_processing(), "a heavy card beside it wakes it")
	card.free()
	other.free()
	await process_frame


## Every step of the game writes on all cards, so nothing may be built anew for the same words.
func _test_card_words() -> void:
	var card := Card3D.new()
	root.add_child(card)
	var about := _permanent(1, 0, "creature")
	about.now.merge({"power": 2, "toughness": 3}, true)
	card.write(about, true, "2/3")
	_check(card._badge.text == "2/3" and card._badge.modulate == Color.WHITE and card._badge_plate.visible, "the strength is on the card")
	# Whoever writes again would change this back.
	card._badge.text = "untouched"
	card.write(about.duplicate(true), true, "2/3")
	_check(card._badge.text == "untouched", "the same words are not written twice")
	about.damage = 1
	card.write(about, true, "2/3")
	_check(card._badge.text == "2/" and card._badge_end.text == "2" and card._badge.modulate == Color.WHITE and card._badge_end.modulate == Card3D.TONES[-1], "after damage, what is left is not red")
	# Both parts stand side by side in the middle, and on the same plate as if they were one.
	var wide := func(words: String) -> float: return Card3D.number_font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, card._badge.font_size).x
	var ends: float = card._badge.offset.x + wide.call("2/") / 2
	_check(is_equal_approx(ends, card._badge_end.offset.x - wide.call("2") / 2) and is_equal_approx(card._badge.offset.x - wide.call("2/") / 2, -card._badge_end.offset.x - wide.call("2") / 2), "the two numbers are apart, or lie over each other")
	var shown := func(power: int, toughness: int, damage: int, printed: String) -> Array:
		return Wording.shown_strength(about.merged({"damage": damage, "now": about.now.merged({"power": power, "toughness": toughness}, true)}, true), printed)
	_check(shown.call(2, 3, 0, "2/3") == [["2/3", 0]] and shown.call(4, 5, 0, "2/3") == [["4/5", 1]] and shown.call(1, 2, 0, "2/3") == [["1/2", -1]], "one color is enough if both are more or less")
	_check(shown.call(4, 2, 0, "2/3") == [["4/", 1], ["2", -1]] and shown.call(5, 6, 1, "2/3") == [["5/", 1], ["5", -1]] and shown.call(2, 4, 0, "2/3") == [["2/", 0], ["4", 1]], "each number has the wrong color")
	_check(shown.call(7, 7, 0, "*/*") == [["7/7", 0]] and shown.call(3, 4, 0, "3/1+*") == [["3/4", 0]] and shown.call(1, 1, 0, "") == [["1/1", 0]], "something is compared with a star")
	card.fade(true)
	_check(is_equal_approx(card._badge_end.modulate.a, 0.45), "only one of the numbers gets faint")
	about.damage = 0
	card.write(about, true, "2/3")
	_check(card._badge_end.text == "" and card._badge.offset.x == 0 and is_equal_approx(card._badge.modulate.a, 0.45) and card._notes.text == "" and not card._notes_plate.visible, "what is half there keeps faint words")
	card.write(about, true, "2/3", 0)
	_check(card._badge.text == "" and not card._badge_plate.visible, "nothing is written below the top of a pile")
	card.fade(false)
	card.write(about, true, "2/3")
	for seat in 4:
		for look in 4:
			card.jump_to(Transform3D(Basis(Vector3.UP, seat * PI / 2), Vector3.ZERO))
			Card3D.facing = look * PI / 2
			card.turn_words()
			var right := Vector3.RIGHT.rotated(Vector3.UP, look * PI / 2)
			_check(card._badge.global_basis.x.normalized().is_equal_approx(right), "words are upright for whoever looks from side %d, card of seat %d" % [look, seat])
			var at := card._badge.position
			_check(absf(at.x) < Card3D.WIDTH / 2 and absf(at.z) < Card3D.HEIGHT / 2 and at.x > 0 and at.z > 0, "the strength stays in its corner, seen from side %d" % look)
	Card3D.facing = 0.0
	# From far away they are larger, but stay on the card.
	Card3D.pixels = 1000.0
	Card3D.eye = card.global_position + Vector3(0, 0.5, 0)
	card.turn_words()
	var near := card._badge.global_basis.x.length()
	Card3D.eye = card.global_position + Vector3(0, 2.2, 0)
	card.turn_words()
	_check(card._badge.global_basis.x.length() > near * 1.5, "far strengths are as small as near ones")
	var edge := card._badge.position.abs() + (card._badge.basis.x * (card._badge_plate.mesh as PlaneMesh).size.x / 2).abs() + (card._badge.basis.y * (card._badge_plate.mesh as PlaneMesh).size.y / 2).abs()
	_check(edge.x < Card3D.WIDTH / 2 + 0.004 and edge.z < Card3D.HEIGHT / 2 + 0.004, "a large strength hangs over the card: %s" % edge)
	_check(Card3D.enlarged(1, 0.01) == 1 and Card3D.enlarged(1, 100) == Card3D.MOST, "words grow without an end")
	Card3D.pixels = 0.0
	card.free()


# ---- What is chosen without asking ----

func _game(step: String, active: int, kind: Variant, choices: Array, stack := []) -> TableGame:
	var engine := Still.new()
	engine.state = {
		"type": "update", "seen": 0, "revision": 1, "events": [], "can_take_back": false, "names": ["Ann", "Bo", "Cy"],
		"view": {"turn": 3, "step": step, "active": active, "viewer": 0, "stack": stack, "combat": [], "battlefield": [], "result": null},
		"decision": {"kind": kind, "question": "?", "options": range(choices.size()).map(func(i: int) -> Dictionary: return {"index": i, "text": "", "choice": choices[i]})},
	}
	return TableGame.new(engine, {"seats": [{"name": "Ann"}, {"name": "Bo", "bot": "rules"}, {"name": "Cy", "bot": "rules"}]})


## Pairs, Attractions, stickers, piles, conspiracies and the choice from all names.
func _test_late_rules() -> void:
	var pair := _game("precombat_main", 0, "priority", ["pass"])
	pair.state.view.battlefield = [1, 2, 3, 4].map(func(id: int) -> Dictionary: return _permanent(id, 0, "creature"))
	pair.state.view.battlefield[0].paired_with = 4
	pair.state.view.battlefield[3].paired_with = 1
	_check(Wording.partner(pair, pair.state.view.battlefield[0]) == "Card 4" and Wording.partner(pair, pair.state.view.battlefield[1]) == "", "mixes up pairs")
	_check("Paired with Card 4" in " ".join(Wording.about(pair.state.view.battlefield[0], ["Ann"], 0, [], "Card 4")), "does not say who is paired")
	var places := TableLayout.new(2, 0).battlefield(pair.state.view)
	var apart := func(a: int, b: int) -> float: return places[a].place.origin.distance_to(places[b].place.origin)
	_check(apart.call(1, 4) < apart.call(1, 2) and apart.call(1, 4) < apart.call(4, 3) + 0.01, "a pair does not lie side by side")
	var same := _permanent(5, 0, "creature")
	var paired := _permanent(6, 0, "creature")
	paired.now.name = same.now.name
	_check(TableLayout._alike(same, paired), "two of the same do not share a pile")
	paired.paired_with = 7
	_check(not TableLayout._alike(same, paired), "a paired creature hides in a pile")

	var ride := _permanent(8, 0, "artifact").merged({"lights": [2, 4, 6]})
	_check(Wording.lights(ride) == "2, 4 or 6" and Wording.lights({"lights": [3]}) == "3" and Wording.lights({}) == "", "misreads the lights: " + Wording.lights(ride))
	_check("when the die shows 2, 4 or 6" in " ".join(Wording.about(ride, ["Ann"], 0)), "does not say when an Attraction is visited")

	var word := {"sheet": "Some Sheet", "number": 0, "kind": "name", "cost": 0, "text": "Tiny"}
	var art := {"sheet": "Some Sheet", "number": 2, "kind": "art", "cost": 1, "text": ""}
	var size := {"sheet": "Some Sheet", "number": 7, "kind": "size", "cost": 3, "text": "4/4"}
	_check(Wording.sticker_offer(word) == "The word “Tiny”", "a sticker without a price: " + Wording.sticker_offer(word))
	_check(Wording.sticker_offer(art) == "Picture 3 of Some Sheet (1 ticket)", "a picture: " + Wording.sticker_offer(art))
	_check(Wording.sticker_offer(size) == "4/4 (3 tickets)", "a size: " + Wording.sticker_offer(size))
	_check("4/4" in " ".join(Wording.about(_permanent(1, 0, "creature").merged({"stickers": [size]}), ["Ann"], 0)), "does not say what is stuck on a card")
	var stick := _game("precombat_main", 0, {"choose_sticker": {"source": 1, "object": 1}}, [{"sticker": size}, "done"])
	_check(Wording.button(stick, stick.state.decision.options[0]) == "4/4 (3 tickets)" and Wording.button(stick, stick.state.decision.options[1]) == "No sticker", "wrong buttons for stickers")

	var piles := _game("precombat_main", 0, {"choose_pile": {"source": 1, "piles": [[1, 2, 3], [4]], "then": []}}, [{"word": "first pile"}, {"word": "second pile"}])
	_check(TableGame.piles_of(piles.state.decision) == [[1, 2, 3], [4]] and TableGame.piles_of(pair.state.decision) == [], "does not find the piles")
	_check(Wording.button(piles, piles.state.decision.options[0]) == "First pile (3 cards)" and Wording.button(piles, piles.state.decision.options[1]) == "Second pile (1 card)", "wrong buttons for piles")

	for words: Array in [["Apply Some Card first: If a card would be put into a graveyard from anywhere, exile it instead.", "Some Card: exile it"],
		["Apply Some Card, Old first: If it would die, put it on top instead", "Some Card, Old: put it on top"], ["shuffle it into the library", "shuffle it into the library"]]:
		_check(Wording.instead_of(words[0]) == words[1], "what happens instead: " + Wording.instead_of(words[0]))

	var stuck := {"kind": "name", "text": "Big Old", "sheet": "Some Sheet", "number": 0}
	_check(CardFaces.plain_name("Big Old Test Bear", [stuck]) == "Test Bear", "a word on a card changes its picture")
	_check(CardFaces.plain_name("Fight the Big Old Fight", [stuck]) == CardFaces.plain_name("Fight the _____ Fight", []), "a word on the line of a card changes its picture")
	_check(CardFaces.plain_name("Big Old-o-test", [stuck]) == CardFaces.plain_name("_____-o-test", []), "a word at the start of a line changes the picture")
	_check(CardFaces.plain_name("Big Old Test Bear", []) == "Big Old Test Bear", "takes words off a card that has no stickers")

	piles.state.decision.question = "Which pile do you choose for Some Card: This and That; or nothing?"
	_check(Wording.question(piles) == "Which pile do you choose for Some Card?", "the question repeats the cards: " + Wording.question(piles))

	_check(Wording.roll({"result": 7}) == "rolls 7" and Wording.roll({"result": 5, "visit": true}) == "rolls 5 to visit" and Wording.roll({"result": 0, "planar": true}) == "rolls the planar die", "misreads the dice")
	_check(Wording.flip({"won": true}) == "wins the flip" and Wording.flip({"won": true, "uncalled": true}) == "heads" and Wording.flip({"won": false, "uncalled": true}) == "tails", "misreads a coin")
	var dice := _game("precombat_main", 0, {"change_roll": {"source": 1, "player": 0, "rolls": [3, 5]}}, [{"roll": {"die": 3, "to": "again"}}, {"roll": {"die": 5, "to": {"number": 6}}}, "done"])
	dice.state.decision.options[0].text = "roll the 3 again"
	_check(Wording.button(dice, dice.state.decision.options[0]) == "Roll the 3 again" and Wording.button(dice, dice.state.decision.options[2]) == "Leave the dice", "wrong buttons for changing a roll")

	var plot := _game("untap", 0, "conspiracy", [{"object": 4}, "done"])
	plot.state.view.players = [{"command": []}, {"command": []}, {"command": []}]
	_check(Wording.button(plot, plot.state.decision.options[1]) == "No conspiracy" and Wording.gives_up(plot, plot.state.decision.options[1]), "no conspiracy would be the main button")

	var names := ["Fire", "Fire Elemental", "Bonfire", "Campfire Tale", "Ice"].map(func(t: String) -> Dictionary: return {"text": t})
	var found := func(words: String) -> Array: return Hud.matching(names, words).map(func(o: Dictionary) -> String: return o.text)
	_check(found.call(" fire ") == ["Fire", "Fire Elemental", "Bonfire", "Campfire Tale"], "the search has a strange order: %s" % [found.call("fire")])
	_check(found.call("").size() == 5 and found.call("water") == [], "the search finds too much or too little")

	var hud: Hud = load("res://view/hud.tscn").instantiate()
	hud.faces = CardFaces.new()
	root.add_child(hud)
	await process_frame
	var many := _game("precombat_main", 0, {"choose": {"source": 1, "topic": "card_name"}}, range(3000).map(func(i: int) -> Dictionary: return {"word": "Name %d" % i}))
	for o: Dictionary in many.state.decision.options:
		o.text = "Name %d" % o.index
	hud.open_menu(many, many.state.decision.options)
	await process_frame
	var search: LineEdit = hud._menu.find_children("*", "LineEdit", true, false)[0]
	_check(hud._menu.find_children("*", "Button", true, false).size() <= Hud.LISTED + 1, "thousands of names are all buttons at once")
	var picked := []
	hud.chosen.connect(func(o: Dictionary) -> void: picked.append(o.index))
	search.text_submitted.emit("name 2999")
	_check(picked == [2999], "Enter does not take the only name that fits: %s" % [picked])
	search.text_submitted.emit("name 29")
	_check(picked == [2999, 29], "Enter does not take the name that was typed: %s" % [picked])
	search.text_submitted.emit("name")
	_check(picked.size() == 2, "Enter takes any name")
	many.state.view.merge({"players": range(3).map(func(_i: int) -> Dictionary: return {"lost": false}), "waiting_for": 0})
	many.state.decision.player = 0
	hud._show_question(many, [], {})
	_check(hud._menu != null, "the list closes although its question is still there")
	many.state.revision += 1
	hud._show_question(many, [], {})
	_check(hud._menu == null, "the list of an old question stays open")
	picked.clear()
	hud.show_piles("Which pile?", [[null, null], []], piles.state.decision.options)
	await process_frame
	var here: Array = hud._tray.usable_cards()
	_check(here.size() == 2, "not every card of the piles can be clicked: %d" % here.size())
	here[1].pressed.emit()
	_check(picked == [0], "a click on a hidden card does not choose its pile: %s" % [picked])
	hud.queue_free()
	await process_frame


func _taken(game: TableGame) -> String:
	var option: Variant = game.auto_choice()
	return TableGame.choice_of(option) if option != null else "ask"


## Several triggers go on the stack by themselves, and the same ability need not ask twice.
func _test_triggers() -> void:
	var order := func() -> TableGame: return _game("upkeep", 0, "order_triggers", [{"trigger": {"source": 5, "index": 0}}, {"trigger": {"source": 6, "index": 1}}])
	var both: TableGame = order.call()
	_check(both.auto_choice() == both.state.decision.options[1], "what triggered first has to be on top of the stack")
	both.settings.order_triggers = false
	_check(_taken(both) == "ask", "does not ask for the order of triggers, although the player wants that")
	both = order.call()
	both.full_control = true
	_check(_taken(both) == "ask", "does not ask for the order of triggers with full control")
	both = order.call()
	both.state.decision.acts_for = 1
	_check(_taken(both) == "ask", "orders the triggers of somebody else for whom we decide")

	var gain := [{"gain_life": {"amount": 1, "who": "you"}}]
	var asks := func(source: int, effects: Array, triggered := true) -> TableGame:
		var game := _game("precombat_main", 0, {"may": {"source": source, "effects": effects, "triggered": triggered}}, ["yes", "no"])
		game.state.decision.question = "Use the effect of Healer?"
		return game
	var item := func(id: int, source: int, effects: Array, targets := []) -> Dictionary:
		return {"id": id, "source": source, "kind": "triggered", "controller": 1, "name": "Healer", "own_text": "Gain 1 life.", "text": "Flying. Gain 1 life.", "targets": targets, "parts": [{"effects": effects}]}
	var one: TableGame = asks.call(5, gain)
	_check(_taken(one) == "ask" and one.asks_again().ways == ["yes", "no"], "the first time it asks, and offers to remember the answer")
	_check(asks.call(5, gain, false).asks_again().is_empty(), "what is not triggered does not come again and again")
	one.answers.follow([item.call(20, 5, gain)], [])
	_check(one.asks_again().text == "Gain 1 life." and Wording.question(one) == "Use the effect of Healer?\nGain 1 life.", "does not say what the ability does: " + Wording.question(one))
	one.state.decision.question = "Healer: gain 1 life?"
	_check(Wording.question(one) == "Healer: gain 1 life?", "says twice what the ability does: " + Wording.question(one))
	var key: String = one.asks_again().key
	one.state.decision.question = "Healer: gain 1 life for Goblin?"
	_check(one.asks_again().key == key, "asks again because the words are about another card")
	one.state.decision.question = "Use the effect of Healer?"
	for answer: String in ["yes", "no"]:
		one.answers.give(one.asks_again(), answer)
		_check(_taken(one) == answer, "does not remember the answer %s" % answer)
		for other: Array in [[asks.call(9, gain), answer, "another copy of the card"], [asks.call(5, [{"draw": {}}]), "ask", "another ability of it"]]:
			other[0].answers = one.answers
			_check(_taken(other[0]) == other[1], "%s is mixed up" % other[2])
	one.full_control = true
	_check(_taken(one) == "ask", "full control asks nothing about an ability with an answer")
	one.full_control = false
	one.state.decision.acts_for = 1
	_check(_taken(one) == "ask", "answers for somebody else as for oneself")
	one.state.decision.erase("acts_for")
	one.answers.give(one.asks_again(), "")
	_check(_taken(one) == "ask" and one.answers.all.is_empty(), "the answer cannot be taken back")

	var theirs := func(id: int, targets := []) -> TableGame: return _game("precombat_main", 1, "priority", ["pass", {"cast": 5}], [item.call(id, 7, gain, targets)])
	var first: TableGame = theirs.call(30)
	_check(first.asks_again().is_empty(), "offers to let a trigger pass that came only once")
	first.answers.follow([], [item.call(31, 7, gain)])
	_check(first.asks_again().ways == ["pass"], "does not offer it for one that came back")
	first.answers.give(first.asks_again(), "pass")
	_check(_taken(first) == "pass", "asks again about a trigger that may always pass")
	first._tapped = true
	first.state.view.players = [{"id": 0, "mana_leaves": [0, 0, 0, 0, 1, 0]}]
	_check(_taken(first) == "ask", "whoever tapped something for mana wants to answer")
	var aimed: TableGame = theirs.call(32, [{"player": 0}])
	aimed.answers = first.answers
	_check(_taken(aimed) == "ask" and aimed.asks_again().is_empty(), "a trigger with a target can do something else every time")
	var spell := _game("precombat_main", 1, "priority", ["pass", {"cast": 5}], [item.call(33, 7, gain), {"id": 34, "kind": "spell", "controller": 1, "name": "Shock", "targets": [], "parts": []}])
	spell.answers = first.answers
	_check(_taken(spell) == "ask", "a spell above it passes as well")

	# Many copies of one trigger resolve after one click.
	var on := func(stack: Array, kind := "priority") -> TableGame: return _game("precombat_main", 1, kind, ["pass", {"cast": 5}] if kind == "priority" else ["yes", "no"], stack)
	var shock := {"id": 50, "kind": "spell", "controller": 1, "name": "Shock", "targets": [], "parts": []}
	var copies: Array = [41, 42, 43].map(func(id: int) -> Dictionary: return item.call(id, id, gain))
	var mine: Dictionary = item.call(44, 7, gain)
	mine.controller = 0
	for case: Array in [[copies, 3], [[shock] + copies, 3], [copies.slice(0, 1), 0], [copies + [shock], 0], [copies + [item.call(45, 7, [{"draw": {}}])], 0], [[mine] + copies, 3], [copies + [mine], 0], [[], 0]]:
		_check(on.call(case[0]).in_a_row().size() == case[1], "%d copies in a row, and not %d" % [case[1], on.call(case[0]).in_a_row().size()])
	var many: TableGame = on.call(copies)
	many.letting_go = [41, 42, 43]
	many.full_control = true
	_check(_taken(many) == "pass" and many._pace() < many.settings.delay, "the next copy waits for an answer")
	for case: Array in [[copies.slice(0, 2), "pass", "what is left"], [copies.slice(0, 2) + [item.call(46, 7, [{"draw": {}}])], "pass", "a trigger that came of it"],
			[copies.slice(0, 2) + [shock], "ask", "a spell above them"], [copies.slice(0, 2) + [item.call(47, 7, gain, [{"player": 0}])], "ask", "a trigger with a target above them"],
			[[shock], "ask", "what lies below them"], [[], "ask", "an empty stack"]]:
		var now: TableGame = on.call(case[0])
		now.letting_go = [41, 42, 43]
		_check(_taken(now) == case[1] and now.letting_go.is_empty() == (case[1] == "ask"), "%s: %s" % [case[2], _taken(now)])
	var wonders: TableGame = on.call(copies, "may")
	wonders.letting_go = [41, 42, 43]
	_check(_taken(wonders) == "ask" and wonders.letting_go, "a question on the way is answered by itself, or ends it")


## A game in which we have the turn of Bo.
func _test_acting_for() -> void:
	var acting := func(step: String, kind: Variant, choices: Array, stack := []) -> TableGame:
		var game := _game(step, 1, kind, choices, stack)
		game.state.decision.acts_for = 1
		return game
	var turn: TableGame = acting.call("precombat_main", "priority", ["pass", {"cast": 5}])
	_check(turn.whose() == 1 and _game("precombat_main", 1, "priority", ["pass"]).whose() == 0, "does not know whose decision it is")
	_check(Wording.question(turn).begins_with("You decide for Bo. ") and "Your" not in Wording.question(turn), "does not say for whom we decide: " + Wording.question(turn))
	_check(Wording.button(turn, turn.state.decision.options[0]) == "Go to combat", "the button ends the wrong turn")
	var rare: TableGame = acting.call("precombat_main", {"save_it": {"object": 3}}, ["done"])
	rare.state.decision.question = "For Player 2: What happens?"
	_check(Wording.question(rare) == "You decide for Bo. What happens?", "names somebody twice: " + Wording.question(rare))
	var fight: TableGame = acting.call("declare_attackers", "declare_attackers", ["done"])
	fight.state.view.battlefield = [_permanent(1, 1, "creature")]
	fight.state.view.combat = [{"attacker": 1, "defender": {"player": 0}, "blockers": [], "blocked": false}]
	_check(Wording.button(fight, fight.state.decision.options[0]) == "Attack with 1" and not Wording.gives_up(fight, fight.state.decision.options[0]), "does not count their attackers")
	var view := {"viewer": 0, "players": [{"id": 0}, {"id": 1, "controlled_by": 0}, {"id": 2, "controlled_by": 1}],
		"looking_at": [{"id": 4, "zone": "hand", "owner": 1}, {"id": 5, "zone": "library", "owner": 1}, {"id": 6, "zone": "hand", "owner": 2}]}
	var hands: Array = range(3).map(func(seat: int) -> Array: return TableGame.hand_of(view, seat).map(func(c: Dictionary) -> int: return c.id))
	_check(hands == [[], [4], []], "opens the wrong hands: %s" % [hands])
	turn.state.view.players = view.players
	var said: Array = range(3).map(func(seat: int) -> String: return Wording.new_turn(turn, seat))
	turn.state.view.players = [{"controlled_by": 2}]
	_check(said + [Wording.new_turn(turn, 0)] == ["Your turn", "You play Bo's turn", "", "Cy plays your turn"], "says the wrong thing about a new turn: %s" % [said])


## What becomes of spells that answer each other.
func _test_stack() -> void:
	# A spell on the stack that counters another one, or does something else.
	var spell := func(id: int, at := -1, effect: Variant = {"counter": {"target": 0}}, text := "") -> Dictionary:
		var aims := [{"object": at}] if at >= 0 else []
		return {"id": id, "name": "Spell %d" % id, "controller": id % 2, "text": text, "targets": aims, "parts": [{"effects": [effect], "targets": [aims]}]}
	var draw := {"draw": 1}
	var fates := func(stack: Array, battlefield := []) -> Array:
		var fate := Forecast.of({"stack": stack, "battlefield": battlefield})
		return stack.map(func(i: Dictionary) -> int: return fate[i.id])
	const YES := Forecast.RESOLVES
	const NO := Forecast.COUNTERED
	const GONE := Forecast.NO_TARGET
	const OPEN := Forecast.OPEN
	_check(fates.call([]) == [] and fates.call([spell.call(1, -1, draw)]) == [YES], "a lonely spell resolves")
	_check(fates.call([spell.call(1, -1, draw), spell.call(2, 1)]) == [NO, YES], "a counterspell counters")
	_check(fates.call([spell.call(1, -1, draw), spell.call(2, 1), spell.call(3, 2)]) == [YES, NO, YES], "one that is countered does not")
	_check(fates.call([spell.call(1, -1, draw), spell.call(2, 1), spell.call(3, 1)]) == [NO, GONE, YES], "the second one against the same spell has no target")
	_check(fates.call([spell.call(1, -1, draw), spell.call(2, 1), spell.call(3, 2), spell.call(4, 3), spell.call(5, 1)]) == [NO, GONE, NO, YES, YES], "a long chain")
	_check(fates.call([spell.call(1, -1, draw), spell.call(2, 1, {"counter_unless_pays": {"what": {"target": 0}, "cost": "{3}"}})]) == [OPEN, YES], "who can pay is not foretold")
	_check(fates.call([spell.call(1, -1, draw, "This spell can't be countered."), spell.call(2, 1)]) == [OPEN, YES], "nor what cannot be countered")
	_check(fates.call([spell.call(1, -1, draw), spell.call(2, 1)], [{"id": 9, "text": "Green spells can't be countered."}]) == [OPEN, YES], "also because of a permanent")
	_check(fates.call([spell.call(1, -1, draw), spell.call(2, 1, {"if": {"then": [{"counter": {"target": 0}}]}}), spell.call(3, 1)]) == [NO, GONE, YES], "what is countered for sure is not open")
	_check(fates.call([spell.call(1, -1, draw), spell.call(2, 1), spell.call(3, 2, {"if": {}})]) == [OPEN, OPEN, YES], "what hangs on something open is open as well")
	_check(not Forecast.matters({"stack": [spell.call(1, -1, draw), spell.call(2, -1, draw)], "battlefield": []}), "that everything resolves goes without saying")
	_check(fates.call([spell.call(1, 7, draw)]) == [GONE] and fates.call([spell.call(1, 7, draw)], [{"id": 7}]) == [YES], "a target that left the table")

	var game := _game("upkeep", 0, "priority", ["pass", {"cast": 5}], [spell.call(2, -1, draw), spell.call(1, 2)])
	_check(Wording.question(game) == "Bo is using Spell 1. If nobody answers, your Spell 2 is countered. Respond?", "the question says what will happen: " + Wording.question(game))

	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 42
	camera.look_at_from_position(Vector3(0, 2.4, 2), Vector3(0, Look.TABLE_HEIGHT, 0))
	for which: Array in [[2, false], [3, false], [4, false], [5, false], [6, false], [2, true], [4, true], [6, true]]:
		for count: int in [1, 2, 5, 8, 14]:
			var players: int = which[0]
			var layout := TableLayout.new(players, 0)
			layout.in_fight = which[1]
			var at: Array = range(count).map(func(i: int) -> Vector3: return camera.global_transform.affine_inverse() * layout.stack(camera, i, count).origin)
			var half := layout.stack(camera, 0, count).basis.x.length() * Card3D.WIDTH / 2
			var high: float = 2 * tan(deg_to_rad(camera.fov) / 2) * -at[0].z
			_check(absf(half * 2.8 / high - layout.stack_high) < 0.02, "a card on the stack is as high as it should be, %d of %d players" % [count, players])
			_check((at[-1].x - at[0].x + 2 * half) / high < TableLayout.STACK_WIDE[1] + 0.03, "the stack is too wide, %d of %d players" % [count, players])
			for i in count - 1:
				_check(at[i + 1].x > at[i].x and at[i + 1].z > at[i].z, "what comes later is further right and in front")
	camera.free()
	_check([1, 2, 3, 4, 11, 12, 13, 21, 22].map(StackTag.ordinal) == ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st", "22nd"], "numbers in words")
	var tag := StackTag.new()
	for seen: float in [1.0, 0.55, 0.3]:
		tag.write(7, "A player with a long name", Color.WHITE, Forecast.COUNTERED, seen, false)
		var strip := Card3D.WIDTH * seen
		for one: Label3D in [tag._order, tag._who, tag._fate]:
			var wide := StackTag.width(one.text) * one.pixel_size / StackTag.POINT
			_check(wide <= strip - 0.004 + 0.00001 and (seen == 1.0 or one == tag._order or wide <= strip * (1 - StackTag.FREE) + 0.00001), "the words under a card on the stack reach the next ones: %s of %s, %s" % [wide, strip, one.text])
		_check(is_equal_approx(tag._order.pixel_size, StackTag.POINT) or seen < 1.0, "a short number is made small without need")
		_check(tag._order.pixel_size > tag._who.pixel_size, "the number is no larger than the name")
		_check(tag._plate.mesh.size.x < strip, "the plate behind the name reaches the next one")
	tag.free()


## Cards for the journal, by the numbers 0 to 3.
class Names extends RefCounted:
	func card_names() -> PackedStringArray:
		return ["Forest", "Bear", "Zap", "Elf [Old]"]
	func card(name: String) -> Dictionary:
		return {"name": name, "types": ["land" if name == "Forest" else "creature"]}


## What the engine tells in many small steps is a line that one can read, with its time.
func _test_journal() -> void:
	var view := {"players": [{"id": 0, "life": 17}, {"id": 1, "life": 20}], "battlefield": [], "hand": [{"id": 50, "card": 2, "owner": 0, "now": {"name": "Zap"}}]}
	var event := func(type: String, about := {}, text: Variant = null) -> Dictionary: return {"text": text, "event": about.merged({"type": type})}
	var moved := func(card: Variant, old: Variant, new: Variant, from: String, to: String, owner := 0) -> Dictionary: return event.call("moved", {"card": card, "old": old, "new": new, "from": from, "to": to, "owner": owner})
	var tap := func(id: int, seat := 0) -> Array: return [event.call("tapped", {"object": id}), event.call("mana_added", {"source": id, "player": seat, "mana": [0, 0, 0, 0, 1, 0]})]
	var now := [1000]
	var told := func(batches: Array, old_times: Variant = null) -> Journal:
		var out := Journal.new(Names.new(), old_times)
		out.clock = func() -> float: return now[0]
		var count := 0
		for batch: Array in batches:
			out.read(batch, count, view, func(_e: Dictionary) -> int: return 2)
			count += batch.size()
			now[0] += 5
		return out
	var texts := func(batch: Array) -> Array: return told.call([batch]).lines.map(func(l: Dictionary) -> String: return l.text)

	var lands := [moved.call(0, 1, 11, "hand", "battlefield"), event.call("land_played", {"player": 0, "land": 11, "from": "hand"}), moved.call(0, 2, 12, "hand", "battlefield")]
	_check(texts.call(lands) == ["Player 1 plays Forest", "Player 1's Forest enters the battlefield from the hand"] or texts.call(lands) == ["Player 1 plays Forest", "Player 1's Forest enters the battlefield"], "a land is played or put there: %s" % [texts.call(lands)])
	var bear: Array = [moved.call(1, 3, 13, "hand", "stack")] + tap.call(11) + tap.call(12) + [event.call("player_did", {"player": 0, "word": "expends 2"}),
		event.call("spell_cast", {"player": 0, "spell": 13, "card": 1, "targets": []}, "Player 1 casts Bear"), event.call("resolved", {"item": 13}), moved.call(1, 13, 14, "stack", "battlefield")]
	_check(texts.call(lands + bear).slice(2) == ["Player 1 taps 2 Forest for 2{G}", "Player 1 casts Bear", "Player 1's Bear enters the battlefield"], "a spell with its mana: %s" % [texts.call(lands + bear)])
	var zap := [moved.call(2, null, 15, "graveyard", "stack", 1), event.call("spell_cast", {"player": 1, "spell": 15, "card": 2, "targets": [{"object": 14}]}), event.call("resolved", {"item": 15}),
		event.call("damage", {"source": 15, "to": {"object": 14}, "amount": 3, "combat": false}), moved.call(2, 15, 16, "stack", "graveyard", 1),
		event.call("destroyed", {"object": 14}), moved.call(1, 14, 17, "battlefield", "graveyard")]
	_check(texts.call(lands + bear + zap).slice(5) == ["Player 2 casts Zap from the graveyard targeting Player 1's Bear", "Player 2's Zap resolves", "Player 2's Zap deals 3 damage to Player 1's Bear", "Player 1's Bear is destroyed"], "what dies is told once: %s" % [texts.call(lands + bear + zap)])
	# Somebody else's creature, which changes sides later. It is the same, read bit by bit or again in one go.
	var stolen := [[moved.call(1, 60, 61, "graveyard", "battlefield"), event.call("tapped", {"object": 61})], [event.call("untapped", {"object": 61})],
		[event.call("control_changed", {"object": 61, "from": 1, "to": 0}), event.call("tapped", {"object": 61})], [event.call("untapped", {"object": 61}), event.call("control_changed", {"object": 61, "from": 0, "to": 1}), event.call("tapped", {"object": 61})]]
	var bits := Journal.new(Names.new())
	var at := 0
	for i in stolen.size():
		bits.read(stolen[i], at, view.merged({"battlefield": [{"id": 61, "card": 1, "owner": 0, "now": {"name": "Bear", "controller": [1, 1, 0, 1][i]}}]}, true), func(_e: Dictionary) -> int: return 2)
		at += stolen[i].size()
	var sides: Array = bits.lines.map(func(l: Dictionary) -> String: return l.text)
	_check(sides.filter(func(t: String) -> bool: return "taps Bear" in t) == ["Player 2 taps Bear", "Player 2 untaps Bear", "Player 1 taps Bear", "Player 1 untaps Bear", "Player 2 taps Bear"], "who taps a stolen creature: %s" % [sides])
	# Later it is gone, and only what was kept tells who had it first.
	var reread := Journal.new(Names.new(), bits.times.duplicate(true), bits.seen.duplicate(true))
	reread.read(stolen[0] + stolen[1] + stolen[2] + stolen[3], 0, view, func(_e: Dictionary) -> int: return 2)
	_check(reread.lines.slice(0, sides.size()).map(func(l: Dictionary) -> String: return l.text) == sides, "read again, it says something else: %s" % [reread.lines.map(func(l: Dictionary) -> String: return l.text)])
	var draws := [moved.call(null, null, 50, "library", "hand"), event.call("drew", {"player": 0, "card": 50}), moved.call(null, 9, 51, "library", "hand"), event.call("drew", {"player": 0, "card": 51}),
		moved.call(null, null, null, "library", "hand", 1), event.call("drew", {"player": 1, "card": null}), moved.call(null, null, null, "library", "hand", 1), event.call("drew", {"player": 1, "card": null}), moved.call(null, null, null, "library", "hand", 1)]
	_check(texts.call(draws) == ["Player 1 draws Zap and a card", "Player 2 draws 2 cards", "Player 2 puts a card from the library into the hand"], "only own cards have names: %s" % [texts.call(draws)])
	var fight := [event.call("attackers_declared", {"player": 0, "attackers": [14, 11]}), event.call("attacked", {"attacker": 14, "defender": {"player": 1}}), event.call("attacked", {"attacker": 11, "defender": {"player": 1}}),
		event.call("not_blocked", {"attacker": 14, "defender": {"player": 1}}), event.call("not_blocked", {"attacker": 11, "defender": {"player": 1}}), event.call("life_lost", {"player": 1, "amount": 2}), event.call("life_gained", {"player": 0, "amount": 1}), event.call("life_lost", {"player": 0, "amount": 4})]
	_check(texts.call(lands + bear + fight).slice(5) == ["Player 1 attacks Player 2 with Bear and Forest", "Player 1's Bear and Forest are not blocked", "Player 2 loses 2 life: 22 → 20", "Player 1 gains 1 life: 20 → 21", "Player 1 loses 4 life: 21 → 17"], "a fight and what it cost: %s" % [texts.call(lands + bear + fight)])
	_check(texts.call([event.call("counters_added", {"object": 99, "kind": "oil", "count": 1, "by": 0}), event.call("untapped", {"object": 99})]) == ["An oil counter is put on a card", "A card untaps"], "what nobody knows: %s" % [texts.call([event.call("counters_added", {"object": 99, "kind": "oil", "count": 1, "by": 0}), event.call("untapped", {"object": 99})])])

	# In a game within the game, everybody has another life total.
	var inner: Array = [event.call("life_lost", {"player": 0, "amount": 1}), event.call("subgame_began", {}, "A game within the game begins"), event.call("life_lost", {"player": 0, "amount": 2})]
	var story := ["Player 2 loses 2 life: 22 → 20", "Player 1 loses 1 life: 17 → 16", "A game within the game begins", "Player 1 loses 2 life", "Player 1 loses 3 life: 20 → 17"]
	var inside: Array = told.call([[event.call("life_lost", {"player": 1, "amount": 2})], inner, [event.call("life_lost", {"player": 0, "amount": 3})]]).lines.map(func(l: Dictionary) -> String: return l.text)
	_check(inside == story, "the life in a game within the game: %s" % [inside])

	# Time, and a game that goes on from the disk.
	now[0] = 1000
	var batches := [lands, bear, [event.call("step_began", {"step": "combat_damage"})] + fight]
	var played: Journal = told.call(batches)
	_check(played.times == [[3, 1000], [12, 1005], [21, 1010]], "when things happened: %s" % [played.times])
	_check(played.lines[0].at == 1000 and played.lines[3].at == 1005 and played.lines[-1].at == 1010 and played.lines[-1].step == "combat_damage", "every line has its time and step")
	now[0] = 9000
	var again: Journal = told.call([lands + bear + [event.call("step_began", {"step": "combat_damage"})] + fight, [event.call("shuffled", {"player": 0})]], played.times.duplicate(true))
	var same := range(played.lines.size()).all(func(i: int) -> bool: return again.lines[i].at == played.lines[i].at and again.lines[i].text == played.lines[i].text)
	_check(same and again.lines.size() == played.lines.size() + 2 and again.lines[-2].at == 9000 and again.lines[-1].at == 9005, "a saved game remembers when it was")
	_check(again.times[-1] == [22, 9005], "and goes on from there: %s" % [again.times])
	var old: Journal = told.call([lands, bear], [])
	_check(old.lines[0].at == 0 and Journal.time_of(0) == "--:--:--" and old.lines[-1].at > 9000 and old.times[0] == [3, 0], "an older one does not know")
	_check(Journal.time_of(1798765058).length() == 8 and " 20" in Journal.day_of(1798765058), "time in words")

	# What came bit by bit within a second has the same lines when all of it is read at once.
	var quick := Journal.new(Names.new())
	# A new second may begin while it reads.
	var ticks := [1000.0]
	quick.clock = func() -> float:
		ticks[0] += 0.4
		return ticks[0]
	var parts: Array = [lands + [moved.call(1, 3, 13, "hand", "stack")], tap.call(11), tap.call(12), [event.call("resolved", {"item": 13})], [moved.call(1, 13, 14, "stack", "battlefield")], [event.call("land_played", {"player": 0, "land": 12, "from": "hand"})], [moved.call(0, 2, 12, "hand", "battlefield")],
		[moved.call(1, 18, 19, "hand", "stack"), event.call("spell_cast", {"player": 0, "spell": 19, "card": 1, "targets": []})], [event.call("resolved", {"item": 19}), moved.call(1, 19, 20, "stack", "battlefield")],
		[moved.call(1, 20, 21, "battlefield", "hand")], [event.call("discarded", {"player": 0, "card": 21}), moved.call(1, 21, 22, "hand", "graveyard")]]
	var so_far := 0
	for part: Array in parts:
		quick.read(part, so_far, view, func(_e: Dictionary) -> int: return 2)
		so_far += part.size()
	var at_once := Journal.new(Names.new(), quick.times.duplicate(true), quick.seen.duplicate(true))
	at_once.read(parts.reduce(func(all: Array, part: Array) -> Array: return all + part, []), 0, view, func(_e: Dictionary) -> int: return 2)
	var words_of := func(of: Journal) -> Array: return of.lines.slice(0, quick.lines.size()).map(func(l: Dictionary) -> String: return l.text)
	_check("Player 1's Bear enters the battlefield" in words_of.call(quick).slice(-3) and "Player 1's Bear goes to the hand" in words_of.call(quick), "a spell that becomes a creature is told once: %s" % [words_of.call(quick)])
	_check(words_of.call(quick) == words_of.call(at_once) and quick.times.size() == parts.size(), "read again at once: %s and %s" % [words_of.call(quick), words_of.call(at_once)])

	# A hand that went back into the library: no event names its cards, so a saved game keeps what was seen.
	var opening := [moved.call(null, null, 50, "library", "hand"), event.call("drew", {"player": 0, "card": 50}), moved.call(null, 50, 60, "hand", "library"), moved.call(null, null, 61, "library", "hand"), event.call("drew", {"player": 0, "card": 61})]
	var turn := func(_e: Dictionary) -> int: return 1
	var live := Journal.new(Names.new())
	live.read(opening.slice(0, 2), 0, view, turn)
	var later := view.merged({"hand": [{"id": 61, "card": 0, "owner": 0, "now": {"name": "Forest"}}]}, true)
	live.read(opening.slice(2), 2, later, turn)
	var first := ["Player 1 draws Zap", "Player 1 puts a card from the hand into the library", "Player 1 draws Forest"]
	_check(live.lines.map(func(l: Dictionary) -> String: return l.text) == first, "a hand that is sent back: %s" % [live.lines.map(func(l: Dictionary) -> String: return l.text)])
	_check(live.seen == {50: ["Zap", 2, 0], 61: ["Forest", 0, 0]}, "what the journal only saw: %s" % [live.seen])
	for kept: Variant in [live.seen, null]:
		var opened := Journal.new(Names.new(), live.times.duplicate(true), kept)
		opened.read(opening, 0, later, turn)
		var goes: Array = opened.lines.map(func(l: Dictionary) -> String: return l.text).slice(0, 3)
		_check(goes == (first if kept else ["Player 1 draws a card"] + first.slice(1)), "a saved game names what was seen before: %s" % [goes])
		_check(kept == null or opened.lines[0].cards == {"Zap": 2}, "and knows which card it was: %s" % [opened.lines[0].cards])
	for nonsense: Variant in [3, [], {"a": ["Zap", 2, 0]}, {50: "Zap"}, {50: ["Zap", 2]}, {50: [2, "Zap", 0]}, {50: ["Zap", 2.5, 0]}]:
		_check(Journal.new(Names.new(), [], nonsense).seen.is_empty(), "takes this for cards that were seen: %s" % [nonsense])

	# The page.
	var game := _game("upkeep", 0, "priority", ["pass"])
	game.journal = played
	game.state.names = ["Ann [x]", "Bo"]
	played.read([event.call("token_created", {"token": 70, "card": 3, "controller": 1})], 21, view, func(_e: Dictionary) -> int: return 2)
	var page: JournalPage = load("res://view/journal_page.tscn").instantiate()
	root.add_child(page)
	var tints: Array[Color] = [Color.RED, Color.BLUE]
	page.open(game, null, tints)
	var text := func() -> String: return (page.get_node("%Text") as RichTextLabel).get_parsed_text()
	_check("Ann [x] plays Forest" in text.call() and "Bo creates a token: Elf [Old]" in text.call() and "Damage" in text.call() and not "Player" in text.call(), "the page shows the journal: " + text.call())
	(page.get_node("%Search") as LineEdit).text = "LOSES"
	page.read_again()
	_check("22 → 20" in text.call() and not "plays" in text.call(), "the search finds lines")
	(page.get_node("%Search") as LineEdit).text = ""
	(page.get_node("%Kinds").get_child(2) as CheckBox).button_pressed = false
	_check(not "loses" in text.call() and "plays" in text.call(), "a kind can be left out")
	(page.get_node("%Players").get_child(0) as CheckBox).button_pressed = false
	_check(not "plays" in text.call() and "Ann [x] attacks Bo" in text.call() and "creates" in text.call(), "a player can be left out")
	(page.get_node("%Players").get_child(0) as CheckBox).button_pressed = true
	(page.get_node("%Kinds").get_child(2) as CheckBox).button_pressed = true
	var before: String = text.call()
	played.read([event.call("shuffled", {"player": 1})], 22, view, func(_e: Dictionary) -> int: return 2)
	page.follow()
	_check(text.call().begins_with(before.strip_edges(false)) and "Bo shuffles" in text.call(), "the page goes on")
	var wide := (page.get_node("%Text") as RichTextLabel).size.x
	(page.get_node("%Text") as RichTextLabel).size.x = JournalPage.WORDS_AT + 220
	_check(page._broken("one two three four five six seven eight nine ten eleven twelve", {}).count("\n\t\t") in [1, 2, 3], "a long line goes on below its words")
	_check(page._broken("a b", {"a": "a name that is long enough to fill all of a line alone"}) == "a\n\t\tb", "and knows how long names are")
	(page.get_node("%Text") as RichTextLabel).size.x = wide
	JournalPage.folder = "user://test-journals"
	page.save()
	var files := DirAccess.get_files_at(JournalPage.folder)
	_check(files.size() == 1 and "Ann [x] taps 2 Forest for 2{G}" in FileAccess.get_file_as_string(JournalPage.folder.path_join(files[0])), "the text file")
	for file in files:
		DirAccess.remove_absolute(JournalPage.folder.path_join(file))
	DirAccess.remove_absolute(JournalPage.folder)
	page.free()


## What the words on cards mean.
func _test_keywords() -> void:
	var card := _permanent(1, 0, "creature")
	card.now.keywords = ["flying", {"ward": [{"mana": "{2}"}]}, "no_such_word"]
	card.text = "Flying, ward {2}\nWhen it comes, scry 2. It fights target creature. Create a Food token. Flashback is no flash-light."
	var words := Keywords.of(card).map(func(one: Array) -> String: return one[0])
	_check(words == ["Flying", "Ward", "Scry", "Fights"], "explains other words: %s" % [words])
	card.now.keywords = []
	card.text = "Its flight is over, and its enemies retreat-haste. Reach!"
	_check(Keywords.of(card).map(func(one: Array) -> String: return one[0]) == ["Reach"], "takes a part of a word for a word: %s" % [Keywords.of(card)])
	var engine: RefCounted = ClassDB.instantiate("RulesEngine")
	Keywords.learn(engine)
	card.now.keywords = ["exalted"]
	_check(Keywords.of(card)[0][0] == "Exalted" and "attacks alone" in Keywords.of(card)[0][1], "the engine explains its own words: %s" % [Keywords.of(card)])
	engine.use_real_cards()
	var book := CardBook.new(engine)
	var angel := CardBook.as_card(book.definition(book.find("Serra Angel")), 1)
	_check(Keywords.of(angel).map(func(one: Array) -> String: return one[0]) == ["Flying", "Vigilance"], "a card that is not in play: %s" % [Keywords.of(angel)])
	for list: Dictionary in [Keywords.ABILITIES, Keywords.ACTIONS, Keywords.THINGS, Keywords._more]:
		for name: String in list:
			_check(list[name].length() > 12 and list[name].length() < 420, "%s is not explained, or too long: %s" % [name, list[name]])


## What a card has now beyond what is printed on it is written on it.
func _test_gained() -> void:
	var engine: RefCounted = ClassDB.instantiate("RulesEngine")
	engine.use_real_cards()
	var book := CardBook.new(engine)
	var now := func(name: String, change := {}) -> Array:
		var number := book.find(name)
		var card := CardBook.as_card(book.definition(number), number).duplicate(true)
		card.now.merge(change, true)
		return [card, book.definition(number)]
	var words := func(name: String, change := {}) -> Array: return Array(Gained.words.callv(now.call(name, change)))
	# It gets this until the turn ends, and its text has the same word all the time.
	_check(words.call("Adanto Vanguard") == [], "gained nothing yet: %s" % [words.call("Adanto Vanguard")])
	_check(words.call("Adanto Vanguard", {"keywords": ["indestructible"]}) == ["Indestructible"], "an ability that it has for a while")
	_check(words.call("Serra Angel", {"keywords": ["flying", "vigilance", "vigilance", "haste"]}) == ["Vigilance", "Haste"], "what is printed on it is not told")
	_check(words.call("Serra Angel", {"keywords": ["flying", "flying", "haste", "haste"]}) == ["Flying", "Haste"], "and nothing twice")
	_check(Array(Gained.lost.callv(now.call("Serra Angel", {"keywords": ["vigilance"]}))) == ["Flying"], "what it lost")
	_check(words.call("Invisible Stalker", {"restrictions": ["cant_be_blocked"]}) == [], "its own rule is no news")
	_check(words.call("Serra Angel", {"restrictions": ["cant_be_blocked", "cant_phase_out"]}) == ["Can't be blocked", "Can't phase out"], "rules for a while")
	var told := {"Ward {2}": {"ward": "{2}"}, "Ward": {"ward": [{"pay_life": 2}]}, "Toxic 1": {"toxic": 1}, "Forestwalk": {"landwalk": {"subtype": "Forest"}},
		"Protection from red": {"protection": {"color": "R"}}, "Protection from white and black": {"protection": {"any_of": [{"color": "W"}, {"color": "B"}]}},
		"Protection from artifacts": {"protection": {"type": "artifact"}}, "Protection from sorceries": {"protection": {"type": "sorcery"}},
		"Protection from green": {"protection": {"all": [{"color": "G"}, {"keeps": "this"}]}}, "Hexproof from blue": {"hexproof_from": {"color": "U"}},
		"Protection from everything": {"protection": "any"}, "Protection from some things": {"protection": {"all": [{"type": "creature"}, {"controller": "opponent"}]}}}
	for name: String in told:
		_check(words.call("Grizzly Bears", {"keywords": [told[name]]}) == [name], "%s is told as %s" % [name, words.call("Grizzly Bears", {"keywords": [told[name]]})])
	_check(words.call("Grizzly Bears", {"given": [[0, {"Object": 7}]]}) == ["1 more ability"], "an ability without a name")
	_check(Gained.words(_permanent(1, 0, "creature").merged({"now": {"keywords": ["haste"]}}, true), {"name": "", "types": [], "text": ""}).is_empty(), "nothing is known without a definition")
	_check(Gained.few(["A", "B {2}", "C"]) == PackedStringArray(["A", "B 2", "C"]) and Gained.few(["A", "B", "C", "D"]) == PackedStringArray(["A", "B", "+2 more"]), "too many words for a card")
	# On the card, and beside its large picture.
	var knight: Array = now.call("Adanto Vanguard", {"keywords": ["indestructible"]})
	_check("\nNow: Indestructible" in Wording.all_about(null, knight[0], 0, knight[1]), "the large card tells it: " + Wording.all_about(null, knight[0], 0, knight[1]))
	_check("Now:" not in Wording.all_about.callv([null, now.call("Adanto Vanguard")[0], 0, knight[1]]), "and only then")
	var card := Card3D.new()
	root.add_child(card)
	knight[0].now.keywords.append({"protection": {"color": "W"}})
	card.write(knight[0], true, "1/1", 1, Gained.words(knight[0], knight[1]))
	_check(card._notes.text == "Indestructible\nProtection from white", "the card on the table tells it: " + card._notes.text)
	_check((card._notes_plate.mesh as PlaneMesh).size.x <= Card3D.WIDTH, "without reaching over its edge")
	card.write_again()
	_check(card._notes.text == "Indestructible\nProtection from white", "also after an option changed")
	# With more of it, the card can still be seen, and all of it is told under the mouse.
	var busy: Dictionary = knight[0].merged({"counters": {"+1/+1": 3}}, true)
	var many := PackedStringArray(["Flying", "Ward 2", "Can't block"])
	card.write(busy, true, "1/1", 1, many)
	_check(card._notes.text == "Can't block\n+3 more", "too much on a card, or the wrong thing: " + card._notes.text)
	_check(card._notes_plate.visible and (card._notes_plate.mesh as PlaneMesh).size.y < Card3D.HEIGHT * 0.3, "its words cover %s of it" % ((card._notes_plate.mesh as PlaneMesh).size.y / Card3D.HEIGHT))
	card.pointed_at = true
	_check(card._notes.text == "Can't block\nFlying\nWard 2\n3 × +1/+1", "not everything is there under the mouse: " + card._notes.text)
	card.pointed_at = false
	card.write(busy, true, "1/1", 2, many.slice(0, 1))
	_check(card._notes.text == "×2\nFlying\n3 × +1/+1", "several of them: " + card._notes.text)
	card.write(now.call("Adanto Vanguard")[0], true, "1/1")
	_check(card._notes.text == "", "until it is over")
	card.free()
	# What a copy has of the card that it copies is no news, and neither is a name from stickers or from nowhere.
	var faces := CardFaces.new()
	faces.definition = book.definition
	faces.called = book.called
	var clone: Dictionary = now.call("Clone", {"name": "Serra Angel", "keywords": ["flying", "vigilance", "haste"], "power": 4, "toughness": 4})[0]
	_check(Array(Gained.words(clone, faces.printed(clone))) == ["Haste"], "a copy gained %s" % Gained.words(clone, faces.printed(clone)))
	_check(Wording.printed_strength(faces.printed(clone)) == "4/4", "a copy is as strong as its card")
	var renamed: Dictionary = now.call("Serra Angel", {"name": "Nobody Knows This Name", "keywords": []})[0]
	_check(faces.printed(renamed).name == "Serra Angel" and Array(Gained.lost(renamed, faces.printed(renamed))) == ["Flying", "Vigilance"], "only its name changed")
	faces.called = Callable()
	_check(faces.printed(clone).name == "Clone", "without the names there is only the card itself")
	faces.free()
	var plain := _permanent(1, 0, "creature")
	plain.now.merge({"keywords": [], "restrictions": []})
	for change: Dictionary in [{"keywords": ["indestructible"]}, {"restrictions": ["cant_block"]}, {"given": [[0, {"Object": 7}]]}]:
		var other := plain.duplicate(true)
		_check(TableLayout._alike(plain, other), "equal cards share a pile")
		other.now.merge(change, true)
		_check(not TableLayout._alike(plain, other), "one that gained something hides in a pile: %s" % change)
	# A land that came this turn is like the others, but a creature that did cannot attack.
	for type: String in ["land", "creature"]:
		var first := _permanent(1, 0, type)
		first.now.merge({"keywords": [], "restrictions": []})
		_check(TableLayout._alike(first, first.merged({"id": 2, "sick": true}, true)) == (type == "land"), "a new %s is together with the old ones, or not" % type)


## The hints in somebody's first game.
func _test_guide() -> void:
	var at := func(step: String, active: int, kind: Variant, choices: Array, mine := [], stack := []) -> TableGame:
		var game := _game(step, active, kind, choices, stack)
		game.state.view.battlefield = mine
		game.state.view.hand = [_permanent(5, 0, "land"), _permanent(6, 0, "creature"), _permanent(7, 0, "instant"), _permanent(8, 0, "sorcery")]
		return game
	var bear := _permanent(1, 0, "creature")
	bear.now.keywords = []
	var new_bear := bear.merged({"sick": true}, true)
	var spell := {"name": "Zap", "controller": 1}
	for one: Array in [[at.call("upkeep", 0, {"mulligan": {"taken": 0}}, ["keep", "mulligan"]), "bad_hand"],
		[at.call("precombat_main", 0, "priority", ["pass", {"play_land": 5}, {"cast": 6}]), "land"],
		[at.call("precombat_main", 0, "priority", ["pass", {"cast": 6}, {"cast": 7}, {"cast": 8}], [bear]), "creature"],
		[at.call("precombat_main", 0, "priority", ["pass", {"cast": 7}, {"cast": 8}], [bear]), "cast"],
		[at.call("precombat_main", 0, "priority", ["pass", {"cast": 7}], [bear]), "later"],
		[at.call("postcombat_main", 0, "priority", ["pass", {"cast": 7}], [bear]), "later"],
		[at.call("declare_blockers", 0, "priority", ["pass", {"cast": 7}], [bear]), "trick"],
		[at.call("declare_blockers", 1, "priority", ["pass", {"cast": 7}], [bear]), "trick"],
		[at.call("precombat_main", 1, "priority", ["pass", {"cast": 7}], [], [spell]), "answer"],
		[at.call("precombat_main", 0, "priority", ["pass"], [new_bear]), "rest"],
		[at.call("precombat_main", 0, "priority", ["pass"], [new_bear, bear]), "fight"],
		[at.call("precombat_main", 0, "priority", ["pass"]), "look"],
		[at.call("postcombat_main", 0, "priority", ["pass"]), "end"],
		[at.call("end", 1, "priority", ["pass", {"cast": 6}]), "theirs"],
		[at.call("precombat_main", 1, "priority", ["pass"], [], [spell]), "coming"],
		[at.call("declare_attackers", 0, "declare_attackers", ["done"]), "attack"],
		[at.call("declare_blockers", 1, "declare_blockers", ["done"]), "block"],
		[at.call("precombat_main", 0, {"choose_target": {"source": 5, "index": 0}}, [{"object": 1}]), "target"]]:
		var said := Guide.new().hint(one[0])
		_check(said != "" and not "{" in said and said.begins_with(Guide.HINTS[one[1]].get_slice("{", 0)), "another hint than %s: %s" % [one[1], said])
	# Two to four lands are a good start.
	for lands in 8:
		var hand: TableGame = at.call("upkeep", 0, {"mulligan": {"taken": 0}}, ["keep", "mulligan"])
		hand.state.view.hand = range(7).map(func(i: int) -> Dictionary: return _permanent(i, 0, "land" if i < lands else "creature"))
		_check(("keep this hand" in Guide.new().hint(hand)) == (lands in [2, 3, 4]), "a wrong hint for a hand with %d lands: %s" % [lands, Guide.new().hint(hand)])
	var guide := Guide.new()
	var game: TableGame = at.call("precombat_main", 0, "priority", ["pass", {"play_land": 5}])
	var heard := []
	for turn: int in [1, 1, 3, 5, 7, 9]:
		game.state.view.turn = turn
		heard.append(guide.hint(game).left(12))
	var land: String = Guide.HINTS.land.left(6)
	var look: String = Guide.HINTS.look.left(6)
	_check(heard.map(func(said: String) -> String: return said.left(6)) == [land, land, Guide.AGAIN.land.left(6), look, look, ""], "a hint does not come twice and then stay away: %s" % [heard])
	# But nobody should learn to waste an instant.
	game = at.call("precombat_main", 0, "priority", ["pass", {"cast": 7}])
	for turn: int in [1, 3, 5, 7, 9]:
		game.state.view.turn = turn
		_check("Card 7" in guide.hint(game), "in turn %d, nobody says to keep an instant: %s" % [turn, guide.hint(game)])
	for name: String in Guide.AGAIN.keys() + Guide.KEYS.keys() + Guide.ALWAYS:
		_check(Guide.HINTS.has(name), "there is no hint %s" % name)

	var engine: RefCounted = ClassDB.instantiate("RulesEngine")
	engine.use_real_cards()
	for list in Decks.FIRST:
		var wrong: Array = engine.check_deck("sixty_card", engine.parse_deck(list))
		_check(engine.problem == "" and wrong.is_empty(), "a deck for the first game is wrong: %s %s" % [engine.problem, wrong])
	var start: StartScreen = load("res://view/start_screen.tscn").instantiate()
	start.engine = engine
	start.look = Look.new()
	start.looks = [start.look]
	start.online = OnlineClient.new()
	start.add_child(start.online)
	start.options = OPTIONS.duplicate()
	root.add_child(start)
	var begun := []
	start.begun.connect(func(wish: Dictionary) -> void: begun.append(wish))
	for who in start.look.characters().size():
		start.wish.who = who
		start._begin_first()
		_check(begun[-1].guide and begun[-1].sitting[0] == who and begun[-1].sitting[1] != who and begun[-1].setup.seats[0].name != begun[-1].setup.seats[1].name, "the wrong players for a first game: %s" % [begun[-1].sitting])
		_check(engine.start(begun[-1].setup), "the first game does not begin: %s" % engine.problem)
		var first := TableGame.new(engine, begun[-1].setup)
		_check("keep this hand" in Guide.new().hint(first) and first.state.view.active == 0, "the first game begins badly: %s" % Guide.new().hint(first))
	start.wish.opponents = 2
	start._fill()
	var begins: OptionButton = start.get_node("%Begins")
	_check(begins.item_count == 4 and begins.selected == 0 and begins.get_item_text(1) == "You", "each player can begin: %d choices" % begins.item_count)
	start._begin()
	_check(not begun[-1].setup.has("first_player"), "and otherwise somebody by chance")
	for seat in 3:
		begins.item_selected.emit(seat + 1)
		start._begin()
		_check(begun[-1].setup.get("first_player") == seat and engine.start(begun[-1].setup), "seat %d is to begin: %s" % [seat, engine.problem])
		_check(engine.handle(0, {"type": "look", "seen": 0}).view.active == seat, "and does")
	_check(not engine.start(begun[-1].setup.merged({"first_player": 3}, true)), "nobody sits there")
	start.wish.opponents = 1
	start._fill()
	_check(start.wish.begins == StartScreen.BY_CHANCE and begins.item_count == 3 and begins.selected == 0, "whoever should begin is gone")
	start.free()
	_test_own_bots()


## The player's own bots stand below those of the engine, and only play where they can.
func _test_own_bots() -> void:
	var usual := StartScreen.own_bots
	StartScreen.own_bots = "user://test-own-bots"
	for about: Array in [["two", {"name": "think ahead", "program": "bot.json", "most_players": 2}], ["none", {"name": "be away", "program": "nothing"}]]:
		var there := StartScreen.own_bots.path_join(about[0])
		DirAccess.make_dir_recursive_absolute(there)
		FileAccess.open(there.path_join("bot.json"), FileAccess.WRITE).store_string(JSON.stringify(about[1]))
	var start: StartScreen = load("res://view/start_screen.tscn").instantiate()
	start.engine = ClassDB.instantiate("RulesEngine")
	start.look = Look.new()
	start.looks = [start.look]
	start.online = OnlineClient.new()
	start.add_child(start.online)
	start.options = OPTIONS.duplicate()
	root.add_child(start)
	var bots: OptionButton = start.get_node("%Bots")
	var names := range(bots.item_count).map(bots.get_item_text)
	_check(names == ["play well", "play anything they can", "be away", "think ahead"] and bots.selected == 0, "bots to choose from: %s" % [names])
	_check(bots.is_item_disabled(2) and "no program" in bots.get_item_tooltip(2) and not bots.is_item_disabled(3), "only those that can play: %s" % bots.get_item_tooltip(2))
	var begun := []
	start.begun.connect(func(wish: Dictionary) -> void: begun.append(wish.setup.seats.map(func(one: Dictionary) -> String: return one.get("bot", ""))))
	bots.item_selected.emit(3)
	start._begin()
	_check(begun[-1] == ["", "bots/two"], "the chosen bot plays: %s" % [begun[-1]])
	start._change("opponents", 2)
	_check(bots.is_item_disabled(3) and bots.selected == 0, "with three players it can't")
	start._begin()
	_check(begun[-1] == ["", "rules", "rules"], "so others play: %s" % [begun[-1]])
	start._change("opponents", 1)
	_check(bots.selected == 3, "and it is still chosen for two")
	start.free()
	for name: String in ["two", "none"]:
		DirAccess.remove_absolute(StartScreen.own_bots.path_join(name).path_join("bot.json"))
		DirAccess.remove_absolute(StartScreen.own_bots.path_join(name))
	DirAccess.remove_absolute(StartScreen.own_bots)
	StartScreen.own_bots = usual


## One player's cards, flat and large.
func _test_board_page() -> void:
	var before := INF
	for counts: Array in [[1], [3, 2, 4], [9, 4, 7, 1, 1], [20, 9, 12, 2, 1, 1]]:
		for room: Vector2 in [Vector2(1180, 700), Vector2(1700, 700), Vector2(900, 800)]:
			var plan := BoardPage.lay_out(counts, room)
			var all: Array[Rect2] = []
			for i in counts.size():
				_check(plan.places[i].size() == counts[i], "a card has no place")
				for at: Vector2 in plan.places[i]:
					all.append(Rect2(at, plan.size))
			for i in all.size():
				_check(all[i].position.x >= 0 and all[i].end.x <= room.x and all[i].end.y <= plan.high + 0.1, "a card lies outside: %s in %s" % [all[i], room])
				_check(not all.slice(0, i).any(func(other: Rect2) -> bool: return other.intersects(all[i])), "cards lie on each other")
			_check(plan.size.y >= BoardPage.LOWEST and (plan.high <= room.y or plan.size.y == BoardPage.LOWEST), "the cards do not fit, although smaller ones would: %s" % plan.size)
		var size: float = BoardPage.lay_out(counts, Vector2(1180, 700)).size.y
		_check(size <= before, "more cards are larger")
		before = size

	var game := _game("declare_blockers", 1, "priority", ["pass", {"activate": {"object": 2, "ability": 0}}])
	var board := [1, 2, 3, 4, 5, 6].map(func(id: int) -> Dictionary: return _permanent(id, 1, "land" if id == 6 else "creature"))
	board[1].now.name = board[0].now.name
	board[2].merge({"attached_to": 4, "now": {"name": "Cloak", "controller": 0, "types": ["enchantment"], "power": null, "toughness": null}}, true)
	board[4].tapped = true
	board.append(_permanent(7, 0, "creature"))
	for c: Dictionary in board:
		c.merge({"text": "", "mana_cost": null})
		c.now.merge({"colors": [], "supertypes": [], "subtypes": [], "keywords": []})
	var seat := func(id: int) -> Dictionary:
		return {"id": id, "lost": false, "life": 20 - id, "hand_size": 7, "library_size": 53 - id, "poison": id, "counters": {}, "command": [], "graveyard": [], "companion": null}
	game.state.view.merge({"battlefield": board, "combat": [{"attacker": 5, "defender": {"player": 0}, "blockers": [7]}], "players": [seat.call(0), seat.call(1)], "exile": []}, true)
	game.state.view.players[1].graveyard = [20, 21].map(func(id: int) -> Dictionary: return board[0].merged({"id": id, "now": board[0].now.merged({"name": "Gone %d" % id}, true)}, true))
	game.state.names = ["Ann", "Bo"]
	var said := BoardPage.parts_of(game, 1).map(func(part: Array) -> Array: return [part[0], part[1].map(func(one: Array) -> Array: return [one[0].id, one[1], one[2], one[3]])])
	_check(said == [["Creatures", [[1, 2, [], ""], [4, 1, [], ""], [3, 1, ["On Card 4"], ""], [5, 1, ["Attacks Ann"], ""]]], ["Lands", [[6, 1, [], ""]]], ["Graveyard", [[21, 2, [], "graveyard"]]]], "sorts a player's cards wrongly: %s" % [said])
	_check(BoardPage.parts_of(game, 0) == [["Creatures", [[board[6], 1, ["Blocks Card 5"], ""]]]], "and those of the other")
	var both := BoardPage.sides_of(game)
	_check(both == [1, 0], "the player's own side comes last: %s" % [both])
	var fighters := func() -> Array: return BoardPage.fight_of(game, BoardPage.sides_of(game)).map(func(part: Array) -> Array: return [part[0], part[1].map(func(one: Array) -> int: return one[0].id)])
	_check(fighters.call() == [["Bo", [5, 1, 4, 3]], ["Ann", [7]]], "wrong cards for a fight: %s" % [fighters.call()])
	board[5].now.types = ["planeswalker"]
	game.state.view.combat.append({"attacker": 7, "defender": {"object": 6}, "blockers": []})
	_check(fighters.call() == [["Bo", [5, 6, 1, 4, 3]], ["Ann", [7]]], "what is attacked belongs to the fight: %s" % [fighters.call()])
	board[5].now.types = ["land"]
	game.state.view.combat.pop_back()
	_check(BoardPage.without_cards(game, [1, 0]) == "", "both have creatures: %s" % BoardPage.without_cards(game, [1, 0]))
	var all := game.state.view.battlefield as Array
	game.state.view.battlefield = all.filter(func(c: Dictionary) -> bool: return TableLayout.side_of(c) != 0)
	_check(BoardPage.without_cards(game, [1, 0]) == "Ann has no creatures", "names who has none: %s" % BoardPage.without_cards(game, [1, 0]))
	game.state.view.battlefield = []
	_check(BoardPage.without_cards(game, [1, 0]) == "", "nobody has any")
	game.state.view.battlefield = all
	# With more players, a fight between two others does not matter for the player's own.
	var three := _game("declare_blockers", 1, "priority", ["pass"])
	three.state.view.merge({"battlefield": board + [_permanent(8, 2, "creature")], "players": [seat.call(0), seat.call(1), seat.call(2)]}, true)
	for one: Array in [[[], []], [[[5, 0]], [1, 0]], [[[5, 2]], [1, 2]], [[[5, 2], [5, 0]], [1, 0]], [[[7, 1], [7, 2]], [1, 2, 0]], [[[8, 1]], [2, 1]]]:
		three.state.view.combat = one[0].map(func(a: Array) -> Dictionary: return {"attacker": a[0], "defender": {"player": a[1]}, "blockers": []})
		var found := BoardPage.sides_of(three)
		_check(found == one[1], "wrong sides of the fight %s: %s" % [one[0], found])
		for who in 3:
			_check(BoardPage.whom(three, who) == (BoardPage.FIGHT if who in one[1] else who), "the key shows the wrong cards at seat %d in %s" % [who, one[0]])
	for room: Vector2 in [Vector2(1180, 700), Vector2(900, 800)]:
		var plan := BoardPage.lay_out([3, 2], room, [0, 1])
		_check(plan.places[0][0].x == 0 and plan.places[1][0].x == 0 and plan.places[1][0].y >= plan.places[0][-1].y + plan.size.y, "both sides share a line: %s" % [plan])
	_check(BoardPage.told(game, 1) == "7 cards in hand   ·   52 cards in the library   ·   1 poison", "what is told of a player: " + BoardPage.told(game, 1))

	var page: BoardPage = load("res://view/board_page.tscn").instantiate()
	root.add_child(page)
	var tints: Array[Color] = [Color.RED, Color.BLUE]
	page.open(game, 1, null, tints, [], {2: true, 1: true})
	var buttons := func() -> Array: return page.get_node("%Room").get_children().filter(func(c: Node) -> bool: return c is Button)
	var happened := []
	page.card_picked.connect(func(id: int) -> void: happened.append(id))
	page.close_wanted.connect(func() -> void: happened.append("closed"))
	_check(buttons.call().size() == 6, "the page shows %d cards" % buttons.call().size())
	(buttons.call()[0] as Button).pressed.emit()
	(buttons.call()[1] as Button).pressed.emit()
	_check(happened == [1], "a card that can be used can be clicked, and no other: %s" % [happened])
	(buttons.call()[0] as Button).mouse_entered.emit()
	_check("Card 1" in (page.get_node("%Words") as Label).text, "the card under the mouse can be read")
	(buttons.call()[-1] as Button).pressed.emit()
	_check(page.pile == "graveyard" and buttons.call().size() == 2, "the graveyard opens")
	page.back()
	_check(page.pile == "" and buttons.call().size() == 6 and happened == [1], "and closes again")
	page._go_to(1)
	_check(page.seat == BoardPage.FIGHT and buttons.call().size() == 5, "both sides of the fight: %d cards of %d" % [buttons.call().size(), page.seat])
	page._go_to(1)
	_check(page.seat == 0 and buttons.call().size() == 1, "the cards of the next player")
	game.state.view.battlefield = []
	page.follow({})
	_check(buttons.call().is_empty() and page.get_node("%Room").get_child_count() == 1, "says that there is nothing")
	page.back()
	_check(happened == [1, "closed"], "closes")
	page.free()


## In a fight, whoever attacks stands on the page beside one's own cards, so that one can block there.
func _test_blocks_on_the_page() -> void:
	var block := func(who: int, whom: int) -> Dictionary: return {"block": {"blocker": who, "attacker": whom}}
	var game := _game("declare_blockers", 1, "declare_blockers", ["done", block.call(7, 1), block.call(7, 2), block.call(8, 1), block.call(8, 2)])
	var board := [1, 2, 3].map(func(id: int) -> Dictionary: return _permanent(id, 1, "creature")) + [7, 8].map(func(id: int) -> Dictionary: return _permanent(id, 0, "creature"))
	for c: Dictionary in board:
		c.merge({"text": "", "mana_cost": null})
		c.now.merge({"colors": [], "supertypes": [], "subtypes": [], "keywords": []})
	var seat := func(id: int) -> Dictionary:
		return {"id": id, "lost": false, "life": 20, "hand_size": 7, "library_size": 53, "poison": 0, "counters": {}, "command": [], "graveyard": [], "companion": null}
	game.state.view.merge({"battlefield": board, "combat": [1, 2].map(func(id: int) -> Dictionary: return {"attacker": id, "defender": {"player": 0}, "blockers": []}), "players": [seat.call(0), seat.call(1)], "exile": []}, true)
	game.state.names = ["Ann", "Bo"]
	game.fight.follow(game.state.decision, 1)
	var usable := {7: true, 8: true}
	var said := func(whose: int) -> Array: return (BoardPage.also_asked(game, whose, usable) + BoardPage.parts_of(game, whose)).map(func(part: Array) -> Array: return [part[0], part[1].map(func(one: Array) -> Array: return [one[0].id, one[2]])])
	_check(said.call(0) == [["Attackers", [[1, ["Attacks Ann"]], [2, ["Attacks Ann"]]]], ["Creatures", [[7, []], [8, []]]]], "who attacks does not stand beside one's own cards: %s" % [said.call(0)])
	_check(said.call(1)[0] == ["Can block", [[7, []], [8, []]]], "who can block does not stand beside the attackers: %s" % [said.call(1)])
	var page: BoardPage = load("res://view/board_page.tscn").instantiate()
	root.add_child(page)
	var tints: Array[Color] = [Color.RED, Color.BLUE]
	page.open(game, 0, null, tints, [], usable)
	var cards := func() -> Array: return page.get_node("%Room").get_children().filter(func(c: Node) -> bool: return c is Button)
	var happened := []
	page.card_picked.connect(func(id: int) -> void: happened.append(id))
	page.foe_picked.connect(func(id: int) -> void: happened.append([id]))
	(cards.call()[0] as Button).pressed.emit()
	(cards.call()[2] as Button).pressed.emit()
	_check(happened == [7], "an attacker can be clicked before anybody is picked: %s" % [happened])
	game.fight.pick(7)
	page.follow(usable)
	_check(said.call(0)[1][1][0] == [7, ["Picked"]], "the page does not say who is picked: %s" % [said.call(0)])
	(cards.call()[1] as Button).pressed.emit()
	_check(happened == [7, [2]], "the attacker cannot be clicked for who is picked: %s" % [happened])
	game.fight.aim({"object": 2})
	page.follow(usable)
	_check(said.call(0)[1][1][0] == [7, ["Blocks Card 2"]], "the page does not show the plan: %s" % [said.call(0)])
	# The question and its buttons
	var pressed := [0]
	var there := Style.button("Block with 1", func() -> void: pressed[0] += 1, true)
	root.add_child(there)
	page.offer([[there, true]])
	var here: Button = page.get_node("%Ways").get_child(0)
	here.pressed.emit()
	_check(here.text == "Block with 1" and pressed == [1] and page._main == here, "the button of the question does not work on the page")
	page.offer([])
	_check(page.get_node("%Ways").get_child_count() == 0 and page._main == null, "a button of another question stays")
	there.free()
	page.free()


## A turn is over when everybody at the table had theirs.
func _test_turns() -> void:
	for one: Array in [
			[[0, 1, 2, 0, 1, 2, 0], [1, 1, 1, 2, 2, 2, 3], "everybody has a turn"],
			[[2, 0, 1, 2, 0], [1, 1, 1, 2, 2], "somebody else begins"],
			[[0, 1, 1, 2, 0, 0, 1], [1, 1, 1, 1, 2, 2, 2], "one more turn belongs to the same one"],
			[[0, 1, 2, 1, 2, 1], [1, 1, 1, 2, 2, 3], "whoever began is out"],
			[[0, 2, 0, 1, 2], [1, 1, 2, 2, 2], "a turn is skipped"]]:
		var game := _game("upkeep", 0, "priority", ["pass"])
		var counted := []
		for i in one[0].size():
			game.state.events = [{"event": {"type": "turn_began", "player": one[0][i], "turn": i + 1}, "text": "--- Turn %d: Player %d ---" % [i + 1, one[0][i]]}]
			game.ask({"type": "look"})
			counted.append(game.table_turn)
		_check(counted == one[1], "wrong turns when %s: %s" % [one[2], counted])
		_check(game.log[-1] == "--- Turn %d: %s ---" % [one[1][-1], ["Ann", "Bo", "Cy"][one[0][-1]]], "the log counts other turns: " + game.log[-1])
	# A game within the game has turns of its own, and so has one that starts over.
	var inner := _game("upkeep", 0, "priority", ["pass"])
	var turns := []
	for what: Variant in [0, 1, 2, 0, "subgame_began", 1, 2, 0, 1, "subgame_began", 2, "subgame_ended", 2, "subgame_ended", 1, 2, 0, "game_restarted", 2, 0, 1, 2]:
		inner.state.events = [{"event": {"type": what}, "text": "So it is"} if what is String else {"event": {"type": "turn_began", "player": what, "turn": 1}, "text": "A turn"}]
		inner.ask({"type": "look"})
		turns.append(inner.table_turn)
	_check(turns == [1, 1, 1, 2, 0, 1, 1, 1, 2, 0, 1, 2, 2, 2, 2, 2, 3, 0, 1, 1, 1, 2], "wrong turns with a game within the game: %s" % [turns])


## How a fight would end comes from the engine. The table only asks again when something changed, and shows it.
class Foreseeing extends Still:
	var questions := []
	var answer := {}

	func handle(seat: int, request: Dictionary) -> Dictionary:
		if request.type != "foresee_fight":
			return super(seat, request)
		questions.append(request)
		return answer.merged({"type": "fight_foreseen", "revision": request.revision}) if answer else {"type": "error", "code": "unknown", "message": "?"}


func _test_foreseen() -> void:
	var attack := func(who: int, whom: int) -> Dictionary: return {"attack": {"attacker": who, "defender": {"player": whom}}}
	var game := _game("declare_attackers", 0, "declare_attackers", ["done", attack.call(7, 1), attack.call(7, 2), attack.call(8, 1), attack.call(8, 2)])
	var engine := Foreseeing.new()
	engine.state = game.engine.state
	game.engine = engine
	game.state.view.battlefield = [_permanent(7, 0, "creature"), _permanent(8, 0, "creature"), _permanent(9, 1, "creature"), _permanent(10, 1, "creature")]
	for card: Dictionary in game.state.view.battlefield:
		card.now.name = {7: "Bear", 8: "Bear", 9: "Elf", 10: ""}[card.id]
		card.text = ""
	game.state.view.players = range(3).map(func(_seat: int) -> Dictionary: return {"life": 20, "poison": 0})
	game.foresee()
	_check(engine.questions.is_empty() and game.outcome.is_empty(), "asks how a fight ends that nobody has begun")
	# An engine that does not know the question.
	game.fight.pick(7)
	game.fight.aim({"player": 1})
	game.foresee()
	game.foresee()
	_check(engine.questions == [{"type": "foresee_fight", "revision": game.state.revision, "plan": [{"creature": 7, "against": {"player": 1}}]}], "asks for something else, or twice: %s" % [engine.questions])
	_check(game.outcome.is_empty() and game.problem == "" and Wording.over_players(game) == {{"player": 1}: "1 damage\n1 creature"}, "without an answer, the words are others: %s" % [Wording.over_players(game)])
	engine.answer = {"gone": [], "may_go": [], "at_risk": [7, 8], "players": [{"player": 1, "damage": 5, "life": 15, "poison": 0, "lost": false}, {"player": 0, "damage": 0, "life": 25, "poison": 0, "lost": false}], "unsure": false}
	game.fight.pick(8)
	game.fight.aim({"player": 1})
	game.foresee()
	_check(engine.questions.size() == 2 and engine.questions[1].plan.size() == 2, "a new plan is not asked about")
	_check(Wording.over_players(game) == {{"player": 1}: "5 damage\n20 → 15 life", {"player": 0}: "20 → 25 life"}, "wrong words above the players: %s" % [Wording.over_players(game)])
	_check("Bo: 2 creatures, 5 damage" in Wording.question(game) and "If blocked, 2 × Bear could die." in Wording.question(game), "the question does not say what is foreseen: " + Wording.question(game))
	_check("could block and kill it" in Wording.all_about(game, game.permanent(7), 0) and not "kill it" in Wording.all_about(game, game.permanent(9), 0), "the words about a card do not say it")
	_check(FightSigns.of(game.outcome) == {7: FightSigns.RISK, 8: FightSigns.RISK}, "wrong signs: %s" % [FightSigns.of(game.outcome)])
	# The same in a fight that is under way, which has no plan.
	engine.answer = {"gone": [7, 9, 10], "may_go": [8], "at_risk": [], "players": [{"player": 1, "damage": 20, "life": 0, "poison": 0, "lost": true}, {"player": 2, "damage": 2, "life": 20, "poison": 2, "lost": false}], "unsure": true}
	game.state.decision = null
	game.state.revision += 1
	game.state.view.step = "declare_blockers"
	game.state.view.combat = [{"attacker": 7, "defender": {"player": 1}, "blockers": [9, 10]}, {"attacker": 8, "defender": {"player": 2}, "blockers": []}]
	game.foresee()
	_check(engine.questions.size() == 3 and not engine.questions[2].has("plan"), "a fight without a plan is not asked about: %s" % [engine.questions])
	_check(Wording.over_players(game) == {{"player": 1}: "20 damage\nloses the game", {"player": 2}: "2 damage\n0 → 2 poison"}, "wrong words at the end: %s" % [Wording.over_players(game)])
	_check(Array(Wording.foreseen(game)) == ["You lose Bear.", "Bo loses Elf and a face-down card.", "Bear may die.", "A trigger may still change this."], "wrong sentences: %s" % [Wording.foreseen(game)])
	_check("does not survive" in Wording.all_about(game, game.permanent(7), 0) and "may die" in Wording.all_about(game, game.permanent(8), 0), "a card does not say that it dies")
	# The marks are on the cards, and go with the fight.
	var cards := {}
	for id: int in [7, 8, 9]:
		cards[id] = Card3D.new()
		root.add_child(cards[id])
	var signs := FightSigns.new()
	root.add_child(signs)
	signs.show_for(game.outcome, cards)
	var on := func(id: int) -> Array: return cards[id].get_children().filter(func(n: Node) -> bool: return n is Sprite3D and not n.is_queued_for_deletion())
	_check([7, 8, 9].all(func(id: int) -> bool: return on.call(id).size() == 1) and on.call(7)[0].texture != on.call(8)[0].texture, "the marks are not on the cards")
	game.state.view.step = "combat_damage"
	game.foresee()
	_check(engine.questions.size() == 3 and game.outcome.is_empty(), "asks when the damage is done")
	signs.show_for(game.outcome, cards)
	_check([7, 8, 9].all(func(id: int) -> bool: return on.call(id).is_empty()), "a mark stays after the fight")
	signs.free()
	for card: Card3D in cards.values():
		card.free()
	# What comes from a server may be anything.
	var told := OnlineMessage.outcome_of({"type": "fight_foreseen", "id": 3, "gone": [1, "x", null], "may_go": 5, "players": [{"player": 1}, 4, {"player": 0, "damage": 1, "life": 2, "poison": 0}]})
	_check(told == {"type": "fight_foreseen", "id": 3, "gone": [1], "may_go": [], "at_risk": [], "players": [{"player": 0, "damage": 1, "life": 2, "poison": 0, "lost": false}], "unsure": false}, "reads something else from a server: %s" % [told])


func _test_choices() -> void:
	var attack := func(who: int, whom: int) -> Dictionary: return {"attack": {"attacker": who, "defender": {"player": whom}}}
	var fight := _game("declare_attackers", 0, "declare_attackers", ["done", attack.call(7, 1), attack.call(7, 2), attack.call(8, 1), attack.call(8, 2)])
	var plan := fight.fight
	_check(plan.is_on() and plan.attacks() and plan.may_end and plan.everybody() == [{"player": 1}, {"player": 2}], "wrong players to attack")
	_check(Wording.gives_up(fight, fight.state.decision.options[0]), "no attack would be the main button")
	_check("whom they attack" in Wording.question(fight), "does not say how to attack: " + Wording.question(fight))
	plan.pick(7)
	_check(plan.picked == [7] and plan.targets().size() == 2 and plan.size() == 0, "a creature is not picked")
	_check(not fight.can_skip(), "goes on although a creature is picked")
	plan.pick(7)
	_check(plan.picked.is_empty(), "a creature is not put back")
	plan.pick_rest()
	_check(plan.picked == [7, 8] and plan.aim({"player": 2}) and plan.picked.is_empty() and plan.size() == 2, "all do not attack together")
	_check(not Wording.gives_up(fight, fight.state.decision.options[0]) and Wording.button(fight, fight.state.decision.options[0]) == "Attack with 2", "the button does not say how many attack")
	_check("Cy: 2 creatures" in Wording.question(fight), "does not say who is attacked: " + Wording.question(fight))
	plan.pick(8)
	_check(plan.picked == [8] and plan.size() == 1 and plan.aim({"player": 1}), "an attacker cannot choose anew")
	_check(plan.steps() == [[8, {"player": 1}], [7, {"player": 2}]], "wrong order of attackers")
	_check(plan.combat([]).map(func(a: Dictionary) -> Dictionary: return a.defender) == [{"player": 2}, {"player": 1}], "the plan is not shown")
	_check(plan.aim({"player": 1}, 7) and plan.whom(7) == {"player": 1}, "a creature cannot be dragged to somebody else")
	_check(not plan.aim({"player": 5}, 7) and plan.whom(7) == {"player": 1}, "attacks somebody who is not there")
	plan.clear()
	_check(plan.size() == 0 and plan.is_on(), "cannot start over")
	# One step after the other is taken back, and starting over is one as well.
	plan.undo()
	_check(plan.whom(7) == {"player": 1} and plan.whom(8) == {"player": 1}, "what was cleared does not come back")
	plan.pick(7)
	_check(plan.picked == [7] and plan.whom(7) == {}, "a creature that attacks is not picked")
	plan.undo()
	_check(plan.picked.is_empty() and plan.whom(7) == {"player": 1}, "the picked creature does not attack again")
	plan.undo()
	_check(plan.whom(7) == {"player": 2} and plan.whom(8) == {"player": 1}, "the drag is not taken back")
	plan.undo()
	_check(plan.whom(7) == {"player": 2} and plan.whom(8) == {"player": 2}, "picking and aiming are not one step")
	plan.undo()
	_check(plan.size() == 0 and plan.picked.is_empty() and not plan.can_undo(), "the first step is not taken back")
	plan.pick(7)
	plan.pick(7)
	_check(not plan.can_undo(), "there is something to undo, although nothing is different")
	plan.pick(8)
	plan.aim({"player": 1})
	plan.send_rest({"player": 2})
	_check(plan.whom(7) == {"player": 2} and plan.whom(8) == {"player": 1}, "sending all changes those that attack already")
	plan.clear()
	plan.send_rest({"player": 9})
	plan.send_rest({"player": 2})
	_check(plan.size() == 2 and plan.whom(8) == {"player": 2}, "all do not attack with one click")
	plan.undo()
	_check(plan.size() == 0 and plan.can_undo(), "sending all is not one step")
	plan.clear()

	var siege := _permanent(9, 0, "battle")
	siege.protector = 2
	siege.counters = {"defense": 4}
	siege.now.subtypes = ["Siege"]
	siege.now.name = "Siege"
	fight.state.decision.options.append({"index": 5, "text": "", "choice": {"attack": {"attacker": 7, "defender": {"object": 9}}}})
	fight.state.view.battlefield = [siege]
	fight.state.revision = 1000
	_check(fight.fight.everybody().size() == 3, "a battle can't be attacked")
	fight.fight.pick(7)
	_check(fight.fight.aim({"object": 9}) and "Siege" in Wording.question(fight), "does not attack the battle")
	_check(not fight.fight.aim({"object": 9}, 8), "a creature attacks what it cannot attack")

	var block := func(who: int, whom: int) -> Dictionary: return {"block": {"blocker": who, "attacker": whom}}
	var guard := _game("declare_blockers", 1, "declare_blockers", ["done", block.call(3, 11), block.call(3, 12), block.call(4, 12)])
	guard.state.view.battlefield = [_permanent(3, 0, "creature"), _permanent(4, 0, "creature"), _permanent(11, 1, "creature"), _permanent(12, 1, "creature")]
	guard.state.view.combat = [{"attacker": 11, "defender": {"player": 0}, "blockers": []}, {"attacker": 12, "defender": {"player": 0}, "blockers": []}]
	_check("Bo attacks you: 2 creatures, 2 damage" in Wording.question(guard), "does not say what comes: " + Wording.question(guard))
	guard.fight.pick(4)
	_check(guard.fight.whom(4) == {"object": 12} and guard.fight.picked.is_empty(), "the only attacker is not blocked at once")
	guard.fight.pick(3)
	_check(guard.fight.picked == [3] and "Which attacker" in Wording.question(guard), "does not ask whom to block")
	_check(guard.fight.aim({"object": 12}) and guard.fight.steps() == [[4, {"object": 12}], [3, {"object": 12}]], "two cannot block one")
	_check("1 of 2 blocked" in Wording.question(guard) and Wording.button(guard, guard.state.decision.options[0]) == "Block with 2", "does not count blocks: " + Wording.question(guard))
	_check(guard.state.view.combat[1].blockers.is_empty(), "the plan changes what the engine said")
	guard.state.view.battlefield[3].now.keywords = ["menace"]
	_check(guard._blocked_by_too_few() == 0, "two may block a creature with menace")
	guard.fight.pick(3)
	guard.fight.put_back()
	_check(guard._blocked_by_too_few() == 12, "one cannot block a creature with menace")
	guard.confirm_fight()
	_check(guard.fight.size() == 1 and "more creatures together" in Wording.question(guard), "does not say why it cannot be blocked: " + Wording.question(guard))
	guard.state.view.combat[1].min_blockers = 3
	guard.state.view.battlefield[3].now.keywords = []
	guard.fight.pick(3)
	guard.fight.aim({"object": 12})
	_check(guard.fight.size() == 2 and guard._blocked_by_too_few() == 12, "two cannot block what takes three")
	guard.confirm_fight()
	_check("by 3 or more creatures together" in Wording.question(guard), "does not say how many it takes: " + Wording.question(guard))
	_check(Wording.target(fight, {"object": 9}) == "Siege ▼4 (Cy)", "the button for a battle does not say who protects it")
	_check(Wording.strength(siege) == "▼4", "a battle does not show its defense")
	_check("Cy protects it" in " ".join(Wording.about(siege, ["Ann", "Bo", "Cy"], 0)), "does not say who protects a battle")
	_check("You protect it" in " ".join(Wording.about(siege, ["Ann", "Bo", "Cy"], 2)), "does not say that we protect a battle")
	var both := siege.duplicate(true)
	both.now.types = ["battle", "creature"]
	_check(Wording.strength(both) == "1/1 ▼4", "a battle that is a creature hides something: " + Wording.strength(both))
	siege.erase("protector")
	var asks := _game("precombat_main", 0, {"choose": {"source": 9, "topic": "player"}}, [{"player": 1}, {"player": 2}])
	asks.state.view.battlefield = [siege]
	_check("Who protects Siege" in Wording.question(asks), "does not ask who protects a battle")
	var offers := _game("combat_damage", 0, {"may_cast": {"objects": [9], "free": true}}, [{"cast": 9}, "no"])
	offers.state.decision.options[0].text = "Cast Siege"
	offers.state.view.casting = [{"object": 9, "way": 0, "side": 1, "name": "Other Side", "by": "", "price": "{0}"}]
	_check(Wording.button(offers, offers.state.decision.options[0]).begins_with("Cast Other Side: "), "the button names the wrong side of a card")
	var alone := _game("untap", 0, "companion", [{"object": 4}, "done"])
	_check(Wording.button(alone, alone.state.decision.options[1]) == "No companion" and Wording.gives_up(alone, alone.state.decision.options[1]), "no companion would be the main button")
	var bands := _game("declare_attackers", 0, "form_bands", ["done", {"band": {"creature": 3, "with": 1}}, {"band": {"creature": 4, "with": 1}}])
	bands.state.view.battlefield = [1, 2, 3, 4].map(func(id: int) -> Dictionary: return _permanent(id, 0, "creature"))
	bands.state.view.combat = [1, 2, 3, 4].map(func(id: int) -> Dictionary: return {"attacker": id, "defender": {"player": 1}, "blockers": [], "blocked": false})
	_check(Wording.button(bands, bands.state.decision.options[0]) == "No band", "does not offer to attack without a band")
	_check(Wording.button(bands, bands.state.decision.options[1]) == "Card 3 with Card 1", "does not say who forms a band")
	bands.state.view.combat[0].band = 1
	bands.state.view.combat[2].band = 1
	_check(TableGame.band_of(bands.state.view, 3) == [1, 3] and TableGame.band_of(bands.state.view, 2) == [], "mixes up bands")
	_check(Wording.button(bands, bands.state.decision.options[2]) == "Card 4 with Card 1 and Card 3", "does not name the whole band")
	_check("Card 3" in " ".join(Wording.about(_permanent(1, 0, "creature"), ["Ann"], 0, Wording.mates(bands, 1))), "does not say who else is in a band")
	var apart := func(places: Dictionary, a: int, b: int) -> float: return places[a].place.origin.distance_to(places[b].place.origin)
	var side_by_side := TableLayout.new(2, 0).battlefield(bands.state.view)
	_check(apart.call(side_by_side, 1, 3) < apart.call(side_by_side, 1, 2), "a band does not lie side by side")
	_check(Wording.about(_permanent(1, 0, "creature"), ["Ann"], 0).is_empty(), "says something about a plain card")
	_test_acting_for()
	_test_triggers()
	await _test_late_rules()
	_check("Phased out" in " ".join(Wording.about(_permanent(1, 0, "creature").merged({"phased_out": true}), ["Ann"], 0)), "does not say what is phased out")


# ---- Putting cards into order ----

func _scry(kind: Variant, ids: Array[int]) -> TableGame:
	var engine := Scrying.new()
	engine.begin(kind, ids)
	return TableGame.new(engine, {"seats": [{"name": "Ann"}, {"name": "Bo", "bot": "rules"}]})


func _test_order() -> void:
	var game := _scry("to_bottom", [1, 2, 3, 4])
	var plan := game.order
	_check(plan.is_on() and plan.has_two_sides() and plan.top == [1, 2, 3, 4] and plan.away.is_empty(), "scry does not begin with the cards as they lie")
	_check("Scry 4" in Wording.question(game), "does not say what it is: " + Wording.question(game))
	plan.turn(2)
	plan.turn(4)
	plan.put(3, false, 0)
	_check(plan.top == [3, 1] and plan.away == [2, 4], "a click does not send a card to the bottom: %s, %s" % [plan.top, plan.away])
	plan.turn(2)
	_check(plan.top == [3, 1, 2] and plan.away == [4], "a click does not bring a card back")
	plan.put(2, true, 0)
	_check(plan.away == [2, 4] and game.order.away == [2, 4], "a card does not go where it is put")
	plan.put(9, true, 0)
	_check(plan.size() == 4, "a card from elsewhere gets in")
	await game.confirm_order()
	_check(game.engine.library == [3, 1] and game.engine.bottom == [2, 4] and game.problem == "", "the engine heard something else: %s, %s %s" % [game.engine.library, game.engine.bottom, game.problem])
	_check(not game.order.is_on(), "scry does not end")

	for away: int in 3:
		game = _scry("to_bottom", [1, 2])
		for i in away:
			game.order.turn(game.order.top[0])
		await game.confirm_order()
		_check(game.engine.bottom.size() == away and game.engine.library.size() == 2 - away and not game.order.is_on(), "%d of 2 cards do not go to the bottom" % away)
	game = _scry("to_bottom", [1, 2])
	game.order.put(2, false, 0)
	await game.confirm_order()
	_check(game.engine.library == [2, 1], "two cards do not change places: %s" % [game.engine.library])

	game = _scry("to_bottom", [1, 2, 3])
	game.engine.interrupts = true
	game.order.put(3, false, 0)
	game.order.turn(1)
	await game.confirm_order()
	_check(not game.order.is_on() and game.my_turn_to_choose(), "something else that is asked gets an answer")
	await game.choose(game.state.decision.options[0])
	_check(game.order.kind == "order_top" and game.order.top == [3, 2], "the order is forgotten in between: %s" % [game.order.top])

	game = _scry("order_top", [5, 6, 7])
	_check(game.order.is_on() and not game.order.has_two_sides() and not game.order.to_the_bottom and "Top of your library" in Wording.order_sides(game.order, ""), "cards cannot go back in any order")
	game.order.turn(7)
	game.order.put(5, true, 0)
	_check(game.order.top == [7, 5, 6], "a click does not put a card first: %s" % [game.order.top])
	await game.confirm_order()
	_check(game.engine.library == [7, 5, 6], "the cards go back in another order: %s" % [game.engine.library])

	game = _scry({"order_top": {"bottom": true}}, [5, 6, 7])
	_check(game.order.is_on() and game.order.to_the_bottom and Wording.order_sides(game.order, "") == PackedStringArray(["Bottom of your library"]) and Wording.order_place(game.order, 0, 3, false, true) == "Highest", "says that they go to the bottom")
	game.order.turn(7)
	await game.confirm_order()
	_check(game.engine.library == [7, 5, 6], "the last one that the engine hears of lies highest at the bottom, too: %s" % [game.engine.library])

	var hand := _scry("to_bottom", [1, 2])
	hand.engine.state.view.looking_at = []
	hand = TableGame.new(hand.engine, hand.setup)
	_check(not hand.order.is_on(), "cards from a hand are put into order like those of a library")
	await _test_order_view()


## After a mulligan: nothing is told to the engine before the player ends it, and every card can be taken back until then.
func _test_mulligan() -> void:
	_check(MulliganPlan.cost_of(0, 2, "modern") == 0 and MulliganPlan.cost_of(2, 2, "modern") == 2, "with two players every mulligan costs a card")
	_check(MulliganPlan.cost_of(1, 4, "commander") == 0 and MulliganPlan.cost_of(3, 4, "commander") == 2 and MulliganPlan.cost_of(1, 2, "brawl") == 0, "the first one is free with more players, and in Brawl")
	if not ClassDB.class_exists("RulesEngine"):
		return
	for players: int in [2, 4]:
		for taken: int in [0, 1, 2, 3]:
			var game := _new_game(players)
			await game.run()
			for i in taken:
				await game.choose(game._find(game.state.decision.options, "mulligan"))
			var cost := maxi(0, taken - int(players > 2))
			var about := "%d mulligans with %d players" % [taken, players]
			_check(game.mulligan.need == cost and not game.mulligan.is_on(), about + " cost %d" % game.mulligan.need)
			var hand: Array = game.state.view.hand.map(func(c: Dictionary) -> int: return c.id)
			_check(hand.size() == 7, about + " give another hand")
			game.mulligan.keep()
			_check(game.mulligan.is_on() == (cost > 0) and TableGame.kind_of(game.state.decision) == "mulligan", about + ": the engine hears too early that the hand is kept")
			if not cost:
				continue
			var plan := game.mulligan
			_check(not plan.is_done() and hand.all(plan.can), about + ": not every card can be chosen")
			await game.end_mulligan()
			_check(game.mulligan.is_on() and game.state.view.hand.size() == 7, about + ": ends without all cards chosen")
			for id: int in hand.slice(0, cost):
				plan.click(id)
			_check(plan.is_done() and ("again" in Wording.question(game)), about + ": " + Wording.question(game))
			plan.click(hand[0])
			_check(not plan.is_done() and hand[0] not in plan.chosen, about + ": a card cannot be taken back")
			plan.click(hand[6])
			plan.click(hand[5])
			_check(plan.is_done() and plan.chosen[-1] == (hand[5] if cost == 1 else hand[6]), about + ": one card too many is chosen, or the only one cannot be changed: %s" % [plan.chosen])
			plan.go_back()
			_check(not plan.is_on() and plan.chosen.is_empty() and game._find(game.state.decision.options, "mulligan") != null, about + ": no way back to another mulligan")
			plan.keep()
			for id: int in hand.slice(7 - cost):
				plan.click(id)
			await game.end_mulligan()
			var left: Array = game.state.view.hand.map(func(c: Dictionary) -> int: return c.id)
			_check(not game.mulligan.is_on() and game.problem == "" and left.slice(0, 7 - cost) == hand.slice(0, 7 - cost) and hand.slice(7 - cost).all(func(id: int) -> bool: return id not in left), about + ": other cards are gone: %s of %s %s" % [left, hand, game.problem])
	# A game from the disk can be in the middle of it: then the rest is chosen in the same way.
	var late := _new_game(2)
	await late.run()
	for i in 3:
		await late.choose(late._find(late.state.decision.options, "mulligan"))
	await late.choose(late._find(late.state.decision.options, "keep"))
	_check(late.mulligan.is_on() and late.mulligan.need == 3 and not late.mulligan.can_go_back, "three cards are missing after three mulligans: %d" % late.mulligan.need)
	await late.choose(late.state.decision.options[0])
	_check(late.mulligan.is_on() and late.mulligan.need == 2, "two are left of them: %d" % late.mulligan.need)
	var gone: Array = late.state.view.hand.map(func(c: Dictionary) -> int: return c.id).filter(late.mulligan.can).slice(0, 2)
	gone.map(late.mulligan.click)
	await late.end_mulligan()
	_check(not late.mulligan.is_on() and late.problem == "" and not late.state.view.hand.any(func(c: Dictionary) -> bool: return c.id in gone), "and then the game begins: " + late.problem)


func _new_game(players: int) -> TableGame:
	var engine: RefCounted = ClassDB.instantiate("RulesEngine")
	var pack: CardPack3D = CardPack3D.all()[0]
	pack.load_into(engine)
	var list := ""
	for format: Dictionary in engine.formats():
		if format.id == "sixty_card":
			list = pack.decks_for(format, engine).values()[0]
	var deck: Variant = engine.parse_deck(list)
	var seats := range(players).map(func(i: int) -> Dictionary: return {"name": "Ann", "deck": deck} if i == 0 else {"name": "Bot %d" % i, "deck": deck, "bot": "rules"})
	_check(engine.start({"format": "open", "seed": 4, "seats": seats}), engine.problem)
	return TableGame.new(engine, {"format": "open", "seats": seats, "delay": 0.0})


func _test_order_view() -> void:
	Style.theme()
	for size: Vector2i in [Vector2i(1600, 900), Vector2i(1600, 1780)]:
		for many: int in [1, 2, 3, 7, 30]:
			for kind: String in ["to_bottom", "order_top"]:
				var screen := SubViewport.new()
				screen.size = size
				root.add_child(screen)
				var hud: Hud = load("res://view/hud.tscn").instantiate()
				hud.faces = CardFaces.new()
				screen.add_child(hud)
				var ids: Array[int] = []
				ids.assign(range(1, many + 1))
				var game := _scry(kind, ids)
				var cards := {}
				for id: int in ids:
					cards[id] = {}
				hud._show_order(game, cards)
				await _look_inside(hud._order, size)
				# It comes closer while it appears.
				hud._order.scale = Vector2.ONE
				_check(hud._order.get_global_rect().end.x < size.x - TableLayout.QUESTION + 1, "the cards lie over the question: %s" % hud._order.get_global_rect())
				_check(hud.buttons().size() >= many + 1, "a player without a mouse does not find all the cards")
				screen.free()

	var hud: Hud = load("res://view/hud.tscn").instantiate()
	hud.faces = CardFaces.new()
	root.add_child(hud)
	var game := _scry("to_bottom", [1, 2, 3])
	game.state.view.players = [{"lost": false}, {"lost": false}]
	hud._fight = game
	hud._show_order(game, {1: {}, 2: {}, 3: {}})
	await process_frame
	var order := hud._order
	var middle := func(id: int) -> Vector2: return order._goal(id) + OrderView.CARD / 2
	var hold := func(id: int, from: Vector2, to: Vector2) -> void:
		# The cards are still on their way from the last time.
		for one: int in order._cards:
			order._cards[one].position = order._goal(one)
		for down: bool in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = (from if down else to) - order._cards[id].position
			if down:
				order._on_card_input(e, id)
				var move := InputEventMouseMotion.new()
				move.position = to - order._cards[id].position
				order._on_card_input(move, id)
			else:
				order._on_card_input(e, id)
				# The button says that it was pressed after every drag.
				order._cards[id].pressed.emit()
	hold.call(3, middle.call(3), middle.call(1) - Vector2(20, 0))
	_check(game.order.top == [3, 1, 2], "a card is not dragged to the front: %s" % [game.order.top])
	await process_frame
	hold.call(1, middle.call(1), order._sides[1].position + Vector2(90, 120))
	_check(game.order.top == [3, 2] and game.order.away == [1], "a card is not dragged to the bottom: %s" % [game.order.away])
	await process_frame
	hold.call(2, middle.call(2), middle.call(2) + Vector2(3, 0))
	_check(game.order.away == [1, 2], "a small movement is no click: %s" % [game.order.away])
	await process_frame
	hold.call(2, middle.call(2), middle.call(3))
	_check(game.order.top.size() == 2 and game.order.away == [1], "a card is not dragged back: %s" % [game.order.top])
	hud.back()
	_check(not order.visible and hud._main != null and hud._menu == null, "the cards do not go out of the way")
	hud.press_main()
	_check(order.visible and hud._order == order, "the cards do not come back")
	var confirmed := [0]
	hud.order_confirmed.connect(func() -> void: confirmed[0] += 1)
	hud.press_main()
	_check(confirmed == [1], "the space bar does not confirm the order")
	await game.confirm_order()
	hud._show_order(game, {})
	_check(hud._order == null, "the cards stay although the question is answered")
	hud.queue_free()
	await process_frame


# ---- Signs and saves ----

func _test_signs() -> void:
	_check(Signs.text("no signs") == "no signs", "changes plain text")
	var text := Signs.text("Pay {2}{R/G} or {T}.")
	_check(text.length() == "Pay ".length() + 2 + " or ".length() + 1 + 1 and not "{" in text, "signs are missing: " + text)
	_check(Signs.text("{R}") == Signs.text("{R}") and Signs.text("{R}") != Signs.text("{G}"), "signs are mixed up")
	_check(Signs.text("{not a sign}") == "{not a sign}", "changes other brackets")
	_check(CardBook.worth("{2}{G}{G}") == 4 and CardBook.worth("{X}{R}") == 1 and CardBook.worth(null) == 0, "counts mana wrong")


## Answers like Scryfall, with drawings that are made up here.
class AnsweringSymbols extends ManaSymbols:
	var asked := 0
	## After so many answers there is no connection any more.
	var ends := 1000
	func _request(address: String, _body := "") -> Array:
		asked += 1
		var silent := asked > ends
		await get_tree().process_frame
		if silent:
			return [0, PackedByteArray()]
		if address == LIST:
			var all := [["{R}", "R"], ["{W/U}", "WU"], ["{E}", "E"], ["{T}", "T"]].map(func(one: Array) -> Dictionary: return {"symbol": one[0], "svg_uri": PLACE + "card-symbols/%s.svg" % one[1], "funny": false})
			return [200, JSON.stringify({"data": all + [{"symbol": "{HW}", "svg_uri": PLACE + "HW.svg", "funny": true}, {"symbol": "{X}", "svg_uri": "https://example.com/X.svg", "funny": false}]}).to_utf8_buffer()]
		if address.ends_with("T.svg"):
			return [404, PackedByteArray()]
		# The sign for energy has no circle.
		var circle := "" if address.ends_with("E.svg") else "<circle fill='#ff0000' cx='50' cy='50' r='50'/>"
		return [200, ("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100'>%s<path d='M40 30h20v40h-20z' fill='#000'/></svg>" % circle).to_utf8_buffer()]


## The official signs take the place of ours, with real cards and when all of them have come.
func _test_mana_symbols() -> void:
	var usual := Pictures.folder
	Pictures.folder = "user://test-pictures"
	var clean := func() -> void:
		for file in DirAccess.get_files_at(ManaSymbols.folder()) if DirAccess.dir_exists_absolute(ManaSymbols.folder()) else PackedStringArray():
			DirAccess.remove_absolute(ManaSymbols.folder().path_join(file))
		DirAccess.remove_absolute(ManaSymbols.folder())
	clean.call()
	var came := [0]
	var symbols := AnsweringSymbols.new()
	symbols.ends = 3
	symbols.came.connect(func() -> void: came[0] += 1)
	root.add_child(symbols)
	while symbols._busy:
		await process_frame
	_check(came == [0] and ManaSymbols.files().is_empty(), "shows only a part of the signs: %s" % ManaSymbols.files())
	symbols.ends = 1000
	symbols.want()
	while symbols._busy:
		await process_frame
	var files := ManaSymbols.files()
	_check(came == [1] and files.size() == 3 and files.has_all(["R", "W/U", "E"]), "other signs than there are: %s" % files)
	var asked := symbols.asked
	symbols.want()
	_check(not symbols._busy and symbols.asked == asked, "asks twice")
	symbols.free()

	var text := Signs.text("{R}{U/W}{E}{T}")
	var ours := Signs.picture("R")
	var tap := Signs.picture("T").get_data()
	var mark := Signs.mark("R", 32)
	var edition := Signs.edition
	Signs.use(files)
	Signs.use(files)
	_check(Signs.edition == edition + 1 and Signs.text("{R}{U/W}{E}{T}") == text, "what was written has to be written again")
	_check(Signs.picture("R").get_pixel(20, 64).is_equal_approx(Color.RED) and Signs.picture("R").get_pixel(64, 64).get_luminance() < 0.1, "it is not the official sign")
	_check(Signs.picture("U/W").get_pixel(20, 64).is_equal_approx(Color.RED) and Signs.picture("W/U").get_data() == Signs.picture("U/W").get_data(), "the other way round it is another sign")
	_check(Signs.picture("E").get_pixel(20, 64).is_equal_approx(Signs.PAINTS.E) and Signs.picture("E").get_pixel(64, 64).get_luminance() < 0.1, "the sign for energy has nothing behind it")
	_check(Signs.picture("T").get_data() == tap, "a sign that did not come is not ours")
	var official := Signs.mark("R", 32)
	_check(official.get_size() == Vector2i(32, 32) and official.get_pixel(16, 16).r > 0.9 and official.get_pixel(16, 3).r > 0.9 and official.get_pixel(2, 16).r < 0.1 and official.get_pixel(0, 0).r < 0.1, "the shape on a marble is wrong")
	FileAccess.open(files.R, FileAccess.WRITE).store_string("no drawing")
	_check(Signs.picture("R").get_data() == ours.get_data() and Signs.mark("R", 32).get_data() == mark.get_data(), "a broken file shows nothing")
	DirAccess.remove_absolute(files.R)
	_check(ManaSymbols.files().is_empty(), "a file is missing")
	Signs.use({})
	_check(Signs.picture("E").get_size() == Vector2i(Signs.SIZE, Signs.SIZE), "the made-up cards keep the official signs")
	clean.call()
	DirAccess.remove_absolute(Pictures.folder)
	Pictures.folder = usual


func _test_saves() -> void:
	Saves.folder = "user://test-saves"
	var pack := CardPack3D.new()
	pack.name = "Some cards"
	var wish := {"setup": {"seed": 9007199254740993, "seats": [{"name": "Ann", "deck": {"main": [["Forest", 24]]}}]}, "pack": pack, "sitting": [2, 0] as Array[int]}
	_check(Saves.write("one", wish, "the record", "Turn 3", [[3, 1000], [9, 1005]], {"a key": {"answer": "yes", "ways": ["yes", "no"], "name": "A card", "text": ""}}), "cannot write")
	var back := Saves.read("one")
	_check(back.get("setup") == wish.setup and back.get("sitting") == [2, 0] and back.get("record") == "the record", "comes back different: %s" % back)
	_check(typeof(back.setup.seats[0].deck.main[0][1]) == TYPE_INT, "whole numbers are no longer whole")
	FileAccess.open(Saves.folder.path_join("other.json"), FileAccess.WRITE).store_string("{\"version\": 1}")
	_check(Saves.list().size() == 1, "another file counts as a game")
	_check(back.times == [[3, 1000], [9, 1005]], "the journal loses its times: %s" % [back.times])
	_check(back.seen == {} and Saves.write("one", wish, "the record", "Turn 3", [], {}, {50: ["Zap", 2, 0], 7: ["", null, 1]}), "cannot write what was seen")
	var seen: Dictionary = Saves.read("one").seen
	_check(seen == {50: ["Zap", 2, 0], 7: ["", null, 1]} and typeof(seen.keys()[0]) == TYPE_INT and typeof(seen[50][1]) == TYPE_INT, "what the journal saw comes back different: %s" % [seen])
	_check(Journal.new(null, [], seen).seen == seen, "the journal does not take it back")
	Saves.write("one", wish, "the record", "Turn 3", [], {}, {}, {"name": "Ox", "card": 5, "power": 2, "toughness": 4, "seat": 1})
	_check(back.biggest == {} and Saves.read("one").biggest == {"name": "Ox", "card": 5, "power": 2, "toughness": 4, "seat": 1}, "the biggest creature comes back different")
	var times := [[3, 1000]]
	for round in 3:
		Saves.write_aside("one", wish, "record %d" % round, "Turn 4", times)
		# The game goes on while it is written.
		times.append([4 + round, 2000])
	var aside := Saves.read("one")
	_check(aside.record == "record 2" and aside.times == [[3, 1000], [4, 2000], [5, 2000]], "what is written aside is not what was there: %s" % [aside])
	var first: int = wish.setup.seed
	Saves.write_aside("one", wish, "the record", "Turn 4")
	wish.setup.seed = 5
	_check(Saves.read("one").setup.seed == first, "a game that is written aside gets the seed of the next one")
	wish.setup.seed = first
	Saves.write_aside("gone", wish, "the record", "Turn 4")
	Saves.remove("gone")
	_check(Saves.read("gone").is_empty(), "a game comes back after it was removed")
	var answers := Answers.new()
	answers.read(back.answers)
	_check(answers.of("a key") == "yes", "a saved game forgets the answers to triggers")
	for nonsense: Variant in [null, 3, [], {"a": 1}, {"a": {"answer": "maybe", "ways": [], "name": "", "text": ""}}, {3: {}}]:
		answers = Answers.new()
		answers.read(nonsense)
		_check(answers.all.is_empty(), "takes this for answers: %s" % [nonsense])
	for file in DirAccess.get_files_at(Saves.folder):
		DirAccess.remove_absolute(Saves.folder.path_join(file))
	DirAccess.remove_absolute(Saves.folder)


# ---- The screens ----

func _test_keys() -> void:
	for one: Array in [["table_next", KEY_RIGHT], ["table_previous", KEY_LEFT], ["table_use", KEY_ENTER], ["table_main", KEY_SPACE], ["table_back", KEY_ESCAPE], ["view_home", KEY_1], ["view_above", KEY_2], ["full_control", KEY_F], ["full_screen", KEY_F11], ["pass_on", KEY_ENTER], ["undo", KEY_Z], ["show_phases", KEY_L], ["quick_tap", KEY_T]]:
		var e := InputEventKey.new()
		e.physical_keycode = one[1]
		e.pressed = true
		_check(e.is_action_pressed(one[0]), "%s is on its key" % one[0])


const OPTIONS := {"stops": "useful", "end_turn": true, "explain": true, "auto_pay": true, "order_triggers": true, "phases": true, "delay": 0.5, "master": 1.0, "background": true, "sound": 1.0, "room": 1.0, "music": 1.0, "effects": true, "reactions": true, "large_spells": true, "entrances": true, "lands_grow": true, "quality": "high", "graphics": {}, "toward_me": true, "begins_with": "essential", "calm": true, "full": false, "microphone": false}


## Every part of a screen has to be inside of it, whatever its shape. What scrolls may be longer.
func _test_screens() -> void:
	Style.theme()
	for size: Vector2i in [Vector2i(1600, 900), Vector2i(2150, 900), Vector2i(1600, 1200), Vector2i(1600, 1780)]:
		var screen := SubViewport.new()
		screen.size = size
		root.add_child(screen)
		var start: StartScreen = load("res://view/start_screen.tscn").instantiate()
		start.engine = ClassDB.instantiate("RulesEngine")
		start.look = Look.new()
		start.looks = [start.look]
		start.online = OnlineClient.new()
		start.add_child(start.online)
		start.options = OPTIONS.duplicate()
		screen.add_child(start)
		start._show_options(start.get_node("%Options"))
		await _look_inside(start, size)
		_check(screen.gui_get_focus_owner() != null, "a gamepad finds something on the start screen")
		start.free()
		var hud: Hud = load("res://view/hud.tscn").instantiate()
		hud.game_settings = OPTIONS.duplicate()
		hud.by_keys = true
		screen.add_child(hud)
		hud.offer_stops(_game("upkeep", 0, "priority", ["pass"]))
		hud.back()
		await _look_inside(hud, size)
		_check(screen.gui_get_focus_owner() != null, "a gamepad finds something in the menu of the game")
		for name: String in GameMenu.PAGES:
			(hud._menu as GameMenu).turn_to(name)
			await _look_inside(hud, size)
			_check(hud._menu.pages[name].is_ancestor_of(screen.gui_get_focus_owner()), "and something on the page %s" % name)
			_check(not (hud._menu.get_node("%Scroll") as ScrollContainer).get_v_scroll_bar().visible, "the page %s does not scroll on a screen of %s" % [name, size])
		var question: Control = hud.get_node("Root/Prompt")
		_check(is_equal_approx(size.x - question.position.x, TableLayout.QUESTION - 6), "TableLayout knows how wide the question is")
		_check(hud._phases.get_child_count() == Hud.PHASES.size() + 1, "every step of a turn has its button")
		screen.free()


## The button that starts the game is always there, with everything that the start screen can offer above it.
func _test_room_to_start() -> void:
	for size: Vector2i in [Vector2i(1600, 900), Vector2i(1612, 675)]:
		var screen := SubViewport.new()
		screen.size = size
		root.add_child(screen)
		var start: StartScreen = load("res://view/start_screen.tscn").instantiate()
		start.engine = ClassDB.instantiate("RulesEngine")
		start.look = Look.new()
		start.looks = [start.look]
		for one in start.look.characters():
			start.portraits.append(Portraits.framed(null, one.color))
		start.options = OPTIONS.duplicate()
		start.online = OnlineClient.new()
		start.add_child(start.online)
		screen.add_child(start)
		start.get_node("%GoOn").show()
		start.get_node("%InDeck").text = "24 creatures, 14 other spells, 22 lands"
		start.get_node("%Credits").text += "\nand one more line"
		for i in 4:
			start._shown.add_child(Style.card_picture(StartScreen.DECK_PICTURE))
		await _look_inside(start, size)
		_check(not _scrolls(start._start) and start._start.is_visible_in_tree(), "the button that starts the game does not scroll away")
		var bar: ScrollBar = start.get_node("%Scroll").get_v_scroll_bar()
		_check(bar.visible == (size.y < 900), "with a game to go on with, everything fits on a screen of %s: %s of %s" % [size, bar.max_value, bar.page])
		var rows := {}
		for one: Control in start.get_node("%Who").get_children():
			rows[one.position.y] = true
		_check(start.look.characters().size() == 4 and rows.size() == 1, "four characters sit in one row on a screen of %s" % size)
		await _sit_in_a_room(start, size)
		start.free()

		var menu: GameMenu = load("res://view/game_menu.tscn").instantiate()
		screen.add_child(menu)
		menu.open(OPTIONS.duplicate(), false)
		await _look_inside(menu, size)
		_check(not _scrolls(menu.get_node("%Leave")), "the menu of the game keeps its buttons on a screen of %s" % size)
		screen.free()


## The start screen shows the room that the player sits in, as a guest and as the host of a full one. The large button stays
## on the screen, and when the room is gone, nothing of it stays.
func _sit_in_a_room(start: StartScreen, size: Vector2i) -> void:
	var client := start.online
	var panel: Control = start.get_node("Root/Panel")
	var wide := panel.size.x
	var bar: ScrollBar = start.get_node("%Scroll").get_v_scroll_bar()
	var look_at_it := func(what: String) -> void:
		for i in 4:
			await process_frame
		_check(panel.size.x == wide and Rect2(Vector2.ZERO, size).encloses(panel.get_global_rect()), "%s is on a screen of %s: %s" % [what, size, panel.get_global_rect()])
	start._change("friends", true)
	await look_at_it.call("the way to friends")
	_check(start._ways.is_visible_in_tree() and not start._start.is_visible_in_tree() and not start.get_node("%Deck").visible, "only what is about friends")
	# On a lower one it may scroll. That depends on the font of the system.
	_check(not bar.visible or size.y < 900, "which fits on a screen of %s: %s of %s" % [size, bar.max_value, bar.page])
	var person := {"kind": "player", "name": "A friend with a name of many words", "ready": false, "connected": true, "figure": "", "deck": {"name": "A deck with a name of many words as well", "cards": 100}}
	var room := {"room": "ABC234", "phase": "over", "game": 1, "you": 1, "host": 0, "options": {"format": "commander"}, "seats": [person, person.merged({"name": "Ann"}, true), {"kind": "free"}]}
	client.seat = 1
	client._token = "nobody knows"
	client._address = "ws://table.example.org/play"
	client.room = room
	client.chat.assign([{"who": person.name, "text": "many words ".repeat(20)}, {"who": "Ann", "text": "Hello"}])
	client.status = OnlineClient.Status.SEATED
	await look_at_it.call("the room of a friend")
	var foot: OnlineRoom = start._room
	_check(start.wish.format == "commander" and not start.get_node("%FormatRow").visible and foot._intro.is_visible_in_tree() and "Commander" in foot._intro.text, "a guest reads the rules: " + foot._intro.text)
	_check(foot._main.text == "I am ready" and not foot._main.disabled and not _scrolls(foot._main), "and can be ready")
	# Everybody of a full table, with Ann as the host.
	client.room = room.merged({"host": 1, "seats": [person, person.merged({"name": "Ann"}, true), person, {"kind": "bot", "name": "Sky", "figure": "sky", "deck": {"name": "", "cards": 100}}, person.merged({"connected": false}), person]}, true)
	client.room_changed.emit(client.room)
	await look_at_it.call("a full table")
	_check(start.get_node("%Title").text == "Ann's table" and foot._copy.is_visible_in_tree() and foot._main.disabled and not _scrolls(foot._main), "the host waits for the others: " + foot._main.text)
	_check(start.sitting_now().size() == 6 and not foot._add_bot.is_visible_in_tree() and not start._side.visible, "all of them are at the table")
	client.status = OnlineClient.Status.OFF
	await look_at_it.call("the way to another room")
	_check(start._ways.is_visible_in_tree() and not start._room.is_visible_in_tree() and start.get_node("%Title").text == StartScreen.NAME and start.sitting_now() == [start.wish.who], "nothing stays of a room that ends meanwhile")
	start._change("friends", false)
	_check(start._start.is_visible_in_tree() and start.get_node("%FormatRow").visible, "and a game alone is possible")


## The format decides which decks are offered, and the player says which card leads their own list.
## A message of a server is the same with the fast reader and without it, also for programs that do not have one.
func _test_messages() -> void:
	var texts := [
		'{"type":"update","seat":1,"names":["Ann","Bo"],"view":{"battlefield":[{"id":7,"now":{"power":2,"name":"Ä \\"x\\""},"tapped":false}],"half":0.5,"none":null}}',
		'{"type":"record","record":{"seed":9007199254740993,"list":[1,2]}}', '{"type":"said","text":"}{"}', '{"type":3}', '[1]', 'x', '',
		# More names than a reader keeps, and one that is too long for that.
		'{"type":"said",%s,"%s":1,"field 2900":2}' % [",".join(range(1500).map(func(i: int) -> String: return '"field %d":%d' % [i, i])), "long".repeat(30)],
	]
	var reader: RefCounted = ClassDB.instantiate("MessageReader")
	for text: String in texts:
		var plain := text.to_utf8_buffer()
		var slow := OnlineMessage.read(plain, true)
		_check(var_to_str(slow) == var_to_str(OnlineMessage.read(plain, true, reader)), "the two ways to read a message differ: %s" % text)
		_check(slow.is_empty() == (not text.begins_with("{\"type\":\"")), "reads %s as %s" % [text, slow])
		_check(OnlineMessage.read(plain.compress(FileAccess.COMPRESSION_GZIP), false) == slow or not plain, "a packed message is different: %s" % text)
	_check(OnlineMessage.read(texts[1].to_utf8_buffer(), true).record == '{"seed":9007199254740993,"list":[1,2]}', "a record gets round numbers")


func _test_formats() -> void:
	var start: StartScreen = load("res://view/start_screen.tscn").instantiate()
	start.engine = ClassDB.instantiate("RulesEngine")
	start.look = Look.new()
	start.looks = [start.look]
	start.online = OnlineClient.new()
	start.add_child(start.online)
	# As the table does it, but without pictures.
	var faces := CardFaces.new()
	start.add_child(faces)
	var books := []
	start.faces_of = func(pack: CardPack3D) -> CardFaces:
		pack.load_into(start.engine)
		# A Callable does not keep its object alive.
		books.append(CardBook.new(start.engine))
		faces.definition = books[-1].definition
		return faces
	root.add_child(start)
	var rules: OptionButton = start.get_node("%Rules")
	_check(rules.is_visible_in_tree(), "the format is among the first choices")
	var choose := func(id: String) -> void:
		for i: int in start._formats.size():
			if start._formats[i].id == id:
				rules.select(i)
				rules.item_selected.emit(i)
	start._change("opponents", 5)
	for id: String in ["standard", "modern", "brawl", "oathbreaker"]:
		choose.call(id)
		_check(start.wish.format == id and start.wish.opponents == 5 and start._ready_made.size() >= 3, "%s with ready decks for six players" % id)
	_check(StartScreen.in_words(start.format_called("brawl")) == "100 cards with the commander, one of each, 25 life, or 30 with more than two players, 2 to 6 players", "Brawl in words: " + StartScreen.in_words(start.format_called("brawl")))
	# The sets and bans of a format.
	choose.call("modern")
	var wrong := PackedStringArray()
	start._deck("52 Forest\n4 Mental Misstep\n4 Counterspell\n4 Black Lotus", "Ann", wrong)
	_check(wrong == PackedStringArray(["Ann: Black Lotus is not part of this format", "Ann: Mental Misstep is banned"]), "what Modern does not allow: %s" % [wrong])
	# The original cards have other formats.
	start._change("pack", 1)
	_check(start.format_called("modern").is_empty() and start.wish.format == start._formats[0].id and start.wish.deck in start._ready_made, "no Modern without real cards")
	# A room decides about both.
	start._play_in("modern", true, 0)
	_check(start.wish.pack == 0 and start.wish.format == "modern", "the cards of the server")
	start._play_in("", true)
	_check(start.wish.format == "modern", "the player's own choice again")
	for pack in start._packs.size():
		start._change("pack", pack)
		choose.call("sixty_card")
		var plain: Array = start._decks
		choose.call("commander")
		_check(start._decks.size() >= 4 and not start._decks.any(func(one: String) -> bool: return one in plain), "Commander has decks of its own")
		_check(start.wish.deck in start._decks and not start.get_node("%LeaderRow").visible, "one of them is chosen")
		for named: String in start._decks:
			var problems := PackedStringArray()
			var deck := start._deck(start._lists[named], named, problems)
			_check(problems.is_empty() and deck.commanders.size() == 1, "%s" % problems)
			_check(start._with_leader(start._lists[named], "") == start._lists[named] or start._read(start._with_leader(start._lists[named], "")).commanders == deck.commanders, "the commander of %s stays" % named)
	start._change("pack", 0)
	# A list that does not say who leads it. The one that fits the other cards comes first.
	var leader: OptionButton = start.get_node("%Leader")
	start.wish.list = "1 Llanowar Elves\n1 Ezuri, Renegade Leader\n96 Mountain\n1 Krenko, Mob Boss\n1 Ajani, Caller of the Pride"
	start._change("deck", StartScreen.OWN)
	var offered := range(leader.item_count).map(leader.get_item_text)
	_check(start.get_node("%LeaderRow").visible and offered == ["Krenko, Mob Boss", "Ezuri, Renegade Leader"], "who can lead the list: %s" % [offered])
	_check(start.own_deck().begins_with("Commander\n1 Krenko, Mob Boss\n\nDeck\n1 Llanowar Elves\n1 Ezuri, Renegade Leader\n96 Mountain\n1 Ajani"), "the likeliest one leads")
	leader.select(1)
	leader.item_selected.emit(1)
	_check(start._read(start.own_deck()).commanders == ["Ezuri, Renegade Leader"], "the player chose another one")
	# What the list says counts, until the player says something else.
	start.wish.leader = ""
	start.wish.list = "Commander\n1 Ezuri, Renegade Leader\n\nDeck\n98 Forest\n1 Krenko, Mob Boss"
	start._fill()
	_check(start._read(start.own_deck()).commanders == ["Ezuri, Renegade Leader"], "the list names its commander")
	start.wish.leader = "Krenko, Mob Boss"
	var turned := start._read(start.own_deck())
	_check(turned.commanders == ["Krenko, Mob Boss"] and turned.main == [["Forest", 98], ["Ezuri, Renegade Leader", 1]], "the old commander goes into the deck: %s" % turned)
	start.wish.list = "60 Forest"
	start._fill()
	_check(leader.disabled and start.own_deck() == "60 Forest", "nobody can lead forests")
	# In somebody else's room, their format counts.
	start._play_in("sixty_card", false)
	_check(start.wish.format == "sixty_card" and start.own_deck() == "60 Forest", "the room decides")
	start.free()


## Finding cards, and putting them into a deck.
func _test_card_finder() -> void:
	var engine: RefCounted = ClassDB.instantiate("RulesEngine")
	engine.use_real_cards()
	var deck: Dictionary = engine.import_deck("4 Shock\n20 Mountain").deck
	deck.commanders = []
	DeckBuilder.add(deck, "Shock")
	DeckBuilder.add(deck, "Krenko, Mob Boss")
	_check(DeckBuilder.count(deck, "Shock") == 5 and DeckBuilder.size(deck) == 26, "adds cards: %s" % deck)
	DeckBuilder.lead(deck, "Krenko, Mob Boss")
	_check(deck.commanders == ["Krenko, Mob Boss"] and DeckBuilder.size(deck) == 26, "one of them leads the deck")
	DeckBuilder.lead(deck, "Ezuri, Renegade Leader")
	_check(deck.commanders == ["Ezuri, Renegade Leader"] and DeckBuilder.count(deck, "Krenko, Mob Boss") == 1 and DeckBuilder.size(deck) == 27, "another one does, and the first one stays in the deck")
	DeckBuilder.take(deck, "Ezuri, Renegade Leader")
	DeckBuilder.take(deck, "Krenko, Mob Boss")
	DeckBuilder.take(deck, "Not in it")
	_check(engine.write_deck(deck) == "5 Shock\n20 Mountain\n", "takes them out again: %s" % engine.write_deck(deck))

	for room: Vector2 in [Vector2(860, 700), Vector2(1450, 700), Vector2(400, 300), Vector2(0, 0)]:
		var plan := CardFinder.lay_out(room)
		_check(plan.across >= 1 and plan.down >= 1 and (room.x < 300 or plan.across * (plan.size.x + CardFinder.GAP) <= room.x + CardFinder.GAP + 1 and plan.down * (plan.size.y + CardFinder.GAP) <= room.y + CardFinder.GAP + 1), "the cards have room in %s: %s" % [room, plan])

	var format: Dictionary = engine.formats().filter(func(f: Dictionary) -> bool: return f.id == "commander")[0]
	var finder: CardFinder = load("res://view/card_finder.tscn").instantiate()
	root.add_child(finder)
	finder.size = Vector2(1600, 900)
	var said: Array[String] = []
	finder.list_changed.connect(func(list: String) -> void: said.append(list))
	finder.open(engine, null, format, "About\nName Elves\n\nDeck\n1 Forest", "Elves")
	while not finder._ready_to_search:
		await process_frame
	await process_frame
	var words: LineEdit = finder.get_node("%Words")
	var search := func(text: String) -> Array:
		words.text = text
		finder._find()
		return finder._found.cards.map(func(c: Dictionary) -> String: return c.name)
	_check(finder._found.total > 20000 and finder._room.get_child_count() == finder._per_page and finder._per_page > 5, "all cards are there, one page of them: %s" % finder._per_page)
	var first: Array = search.call("")
	finder._turn(1)
	_check(finder._skip == finder._per_page and finder._found.cards[0].name not in first and not finder.get_node("%Before").disabled, "the next page")
	finder._turn(-1)
	finder._turn(-1)
	_check(finder._skip == 0 and finder._found.cards[0].name == first[0], "and back to the first one, where it stops")
	_check(search.call("llanowar elves")[0] == "Llanowar Elves", "finds a name")
	words.text_submitted.emit(words.text)
	_check(DeckBuilder.count(finder.deck, "Llanowar Elves") == 1 and said[-1] == "About\nName Elves\n\n1 Forest\n1 Llanowar Elves", "Enter adds it, and the deck keeps its name: %s" % said[-1].c_escape())
	await process_frame
	var found: Control = finder._room.get_child(0)
	var plate: Control = found.get_meta("plate") if found.has_meta("plate") else null
	_check(plate and found.get_global_rect().encloses(plate.get_global_rect()), "the number of copies stands on the card: %s on %s" % [plate.get_global_rect() if plate else Rect2(), found.get_global_rect()])
	# Somebody has to lead the deck.
	(finder.get_node("%Leads") as CheckBox).button_pressed = true
	_check(search.call("ezuri")[0].begins_with("Ezuri") and not "Llanowar Elves" in search.call(""), "only cards that can be a commander")
	search.call("Ezuri, Renegade Leader")
	finder._use("Ezuri, Renegade Leader")
	_check(finder.deck.commanders == ["Ezuri, Renegade Leader"] and not (finder.get_node("%Leads") as CheckBox).button_pressed and finder.colors_of_leaders() == ["G"], "a click makes it the commander")
	_check("Shock" not in search.call("shock") and finder.get_node("%Fits").visible, "then only cards in its colours are offered")
	(finder.get_node("%Fits") as CheckBox).button_pressed = false
	_check("Shock" in search.call("shock"), "unless the player wants the others")
	finder._choose_color("R")
	_check(finder.wanted().colors == ["R"] and finder.get_node("%Match").visible and "Shock" in search.call("shock"), "red cards")
	finder._choose_color("")
	_check(finder.wanted().colors == [] and "Shock" not in search.call("shock") and not finder.get_node("%Match").visible, "colourless cards")
	finder._choose_color("")
	(finder.get_node("%Mana") as OptionButton).select(CardFinder.MOST_MANA + 1)
	_check(finder.wanted().min_mana_value == 7 and not finder.wanted().has("max_mana_value"), "for seven mana or more")
	(finder.get_node("%Mana") as OptionButton).select(0)
	for kind in CardFinder.TYPES.size():
		(finder.get_node("%Type") as OptionButton).select(kind)
		search.call("")
		_check(finder._found.total > 200, "there are cards of every type: %s" % CardFinder.TYPES[kind])
	(finder.get_node("%Type") as OptionButton).select(0)
	search.call("nobody has this name")
	_check(finder._found.total == 0 and finder.get_node("%Told").text == "Nothing was found" and finder.get_node("%After").disabled, "says so if there is nothing")
	# In a room, the host chooses another format.
	finder.take_format(engine.formats().filter(func(f: Dictionary) -> bool: return f.id == "open")[0])
	_check(not finder.wanted().has("format") and not finder.wanted().has("identity") and not finder.get_node("%Leads").visible, "the format changes")
	finder._take("Ezuri, Renegade Leader")
	_check(finder.deck.commanders.is_empty() and engine.problem == "", "takes the commander out: %s" % engine.problem)
	finder.free()


## The player's own decks stay on the disk, and everybody at the table can have another one.
func _test_saved_decks() -> void:
	var usual := SavedDecks.folder
	SavedDecks.folder = "user://test-decks"
	for file in DirAccess.get_files_at(SavedDecks.folder) if DirAccess.dir_exists_absolute(SavedDecks.folder) else PackedStringArray():
		DirAccess.remove_absolute(SavedDecks.folder.path_join(file))
	_check(SavedDecks.all().is_empty(), "begins without decks")
	_check(SavedDecks.write("What/is: this?", "sixty_card", "", "60 Forest") and SavedDecks.write("What?is: this/", "sixty_card", "", "60 Island"), "names can have any sign in them")
	_check(SavedDecks.all().map(func(one: Dictionary) -> String: return one.name + one.list) == ["What/is: this?60 Forest", "What?is: this/60 Island"], "both are there: %s" % [SavedDecks.all()])
	_check(SavedDecks.write("what/IS: this?", "open", "", "9 Forest") and SavedDecks.all().size() == 2 and SavedDecks.find("What/is: this?").list == "9 Forest", "the same name takes its place")
	_check(SavedDecks.write("con", "", "", "1 Forest", "What?is: this/") and SavedDecks.all().map(func(one: Dictionary) -> String: return one.name) == ["con", "what/IS: this?"], "gets another name")
	var file := FileAccess.open(SavedDecks.folder.path_join("From a friend.txt"), FileAccess.WRITE)
	file.store_string("4 Shock (M21) 159 *F*\r\n56 Mountain\r\n")
	file.close()
	_check(SavedDecks.find("From a friend").list == "4 Shock (M21) 159 *F*\n56 Mountain" and SavedDecks.find("From a friend").format == "", "reads a list that somebody put there")
	for name: String in ["con", "what/IS: this?"]:
		SavedDecks.remove(name)

	var start: StartScreen = load("res://view/start_screen.tscn").instantiate()
	start.engine = ClassDB.instantiate("RulesEngine")
	start.look = Look.new()
	start.looks = [start.look]
	start.online = OnlineClient.new()
	start.add_child(start.online)
	start.options = OPTIONS.duplicate()
	var faces := CardFaces.new()
	root.add_child(faces)
	var books := []
	start.faces_of = func(pack: CardPack3D) -> CardFaces:
		pack.load_into(start.engine)
		# A Callable does not keep its object alive.
		books.append(CardBook.new(start.engine))
		faces.definition = books[-1].definition
		return faces
	start.wish.merge({"opponents": 3, "list": "1 Krenko, Mob Boss\n99 Mountain", "deck": StartScreen.OWN, "format": "commander"}, true)
	root.add_child(start)
	await process_frame
	var offered := func(list: OptionButton) -> Array: return range(list.item_count).filter(func(i: int) -> bool: return not list.is_item_separator(i)).map(list.get_item_text)
	var choose := func(list: OptionButton, text: String) -> void:
		list.select(range(list.item_count).map(list.get_item_text).find(text))
		list.item_selected.emit(list.selected)
	var mine: OptionButton = start.get_node("%YourDeck")
	var keep: Button = start.get_node("%Keep")
	_check("From a friend" in offered.call(mine) and mine.get_item_metadata(mine.selected) == StartScreen.OWN and start.get_node("%KeepRow").visible and not start.get_node("%SavedRow").visible, "a deck without a format is for every format: %s" % [offered.call(mine)])
	_check(start._ready_list("Saved: From a friend") == "4 Shock\n56 Mountain", "and hands it on without what only the other program knows")
	start.wish.list = "About\nName Goblin party\n\nDeck\n1 Krenko, Mob Boss\n99 Mountain"
	start._fill()
	_check(start.get_node("%DeckName").placeholder_text == "Name (Goblin party)", "takes the name from the list: %s" % start.get_node("%DeckName").placeholder_text)
	# Some cards have no cost, and some are two.
	start.wish.list = "4 Ancestral Vision\n1 Fire\n1 Krenko, Mob Boss\n1 Island"
	start._fill()
	_check(start.get_node("%InDeck").text == "1 creature, 5 other spells, 1 land" and start._shown.get_children().filter(func(one: Node) -> bool: return not one.is_queued_for_deletion()).size() == 3, "says what is in every deck: %s" % start.get_node("%InDeck").text)
	start.wish.list = "1 Krenko, Mob Boss\n99 Mountain"
	start._fill()
	_check(start.get_node("%DeckName").placeholder_text == "Name (Krenko, Mob Boss)", "proposes a name: %s" % start.get_node("%DeckName").placeholder_text)
	keep.pressed.emit()
	_check(start.wish.deck == "Saved: Krenko, Mob Boss" and start.wish.list == "" and start.get_node("%SavedRow").visible and not start.get_node("%OwnList").visible, "saves it, and plays it")
	_check(SavedDecks.find("krenko, mob boss").format == "commander" and start.own_deck() == "Commander\n1 Krenko, Mob Boss\n\nDeck\n99 Mountain" and start.deck_name() == "Krenko, Mob Boss", "with its format and its commander")
	# A second list with the name of the first one.
	choose.call(mine, StartScreen.OWN)
	start.wish.merge({"list": "1 Krenko, Mob Boss\n98 Mountain\n1 Shock", "deck_name": "Krenko, mob boss"}, true)
	start._fill()
	keep.pressed.emit()
	_check(keep.text == StartScreen.REPLACE and SavedDecks.find("Krenko, Mob Boss").list.ends_with("99 Mountain"), "asks before it takes the place of another one")
	start.get_node("%DeckName").text_changed.emit("Goblins")
	keep.pressed.emit()
	_check(start.wish.deck == "Saved: Goblins" and start._shelf.size() == 3, "there are two now")
	# Every opponent has a deck of their own.
	var bots: Array = start._bot_rows.map(func(row: Array) -> OptionButton: return row[1])
	_check(bots.size() == TableShape.MOST - 1 and bots.filter(func(b: OptionButton) -> bool: return b.is_visible_in_tree()).size() == 3, "three opponents, three choices")
	_check(offered.call(bots[0]).slice(0, 2) == [StartScreen.SURPRISE, StartScreen.SAME] and offered.call(bots[0]).slice(-3) == ["From a friend", "Goblins", "Krenko, Mob Boss"], "saved decks are for bots, too: %s" % [offered.call(bots[0])])
	choose.call(bots[1], "Krenko, Mob Boss")
	choose.call(bots[2], StartScreen.SAME)
	_check(start.deck_of(1).ends_with("99 Mountain") and start.deck_of(2).ends_with("1 Shock") and start.deck_of(0) in start._ready_made.map(func(n: String) -> String: return start._lists[n]), "everybody gets what was chosen for them")
	var began := []
	start.begun.connect(func(wish: Dictionary) -> void: began.append(wish.setup.seats))
	start._begin()
	_check(began.size() == 1 and began[0].size() == 4 and began[0][2].deck.main == [["Mountain", 99]] and began[0][3].deck.main == began[0][0].deck.main and began[0][1].deck.main.size() > 20, "the game begins with these decks: %s" % start._problem.text)
	# Changing a deck, and giving it another name.
	choose.call(mine, "Krenko, Mob Boss")
	start.get_node("%ChangeDeck").pressed.emit()
	_check(start.get_node("%OwnList").text.ends_with("99 Mountain") and start.get_node("%DeckName").text == "Krenko, Mob Boss" and keep.text == "Save changes", "a saved deck can be changed")
	start.get_node("%DeckName").text_changed.emit("The boss")
	keep.pressed.emit()
	_check(start._shelf.map(func(one: Dictionary) -> String: return one.name) == ["From a friend", "Goblins", "The boss"] and start._deck_of_bot(1) == "Saved: The boss", "the bot keeps the deck under its new name")
	# What is not saved yet does not get lost without a question.
	choose.call(mine, StartScreen.OWN)
	start.wish.list = "1 Forest"
	choose.call(mine, "Goblins")
	start.get_node("%ChangeDeck").pressed.emit()
	_check(start.wish.deck == "Saved: Goblins" and start.get_node("%ChangeDeck").text == StartScreen.DROP, "asks before a list goes")
	start.get_node("%ChangeDeck").pressed.emit()
	_check(start.wish.deck == StartScreen.OWN and start.wish.changing == "Goblins", "and goes on after that")
	# In another format, the deck still stands there with its own. Choosing it goes back to that.
	choose.call(mine, "Goblins")
	start._take_format(start.format_called("sixty_card"))
	_check(start.wish.deck in start._ready_made and "Goblins (Commander)" in offered.call(mine) and not "Goblins" in offered.call(bots[0]), "a deck of another format: %s" % [offered.call(mine)])
	choose.call(mine, "Goblins (Commander)")
	_check(start.wish.format == "commander" and start.wish.deck == "Saved: Goblins", "brings its format along")
	start._play_in("sixty_card", false)
	choose.call(mine, "Goblins")
	_check(start.wish.format == "sixty_card" and start.wish.deck == "Saved: Goblins", "but not in somebody else's room")
	start._play_in("", true)
	choose.call(mine, "Goblins (Commander)")
	start.get_node("%DeleteDeck").pressed.emit()
	start.get_node("%DeleteDeck").pressed.emit()
	_check(SavedDecks.find("Goblins").is_empty() and start.wish.deck in start._ready_made, "a deck can go")
	start.free()
	faces.free()
	for file_name in DirAccess.get_files_at(SavedDecks.folder):
		DirAccess.remove_absolute(SavedDecks.folder.path_join(file_name))
	DirAccess.remove_absolute(SavedDecks.folder)
	SavedDecks.folder = usual


# ---- Who sits at the table, and what they do there ----

## Everybody who will play has a place on the start screen, however many they are.
func _test_seats() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	main.remember = false
	root.add_child(main)
	while not main.start:
		await process_frame
	var cast: int = main.look.characters().size()
	for who in cast:
		for opponents in range(1, TableShape.MOST):
			main.start.wish.merge({"who": who, "opponents": opponents}, true)
			main._show_choice()
			var here: Array = main._cast.values().filter(func(one: TableCharacter) -> bool: return one.visible)
			_check(here.size() == opponents + 1, "%d opponents: %d characters on the start screen" % [opponents, here.size()])
			for one: TableCharacter in here:
				_check(one.position.length() > Look.HALF, "everybody sits at the table before the game")
				for other: TableCharacter in here:
					_check(one == other or one.position.distance_to(other.position) > 0.59, "nobody sits in somebody else")
			var colors := {}
			for at: int in main.start.sitting_now():
				colors[main.look.about(at).color] = true
			_check(colors.size() == opponents + 1, "two players have the same color, %d opponents" % opponents)
			_check(main._board.shape.players == opponents + 1 and main.rig.shape == main._board.shape, "the table on the start screen is for %d" % (opponents + 1))
	main.start.wish.opponents = 1
	main._settings.delay = 0.0
	main.start._begin()
	for i in 5:
		await process_frame
	main.leave()
	for one: TableCharacter in main._cast.values():
		_check(one.holding == 0 and one.alone and not one.busy, "after a game nobody holds cards")
	for i in 3:
		await process_frame
	main.free()


## A look may have fewer characters than there are seats.
class Few extends Look:
	var count := 1

	func characters() -> Array[Dictionary]:
		return super().slice(0, count)


func _test_few_characters() -> void:
	for count in range(1, 5):
		var look := Few.new()
		look.count = count
		var start := StartScreen.new()
		start.look = look
		start.wish.merge({"who": 0, "opponents": TableShape.MOST - 1}, true)
		var names := []
		var colors := []
		for at in start.sitting_now():
			var named := StartScreen.not_taken(look.about(at).name, names)
			_check(named not in names and look.about(at).color not in colors, "with %d characters %s sits there twice" % [count, named])
			names.append(named)
			colors.append(look.about(at).color)
		start.free()


## Whoever cannot be seen does not cost time, and a laugh does not keep the eyes shut.
func _test_unseen() -> void:
	var one := TableCharacter.pawn(Color.RED)
	one.visible = false
	root.add_child(one)
	_check(not one.is_processing(), "a hidden character rests")
	one.visible = true
	_check(one.is_processing(), "and moves again when it comes back")
	one.feel("happy", 30)
	var shut := 0
	for i in 600:
		one._process(0.02)
		if i % 50 == 0:
			one.feel("happy", 30)
		shut += int(one.laugh() > 0.5)
	_check(shut > 60 and shut < 250, "laughs come and go: %d of 600" % shut)
	one.free()


## Whoever is out takes fright, sinks down, weeps for a while and stays sad.
func _test_sorrow() -> void:
	var one := TableCharacter.pawn(Color.RED)
	root.add_child(one)
	var wait := func(seconds: float) -> void:
		for i in roundi(seconds * 50):
			one._process(0.02)
	var high := func() -> float: return one._head.global_position.y
	wait.call(1)
	var upright: float = high.call()
	one.give_up()
	wait.call(0.3)
	_check(one.fright > 0.9 and one.slump < 0.01 and high.call() > upright, "first comes a fright")
	wait.call(2.2)
	_check(one.fright == 0 and one.slump > 0.95 and one.weeps > 0.9 and high.call() < upright - 0.02, "then it sinks down and weeps: %.2f, %.2f" % [one.slump, one.weeps])
	_check(one.idle.habit == "weep" and one._tears.are_falling() and one._frown.visible and not one._mouth.visible, "with its face in its hands, and with tears")
	for side: Node3D in [one._arm, one._other_arm]:
		_check(side.position.distance_to(one._body.transform * one._head.position) < 0.3, "the hands are at the face: %s" % side.position)
	wait.call(6)
	_check(one.weeps == 0 and one.slump > 0.7 and one.idle.habit == "" and one.idle.pose == "table", "later it only sits there")
	one.feel("happy", 1)
	wait.call(1.5)
	_check(one.feeling == "sad" and one.strength > 0, "what it feels in between passes")
	var wept := false
	for i in 50 * 30:
		one._process(0.02)
		wept = wept or one._tears.are_falling()
		if one.idle.habit:
			_check(false, "whoever is sad finds nothing to do: %s" % one.idle.habit)
			break
	_check(wept, "a last tear falls now and then")
	one.take_heart()
	wait.call(6)
	_check(one.slump == 0 and not one._frown.visible and not one._tears.are_falling() and absf(high.call() - upright) < 0.02, "and it can sit up again")
	one.free()
	one = TableCharacter.pawn(Color.RED)
	root.add_child(one)
	one.idle.begin("stretch")
	one.give_up(true)
	one._process(0.02)
	_check(one.slump > 0.7 and one.fright == 0 and one.weeps == 0 and one.idle.habit == "", "who was out long ago does not do it all again")
	one.go_free()
	_check(not one.beaten and not one.idle.grieves, "nobody takes that along to another table")
	one.free()
	one = TableCharacter.pawn(Color.RED)
	root.add_child(one)
	one.give_up(false, false)
	var moved := 0.0
	for i in 150:
		one._process(0.02)
		moved = maxf(moved, one.fright + one.weeps + absf(one.sob))
	_check(one.slump > 0.7 and moved == 0 and not one._tears and one.idle.habit == "", "without effects it only sinks down")
	one.free()


func _test_idle() -> void:
	var idle := Idle.new()
	# A round body, as measured from a model.
	for i in 400:
		var turn := i * 0.37
		idle.add(Vector3(sin(turn) * 0.16, 0.45 + i * 0.001, cos(turn) * 0.14))
	var temper := {"pace": 1.0, "lively": 1.0}
	for what: String in Idle.POSES.keys() + Idle.HABITS.keys():
		if Idle.POSES.has(what):
			idle.pose = what
		else:
			idle.begin(what)
		idle._next_pose = 100.0
		idle._next_habit = 100.0
		var before := idle.right.at
		var fastest := 0.0
		var turns := [idle.left._turn(), idle.right._turn()]
		var turning := 0.0
		for i in 60 * (roundi(Idle.HABITS[what][1]) + 1 if Idle.HABITS.has(what) else 3):
			idle.step(1.0 / 60, temper, false, false, true, true)
			fastest = maxf(fastest, idle.right.at.distance_to(before) * 60 if i else 0.0)
			before = idle.right.at
			for k in 2:
				var now: Basis = [idle.left, idle.right][k]._turn()
				turning = maxf(turning, rad_to_deg(now.get_rotation_quaternion().angle_to(turns[k].get_rotation_quaternion())) * 60 if i else 0.0)
				turns[k] = now
			for hand: Idle.Hand in [idle.left, idle.right]:
				if not hand.at.is_finite() or not is_equal_approx(hand.along.length(), 1) or not is_equal_approx(hand.out.length(), 1) or hand.at.z > 0.2 and hand.at.y < Look.TABLE_HEIGHT + 0.03:
					_check(false, "%s: a hand is somewhere impossible, %s" % [what, hand.at])
					break
		_check(fastest < 4, "%s: hands do not jump, %.1f m/s" % [what, fastest])
		_check(turning < 700, "%s: hands do not snap around, %d degrees a second" % [what, turning])
		_check(idle.habit == "", "%s ends by itself" % what)
	# Hands that want to go where the body is lie still on it.
	for what: String in Idle.POSES:
		idle.pose = what
		var shaken := 0.0
		for i in 60 * 6:
			var before := [idle.left.at, idle.right.at]
			idle._next_pose = 100.0
			idle._next_habit = 100.0
			idle.step(1.0 / 60, temper, false, false, true, true)
			if i > 60 * 4:
				shaken = maxf(shaken, maxf(idle.left.at.distance_to(before[0]), idle.right.at.distance_to(before[1])) * 60)
		_check(shaken < 0.03, "%s: resting hands do not tremble, %.3f m/s" % [what, shaken])
	# Few pictures per second do not make them swing.
	var hand := Idle.Hand.new()
	var goal := Idle.Hand.new()
	goal.at = Vector3(0.3, 0.7, 0.2)
	goal.along = Vector3.UP
	goal.out = Vector3.BACK
	for i in 30:
		hand.follow(goal, 45, 0.1)
		hand.keep(hand._place, 1)
	_check(hand.at.distance_to(goal.at) < 0.001 and hand.along.dot(goal.along) > 0.999, "a hand arrives with ten pictures per second too")
	idle.begin("doze")
	for i in 60 * 4:
		idle.step(1.0 / 60, temper, false, false, true, true)
	_check(idle.lids > 0.9 and idle.nod > 0.3, "whoever dozes closes their eyes")
	idle.wake()
	for i in 40:
		idle.step(1.0 / 60, temper, false, false, true, true)
	_check(idle.lids < 0.1, "and opens them when something happens")
	var seen := {}
	# What they do is up to chance, so this takes as long as it needs, but not for ever.
	for busy: bool in [false, true]:
		for i in 60 * (200 if busy else 3000):
			if not busy and seen.size() == Idle.ONE_HANDED.size():
				break
			idle.step(1.0 / 60, temper, true, busy, true, false)
			if idle.habit:
				_check(idle.habit in (Idle.THINKING if busy else Idle.ONE_HANDED), "cards leave only one hand free for %s" % idle.habit) if not seen.has(idle.habit) else null
				seen[idle.habit] = true
	_check(seen.size() == Idle.ONE_HANDED.size(), "players find something to do as well: %s" % [seen.keys()])
	idle.step(1.0 / 60, temper, false, false, false, true)
	_check(idle.habit == "", "whoever plays a card or feels something stops")
	idle.likes = {"doze": 1.0}
	for what: String in Idle.HABITS:
		idle.likes.get_or_add(what, 0.0)
	for i in 20:
		_check(idle._pick(Idle.HABITS.keys().reduce(func(all: Dictionary, what: String) -> Dictionary: all[what] = 1.0; return all, {})) == "doze", "a look says what somebody likes to do")


## A left arm that hangs down a little, with fingers. `begin` says where they begin, from the wrist (0) to the tips (1).
func _arm(begin: float) -> Arm:
	var skeleton := Skeleton3D.new()
	var add := func(bone: String, parent: String, at: Vector3) -> void:
		var i := skeleton.add_bone(bone)
		var from := Vector3.ZERO
		if parent:
			skeleton.set_bone_parent(i, skeleton.find_bone(parent))
			from = skeleton.get_bone_global_rest(skeleton.find_bone(parent)).origin
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, at - from))
	add.call("shoulder_L", "", Vector3(0.05, 1, 0))
	add.call("upper_arm_L", "shoulder_L", Vector3(0.15, 1, 0))
	add.call("lower_arm_L", "upper_arm_L", Vector3(0.35, 0.9, 0))
	add.call("hand_L", "lower_arm_L", Vector3(0.53, 0.82, 0.06))
	var way := Vector3(0.18, -0.08, 0.06).normalized()
	for k in 4:
		for j in 3:
			var far := lerpf(begin, 1.0, j / 2.0) * 0.1
			add.call("%s%d_L" % [Arm.FINGERS[k], j + 1], "%s%d_L" % [Arm.FINGERS[k], j] if j else "hand_L", Vector3(0.53, 0.82, 0.06) + way * far + Vector3(0, 0, 0.03 - 0.02 * k))
	for j in 3:
		add.call("thumb%d_L" % (j + 1), "thumb%d_L" % j if j else "hand_L", Vector3(0.53, 0.82, 0.06) + way * 0.015 * (j + 1) + Vector3(0, 0, 0.03 + 0.012 * j))
	skeleton.reset_bone_poses()
	root.add_child(skeleton)
	return Arm.find(skeleton, "_L")


## Wherever a hand goes and however it should turn, the wrist stays one that a body could have.
func _test_arms() -> void:
	for begin: float in [0.6, -0.05]:
		var arm := _arm(begin)
		var about := "fingers from the wrist: " if begin < 0 else "fingers from the knuckles: "
		_check(arm != null and arm.fingers.size() == 4 and arm.palm.x.dot(Vector3(0.18, -0.08, 0.06).normalized()) > 0.95, about + "the hand points where the fingers end")
		var bend := 0.0
		var twist := 0.0
		var missed := 0.0
		for i in 200:
			arm.skeleton.reset_bone_poses()
			var turn := i * 2.4
			var goal := Vector3(0.15, 1, 0) + Vector3(sin(turn), -0.8 + 0.6 * sin(i * 0.7), 1.2 + 0.4 * cos(turn)).normalized() * (0.26 + 0.09 * sin(i * 1.3))
			arm.bring(goal, 1, Basis.from_euler(Vector3(i * 0.9, i * 1.7, i * 0.4)), Vector3(0.7, -0.75, -0.1))
			var at: Array = arm.bones.map(func(b: int) -> Transform3D: return arm.skeleton.get_bone_global_pose(b))
			var way: Vector3 = (at[3].origin - at[2].origin).normalized()
			var hinge: Vector3 = (at[2].origin - at[1].origin).cross(way)
			var easy: Basis = Arm._frame(way, hinge) * arm._built[2]
			bend = maxf(bend, way.angle_to(at[3].basis * arm.palm.x))
			twist = maxf(twist, absf(Arm.twist_of(at[3].basis.orthonormalized() * easy.inverse(), way)))
			missed = maxf(missed, at[3].origin.distance_to(goal))
		_check(missed < 0.03, about + "the hand gets there, but for %.3f m" % missed)
		_check(bend < Arm.BEND + 0.02, about + "no wrist folds, %d degrees" % rad_to_deg(bend))
		_check(twist < Arm.TWIST + 0.02, about + "and none wrings, %d degrees" % rad_to_deg(twist))
		arm.skeleton.free()


## Models with other names for their bones, and fur that never gets too much for the graphics card.
func _test_bodies() -> void:
	for pair: Array in [["LeftHand", "hand_L"], ["RightIndexProximal", "index1_R"], ["Head", "head"], ["ear_L", "ear_L"], ["LeftOver", "LeftOver"]]:
		_check(SkeletonCharacter._short_name(pair[0]) == pair[1], "%s is called %s" % pair)
	for step in Quality.STEPS.fur.size():
		_check(Fur.how_many(step, false) <= 8, "fur has few layers at step %d" % step)
		_check(Fur.how_many(step, true) <= Fur.how_many(step, false), "and not more of them far away")
	_check(Fur.how_many(Quality.PRESETS.low.fur, false) == 0, "low graphics have no fur")


# ---- How a game begins ----

func _test_opening() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	main.remember = false
	main.openings = main.ALWAYS
	root.add_child(main)
	while not main.start:
		for one: TableCharacter in main.find_children("*", "TableCharacter", true, false):
			_check(not one.is_visible_in_tree() or one.position.length() > Look.HALF, "nobody stands in the middle while everything loads")
		await process_frame
	main._settings.delay = 0.0
	main.start._begin()
	var opening := _opening_of(main)
	_check(opening != null and not main.hud.visible, "a game begins with the opening")
	for i in 7:
		await process_frame
		opening._process(0.05)
	_check(main._board.position.y < -0.1, "the island rises")
	# Somebody has just looked up when a key ends it.
	opening._present(1)
	var eyes: Attention = main.view.attention
	eyes._process(0.5)
	var from_there := opening._home_at
	_check(Attention._find(from_there) != null, "what gives a point is not asked")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	opening._input(key)
	await process_frame
	await process_frame
	_begun(main, "a key ends the opening")
	_check(Attention._find(from_there) == null, "what is gone still gives a point")
	for i in 4:
		eyes._process(0.6)
	_check(eyes._minds.all(func(mind: Attention.Mind) -> bool: return mind.left > 0), "after the opening, somebody looks at nothing else any more")
	# As in a game from the disk, which brings its answers to triggers
	main._played.answers = {"a": {"answer": "yes", "ways": ["yes", "no"], "name": "A card", "text": ""}}
	main.play_again()
	_check(main.game.answers.all.is_empty(), "the next game begins with the answers to the triggers of the last one")
	opening = _opening_of(main)
	_check(opening != null, "the next game has an opening too")
	var pictures := 0
	while _opening_of(main) and pictures < 400:
		opening._process(0.05)
		pictures += 1
		await process_frame
	_check(pictures < 400, "the opening ends by itself")
	_begun(main, "after the opening")
	main.leave()
	# The game that was left looks once more whether its pause is over.
	for i in 3:
		await process_frame
	main.free()


## Players are chosen by a click on their character or their life total, and rings show when.
func _test_picking() -> void:
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	main.remember = false
	main.openings = main.NEVER
	root.add_child(main)
	while not main.start:
		await process_frame
	main._settings.delay = 0.0
	main.start.wish.opponents = 3
	main.start._fill()
	main.start._begin()
	while not main.game or not main.game.my_turn_to_choose():
		await process_frame
	var view: TableView = main.view
	var input: TableInput = view._input
	var signs: TargetSigns = view.get_children().filter(func(n: Node) -> bool: return n is TargetSigns)[0]
	var on_screen := func(at: Vector3) -> Vector2: return main.rig.camera.unproject_position(at)
	_check(main.rig.view == CameraRig.ESSENTIAL, "the game does not begin with the essential view")
	# The camera may still be on its way, longer on a busy computer.
	main.rig.go_above(true)
	await _test_plain(main)
	await _test_feelings(main)
	await _test_rope(main)
	await _test_long_play(main)
	await _test_names_and_hand(main)
	for i in 4:
		await physics_frame
	for seat in 4:
		_check(input.seat_at(on_screen.call(view._lives[seat].global_position + Vector3(0, 0.06, 0))) == seat, "the life total of seat %d can be clicked" % seat)
		_check(not view.can_pick(seat), "nobody is chosen while a hand is kept")
		if seat > 0:
			_check(input.seat_at(on_screen.call(view.people[seat].top() - Vector3(0, 0.6, 0))) == seat, "the character of seat %d can be clicked" % seat)
	_check(not view.people[0].visible, "one's own character is not seen from its place")
	_check(range(4).all(input.life_is_seen), "every life total can be seen from one's place")
	input.at = Vector2(-1, -1)
	input._process(0.1)
	_check(range(4).all(func(seat: int) -> bool: return not main.hud._plates[seat].wanted), "so no name is written while nobody points")
	input.at = on_screen.call(view.people[2].top() - Vector3(0, 0.6, 0))
	input._process(0.1)
	_check(range(4).filter(func(seat: int) -> bool: return main.hud._plates[seat].wanted) == [2], "but the name of whoever is under the mouse is")
	input.at = Vector2(-1, -1)
	input._process(0.1)
	# The table tells the card under the mouse, because it then says in words what its letters mean.
	var one: Card3D = view.hand.cards[1]
	input.at = view.hand.point_of(one)
	input._process(0.1)
	view._process(0.01)
	_check(input.hovered == one and view.hand.is_up, "the hand does not go up under the mouse")
	_check(input.hovered and input.hovered.pointed_at and view.cards.values().filter(func(c: Card3D) -> bool: return c.pointed_at).size() == 1, "the card under the mouse does not know it")
	input.at = Vector2(-1, -1)
	input._process(0.1)
	view._process(0.01)
	_check(not view.cards.values().any(func(c: Card3D) -> bool: return c.pointed_at), "a card thinks that the mouse is still on it")
	_test_own_hand(main)
	await _test_shown(main)
	var place: Vector3 = view.people[3].global_position
	view.people[3].global_position = view._lives[3].global_position.lerp(main.rig.camera.global_position, 0.3) - Vector3(0, 0.7, 0)
	for i in 3:
		await physics_frame
	_check(not input.life_is_seen(3), "a character can hide a life total")
	input._process(0.1)
	_check(not main.hud._plates[3].wanted, "for a moment that does not matter")
	input._process(TableInput.UNSEEN)
	_check(main.hud._plates[3].wanted and main.hud._plates[3].get_node("%Life").visible, "but then it is written on the name")
	view.people[3].global_position = place
	for i in 3:
		await physics_frame
	input._process(0.1)
	_check(not main.hud._plates[3].wanted, "until it can be seen again")
	for x in range(0, 1600, 50):
		for y in range(0, 900, 50):
			if input.seat_at(Vector2(x, y)) == 0:
				_check(Vector2(x, y).distance_to(on_screen.call(view._lives[0].global_position)) < 200, "a click beside the life total does not choose oneself: %d, %d" % [x, y])
	var attack := func(who: int, whom: int) -> Dictionary: return {"choice": {"attack": {"attacker": who, "defender": {"player": whom}}}}
	var asked: Dictionary = main.game.state.decision
	main.game.state.decision = {"player": 0, "kind": "declare_attackers", "options": [{"choice": "done"}, attack.call(1, 1), attack.call(1, 2), attack.call(1, 3), attack.call(2, 1)]}
	var plan: FightPlan = main.game.fight
	_check(not range(4).any(view.can_pick), "nobody is clicked before a creature is picked")
	plan.pick(1)
	_check(range(4).filter(view.can_pick) == [1, 2, 3], "whoever can be attacked can be clicked")
	for i in 30:
		signs._process(0.05)
	_check(signs._signs.map(func(one: Node3D) -> bool: return one.visible) == [false, true, true, true], "and has a ring")
	for key: String in ["pass_on", "pass_turn", "undo"]:
		plan.aim({"player": 1})
		var pressed := InputEventAction.new()
		pressed.action = key
		pressed.pressed = true
		main._shortcuts._unhandled_input(pressed)
		_check(main.game.engine.waiting_for() == 0 and plan.is_on() and plan.size() == int(key != "undo"), "Enter does not begin a fight, and Z forgets who attacks: %s" % key)
	plan.pick(1)
	plan.put_back()
	_check(not range(4).any(view.can_pick), "and nobody after it was put back")
	main.game.state.decision = asked
	view._by_player = {0: [{}], 2: [{}]}
	_check(range(4).filter(view.can_pick) == [0, 2], "so can everybody whom a spell can target")
	view._by_player = {}
	for i in 30:
		signs._process(0.05)
	_check(signs._signs.all(func(one: Node3D) -> bool: return not one.visible), "the rings go when the choice is over")
	_test_aiming(main)
	_test_veil(main)
	_test_plays(main)
	main.leave()
	for i in 3:
		await process_frame
	main.free()


## While a spell or ability gets a target, an arrow goes from it to what a click would choose, or else to the mouse.
func _test_aiming(main: Node) -> void:
	var view: TableView = main.view
	var input: TableInput = view._input
	var asked: Dictionary = main.game.state.decision
	var held: Array = view.hand.cards
	var source: Card3D = held[0]
	var to := func(whom: Dictionary) -> Dictionary: return {"index": 0, "text": "", "choice": {"target": whom}}
	_check(view.asks_for() == -1, "nothing gets a target while a hand is kept")
	main.game.state.decision = {"player": 0, "question": "", "kind": {"choose_target": {"source": source.id}}, "options": [to.call({"player": 2}), to.call({"object": held[1].id})]}
	view._sort_options()
	_check(view.asks_for() == source.id, "the one that gets a target: %d" % view.asks_for())
	for whom: Dictionary in [{"player": 2}, {"object": held[1].id}]:
		var there: Vector3 = view._point_of(whom).call()
		input.at = main.rig.camera.unproject_position(there if whom.has("object") else view._lives[2].global_position + Vector3(0, 0.06, 0))
		input.hovered = held[1] if whom.has("object") else null
		_check(view._spot_to_choose().is_equal_approx(there), "the arrow ends at %s, which can be chosen" % whom)
	input.hovered = null
	input.at = main.rig.camera.unproject_position(view._lives[1].global_position + Vector3(0, 0.06, 0))
	_check(not view._spot_to_choose().is_equal_approx(view.life_point(1)), "the arrow goes to somebody who cannot be chosen")
	input.at = main.rig.camera.unproject_position(Vector3(0, Look.TABLE_HEIGHT, 0))
	_check(view._spot_to_choose().distance_to(Vector3(0, Look.TABLE_HEIGHT, 0)) < 0.01, "the arrow ends at the mouse: %s" % view._spot_to_choose())
	input.at = Vector2(-1, -1)
	var begins: Vector3 = view._point_of({"object": source.id}).call()
	_check(view._spot_to_choose().is_equal_approx(begins), "there is an arrow without a mouse")
	# The hand lies on the screen, so the arrow is where the table is seen behind the card.
	for i in 2:
		source._process(5)
	for look: Callable in [main.rig.go_above, main.rig.go_home]:
		look.call(true)
		view._process(0.01)
		begins = view._point_of({"object": source.id}).call()
		_check(source.on_screen and absf(begins.y - Look.TABLE_HEIGHT) < 0.001, "the arrow does not lie on the table: %s" % begins)
		var apart: float = main.rig.camera.unproject_position(begins).distance_to(main.rig.camera.unproject_position(source.global_position))
		_check(apart < 1, "the arrow is not at the card in the hand, but %f away" % apart)
	input._by_keys = true
	input.hovered = held[1]
	_check(view._spot_to_choose().is_equal_approx(view._point_of({"object": held[1].id}).call()), "the keys do not move the arrow")
	input._by_keys = false
	input.hovered = null
	main.game.state.decision = asked
	view._sort_options()


## What the others play is shown large, one after the other, and the same trigger only once.
func _test_plays(main: Node) -> void:
	var view: TableView = main.view
	var source: int = view.hand.cards[0].id
	var event := func(kind: String, player: int, text: String) -> Dictionary: return {"event": {"type": kind, "player": player, "source": source, "item": -5}, "text": text}
	main.hud._plays.clear()
	main.game.hold = 0
	view._story._show_large([event.call("spell_cast", 1, "One casts a spell"), event.call("ability_triggered", 2, "It triggers"), event.call("ability_triggered", 2, "It triggers"),
		event.call("ability_triggered", 2, "It triggers"), event.call("ability_triggered", 3, "Another one"), event.call("spell_cast", 0, "This one is ours"), event.call("land_played", 1, "No spell")])
	_check(main.hud._plays.map(func(one: Dictionary) -> String: return one.text) == ["One casts a spell", "It triggers\n3 times", "Another one"], "these are shown: %s" % [main.hud._plays.map(func(one: Dictionary) -> String: return one.text)])
	_check(is_equal_approx(0.55 * (1 + main.game.hold), 1.9 + 1.3 + 1.3), "the game does not wait until all are seen, but %f" % main.game.hold)
	main.hud._plays.clear()
	main.game.hold = 0


## While something on the table has to be chosen, only that keeps its light.
func _test_veil(main: Node) -> void:
	var view: TableView = main.view
	var veil := view._veil
	var asked: Dictionary = main.game.state.decision
	var held: Array = view.hand.cards
	var source: int = held[0].id
	var ask := func(kind: Variant, whom: Array) -> void:
		main.game.state.decision = {"player": 0, "question": "", "kind": kind, "options": range(whom.size()).map(func(i: int) -> Dictionary: return {"index": i, "text": "", "choice": {"target": whom[i]}})}
		view._sort_options()
		view.darken()
	var bright := func() -> Array: return view.cards.values().filter(func(c: Card3D) -> bool: return c.spared).map(func(c: Card3D) -> int: return c.id)
	var players := func() -> Array: return range(4).filter(func(seat: int) -> bool: return view._lives[seat].spared)
	var fade := func() -> void:
		veil._process(1)
		view.hand.follow(1)
	# For the question about the first hand, the hand is up.
	var up := view.hand.asked_for
	view.hand.asked_for = false
	view.darken()
	fade.call()
	_check(veil.goal == 0 and not veil.visible and bright.call().is_empty() and players.call().is_empty(), "it is dark while a hand is kept")
	ask.call({"choose_target": {"source": source}}, [{"player": 2}, {"player": 3}])
	fade.call()
	_check(veil.visible and veil.dark == Veil.DARK, "it does not get dark")
	_check(bright.call() == [source] and players.call() == [2, 3], "these stay bright: %s and the players %s" % [bright.call(), players.call()])
	for seat in 4:
		var marked := func(part: MeshInstance3D) -> bool: return part.material_overlay != null
		var parts := view.people[seat].find_children("*", "MeshInstance3D", true, false)
		_check(parts.all(marked) if seat >= 2 else not parts.any(marked), "the character of seat %d has the wrong light" % seat)
	_check(held[0]._aura.visible == (held[0].glow != "none") and view.hand._sheet.modulate.r == 1, "the card that is used is dark")
	ask.call({"choose_target": {"source": -1}}, [{"player": 2}])
	fade.call()
	_check(is_equal_approx(view.hand._sheet.modulate.r, 1 - Veil.DARK), "the hand is as bright as before: %f" % view.hand._sheet.modulate.r)
	# Choosing in the hand alone, or doing this and that, needs no darkness. What was bright stays so until it is light again.
	ask.call({"choose": {"source": source}}, [{"object": held[1].id}])
	_check(veil.goal == 0 and players.call() == [2], "it is dark while a card in the hand is chosen")
	ask.call("priority", [{"player": 2}])
	_check(veil.goal == 0, "it is dark while the player may do anything")
	fade.call()
	_check(not veil.visible and bright.call().is_empty() and players.call().is_empty() and view.hand._sheet.modulate.r == 1, "something stays dark")
	_check(not view.people[2].find_children("*", "MeshInstance3D", true, false).any(func(part: MeshInstance3D) -> bool: return part.material_overlay != null), "a character is still marked")
	# In a fight, only once it is asked whom a creature fights, and not as dark.
	var fight := func(picked: Array) -> void:
		var options := [1, 2].map(func(seat: int) -> Dictionary: return {"index": seat, "text": "", "choice": {"attack": {"attacker": source, "defender": {"player": seat}}}})
		main.game.state.decision = {"player": 0, "question": "", "kind": "declare_attackers", "options": options + [{"index": 0, "text": "", "choice": "done"}]}
		main.game.fight.follow(main.game.state.decision, -2)
		picked.map(main.game.fight.pick)
		view._sort_options()
		view.darken()
	fight.call([])
	_check(veil.goal == 0, "it is dark before a creature is picked")
	fight.call([source])
	_check(veil.goal == Veil.FIGHT and bright.call() == [source] and players.call() == [1, 2], "these could be attacked: %s" % [players.call()])
	main.game.fight.put_back()
	view.darken()
	_check(veil.goal == 0, "it stays dark after the creature is put back")
	main.game.state.decision = asked
	main.game.fight.follow(asked, main.game.state.revision)
	view._sort_options()
	view.darken()
	fade.call()
	view.hand.asked_for = up


## The hand on the screen, and the blank cards that one's own character holds.
func _test_own_hand(main: Node) -> void:
	var view: TableView = main.view
	var input: TableInput = view._input
	var screen: Vector2 = root.get_visible_rect().size
	for card in view.hand.cards:
		_check(card.on_screen == card.arrives(), "a card in the hand is not seen by the camera for it")
	_check(view.held_by(0).size() == main.game.state.view.hand.size() and view.people[0].holding == view.held_by(0).size(), "one's own character holds no cards: %d" % view.held_by(0).size())
	for card: Card3D in view.held_by(0):
		_check(card.data.is_empty() and card._body.get_surface_override_material(0) == view._back, "the others can see what is in one's own hand")
	main.rig.go_home(true)
	view._process(0.01)
	_check(not view.people[0].visible and view.held_by(0).all(func(c: Card3D) -> bool: return not c.visible), "one's own character covers the view from the own seat")
	main.rig.go(Vector3(0, Look.TABLE_HEIGHT, 0), PI, 0.4, 2.0, true)
	view._process(0.01)
	_check(view.people[0].visible and view.held_by(0).all(func(c: Card3D) -> bool: return c.visible), "from another seat, one's own character holds nothing")
	# While a card is dragged out of the hand, the hand goes out of the way.
	main.rig.go_above(true)
	view._process(0.01)
	_check(not view.held_by(0).any(func(c: Card3D) -> bool: return c.visible), "one's own blank cards lie on the plain board")
	var one: Card3D = view.hand.cards[0]
	input.at = view.hand.point_of(one)
	view._process(0.01)
	_check(view.hand.is_up and not view.hand.lets_go(input.at) and view.hand.holds(Vector2(input.at.x, screen.y * 0.7)), "a card leaves the hand at once")
	input.dragged = one
	input.at = screen * 0.4
	view._process(0.5)
	_check(not view.hand.is_up and view.hand.lets_go(input.at), "the hand stays up while a card is dragged over the table")
	input.dragged = null
	input.at = Vector2(-1, -1)
	main.rig.go_home(true)
	view._process(0.01)


## Cards from elsewhere that may be played are beside the hand, and those that are only shown are at the edge. Only a question
## about such cards opens a window.
func _test_shown(main: Node) -> void:
	var view: TableView = main.view
	var hud: Hud = main.hud
	var game: TableGame = main.game
	var before := [game.state.view.looking_at, game.state.decision, game.state.view.may_play]
	var top: Dictionary = game.state.view.hand[0].merged({"id": 9001, "zone": "library"}, true)
	var theirs: Dictionary = top.merged({"id": 9002, "zone": "hand", "owner": 1}, true)
	var asks := func(kind: Variant, choices: Array) -> void:
		game.state.decision = before[1].merged({"kind": kind, "question": "Which one?", "options": range(choices.size()).map(func(i: int) -> Dictionary: return {"index": i, "text": "", "choice": choices[i]})}, true)
		view.refresh([])
	var in_hand := func() -> Array: return view.hand.cards.slice(game.state.view.hand.size()).map(func(c: Card3D) -> int: return c.id)
	game.state.view.looking_at = [top, theirs]
	asks.call("priority", ["pass"])
	_check(in_hand.call() == [] and hud._tray and hud._beside and hud._tray_shows[0] == "Shown to you" and hud._tray_shows[1] == [9001, 9002], "what is only shown is not at the edge: %s" % [hud._tray_shows])
	await process_frame
	await process_frame
	var screen: Vector2 = hud._root.size
	_check(hud._tray.position.x < 20 and hud._tray.size.x < screen.x * 0.2 and hud._tray.get_rect().end.y <= hud.get_node("Root/Turn").position.y, "it covers something: %s" % hud._tray.get_rect())
	asks.call("priority", ["pass", {"play_land": 9001}])
	_check(in_hand.call() == [9001] and hud._tray_shows[1] == [9002] and hud._tray_shows[0] == "From %s's hand" % game.state.names[1], "a card that may be played is not in the hand: %s %s" % [in_hand.call(), hud._tray_shows])
	_check(view.hand.cards[-1]._notes.text == "Library" and view.can_use(9001) and view.hand.cards[-1].has_meta("hand"), "it cannot be told from the others, or cannot be used")
	asks.call("declare_blockers", ["done"])
	_check(in_hand.call() == [9001] and hud._beside, "it does not stay there for the next question")
	game.state.view.looking_at = [theirs]
	asks.call("priority", ["pass"])
	_check(in_hand.call() == [], "it stays although it is gone")
	game.state.view.looking_at = [theirs]
	asks.call({"choose": {"source": 1, "topic": "card"}}, [{"object": 9002}])
	_check(hud._tray and not hud._beside and hud._tray_shows[0].begins_with("Which one?") and hud._tray.usable_cards().size() == 1, "a question about a card opens no window: %s" % [hud._tray_shows])
	game.state.view.may_play = [[9002, false]]
	asks.call("priority", ["pass"])
	_check(in_hand.call() == [9002] and view.hand.cards[-1]._notes.text == "%s's\nhand" % game.state.names[1] and not hud._tray, "a card of somebody else that may be played is not in the hand: %s" % [in_hand.call()])
	game.state.view.looking_at = before[0]
	game.state.decision = before[1]
	game.state.view.may_play = before[2]
	view.refresh([])
	_check(in_hand.call() == [] and not hud._tray, "something is left of it")
	for count in range(1, 40):
		for room: Vector2 in [Vector2(154, 180), Vector2(154, 260), Vector2(300, 300)]:
			var size := CardList.size_beside(count, room)
			_check(size.x >= 25 and size.x <= CardList.BESIDE and size.x <= room.x, "%d cards at the edge are %s large" % [count, size])


## Both views from above have a table of their own, and nobody sits there. From above, all that is on it lies as it does from our
## seat. Afterwards we are back there. A fight that is half planned stays so.
func _test_plain(main: Node) -> void:
	var view: TableView = main.view
	var rig: CameraRig = main.rig
	var world: Node3D = main._world
	var layers := world.find_children("*", "CanvasLayer", true, false)
	_check(rig.view == CameraRig.ABOVE, "the view from above is not there")
	# A creature that is not on the table, and can attack the player after us
	var nobody := 987
	main.game.fight._can[nobody] = [{"player": posmod(main.game.seat + 1, 4)}]
	main.game.fight.picked.append(nobody)
	var asked := view.hand.asked_for
	for which: String in [CameraRig.ABOVE, CameraRig.ESSENTIAL, CameraRig.ABOVE, CameraRig.ESSENTIAL]:
		view.look_from(which)
		# A name makes room for the cards in the hand while they are up, see `_test_names_and_hand`. Each look asks for the
		# opening hand again.
		view.hand.asked_for = false
		view.hand.is_up = false
		rig.go(rig._to.target, 0.0, rig._to.height, rig._to.distance, true, rig._to.fov, which)
		_check(rig.view == which and view.plain and not world.visible and not world.can_process(), "%s: the room or the island can be seen, or moves" % which)
		_check(layers.all(func(layer: CanvasLayer) -> bool: return not layer.visible), "%s: the edge of the picture is dark" % which)
		var light := WideTable.light(main.look)
		_check(main._light.environment.background_color == light.background_color and main._light.environment.ambient_light_energy == light.ambient_light_energy and Quality.readable, "%s: the light is that of the room" % which)
		_check(view._tables[which].visible and view._tables.keys().all(func(one: String) -> bool: return view._tables[one].visible == (one == which) and view._tables[one].can_process() == (one == which)), "%s: the wrong table" % which)
		_check((view._tables[which].board.land == null) == (which == CameraRig.ABOVE), "%s: an island too much, or none" % which)
		_check(view._layout.is_flat() == (which == CameraRig.ESSENTIAL) and (view._layout.above != null) == (which == CameraRig.ABOVE) and view._layout.size == view._layout.shape.size, "%s: the cards lie as in another view" % which)
		# Arrows of attackers go to the part of whoever they attack, and no further. From above they end before the life total, as
		# from our seat.
		for seat in 4:
			var from := view.life_point(view.game.seat)
			var end: Vector3 = view._before({"player": seat}, func() -> Vector3: return from).call()
			if which == CameraRig.ABOVE:
				_check(end.distance_to(view.life_point(seat)) < 0.2 and end.distance_to(view.life_point(seat)) > 0.1, "an attack on seat %d does not end before their life" % seat)
				continue
			_check(view._layout.seat_on(end) == seat and (seat == view.game.seat or _flat(end).distance_to(_flat(from)) < _flat(view.life_point(seat)).distance_to(_flat(from))), "%s: an attack on seat %d ends somewhere else" % [which, seat])
		for i in 3:
			await physics_frame
		view._process(0.01)
		view._input._process(0.01)
		for seat in 4:
			_check(view._lives[seat].position.is_equal_approx(view._layout.life(seat)), "%s: the life total of seat %d lies somewhere else" % [which, seat])
			_check(view._input.seat_at(rig.camera.unproject_position(view.life_point(seat))) == seat, "%s: the life total of seat %d cannot be clicked" % [which, seat])
			_check(main.hud._plates[seat].wanted and main.hud._plates[seat].get_node("%Cards").visible, "%s: the cards of seat %d are not counted" % [which, seat])
			_check(seat == view.game.seat or main.hud._plates[seat].width > 0, "%s: the name of seat %d has the wrong shape" % [which, seat])
			for card: Card3D in view._hands[seat]:
				_check(not card.visible or card.is_flying(), "%s: somebody holds cards" % which)
			for name: String in ["library", "graveyard"]:
				_check(view._layout.pile(seat, name).basis.orthonormalized().z.z > 0.99 or name == "library", "%s: the %s of seat %d is not upright" % [which, name, seat])
		_check(view._layout.facing and view._lives.all(func(life: LifeToken) -> bool: return life.plain and not life._bowl.any(func(part: Node) -> bool: return part.visible)), "%s: fires burn" % which)
		_check(main.game.fight.picked == [nobody], "%s: what was planned is lost" % which)
	rig.go_home(true)
	_check(main.game.fight.picked == [nobody], "what was planned is lost at the own seat")
	main.game.fight.picked.clear()
	main.game.fight._can.clear()
	view.refresh([])
	view._process(0.01)
	_check(view._tables.values().all(func(one: WideTable) -> bool: return not one.visible and not one.can_process()), "a table of the views from above is still there")
	_check(not view.plain and world.visible and world.can_process() and layers.all(func(layer: CanvasLayer) -> bool: return layer.visible), "the room does not come back")
	_check(main._light.environment.background_color != WideTable.light(main.look).background_color and not Quality.readable, "the light of the room does not come back")
	_check(view._layout.facing, "from one's own seat, the cards of the others are upside down")
	main._settings.toward_me = false
	view.look_from(CameraRig.ABOVE)
	rig.go_home(true)
	_check(not view._layout.facing, "the option to see them as they lie does nothing")
	main._settings.toward_me = true
	view.look_from(CameraRig.ABOVE)
	rig.go_home(true)
	view._process(0.01)
	_check(view._layout.facing and view._lives.all(func(life: LifeToken) -> bool: return not life.plain and life._bowl.all(func(part: Node) -> bool: return part.visible)), "the fires do not come back")
	_check(view._hands.slice(1).all(func(hand: Array) -> bool: return hand.size() == 7 and hand.all(func(card: Card3D) -> bool: return card.visible)), "the others do not hold their cards again")
	view.hand.asked_for = asked


## The wheel of emotes fits on the screen wherever it opens, and what somebody shows stands at their character.
func _test_feelings(main: Node) -> void:
	var view: TableView = main.view
	var hud: Hud = main.hud
	var screen := Rect2(Vector2.ZERO, hud._root.size)
	var open := func(at: Vector2) -> EmoteWheel:
		hud.open_emotes()
		hud._wheel.open(at)
		return hud._wheel
	for at: Vector2 in [Vector2.ZERO, screen.size / 2, screen.size]:
		var wheel: EmoteWheel = open.call(at)
		for i in 20:
			await process_frame
		_check(wheel._faces.size() == Emotes.WORDS.size() and wheel._others.get_child_count() == view.people.size() - 1, "the wheel has other buttons: %d and %d" % [wheel._faces.size(), wheel._others.get_child_count()])
		for b: Control in wheel._faces + wheel._others.get_children():
			_check(screen.encloses(b.get_global_rect()), "a button of the wheel at %s is not on the screen: %s" % [at, b.get_global_rect()])
		hud.open_emotes()
		await process_frame
		_check(not is_instance_valid(wheel), "the wheel does not shut")
	var wheel: EmoteWheel = open.call(screen.size / 2)
	wheel._others.get_child(0).pressed.emit()
	_check(main.game.is_muted(1), "nobody is muted")
	_check(wheel._others.get_child(0).text.begins_with("Hear"), "a muted player cannot be heard again")
	wheel._faces[1].pressed.emit()
	_check(hud._bubbles.keys() == [0] and not main.game.is_muted(0), "one's own feelings are not shown: %s" % [hud._bubbles.keys()])
	for muted: bool in [true, false]:
		main.game.mute(1, muted)
		main.game._hear(1, "nice")
		_check(is_instance_valid(hud._bubbles.get(1)) != muted, "a muted player shows something, or another one does not")
	_check(view.people[1].idle.habit == "cheer" and view.people[1].feeling == "happy", "the character does nothing")
	for which: String in [CameraRig.ABOVE, CameraRig.ESSENTIAL, CameraRig.HOME]:
		{CameraRig.ABOVE: view.rig.go_above, CameraRig.ESSENTIAL: view.rig.go_essential, CameraRig.HOME: view.rig.go_home}[which].call(true)
		await process_frame
		for seat in view.people.size():
			hud.show_emote(seat, "good_game", view.head_of.bind(seat))
			await process_frame
			var bubble: SpeechBubble = hud._bubbles[seat]
			# Heads move, and a picture can take long here. The bubble follows, one picture later.
			bubble._process(0)
			var place := Rect2(bubble.position, bubble.size)
			_check(screen.encloses(place), "%s: what seat %d shows is not on the screen: %s" % [which, seat, place])
			if seat and which == CameraRig.ESSENTIAL:
				_check(not place.intersects((view._layout.shape as Quarters).names[view._layout.place_of(seat)]), "what seat %d shows covers their name" % seat)
			if not seat:
				_check(place.grow(SpeechBubble.TIP + 1).intersects(hud._plates[0].get_global_rect()), "%s: what we show is far from our name: %s" % [which, place])
			else:
				var head := view.head_of(seat)
				_check(not place.grow(-2).has_point(head.get_center()), "what seat %d shows covers their face" % seat)
				_check(place.grow(SpeechBubble.TIP + 2).intersects(head), "what seat %d shows is far from them: %s and %s" % [seat, place, head])
	for seat: int in hud._bubbles:
		hud._bubbles[seat].queue_free()
	main.game._feelings = Emotes.new()


## The rope lies before whoever's time runs out, and is gone as soon as they have answered.
func _test_rope(main: Node) -> void:
	var view: TableView = main.view
	var rope: TurnRope = view.get_children().filter(func(one: Node) -> bool: return one is TurnRope)[0]
	rope._process(1)
	_check(not rope.visible, "a rope burns in a game without a limit")
	var clock := {"seat": 2, "free": 5.0, "reserve": [60.0, 60.0, 60.0, 60.0]}
	rope.clock = func() -> Dictionary: return clock
	rope.limit = func() -> Dictionary: return {"free": 20.0, "reserve": 60.0}
	for flat: bool in [false, true]:
		if flat:
			view.rig.go_essential(true)
			await process_frame
		for seat in view.people.size():
			clock.seat = seat
			for i in 3:
				rope._process(1)
			_check(rope.visible and rope.burns.seat == seat and absf(rope.burns.left - 0.5) < 0.01 and rope._seconds.text == "5" and rope._seconds.visible, "no rope for seat %d: %s" % [seat, rope.burns])
			var before := view._layout.seat_space(seat).affine_inverse() * rope._spark.global_position
			# It is a little crooked.
			_check(view._layout.area(seat).grow(0.08).has_point(Vector2(before.x, before.z)) and before.z < view._layout.area(seat).position.y + 0.014, "the rope of seat %d lies somewhere else: %s" % [seat, before])
			_check(not flat or view._layout.seat_on(rope._spark.global_position) == seat, "the rope of seat %d is in the part of somebody else" % seat)
	view.rig.go_home(true)
	clock.free = 0.0
	for i in 3:
		rope._process(1)
	_check(rope.burns.spare and rope.burns.left == 1, "the spare time does not burn after that")
	clock.seat = -1
	for i in 2:
		rope._process(1)
	_check(not rope.visible, "the rope burns on after the answer")
	rope.clock = main.game.clock
	rope.limit = main.game.time_limit


## In the essential view, a name lies near the hand. It makes room as long as the cards there are up, and comes back.
func _test_names_and_hand(main: Node) -> void:
	var view: TableView = main.view
	view.rig.go_essential(true)
	var asked := view.hand.asked_for
	for up: bool in [false, true, false]:
		view.hand.asked_for = up
		await create_timer(0.5).timeout
		_check(view.hand.is_up == up, "the hand is not %s" % ["down", "up"][int(up)])
		var under := 0
		for seat in range(1, view.hud._plates.size()):
			var plate: NamePlate = view.hud._plates[seat]
			var over := view.hand.fan().area(true).intersects(plate.get_rect())
			under += int(over)
			_check(plate.visible != (up and over) and plate.wanted == plate.visible, "the name of seat %d is %s while the hand is %s, %s" % [seat, "there" if plate.visible else "gone", "up" if up else "down", plate.get_rect()])
		_check(under > 0, "no name is where the hand goes, so this shows nothing")
	view.hand.asked_for = asked
	view.rig.go_home(true)


## However much there is to say about a play, one can read whose turn it is, and the picture stays large for a short one.
func _test_long_play(main: Node) -> void:
	var view: TableView = main.view
	var hud: Hud = main.hud
	var highest := {}
	for which: String in [CameraRig.ABOVE, CameraRig.ESSENTIAL]:
		{CameraRig.ABOVE: view.rig.go_above, CameraRig.ESSENTIAL: view.rig.go_essential}[which].call(true)
		for words: String in ["Ann casts Shock", "Ann casts Shock targeting Goblin Piker, Goblin Piker, Goblin Piker, Goblin Piker and Goblin Piker"]:
			hud._plays.clear()
			hud._showcase_until = 0
			hud.showcase([{"card": view.hand.cards[0].data, "text": words, "seconds": 60.0, "color": Color.RED}])
			for i in 5:
				await process_frame
			_check(hud._showcase.visible and hud._showcase_text.text == words, "%s: the play is not shown: %s" % [which, hud._showcase_text.text])
			# Without how it comes close, which has a little swing.
			var end := hud._showcase.position.y + hud._showcase.size.y
			_check(end <= hud._turn.global_position.y, "%s: %s goes to %f, over the turn at %f" % [which, words, end, hud._turn.global_position.y])
			highest[words.length() > 20] = hud._showcase_card.size.y
		_check(highest[false] > highest[true] and highest[true] >= Hud.LEAST_LEFT, "%s: pictures are so high: %s" % [which, highest])
	hud._showcase_until = 0
	hud._showcase_on = false
	hud._plays.clear()
	view.rig.go_home(true)


func _opening_of(main: Node) -> Opening:
	for one in main.get_children():
		if one is Opening and not one.is_queued_for_deletion():
			return one
	return null


func _begun(main: Node, when: String) -> void:
	_check(_opening_of(main) == null, when + " nothing is left of it")
	_check(main.hud.visible and main.view.visible and not main.view.filming, when + " the game can be seen")
	_check(main._board.position.y == 0 and main._board.around.position.y == 0, when + " the island is where it belongs")
	_check(not main.view._undealt, when + " the cards are dealt")
	for seat: int in main.view.people.size():
		var one: TableCharacter = main.view.people[seat]
		_check(one.position.length() > Look.HALF, when + " everybody sits at the table")
		_check(one.visible or seat == main.game.seat, when + " the others can be seen")


func _look_inside(what: Node, size: Vector2i) -> void:
	for i in 3:
		await process_frame
	for one: Control in what.find_children("*", "Control", true, false):
		var place := one.get_global_rect()
		if one.is_visible_in_tree() and one.size and not _scrolls(one):
			_check(Rect2(Vector2.ZERO, size).grow(0.5).encloses(place), "%s is on a screen of %s: %s" % [what.get_path_to(one), size, place])


static func _scrolls(one: Node) -> bool:
	while one:
		one = one.get_parent()
		# As long as all of it fits, nothing scrolls, and what is in it has to be on the screen like the rest.
		if one is ScrollContainer and (one.get_v_scroll_bar().visible or one.get_h_scroll_bar().visible):
			return true
	return false
