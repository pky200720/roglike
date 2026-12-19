extends SceneTree

var failed := false

func _initialize() -> void:
	test.call_deferred()

func capture(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png("res://reports/"+label+".png")
	print("capture ",label," ",result)
	failed = failed or result != OK

func test() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://reports"))
	change_scene_to_file("res://app/Main.tscn")
	await scene_changed
	await capture("menu")
	current_scene.options.open()
	await capture("settings")
	current_scene.options.toggle.button_pressed = true
	for i in 10:
		await process_frame
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	current_scene.options.toggle.button_pressed = false
	for i in 10:
		await process_frame
	var windowed := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED
	print("DISPLAY fullscreen=",full," windowed=",windowed)
	failed = failed or not full or not windowed
	current_scene.options.close()
	current_scene.start()
	await scene_changed
	var room = current_scene
	room.player.set_physics_process(false)
	room.player.aim = Vector2.RIGHT
	room.player.facing = 1
	room.player.queue_redraw()
	room.weapon.try_fire(room.player,Vector2.RIGHT)
	for i in 10:
		await physics_frame
	await capture("room")
	room.pause_room()
	await capture("pause")
	room.pause_screen.resume()
	for i in 4:
		for tick in 42:
			await physics_frame
		room.weapon.try_fire(room.player,Vector2.RIGHT)
	for i in 42:
		await physics_frame
	await capture("victory")
	print("GRAPHICS hits=",room.hits," kills=",room.kills)
	failed = failed or room.hits != 5 or room.kills != 1
	room.pause_room()
	room.pause_screen.back()
	await scene_changed
	print("BACK ",current_scene.name," paused=",paused)
	failed = failed or current_scene.name != "Main" or paused
	quit(1 if failed else 0)
