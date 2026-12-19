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
	check(player.position.distance_to(Vector2(1188,72)) < 1, "north and east walls")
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
	print("RESULT ",count-failures,"/",count)
	quit(1 if failures else 0)
