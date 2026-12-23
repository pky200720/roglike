extends "res://tests/m3_flow.gd"
## Exercise actual button events and both isolated, on-disk run slots.
var titles := []
var scene_start := 0

func persisted(data: Dictionary) -> Dictionary:
	# Godot reads JSON numbers as floats, even in deeply nested route data.
	return JSON.parse_string(JSON.stringify(data,"",false,true))

func tap(button: Button) -> void:
	click(button.get_global_rect().get_center())

func escape() -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event,true)
	await ticks(3)

func title_ready() -> void:
	await scene_changed
	titles.append(Time.get_ticks_usec()-scene_start)
	await ticks(4)

func return_to_menu() -> void:
	scene_start = Time.get_ticks_usec()
	room.pause_screen.back()
	await title_ready()

func open_run(button: Button) -> void:
	tap(button)
	await scene_changed
	room = current_scene
	if pictures and root.focus_exited.is_connected(room._lost_focus):
		root.focus_exited.disconnect(room._lost_focus)
	await ticks(18)

func choice(index: int) -> Button:
	return current_scene.picker.get_children().filter(func(child): return child is Button)[index]

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	pictures = OS.get_cmdline_user_args().has("--pictures")
	root.content_scale_size = Vector2i(1280,720)
	var beads = root.get_node("Counter")
	var bricks = root.get_node("BrickCounter")
	for ledger in [beads,bricks]:
		ledger.root = "user://tests/title-%s-%d/"%[ledger.name,Time.get_ticks_usec()]
		ledger.disk = true
	scene_start = Time.get_ticks_usec()
	change_scene_to_file("res://app/Main.tscn")
	await title_ready()
	var controls: Array = current_scene.menu.get_children()
	verify(controls.size()==4 and controls.all(func(n): return n is Button) and controls.map(func(n): return n.text)==["新游戏","继续游戏","设置","退出"],"four menu actions only")
	verify(current_scene.resume.disabled and root.gui_get_focus_owner()==current_scene.begin,"empty saves")
	if OS.get_cmdline_user_args().has("--test-exit"):
		print("TITLE exit requested")
		tap(controls[3])
		await ticks(4)
		verify(false,"exit did not stop the game")
		return
	tap(current_scene.resume)
	await ticks(2)
	verify(current_scene.name=="Main" and not current_scene.picker,"no accidental new run")
	await capture("055a-title")
	tap(controls[2])
	await ticks(3)
	verify(current_scene.options.visible,"settings")
	await escape()
	verify(not current_scene.options.visible and root.gui_get_focus_owner()==controls[2],"settings restores focus")
	await open_run(current_scene.begin)
	verify(room.book==beads and room.game.phase=="home" and not room.game.model_chosen,"new game starts at the shared rack")
	await press("正珠")
	await press("开门收账")
	await use_gate("charm")
	var snapshot := persisted(beads.saved)
	verify(snapshot.phase=="fight" and snapshot.trail.size()==1,"abacus entry checkpoint")
	await return_to_menu()
	beads.load_saved()
	verify(not current_scene.resume.disabled,"continue available")
	await open_run(current_scene.resume)
	verify(room.book==beads and room.game.phase=="fight" and room.game.trail==snapshot.trail,"one save resumes without prompt")
	await return_to_menu()
	await open_run(current_scene.begin)
	verify(room.book==bricks and room.game.phase=="home" and beads.saved==snapshot,"open unused slot")
	await press("镇门")
	await press("抽取武器")
	var original: Dictionary = bricks.saved.opening.duplicate(true)
	var draw := persisted(bricks.saved)
	verify(draw.phase=="draw","second pending checkpoint")
	await return_to_menu()
	bricks.load_saved()
	tap(current_scene.resume)
	await ticks(3)
	verify(current_scene.picker!=null and "正珠" in choice(0).text and "镇门" in choice(1).text,"two save selector")
	await capture("055a-continue")
	await escape()
	verify(not current_scene.picker and root.gui_get_focus_owner()==current_scene.resume,"cancel selection")
	tap(current_scene.begin)
	await ticks(3)
	verify(current_scene.picker!=null and beads.saved==snapshot and bricks.saved==draw,"full slots protected")
	tap(choice(2))
	await ticks(3)
	verify(not current_scene.picker and root.gui_get_focus_owner()==current_scene.begin,"back without changes")
	tap(current_scene.resume)
	await ticks(3)
	await open_run(choice(1))
	verify(room.book==bricks and room.game.phase=="draw" and room.game.opening==original and beads.saved==snapshot,"brick draw kept")
	await return_to_menu()
	tap(current_scene.resume)
	await ticks(3)
	await open_run(choice(0))
	verify(room.book==beads and room.game.phase=="fight" and bricks.saved==draw,"other save still available")
	room.player.protected_time = 0
	room.player.hurt(999)
	await ticks(20)
	await press("回到当铺")
	await return_to_menu()
	verify(beads.saved.is_empty() and not current_scene.resume.disabled,"settled slot free")
	await open_run(current_scene.resume)
	verify(room.book==bricks and room.game.phase=="draw","single brick resume")
	await return_to_menu()
	bricks.blocked = true
	await open_run(current_scene.resume)
	verify(room.hud.mode=="error" and bricks.saved==draw,"blocked slot remains protected")
	await return_to_menu()
	titles.sort()
	print("TITLE scene_change_us=",titles," menu_nodes=",current_scene.menu.get_child_count())
	await ticks(8)
