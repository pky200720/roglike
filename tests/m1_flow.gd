extends SceneTree
## Drive the same action map and HUD used in play, without a physical controller.
var total := 0
var passed := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	total += 1
	passed += int(ok)
	print("PASS " if ok else "FAIL ",label)

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func click_at(at: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
		root.push_input(event,true)

func key(code: Key) -> void:
	for down in [true,false]:
		var press := InputEventKey.new()
		press.keycode = code
		press.physical_keycode = code
		press.pressed = down
		root.push_input(press,true)

func joy_axis(axis: JoyAxis,value: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = axis
	motion.axis_value = value
	Input.parse_input_event(motion)
	Input.flush_buffered_events()

func joy_press(code: JoyButton) -> void:
	for down in [true,false]:
		var press := InputEventJoypadButton.new()
		press.button_index = code
		press.pressed = down
		Input.parse_input_event(press)
		Input.flush_buffered_events()

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	var settings = root.get_node("Settings")
	settings.path = "res://.godot/m1_flow.cfg"
	settings.effects = true
	change_scene_to_file("res://app/Main.tscn")
	await scene_changed
	await ticks(3)
	var nodes := get_node_count()
	var listeners := root.focus_exited.get_connections().size()
	click_at(Vector2(310,415))
	await ticks(6)
	expect(current_scene.name=="Battle","M1 title button opens combat")
	var room = current_scene
	var player = room.player
	var f = room.fight
	expect(room.weapon.shots==0 and player.hp==100,"no phantom input")
	joy_axis(JOY_AXIS_RIGHT_X,0.13)
	await ticks(4)
	expect(room.weapon.shots==0,"aim dead zone")
	joy_axis(JOY_AXIS_RIGHT_X,1.0)
	joy_axis(JOY_AXIS_LEFT_Y,1.0)
	await ticks(6)
	expect(room.weapon.shots==1 and player.aim.dot(Vector2.RIGHT)>0.99 and player.position.y>360,"independent stick move and fire")
	joy_press(JOY_BUTTON_RIGHT_SHOULDER)
	await ticks(1)
	expect(room.weapon.get_child_count()>0 and room.weapon.get_child(0).returning,"right shoulder recall")
	joy_press(JOY_BUTTON_B)
	await ticks(2)
	expect(player.dash_left>0 and player.dash_direction.y>0.99,"joy dash")
	joy_axis(JOY_AXIS_RIGHT_X,0.0)
	joy_axis(JOY_AXIS_LEFT_Y,0.0)
	joy_press(JOY_BUTTON_START)
	await ticks(2)
	expect(paused,"Start opens pause menu")
	var left: float = player.dash_left
	await ticks(24)
	expect(player.dash_left==left,"dash freezes in pause")
	joy_press(JOY_BUTTON_START)
	await ticks(16)
	expect(not paused and player.dash_left<0.001,"resume after dash")
	joy_press(JOY_BUTTON_Y)
	await ticks(2)
	expect(player.position==Vector2(640,360) and room.weapon.shots==0,"controller restart")
	click_at(Vector2(1140,23))
	await ticks(2)
	click_at(Vector2(635,422))
	await ticks(2)
	expect(room.pause_screen.options.visible,"pause settings accessible")
	var options = room.pause_screen.options
	options.effects.button_pressed=false
	key(KEY_ESCAPE)
	await ticks(3)
	settings.effects = true
	settings.load_values()
	expect(paused and not settings.effects,"feedback preference persists")
	key(KEY_ESCAPE)
	await ticks(3)
	expect(not paused,"settings back to gameplay")
	room.fx.add_mark(Vector2(220,300),Vector2.RIGHT,20,"break")
	await ticks(2)
	expect(room.fx.marks.is_empty() and root.canvas_transform==Transform2D.IDENTITY,"reduced effects leave camera steady")
	settings.effects = true
	for n in 35:
		room.fx.add_mark(Vector2(220,300),Vector2.RIGHT,20,"break")
	await ticks(2)
	expect(room.fx.marks.size()==24 and root.canvas_transform!=Transform2D.IDENTITY,"damage effects bounded")
	await ticks(32)
	expect(room.fx.marks.is_empty() and root.canvas_transform==Transform2D.IDENTITY,"effects retire on time")
	key(KEY_R)
	await ticks(2)
	f._shoot(Vector2(420,360),Vector2.RIGHT)
	await ticks(3)
	var bolt = f.bolts.get_child(0)
	var before: Vector2 = bolt.position
	key(KEY_ESCAPE)
	await ticks(14)
	expect(paused and bolt.position==before,"ranged attack freezes")
	key(KEY_ESCAPE)
	await ticks(3)
	expect(not paused and bolt.position!=before,"projectile continues")
	player.hurt(100)
	await ticks(5)
	expect(f.finished() and room.hud.end_screen.visible,"lost round")
	click_at(Vector2(540,440))
	await ticks(4)
	expect(player.hp==100 and room.weapon.shots==0 and f.living==4,"retry by click consumes event")
	player.hurt(100)
	await ticks(4)
	key(KEY_ESCAPE)
	await ticks(6)
	expect(current_scene.name=="Main" and not paused,"Esc after death returns to title")
	for i in 10:
		current_scene.battle()
		await scene_changed
		await ticks(3)
		current_scene.fight._shoot(Vector2(420,360),Vector2.RIGHT)
		current_scene.player.hurt(8)
		await ticks(2)
		current_scene.pause_room()
		current_scene.pause_screen.back()
		await scene_changed
		await ticks(4)
	expect(get_node_count()==nodes and root.focus_exited.get_connections().size()==listeners,"ten battle exits clean")
	expect(get_nodes_in_group("player").size()==0 and root.canvas_transform==Transform2D.IDENTITY,"no past player or camera")
	await controller_round()
	print("M1_FLOW ",passed,"/",total)
	quit(0 if passed==total else 1)

func controller_round() -> void:
	# Only touch the action map. Let the player, weapon, collisions and waves run.
	# The new storefront sits just above the former five-wave entry.
	joy_press(JOY_BUTTON_DPAD_DOWN)
	await ticks(3)
	expect(root.gui_get_focus_owner().text=="五波开铺","D-pad reaches M2 from storefront")
	joy_press(JOY_BUTTON_DPAD_DOWN)
	await ticks(3)
	for code in [JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_UP]:
		for down in [true,false]:
			var button := InputEventJoypadButton.new()
			button.button_index = code
			button.pressed = down
			Input.parse_input_event(button)
			Input.flush_buffered_events()
			await ticks(5)
		if code==JOY_BUTTON_DPAD_DOWN:
			expect(root.gui_get_focus_owner().text=="木桩练习","D-pad selects practice")
	joy_press(JOY_BUTTON_A)
	await ticks(6)
	expect(current_scene.name=="Battle","controller confirms on title")
	if current_scene.name!="Battle":
		return
	var room = current_scene
	var f = room.fight
	var player = room.player
	root.focus_exited.emit()
	await ticks(4)
	expect(paused and room.pause_screen.visible,"focus loss in battle")
	var hp_before: int = player.hp
	var time_before: float = f.elapsed
	joy_press(JOY_BUTTON_DPAD_DOWN)
	await ticks(3)
	joy_press(JOY_BUTTON_DPAD_DOWN)
	await ticks(3)
	joy_press(JOY_BUTTON_A)
	await ticks(3)
	var panel = room.pause_screen.options
	expect(panel.visible and root.gui_get_focus_owner()==panel.slider,"D-pad enters pause settings")
	panel.slider.value = 31
	await ticks(8)
	expect(paused and room.prefs.volume==31 and f.elapsed==time_before and player.hp==hp_before,"change volume during pause")
	joy_press(JOY_BUTTON_START)
	await ticks(2)
	expect(paused and not panel.visible,"back from options remains paused")
	joy_press(JOY_BUTTON_DPAD_UP)
	await ticks(3)
	joy_press(JOY_BUTTON_DPAD_UP)
	await ticks(3)
	var confirm := InputEventJoypadButton.new()
	confirm.button_index = JOY_BUTTON_A
	confirm.pressed = true
	Input.parse_input_event(confirm)
	Input.flush_buffered_events()
	await ticks(45)
	confirm = confirm.duplicate()
	confirm.pressed = false
	Input.parse_input_event(confirm)
	Input.flush_buffered_events()
	await ticks(4)
	expect(not paused and room.weapon.shots==0,"hold A to resume without firing")
	if paused:
		room.pause_screen.resume()
	key(KEY_R)
	await ticks(3)
	var seen := []
	var max_living := 0
	var rest_clear := true
	var t := Time.get_ticks_usec()
	for i in 3600:
		if f.finished():
			break
		var aim := Vector2.ZERO
		var best := 343.0
		if f.stage==f.Stage.FIGHT:
			if f.wave not in seen:
				seen.append(f.wave)
			max_living = maxi(max_living,f.living)
			for foe in f.foes.get_children():
				var offset: Vector2 = foe.position-player.position
				if foe.hp>0 and offset.length()<best:
					best = offset.length()
					aim = offset.normalized()
		else:
			rest_clear = rest_clear and f.bolts.get_child_count()==0 and room.weapon.get_child_count()==0
		joy_axis(JOY_AXIS_RIGHT_X,aim.x)
		joy_axis(JOY_AXIS_RIGHT_Y,aim.y)
		await ticks(1)
	joy_axis(JOY_AXIS_RIGHT_X,0.0)
	joy_axis(JOY_AXIS_RIGHT_Y,0.0)
	print("PROFILE stick game us ",Time.get_ticks_usec()-t)
	print("STICK hp=",player.hp," shots=",f.last_wave_shots," kills=",room.kills," hits=",room.hits," time=",f.elapsed," first_hurt=",f.first_hurt)
	expect(seen==[0,1,2] and max_living==6,"reach mixed wave through stick input")
	expect(rest_clear,"no intermission projectiles")
	expect(f.stage==f.Stage.WON and room.kills==12 and room.hits==36,"win by right stick alone")
	joy_press(JOY_BUTTON_B)
	joy_axis(JOY_AXIS_RIGHT_X,1.0)
	await ticks(5)
	joy_axis(JOY_AXIS_RIGHT_X,0.0)
	expect(player.dash_left<=0 and room.weapon.get_child_count()==0 and room.hud.end_screen.visible,"block battle controls at end")
	joy_press(JOY_BUTTON_A)
	await ticks(6)
	expect(player.hp==100 and f.living==4 and f.wave==0 and room.weapon.shots==0,"controller confirms retry")
	Input.joy_connection_changed.emit(0,false)
	await ticks(4)
	expect(paused and room.pause_screen.visible,"simulated disconnect pauses battle")
	if paused:
		room.pause_screen.resume()
	await intermission(room)
	joy_press(JOY_BUTTON_START)
	await ticks(3)
	room.pause_screen.back()
	await scene_changed
	await ticks(12)
	expect(current_scene.name=="Main" and not paused,"controller round clean exit")

func mouse_hold(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(1010,300)
	event.global_position = event.position
	event.pressed = down
	root.push_input(event,true)

func intermission(room) -> void:
	# Finish these waves immediately to isolate the input transition.
	mouse_hold(true)
	for foe in room.fight.foes.get_children():
		foe.receive_bead(60,901,Vector2.RIGHT)
	await ticks(15)
	expect(room.held and room.weapon.shots==0 and room.fight.stage==room.fight.Stage.REST,"no firing between waves")
	await ticks(95)
	expect(room.weapon.shots==1 and room.fight.wave==1,"mouse hold spans waves")
	for foe in room.fight.foes.get_children():
		foe.receive_bead(60,902,Vector2.RIGHT)
	await ticks(15)
	mouse_hold(false)
	await ticks(95)
	expect(not room.held and room.weapon.shots==0 and room.fight.wave==2,"release during intermission cancels firing")
