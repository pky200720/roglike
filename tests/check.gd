extends SceneTree

const ROOM := preload("res://dev/TestRoom.tscn")
var failures := 0
var count := 0
var room
var player

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", label)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func run() -> void:
	room = ROOM.instantiate()
	root.add_child(room)
	player = room.get_node("Player")
	await frames(3)
	check(player.position == Vector2(640,360), "spawn")
	check(InputMap.action_has_event("pause", InputMap.action_get_events("ui_cancel")[0]) or InputMap.action_get_events("pause")[0].physical_keycode == KEY_ESCAPE, "Esc mapping")
	var start: Vector2 = player.position
	Input.action_press("move_right")
	await frames(60)
	check(absf(player.position.distance_to(start) - 240) < 0.1, "right 240 px/s")
	player.position = start
	Input.action_press("move_up")
	await frames(60)
	check(absf(player.position.distance_to(start) - 240) < 0.1, "diagonal 240 px/s")
	await frames(180)
	check(player.position.distance_to(Vector2(1188,138)) < 1, "north and east walls")
	Input.action_release("move_right")
	Input.action_release("move_up")
	Input.action_press("move_left")
	Input.action_press("move_down")
	var t := Time.get_ticks_usec()
	await frames(410)
	print("PROFILE walk / tick us ", (Time.get_ticks_usec()-t)/410.0)
	check(player.position.distance_to(Vector2(92,648)) < 1, "west and south walls")
	Input.action_release("move_left")
	Input.action_release("move_down")
	room.reset_room()
	await frames(2)
	var weapon = room.weapon
	check(weapon.damage_at(4,0,0.55) == 14 and weapon.damage_at(1,0,0) == 0, "damage rounding")
	for i in range(1,6):
		check(weapon.try_fire(player,Vector2.RIGHT) and not weapon.try_fire(player,Vector2.RIGHT), "cast %d and cooldown" % i)
		await frames(24)
		check(room.dummy.hp == 100-20*i and room.last_hit == Vector2i(i,1), "outbound hit %d" % i)
		await frames(18)
		check(weapon.get_child_count() == 0 and room.hits == i, "return without damage %d" % i)
	check(not room.dummy.visible and room.kills == 1, "one death")
	room.reset_room()
	weapon.try_fire(player, Vector2.LEFT)
	await frames(31)
	check(weapon.get_child(0).distance == 360, "360 px limit")
	await frames(34)
	check(weapon.get_child_count() == 0, "return to owner")
	weapon.try_fire(player, Vector2.RIGHT)
	await frames(4)
	weapon.recall()
	await frames(31)
	check(room.hits == 0 and weapon.get_child_count()==0, "manual recall")
	for i in 10:
		room.reset_room()
		weapon.try_fire(player,Vector2.RIGHT)
		await frames(9)
		room.reset_room()
		await frames(18)
	check(room.hits == 0 and room.dummy.hp == 100 and weapon.get_child_count() == 0, "ten midair resets")
	check(get_nodes_in_group("player").size() == 1 and room.dummy.health_changed.get_connections().size() == 1, "one player and listener")
	room.automatic_test = true
	t = Time.get_ticks_usec()
	await frames(600)
	print("PROFILE continuous / tick us ", (Time.get_ticks_usec()-t)/600.0)
	check(weapon.shots == 20 and weapon.get_child_count() <= 3, "20 casts per ten seconds")
	room.automatic_test = false
	await frames(96)
	check(weapon.get_child_count() == 0,"no stale beads")
	room.reset_room()
	weapon.try_fire(player,Vector2.RIGHT)
	await frames(5)
	var old_position: Vector2 = weapon.get_child(0).position
	var remaining: float = weapon.cooldown
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc,true)
	await frames(45)
	check(paused and weapon.get_child(0).position == old_position and weapon.cooldown == remaining and room.hits==0, "pause freezes projectile and timer")
	root.push_input(esc,true)
	await frames(45)
	check(not paused and room.hits==1 and weapon.shots==1, "resume one hit")
	check(room.hud.hp_label.text.contains("80") and room.hud.hit_label.text.contains("1 / 5"), "HUD health + hits")
	room.pause_room()
	room.pause_screen.restart()
	check(not paused and room.hits==0 and room.dummy.hp==100,"restart while paused")
	var cfg = root.get_node("Settings")
	cfg.path = "res://.godot/test-settings.cfg"
	room.pause_room()
	var options = room.pause_screen.options
	options.open()
	options.slider.value = 27
	options.toggle.button_pressed = true
	options.close()
	cfg.volume = 0
	cfg.fullscreen = false
	cfg.load_values()
	check(cfg.volume==27 and cfg.fullscreen and paused, "persistent settings and pause")
	options.open()
	options.defaults()
	check(cfg.volume==70 and not cfg.fullscreen, "restore defaults")
	options.slider.value = 0
	check(AudioServer.is_bus_mute(0),"mute audio")
	options.defaults()
	options.close()
	room.pause_screen.resume()
	print("RESULT ",count-failures,"/",count)
	quit(1 if failures else 0)
