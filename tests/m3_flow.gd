extends "res://tests/m2_base.gd"
var room
var counter
var pictures := false
var frames := PackedInt64Array()
var heap_peak := 0

func capture(id: String) -> void:
	if not pictures:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var target := root.get_texture().get_image()
	verify(target.save_png("res://reports/m3-"+id+".png")==OK,"capture "+id)

func click(at: Vector2) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e,true)

func press(word: String) -> void:
	for b in room.hud.actions:
		if word in b.text:
			click(b.global_position+b.size*0.5)
			await ticks(18)
			return
	verify(false,"no "+word+" at "+room.game.phase+" buttons "+str(room.hud.actions.map(func(b):return b.text)))

func enter() -> void:
	var button: Button = current_scene.begin if counter.saved.is_empty() else current_scene.resume
	click(button.get_global_rect().get_center())
	await scene_changed
	room = current_scene
	# The automated route keeps ticking when another window gains focus.
	if pictures:
		root.focus_exited.disconnect(room._lost_focus)
	await ticks(18)
	verify(room.name=="Run","title entry")

func start(easy: bool) -> void:
	await press("正珠")
	if easy:
		await press("普通")
	verify(room.game.plain and room.game.easy==easy and not paused,"home configuration")
	room.game.reward_rng.seed = 418 ^ 0x27f1
	room.game.seed_id = 418
	room.game.route_version = room.game.Route.LEGACY
	while room.game.Route.create_legacy(room.game.seed_id)["11"].doors.size()!=3:
		room.game.seed_id += 1
	await press("开门收账")
	verify(counter.profile.cabinet=="" and room.game.build.rerolls==1 and not room.game.build.slots,"white start without drawing")
	verify(room.game.phase=="doors" and not paused and room.hud.gate_buttons.size()>=2,"start on floor")

func aim() -> void:
	var dist: float = room.game.build.reach()-5.0
	for foe in room.fight.foes.get_children():
		var delta: Vector2 = foe.position-room.player.position
		if foe.active and delta.length()<dist:
			dist = delta.length()
			room.tapped = delta.normalized()

func use_gate(kind: String, nearby := false) -> void:
	var g = room.game
	var gates: Array = g.exits()
	var i := gates.find_custom(func(id): return g.graph[id].kind==kind)
	if i<0 or g.phase!="doors":
		verify(false,"unavailable room "+kind)
		return
	var button: Button = room.hud.gate_buttons[i]
	var in_field: bool = room.arena.visible
	var at := button.get_global_rect().get_center()
	if not Rect2(0,0,1280,720).has_point(at):
		print("GATE ",at," steps=",room.decor.steps," player=",room.player.position," clear=",g.cleared_at," view=",room.arena.view()," tag=",button.text)
	verify(button.text==g.prize(gates[i]) and Rect2(0,0,1280,720).has_point(at),"reward on door")
	if nearby:
		room.player.position = room.decor.steps[i]+Vector2(0,24) if in_field else Vector2(room.decor.center(i),212)
		await ticks(2)
		for down in [true,false]:
			var e := InputEventKey.new()
			e.physical_keycode = KEY_E
			e.keycode = KEY_E
			e.pressed = down
			root.push_input(e,true)
	else:
		click(at+Vector2(0,87) if in_field else Vector2(room.decor.center(i),135))
	await ticks(18)
	verify(g.trail.back()==gates[i] and g.kind()==kind,"right room")

