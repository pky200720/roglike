extends SceneTree
## Input routing, cooldown, cleanup and scene re-entry. Uses test settings only.
var failures := 0
var total := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	total += 1
	failures += 0 if ok else 1
	print("PASS " if ok else "FAIL ",title)

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)

func mouse(pos: Vector2, down: bool) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion,true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = down
	click.position = pos
	click.global_position = pos
	root.push_input(click,true)

func click_at(pos: Vector2) -> void:
	mouse(pos,true)
	mouse(pos,false)

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		printerr("Run with -- --check")
		quit(2)
		return
	root.get_node("Settings").path = "res://.godot/flow-settings.cfg"
	change_scene_to_file("res://app/Main.tscn")
	await scene_changed
	await ticks(3)
	var base_nodes := get_node_count()
	var base_listeners := root.focus_exited.get_connections().size()
	var t := Time.get_ticks_usec()
	click_at(current_scene.menu.get_child(2).get_global_rect().get_center())
	await ticks(2)
	check(current_scene.options.visible,"open settings by click")
	press(KEY_ESCAPE)
	await ticks(2)
	check(not current_scene.options.visible,"close settings by Esc")
	print("PROFILE settings open/save us (incl. 4 ticks) ", Time.get_ticks_usec()-t)
	current_scene.start()
	await ticks(6)
	check(current_scene.name=="TestRoom","open standalone practice scene")
	if current_scene.name!="TestRoom":
		quit(1)
		return
	var room = current_scene
	check(room.weapon.shots==0,"no shot from menu click")
	mouse(Vector2(880,330),true)
	await ticks(8)
	check(room.weapon.shots==1 and room.held,"mouse down fires immediately")
	press(KEY_ESCAPE)
	var pos: Vector2 = room.weapon.get_child(0).position
	await ticks(90)
	check(paused and room.weapon.get_child(0).position==pos,"hold fire then pause")
	mouse(Vector2(880,330),false)
	press(KEY_ESCAPE)
	await ticks(65)
	check(not paused and room.weapon.shots==1 and not room.held,"release while paused")
	click_at(Vector2(1000,30))
	await ticks(2)
	check(room.weapon.shots==0 and room.hits==0,"HUD reset consumes click")
	mouse(Vector2(880,330),true)
	await ticks(96)
	mouse(Vector2(880,330),false)
	check(room.weapon.shots==4,"hold for 1.6 s -> 4 shots")
	press(KEY_R)
	await ticks(4)
	check(room.weapon.shots==0 and room.weapon.get_child_count()==0,"keyboard reset")
	click_at(Vector2(1130,29))
	await ticks(3)
	check(paused and room.pause_screen.visible and room.weapon.shots==0,"HUD pause consumes click")
	click_at(Vector2(655,413))
	await ticks(3)
	check(room.pause_screen.options.visible,"settings in pause")
	press(KEY_ESCAPE)
	await ticks(3)
	check(paused and not room.pause_screen.options.visible,"Esc closes settings first")
	click_at(Vector2(630,266))
	await ticks(2)
	check(not paused and room.weapon.shots==0,"resume button does not fire")
	root.focus_exited.emit()
	await ticks(4)
	check(paused,"focus loss pauses combat")
	click_at(Vector2(637,477))
	await ticks(5)
	check(current_scene.name=="Main" and not paused,"pause to title")
	var nodes_ok := true
	var signal_ok := true
	var t0 := Time.get_ticks_usec()
	for i in 10:
		current_scene.start()
		await scene_changed
		await ticks(2)
		current_scene.weapon.try_fire(current_scene.player,Vector2.RIGHT)
		await ticks(4)
		current_scene.pause_room()
		current_scene.pause_screen.back()
		await scene_changed
		await ticks(3)
		nodes_ok = nodes_ok and get_nodes_in_group("player").is_empty() and get_node_count()==base_nodes
		signal_ok = signal_ok and root.focus_exited.get_connections().size()==base_listeners
	print("PROFILE 10 scene roundtrips us ",Time.get_ticks_usec()-t0)
	check(nodes_ok,"ten scene exits restore node count")
	check(signal_ok,"ten scene exits restore signal count")
	print("FLOW ",total-failures,"/",total)
	quit(1 if failures else 0)
