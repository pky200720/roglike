extends "res://tests/m3_flow.gd"
const Stats = preload("res://m4/brick.gd")
const Trip = preload("res://m4/journey.gd")
const Arena = preload("res://m3/arena.gd")
const Foe = preload("res://actors/Foe.tscn")
const Hammer = preload("res://m4/hammer.gd")
const BrickBook = preload("res://m4/counter.gd")

func records() -> void:
	var valid := true
	var blue := 0
	for i in range(1,601):
		var plan := Trip.new(i,3)
		var b = plan.build
		var roll: Dictionary = plan.opening
		valid = valid and roll.items.size()==roll.grade and roll.items.all(func(id): return b.eligible(id) and roll.items.count(id)==1)
		valid = valid and roll.grade<=2
		if roll.grade==2:
			blue += 1
		valid = valid and b.trait_choices(plan.reward_rng).size()==3
	verify(valid and blue>0,"600 brick draws capped at blue")
	var g := Trip.new(423,5)
	g.prepare(1,true,false)
	verify(g.choose_model("stamp") and g.redraw() and g.build.model=="stamp","choose and redraw")
	g.opening = {"grade":3,"items":["weight","echo","guard"]}
	verify(g.take_opening() and g.build.level==4 and g.build.rank("weight")==1,"purple intact")
	verify(g.tickets==3 and not g.depart(true,"pierce") and not g.depart(true,"mortar"),"reject incompatible or private redemption")
	var short := Trip.new()
	verify(short.restore(g.snapshot()),"restore before redemption")
	short.tickets = 2
	verify(not short.depart(true,"haste") and short.tickets==2 and short.build.rank("haste")==0,"no redemption below three tickets")
	verify(g.depart(true,"haste") and g.build.rank("haste")==1 and g.tickets==0,"common redemption")
	var restored := Trip.new()
	verify(restored.restore(JSON.parse_string(JSON.stringify(g.snapshot()))) and restored.build.model=="stamp" and restored.build.level==4,"restore independent version")
	var invalid := g.snapshot()
	invalid.stats.model = "bloom"
	verify(not restored.restore(invalid),"cannot accept a bead save")
	g.phase = "won"
	verify("weight" not in g.keepable() and "echo" in g.keepable(),"private traits stay local")
	profile("roll and persistence")