func walk(side: int) -> void:
	var g = room.game
	var trigger := Time.get_ticks_usec()
	var plan := ["trait","forge","pawn","forge","market","trait","guard"] if side==0 else ["talent","trait","style","talent","trait","forge","guard"]
	var paid := 0
	for step in range(1,8):
		var kind: String = plan[step-1]
		var old_level: int = g.build.level
		var old_slots: Dictionary = g.build.slots.duplicate()
		var cash: int = g.build.coins
		if step==2:
			verify(room.hud.gate_buttons.size()==3,"three door room")
			await capture("doors")
		if step==3:
			await capture("pawn-door")
		if step==4:
			await capture("special")
		await use_gate(kind,step==1)
		if g.trail.size()!=step:
			return
		verify(g.trail.size()==step and g.build.coins==cash and g.build.level==old_level,"no early prize")
		if kind=="pawn":
			verify(g.phase=="contract" and room.fight.living==0 and paused,"pawn standalone")
			await capture("pawn")
			await press("双腿")
			await press("确认落印")
			verify(g.build.deal=="legs" and g.tickets==paid,"contract does not count as a clear")
		elif kind=="market":
			await capture("market")
			await press("离开夜市")
		elif kind=="tea":
			await press("喝茶上路")
			verify(g.build.shield>=4 and not g.leave_stop(),"rest once")
		else:
			var prior_kills: int = g.kills
			var amount: int = g.income()
			verify(room.arena.shape==g.graph[g.trail.back()].layout and not g.forge(),"preview and combat agree")
			verify(room.fight.foes.get_children().all(func(foe):return not room.arena.view().grow(52).has_point(foe.position)),"off-screen entry")
			verify(room.fight.living>0 and not g.enter("71") and room.hud.gate_buttons.is_empty(),"doors locked")
			var movement := ["move_right","move_down","move_left","move_up"]
			for tick in 6500:
				if g.phase!="fight":
					break
				if tick==390 and step==3:
					await capture("battle")
				if side==1 and tick%84==0:
					var segment := floori(tick/84.0)%4
					Input.action_release(movement[segment-1])
					Input.action_press(movement[segment])
				if side==1 and room.player.recharge<=0 and room.fight.foes.get_children().any(func(f): return f.active and not f.ranged and f.state==f.State.WINDUP and f.timer<0.22 and f.position.distance_to(room.player.position)<85):
					room.player.dash_requested = true
				aim()
				var began := Time.get_ticks_usec()
				await physics_frame
				if pictures and g.phase=="fight" and tick>3:
					frames.append(Time.get_ticks_usec()-began)
					heap_peak = maxi(heap_peak,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
			for action in movement:
				Input.action_release(action)
			await ticks(17)
			print("CHECK station=",step," hp=",g.hp," kills=",g.kills-prior_kills," shots=",g.shots," t=",snappedf(g.time,0.1)," traits=",g.build.slots," learned=",g.build.talents)
			verify(g.phase not in ["fight","lost"],"clear "+g.place())
			if g.phase in ["fight","lost"]:
				print("FAIL layer ",step," phase ",g.phase," hp ",g.hp)
				return
			verify(g.kills-prior_kills==g.Route.ENEMIES[step-1],"all reinforcements before reward")
			verify(g.build.coins==cash+amount and room.weapon.balls.is_empty() and room.weapon.queue.is_empty() and not room.fight.bolts.get_child_count(),"coins and cleanup")
			if step==7:
				break
			paid += 1
			if kind=="forge":
				verify(g.phase=="forge" and g.build.level==old_level and g.choices.is_empty(),"upgrade only after fight")
				await capture("forge")
				if old_level==1:
					await press("确认锻造")
				else:
					await press("稳定精炼")
					await press(g.build.catalog()[g.choices[0]][0])
				verify(g.build.level==2 and (g.build.slots==old_slots)==(old_level==1) and not g.forge(),"smith resolves only once")
				await capture("forged")
			elif kind=="talent":
				var pick: String = g.choices[0]
				for id in ["vault","pace","count","drum","spark","wrist","coat"]:
					if id in g.choices:
						pick = id
						break
				await press("习得"+g.build.Traits.NAMES[pick])
				verify(pick in g.build.talents and g.build.slots==old_slots,"learn after winning")
			elif kind=="trait":
				verify(g.phase=="reward" and g.choices.size()==3 and amount==0,"only trait reward")
				if side==0 and step==1:
					await capture("traits")
				if g.build.rerolls:
					await press("重掷")
				var index := 0
				for choice in ["guard","siphon","haste","sharp","echo","split","finish","ward","blast","pierce","magnet","balance"]:
					if choice in g.choices:
						index = g.choices.find(choice)
						break
				click(room.hud.actions[index].global_position+Vector2(45,20))
				await ticks(18)
				verify(g.build.slots!=old_slots and g.build.level==old_level,"trait keeps grade")
			elif kind=="style":
				verify(g.phase=="style","style only")
				await press("清群招式")
				verify(g.build.path=="fan" and g.build.slots==old_slots,"technique separate")
			else:
				verify(g.choices.is_empty() and g.build.slots==old_slots and amount>0,"cash only")
		if kind in ["forge","trait","style","coins","talent"]:
			verify(room.arena.visible and room.player.visible and room.decor.steps.size()==g.exits().size() and g.cleared_at==room.player.position and room.player.collision_mask==room.arena.WALL,"open exits on same floor")
		verify(g.phase=="doors" and not paused and g.earned==paid,"return to gate")
		verify(g.build.level==(2 if step>=(2 if side==0 else 6) else 1),"grade invariant")
	print("WALK seed=",g.seed_id," ",g.trail," hp=",g.hp," kills=",g.kills," shots=",g.shots," auto=",room.weapon.auto_count," quality=",g.quality()," time=",g.time," us=",Time.get_ticks_usec()-trigger)
	verify(g.phase=="won" and g.tickets==paid+2 and g.earned==paid+2,"finish")
	verify(room.weapon.auto_count==0,"manual including final room")
	await capture("result")
	var id = g.keepable()[0]
	await press(g.build.catalog()[id][0])
	await press("确认寄存")
	verify(counter.profile.cabinet==id,"actual cabinet")
	verify(room.game.phase=="home" and not paused and counter.saved.is_empty() and counter.profile.tickets==paid+2,"back home")

func run() -> void:
	pictures = OS.get_cmdline_user_args().has("--pictures")
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	counter = root.get_node("Counter")
	if pictures:
		counter.root = "res://.godot/m3-display-%d/"%int(Time.get_unix_time_from_system()*1000000)
		counter.disk = true
	change_scene_to_file("res://app/Main.tscn")
	await scene_changed
	await ticks(8)
	await capture("main")
	await enter()
	await capture("home")
	await start(true)
	var old_map: Dictionary = room.game.graph.duplicate(true)
	room.pause_screen.back()
	await scene_changed
	await ticks(6)
	await enter()
	verify(room.game.phase=="doors" and room.game.easy and room.game.graph==old_map,"resume checkpoint")
	await walk(0)
	if room.game.phase!="home":
		return
	await press("正珠")
	await press("开门收账")
	await press("赎回并选门")
	await use_gate("trait")
	verify(room.game.tickets==3 and counter.profile.cabinet=="","redeem")
	room.player.hurt(999)
	await ticks(22)
	verify(room.game.phase=="lost" and counter.saved.phase=="lost","pending death")
	await press("回到当铺")
	verify(room.game.phase=="home","death home")
	await press("正珠")
	await press("开门收账")
	await press("放弃本局")
	await press("继续本局")
	await press("放弃本局")
	await press("确认放弃")
	await press("回到当铺")
	verify(room.game.phase=="home","abandon flow")
	# Independent wallet for a symmetric test of the other branch.
	counter.profile.tickets=0
	room.game.tickets=0
	await start(false)
	await walk(1)
	room.pause_screen.back()
	await scene_changed
	await ticks(28)
	if pictures:
		frames.sort()
		print("PERF fixed_step_count=",frames.size()," p95_us=",frames[floori(frames.size()*0.95)]," max_us=",frames[-1]," engine_peak=",heap_peak)
		var end := Time.get_ticks_msec()+450
		while Time.get_ticks_msec()<end:
			await process_frame
