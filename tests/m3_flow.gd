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
	click(Vector2(317,283))
	await scene_changed
	room = current_scene
	await ticks(18)
	verify(room.name=="Run","title entry")

func start(easy: bool) -> void:
	await press("抽取算盘")
	if easy:
		await press("普通")
	verify(room.game.plain and room.game.easy==easy and not paused,"home configuration")
	room.game.reward_rng.seed = 418 ^ 0x27f1
	room.game.seed_id = 418
	await press("开门收账")
	await press("带上白板")
	verify(room.game.phase=="redeem" and paused,"cabinet before battle")
	await press("直接去南街")
	verify(room.game.phase=="fight" and room.weapon.shots==0,"manual first room")

func aim() -> void:
	var dist := 355.0
	for foe in room.fight.foes.get_children():
		var delta: Vector2 = foe.position-room.player.position
		if foe.active and delta.length()<dist:
			dist = delta.length()
			room.tapped = delta.normalized()

func walk(side: int) -> void:
	var g = room.game
	var trigger := Time.get_ticks_usec()
	for step in range(1,8):
		verify(g.trail.size()==step,"path length")
		if step==4:
			if g.phase=="market":
				await capture("market")
				var old: int = g.build.coins
				if g.stock!="":
					await press("20 铜钱")
					verify(g.build.coins==old-20,"purchase")
				await press("离开夜市")
			else:
				await press("喝茶上路")
				verify(g.build.shield>=4,"rest")
		else:
			var amount: int = g.income()
			var cash: int = g.build.coins
			verify(g.phase=="fight" and room.fight.living>0 and not g.enter("71"),"doors locked")
			for tick in 2500:
				if g.phase!="fight":
					break
				if tick==49 and step==3:
					await capture("battle")
				aim()
				var began := Time.get_ticks_usec()
				await physics_frame
				if pictures and g.phase=="fight" and tick>3:
					frames.append(Time.get_ticks_usec()-began)
					heap_peak = maxi(heap_peak,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
			await ticks(17)
			verify(g.phase not in ["fight","lost"] and paused,"room "+g.place())
			if g.phase in ["fight","lost"]:
				print("FAIL combat layer ",step," phase ",g.phase," hp ",g.hp," remaining ",room.fight.living)
				return
			verify(g.build.coins==cash+amount and room.weapon.balls.is_empty() and room.weapon.queue.is_empty() and not room.fight.bolts.get_child_count(),"coins and cleanup")
			if step==7:
				break
			if step==3:
				await press("清群" if side==0 else "追单")
			verify(g.phase=="reward" and g.build.level==g.wave+1,"one reward per room")
			if step==1:
				await press("重掷")
			var index := 0
			for choice in ["guard","siphon","balance","haste","sharp","echo","split"]:
				if choice in g.choices:
					index = g.choices.find(choice)
					break
			click(room.hud.actions[index].global_position+Vector2(45,20))
			await ticks(18)
			if step==3:
				if side==0:
					await press("双腿")
					await press("确认落印")
				else:
					await press("不签")
		verify(g.phase=="doors" and g.earned==mini(step,3)+maxi(step-4,0),"no duplicate tickets")
		if step==2:
			await capture("doors")
		await press("正门" if step==6 else ("左门" if side==0 else "右门"))
	print("WALK ",g.trail," hp=",g.hp," kills=",g.kills," shots=",g.shots," auto=",room.weapon.auto_count," time=",g.time," us=",Time.get_ticks_usec()-trigger)
	verify(g.phase=="won" and g.tickets==7 and g.earned==7 and g.kills==34 and g.build.level==6,"finish")
	verify(room.weapon.auto_count==0,"manual including final room")
	await capture("result")
	if g.keepable():
		var id = g.keepable()[0]
		await press(g.Build.AFFIX[id][0])
		await press("确认寄存")
		verify(counter.profile.cabinet==id,"actual cabinet")
	else:
		await press("直接回到")
	verify(room.game.phase=="home" and not paused and counter.saved.is_empty() and counter.profile.tickets==7,"back home")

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
	room.pause_screen.back()
	await scene_changed
	await ticks(6)
	await enter()
	verify(room.game.phase=="fight" and room.game.easy and room.game.wave==1,"resume checkpoint")
	await walk(0)
	if room.game.phase!="home":
		return
	await press("抽取算盘")
	await press("开门收账")
	await press("带上白板")
	await press("赎回并出门")
	verify(room.game.tickets==4 and counter.profile.cabinet=="","redeem")
	room.player.hurt(999)
	await ticks(22)
	verify(room.game.phase=="lost" and counter.saved.phase=="lost","pending death")
	await press("回到当铺")
	verify(room.game.phase=="home","death home")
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