func check_disk() -> void:
	var book := BrickBook.new()
	book.root = "res://.godot/m4-test-%d/"%int(Time.get_unix_time_from_system()*1000000)
	var g := Trip.new(423,0)
	g.prepare(1,false,false)
	g.opening = {"grade":2,"items":["breadth","mortar"]}
	verify(g.choose_model("stamp") and book.store_step(g),"save chosen model")
	verify(g.take_opening() and g.depart(false,"") and g.enter("11") and book.store_step(g),"commit first battle")
	var fresh := BrickBook.new()
	fresh.root = book.root
	fresh.load_saved()
	var resumed = fresh.open()
	verify(not fresh.blocked and fresh.generation==2 and resumed.phase=="fight" and resumed.build.model=="stamp" and resumed.build.level==3 and resumed.build.rank("mortar")==1,"brick disk resume")
	var file := FileAccess.open(book.folder(2)+"run.json",FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	fresh.load_saved()
	var backup = fresh.open()
	verify(not fresh.blocked and fresh.generation==1 and backup.phase=="draw" and backup.opening.items==g.opening.items,"recover earlier brick draw")
	fresh.free()
	book.free()
	profile("brick two-generation disk")

func step_hammer(w, count: int) -> void:
	for i in count:
		w._physics_process(1.0/60)

func test_hammer() -> void:
	var a := Arena.new()
	var w := Hammer.new()
	var p = preload("res://actors/Player.tscn").instantiate()
	var enemies := Node2D.new()
	for node in [a,w,p,enemies]:
		root.add_child(node)
		node.set_physics_process(false)
	a.configure("chain")
	w.arena = a
	p.reset()
	p.position = Vector2(410,180)
	var b := Stats.new()
	p.loadout = b
	var center := Vector2(610,180)
	for at in [center,center+Vector2(0,110),center+Vector2(84,0),Vector2(1058,180)]:
		var f = Foe.instantiate()
		f.setup(p,false,enemies.get_child_count()+1,at)
		enemies.add_child(f)
		f.hp = 50000
		f.set_physics_process(false)
	var first = enemies.get_child(0)
	var side = enemies.get_child(1)
	var forward = enemies.get_child(2)
	w.start(p,enemies,b)
	w.auto_fire()
	verify(not w.charging and w.shots==0,"manual by default")
	w.charge_at(center)
	step_hammer(w,25)
	verify(w.windup==1 and first.hp==50000 and w.shots==0,"hold does not hit")
	w.release_at(center)
	step_hammer(w,5)
	verify(first.hp==50000,"no early damage")
	step_hammer(w,1)
	verify(first.hp==49938 and side.hp==49938 and forward.hp==50000,"sweep width and depth")
	verify(not w.charge_at(center),"shared cooldown")
	w.start(p,enemies,b)
	b.model = "stamp"
	b.equip("echo")
	b.equip("mortar")
	w.charge_at(center)
	step_hammer(w,41)
	w.release_at(center)
	step_hammer(w,6)
	verify(first.hp==49847 and forward.hp==49909 and side.hp==49938 and b.shield==2,"stamp and one shield per swing")
	p.position += Vector2(0,155)
	step_hammer(w,62)
	verify(first.hp==49801 and w.echoes==1 and w.falls.is_empty() and b.shield==2,"single echo at original tile")
	w.start(p,enemies,b)
	p.position = Vector2(826,180)
	w.charge_at(Vector2(1150,180))
	verify(w.focus_point.x<860,"target clipped before wall")
	w.release_at(Vector2(1150,180))
	step_hammer(w,40)
	verify(enemies.get_child(3).hp==50000,"no damage beyond partition")
	w.start(p,enemies,b)
	p.position = Vector2(410,180)
	b.model = "sweep"
	b.path = "meteor"
	b.level = 4
	for k in 3:
		w.charge_at(center)
		step_hammer(w,26)
		w.release_at(center)
		var kinds := w.falls.map(func(e):return e.kind)
		verify("meteor" in kinds and ("street" in kinds)==(k==2),"purple third full sweep")
		step_hammer(w,54)
	b.model = "stamp"
	b.path = "bastion"
	b.shield = 4
	w.charge_at(center)
	step_hammer(w,41)
	w.release_at(center)
	verify(w.falls.size()==4 and b.shield==1,"both shield costs once")
	var hp: int = first.hp
	w.clear()
	step_hammer(w,65)
	verify(first.hp==hp and w.falls.is_empty() and not w.charging,"clear cancels delayed strikes")
	w.start(p,enemies,b)
	b.equip("seek")
	w.auto_fire()
	verify(w.charging and not w.manual_swing,"automatic trait")
	step_hammer(w,12)
	w.charge_at(center)
	verify(w.manual_swing and w.windup==0.0,"manual takeover starts own charge")
	w.cancel_charge()
	for j in 50:
		w.auto_fire()
		step_hammer(w,1)
	verify(w.auto_count==1,"automatic full strike")
	w.clear()
	b.slots = {"echo":1,"haste":3,"blast":1}
	b.path = "meteor"
	var totals := []
	var peak := 0
	var began := Time.get_ticks_usec()
	for visible in [false,true]:
		# Purple stamp spends a shield for each extra impact. Both runs must
		# start with the same supply, independent of the previous test.
		b.shield = 2
		w.reset_metrics()
		w.start(p,enemies,b)
		w.effects = visible
		var before_hits: int = w.hit_serial
		for f in enemies.get_children():
			f.hp = 5000000
		for k in 100:
			w.charge_at(center)
			step_hammer(w,30)
			w.release_at(center)
			step_hammer(w,18)
		step_hammer(w,60)
		peak = maxi(peak,w.peak)
		totals.append([w.damage_total,w.hit_serial-before_hits])
		verify(w.shots==100 and w.echoes==100 and w.denied==0 and w.falls.is_empty() and b.shield==0,"bounded impacts")
	verify(totals[0][0]>0 and totals[0][1]>0 and totals[0]==totals[1],"identical results without ornaments")
	print("BRICK STRESS 200 swings us=",Time.get_ticks_usec()-began," peak=",peak," cap=",w.MAX_FALLS," damage/hits=",totals)
	for node in [w,p,a,enemies]:
		node.free()
	profile("combat")

func snap(id: String) -> void:
	if pictures:
		await RenderingServer.frame_post_draw
		verify(root.get_texture().get_image().save_png("res://reports/m4-"+id+".png")==OK,"capture "+id)

func swing_button(down: bool, at := Vector2(780,395), button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = event.position
	event.button_index = button
	event.pressed = down
	root.push_input(event,true)

func play_brick() -> void:
	counter = root.get_node("BrickCounter")
	var old = root.get_node("Counter")
	var before: Dictionary = old.saved.duplicate(true)
	verify(counter.root!=old.root and not counter.disk,"isolated save path")
	# Match the release save volume even when the project lives on a shared drive.
	counter.root = "user://tests/brick-route-%d/"%int(Time.get_unix_time_from_system()*1000000)
	if pictures:
		counter.disk = true
	change_scene_to_file("res://app/Main.tscn")
	await scene_changed
	await ticks(12)
	await snap("title")
	click(current_scene.begin.get_global_rect().get_center())
	await scene_changed
	room = current_scene
	if pictures:
		root.focus_exited.disconnect(room._lost_focus)
	await ticks(18)
	await press("镇门")
	room = current_scene
	if pictures:
		root.focus_exited.disconnect(room._lost_focus)
	await ticks(18)
	verify(room.name=="BrickRun" and room.player.brick_equipped,"new game opens the shop and switches to brick")
	await snap("home")
	room.game.route_version = room.game.Route.LEGACY
	room.game.seed_id = 423
	room.game.reward_rng.seed = 418 ^ 0x27f1
	var easy := OS.get_cmdline_user_args().has("--easy")
	if easy:
		await press("普通")
	verify(room.game.plain and room.game.easy==easy,"explicit difficulty and blank start")
	verify(room.game.phase=="home" and room.game.build.model=="stamp" and room.game.model_chosen,"model before optional draw")
	await snap("pick")
	await press("开门收账")
	verify(room.game.phase=="doors" and room.game.build.rerolls==1 and room.game.build.level==1 and room.game.build.talents.is_empty(),"white start without draw")
	var g = room.game
	var manual_releases := 0
	var combat_max := 0
	var transition_max := 0
	for kind in ["coins","trait","style","tea","trait","forge","guard"]:
		await use_gate(kind)
		if kind=="tea":
			await press("喝茶上路")
			continue
		if kind=="coins":
			swing_button(true)
			await ticks(44)
			verify(room.weapon.charging and room.weapon.windup==1 and room.weapon.shots==0,"mouse hold")
			await snap("aim")
			var cursor := Vector2(832,398)
			swing_button(false,cursor)
			await ticks(3)
			verify(room.weapon.shots==1 and room.weapon.manual==1 and not room.weapon.charging and not room.held,"mouse release")
			verify(room.weapon.falls.size()==1 and (room.get_canvas_transform()*(room.weapon.falls[0].at+room.player.HAND)).is_equal_approx(cursor),"release follows cursor")
			await snap("fall")
			swing_button(true)
			await ticks(32)
			verify(room.weapon.charging and room.held,"holding through cooldown")
			swing_button(true,cursor,MOUSE_BUTTON_RIGHT)
			swing_button(false,cursor,MOUSE_BUTTON_RIGHT)
			swing_button(false)
			verify(not room.weapon.charging and not room.held and room.weapon.shots==1,"right-click cancels before release")
			swing_button(true)
			await ticks(4)
			room.pause_room()
			swing_button(false)
			room.pause_screen.resume()
			verify(not room.weapon.charging and not room.held and room.weapon.shots==1,"pause cannot cause a late release")
			room.reset_room()
			g = room.game
			await ticks(3)
			verify(room.weapon.shots==0 and g.build.model=="stamp","retry with same model")
		var captured := false
		var movement := ["move_right","move_down","move_left","move_up"]
		for tick in 8000:
			if g.phase!="fight":
				break
			if tick%78==0 and not OS.get_cmdline_user_args().has("--stationary"):
				var index := floori(tick/78.0)%4
				Input.action_release(movement[index-1])
				Input.action_press(movement[index])
			var target = room.weapon.target()
			if target and room.weapon.cooldown<=0.00001:
				var cursor: Vector2 = room.get_canvas_transform()*(target.position+room.player.HAND)
				if not room.held:
					swing_button(true,cursor)
				elif room.weapon.windup>=1.0:
					swing_button(false,cursor)
					manual_releases += 1
				else:
					var motion := InputEventMouseMotion.new()
					motion.position = cursor
					motion.global_position = cursor
					motion.button_mask = MOUSE_BUTTON_MASK_LEFT
					root.push_input(motion,true)
			if not captured and kind=="forge" and room.weapon.falls and room.weapon.falls[0].due+3==room.weapon.tick and (room.get_canvas_transform()*room.weapon.falls[0].at).y>240:
				captured = true
				await snap("impact")
			var began := Time.get_ticks_usec()
			await physics_frame
			var elapsed := Time.get_ticks_usec()-began
			frames.append(elapsed)
			if g.phase=="fight":
				combat_max=maxi(combat_max,elapsed)
			else:
				transition_max=maxi(transition_max,elapsed)
			heap_peak = maxi(heap_peak,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
		for action in movement:
			Input.action_release(action)
		await ticks(17)
		print("ROOM ",kind," ",g.phase," hp=",g.hp," kills=",g.kills)
		verify(g.phase!="lost" and g.phase!="fight","complete "+kind)
		if g.phase in ["lost","fight"]:
			return
		if kind=="trait":
			var choice := 0
			for id in ["guard","mortar","siphon","haste","weight","breadth","echo","sharp","blast"]:
				if id in g.choices:
					choice = g.choices.find(id)
					break
			var button: Button = room.hud.actions[choice]
			click(button.get_global_rect().get_center())
			await ticks(18)
		elif kind=="style":
			await snap("styles")
			await press("选择延迟爆发")
			verify(g.build.path=="meteor","style")
		elif kind=="forge":
			await press("确认锻造")
			verify(g.build.level==2 and g.build.model=="stamp","forge preserves stamp")
		if kind!="guard":
			verify(room.arena.visible and not room.weapon.falls and g.phase=="doors","same-room doors")
	verify(g.phase=="won" and g.kills==127 and room.weapon.auto_count==0,"manual full route")
	verify(manual_releases>0 and room.weapon.manual==manual_releases+1 and g.shots==manual_releases,"one cast per release, excluding retry")
	print("BRICK MOUSE easy=",g.easy," releases=",manual_releases," shots=",g.shots," auto=",room.weapon.auto_count)
	await snap("won")
	await press("直接回到当铺")
	verify(room.game.phase=="home" and counter.saved.is_empty() and old.saved==before,"independent settlement")
	frames.sort()
	print("PERF fixed_step_count=",frames.size()," p95_us=",frames[floori(frames.size()*0.95)]," max_us=",frames[-1]," engine_peak=",heap_peak," combat_max_us=",combat_max," transition_max_us=",transition_max)
	room.pause_screen.back()
	await scene_changed
	await ticks(30)

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	pictures = OS.get_cmdline_user_args().has("--pictures")
	root.content_scale_size = Vector2i(1280,720)
	records()
	check_disk()
	test_hammer()
	await play_brick()
