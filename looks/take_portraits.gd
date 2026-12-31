extends SceneTree
## Takes a picture of the face of every character of a look, for the round portraits. It opens a small window for
## some seconds and writes `portraits/NAME.png` into the folder of the look:
## godot --path . --script looks/take_portraits.gd -- FOLDER

const SIZE := 384


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var folder: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else ""
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(SIZE, SIZE)
	var main: Node = load("res://main.tscn").instantiate()
	main.remember = false
	root.add_child(main)
	while not main.start:
		await process_frame
	var at: int = main.looks.find_custom(func(l: Look) -> bool: return l is FolderLook and l.folder.get_file() == folder)
	if at < 0:
		printerr("There is no look in a folder called \"%s\"" % folder)
		quit(1)
		return
	if main.look != main.looks[at]:
		await main.build_room(main.looks[at])
	var look: FolderLook = main.look
	main.process_mode = Node.PROCESS_MODE_DISABLED
	# Nothing but one character at a time, with lamps of its own.
	for one in main.get_children():
		if one is CanvasLayer or one is Control or one is Node3D:
			one.visible = one == main._world
	for one in main._world.get_children():
		if one is Node3D:
			one.visible = false
	root.transparent_bg = true
	var camera := Camera3D.new()
	camera.fov = 26
	camera.near = 0.2
	camera.far = 3.0
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("cdbfe6")
	camera.environment.ambient_light_energy = 0.55
	camera.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(camera)
	camera.make_current()
	DirAccess.make_dir_recursive_absolute(look.folder.path_join("portraits"))
	for i in look.characters().size():
		var about := look.characters()[i]
		var one: TableCharacter = main.person(i)
		one.visible = true
		one.process_mode = Node.PROCESS_MODE_ALWAYS
		one.global_transform = Transform3D.IDENTITY
		var lamps := Node3D.new()
		for lamp: Array in [[Vector3(-0.45, 0.35, 0.75), Color("ffdcb0"), 1.1], [Vector3(0.5, 0.35, -0.3), (about.color as Color).lightened(0.3), 1.6]]:
			var light := OmniLight3D.new()
			light.position = lamp[0]
			light.light_color = lamp[1]
			light.light_energy = lamp[2]
			light.omni_range = 2.0
			lamps.add_child(light)
		root.add_child(lamps)
		var calm := 0
		while calm < 50:
			# It turns its head until it looks at the camera with open eyes.
			one.idle.habit = ""
			one.idle._next_habit = 100.0
			calm = calm + 1 if [one.gaze.closed, one.idle.lids, one.idle.mouth, one.strength].max() < 0.05 else mini(calm, 40)
			var face := one.face()
			lamps.position = face
			camera.look_at_from_position(face + Vector3(-0.22, 0.05, 1.02), face + Vector3(0, 0.005, -0.05))
			one.looking_at = camera.global_position
			await process_frame
		await RenderingServer.frame_post_draw
		var file := look.folder.path_join("portraits").path_join("%s.png" % about.id)
		var photo := root.get_texture().get_image()
		_close_holes(photo)
		photo.save_png(file)
		print(file)
		lamps.queue_free()
		one.visible = false
	quit()


## Fur leaves single points empty. They get the colour of what is around them.
static func _close_holes(photo: Image) -> void:
	for round in 2:
		var before := photo.duplicate() as Image
		for y in range(1, photo.get_height() - 1):
			for x in range(1, photo.get_width() - 1):
				if before.get_pixel(x, y).a > 0.9:
					continue
				var sum := Color(0, 0, 0, 0)
				var full := 0
				for near: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
					var one := before.get_pixel(x + near.x, y + near.y)
					if one.a > 0.9:
						sum += one
						full += 1
				if full >= 5:
					photo.set_pixel(x, y, sum / full)
