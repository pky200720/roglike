extends SceneTree

func _initialize() -> void:
	test.call_deferred()

func capture(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png("res://reports/"+label+".png")
	print("capture ",label," ",result)

func test() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://reports"))
	change_scene_to_file("res://app/Main.tscn")
	await scene_changed
	await capture("menu")
	current_scene.options.open()
	await capture("settings")
	current_scene.options.close()
	current_scene.start()
	await scene_changed
	var room = current_scene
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
	room.pause_room()
	room.pause_screen.back()
	await scene_changed
	print("BACK ",current_scene.name," paused=",paused)
	quit()
