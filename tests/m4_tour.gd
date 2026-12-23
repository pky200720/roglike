extends "res://tests/m4_brick.gd"
## Both routes use the actual gates, waves, reward buttons and save slots.
## --play uses regular combat. The shorter UI pass dispatches hits to each spawn.
var play := false
var pure_brick := false
var normal := false
var dodges := 0

# Optional comparison with the same seed, enemies, equipment and route.
func avoid_warning(enemies: Array) -> void:
	var player = room.player
	if not player.can_dash() or player.protected_time>0 or room.held:
		return
	var danger := false
	for bolt in room.fight.bolts.get_children():
		var delta: Vector2 = player.position-bolt.position
		if delta.length()<49 and delta.dot(bolt.direction)>0 and absf(delta.cross(bolt.direction))<24:
			danger = true
	for foe in enemies:
		if not foe.active or foe.state!=foe.State.WINDUP or foe.timer>0.10:
			continue
		if foe.role=="captain" and not foe.rays:
			danger = danger or player.position.distance_to(foe.mark)<foe.STOMP+12
		elif foe.role=="spear":
			danger = danger or absf((player.position-foe.position).cross(foe.lock))<32
		else:
			danger = danger or foe.position.distance_to(player.position)<65
	if danger:
		dodges += 1
		for down in [true,false]:
			var e := InputEventKey.new()
			e.physical_keycode = KEY_SPACE
			e.keycode = KEY_SPACE
			e.pressed = down
			root.push_input(e,true)

func chapter_fight(brick: bool) -> void:
	var g = room.game
	var movement := ["move_right","move_down","move_left","move_up"]
	var captain := false
	var boss_tick := -1
	var boss_frames := -1
	var frame_start := frames.size()
	var dodge := OS.get_cmdline_user_args().has("--dodge")
	var peak := 0
	var started: int = g.kills
	for tick in 11000:
		if g.phase!="fight":
			break
		peak = maxi(peak,room.fight.living)
		var enemies: Array = room.fight.foes.get_children()
		for enemy in enemies:
			if enemy.role=="captain" and not captain:
				verify(g.depth()==10 and enemy.number==30,"captain in final wave only")
				captain = true
				boss_tick = tick
		if captain and boss_frames<0 and (not is_instance_valid(room.fight.commander) or not room.fight.commander.active):
			boss_frames = tick-boss_tick
		if not play:
			for enemy in enemies:
				if enemy.active:
					enemy.receive_bead(99999,1000+tick,Vector2.RIGHT)
		else:
			if tick%78==0:
				var i := floori(tick/78.0)%4
				Input.action_release(movement[i-1])
				Input.action_press(movement[i])
			if dodge:
				avoid_warning(enemies)
			var target = room.weapon.target()
			if brick and target and room.weapon.cooldown<=0.00001:
				var cursor: Vector2 = room.get_canvas_transform()*(target.position+room.player.HAND)
				if not room.held:
					swing_button(true,cursor)
				# Full stamps one-shot the early easy enemies. Open room two
				# with light strikes until a surviving target can take a pursuit.
				elif room.weapon.windup>=1 or (g.depth()==2 and room.weapon.bamboo_hits==0):
					swing_button(false,cursor)
			elif not brick:
				aim()
		var begin_us := Time.get_ticks_usec()
		await physics_frame
		frames.append(Time.get_ticks_usec()-begin_us)
	for action in movement:
		Input.action_release(action)
	await ticks(18)
	if g.depth()==10 or g.phase=="lost":
		var w = room.weapon
		print("REPORT ",g.build.model," room=",g.depth()," hp=",g.hp," received=",g.damage," captain_frames=",boss_frames if boss_frames>=0 else (frames.size()-frame_start-boss_tick if captain else -1)," valid=",w.valid_casts," bamboo trigger/sent/hit/kill/lost/wall=",[w.bamboo_triggers,w.bamboo_sent,w.bamboo_hits,w.bamboo_lethal,w.bamboo_lost,w.bamboo_blocked]," dodge_keys=",dodges," impacts=",w.impacts)
	var id: String = g.trail.back()
	print("ROOM 418 ",g.build.model," n=",g.depth()," id=",id," kind=",g.kind()," layout=",g.graph[id].layout," phase=",g.phase," hp=",g.hp," kills=",g.kills-started," peak=",peak," shots=",g.shots," bamboo=",room.weapon.bamboo_hits," tickets=",g.tickets)
	verify(g.phase not in ["lost","fight"] and g.kills-started==g.Route.enemy_count(id,g.graph[id]),"all enemies cleared, room "+id)
	verify(captain==(g.depth()==10) and peak<=room.fight.limit,"spawn cap and boss")

func kit_key(code: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		root.push_input(e,true)
	await ticks(18)

func tour(brick: bool) -> void:
	counter = root.get_node("BrickCounter" if brick else "Counter")
	counter.root = "user://tests/tour-055-%d/"%int(Time.get_unix_time_from_system()*1000000)
	counter.disk = true
	var path := "res://m4/Run.tscn" if brick else "res://m3/Run.tscn"
	change_scene_to_file(path)
	await scene_changed
	room = current_scene
	if pictures:
		root.focus_exited.disconnect(room._lost_focus)
	await ticks(18)
	var g = room.game
	g.seed_id = 418
	g.reward_rng.seed = 418 ^ 0x27f1
	await press("镇门" if brick else "正珠")
	if play and not normal:
		await press("普通")
	await press("开门收账")
	verify(g.easy==(play and not normal) and g.room_count()==10,"start white")
	var pure := not brick or pure_brick
	var plan := ["charm","talent","trait","forge","style","trait","talent","forge","trait","guard"]
	for n in range(1,11):
		var kind: String = plan[n-1] if not pure or n==10 else "charm"
		if n==1 and not brick:
			await capture("055-doors")
		await use_gate(kind,n==1)
		if g.phase!="fight":
			return
		verify(g.depth()==n and not g.choose_charm("E025"),"no prize on entry")
		if n==10 and pure:
			var kit = g.build.charms
			verify(g.plain and g.build.level==1 and not g.build.slots and not g.build.talents and not g.redeemed and g.build.path=="" and kit.receipts.size()==9 and kit.power()==28 and kit.worn.size()==6 and kit.spare.size()==2 and kit.worn.all(func(k): return k<"E034"),"six whites, no inheritance or weapon upgrades")
			print("CHALLENGE ",g.build.model," easy=",g.easy," worn=",kit.worn," spare=",kit.spare," tickets=",g.tickets," time=",g.time)
			await capture("055-belt")
		await chapter_fight(brick)
		if g.phase in ["lost","fight"]:
			return
		var feet: Vector2 = room.player.position
		var c = g.build.charms
		match kind:
			"charm","guard":
				verify(paused and g.phase=="charm" and g.tickets==mini(n,9) and counter.saved.choices==g.choices,"save pending reward")
				if n==10:
					# The next scene has a new weapon instance. Sample local counters here.
					if play:
						verify(g.shots>0 and room.weapon.bamboo_hits>0 and room.weapon.auto_count==0,"real attacks and pursuit")
					await capture("055-boss-"+g.build.model)
					room.pause_screen.back()
					await scene_changed
					await ticks(6)
					counter.load_saved()
					change_scene_to_file(path)
					await scene_changed
					room = current_scene
					if pictures:
						root.focus_exited.disconnect(room._lost_focus)
					await ticks(18)
					g = room.game
					c = g.build.charms
					verify(g.phase=="charm" and g.choices==c.BOSS and paused and room.arena.visible,"resume boss prize from disk")
				if n==1 and not brick:
					await capture("055-bamboo")
				var id: String = g.choices[0]
				if pure and n<10:
					for white in [c.BAMBOO,c.SHELL,c.SCENT,c.LAMP,c.COMB,c.MIRROR]:
						if white in g.choices:
							id = white
							break
				var count: int = c.receipts.size()
				print("CHOICE ",n," ",g.choices," take=",id)
				await press("查看"+c.NAMES[id])
				if n==1:
					await press("返回选择")
					verify(c.receipts.size()==count and g.phase=="charm","cancel preview")
					await press("查看"+c.NAMES[id])
				if c.worn.size()==6:
					if n==7:
						await capture("055-replace")
					if c.spare.size()<2:
						var green: Array = c.worn.filter(func(k): return k>="E034")
						if id<"E034" and green:
							await press("替换"+c.NAMES[green[0]])
							verify(green[0] in c.spare and id in c.worn,"new white equipped and replaced item stored")
						else:
							await press("放入备用")
					elif n==9:
						await press("领取后舍弃")
						await press("再想想")
						verify(g.phase=="charm" and c.receipts.size()==count,"no discard until confirmed")
						await press("领取后舍弃")
						await press("确认舍弃")
					else:
						await press("替换"+c.NAMES[c.worn[1]])
						await press("确认舍弃")
				else:
					await press("确认领取并收铺" if n==10 else "确认佩戴")
				if pure and n==8:
					await kit_key(KEY_I)
					verify(paused and room.hud.managing,"I pauses gates")
					await kit_key(KEY_ESCAPE)
					verify(not paused and not room.hud.managing and g.phase=="doors","Esc closes kit without leaving the run")
					await press("整理饰品")
					var old: String = c.worn[0]
					var next: String = c.spare[0]
					await press(c.NAMES[old])
					await capture("055-kit")
					await press("互换 · "+c.NAMES[next])
					verify(paused and room.hud.managing and old in c.spare and next in c.worn and counter.open().build.charms.worn==c.worn,"swap checkpoint")
					await press(c.NAMES[old])
					await press("互换 · "+c.NAMES[next])
					await press("完成换装")
					verify(not paused and c.worn[0]==old and c.spare[0]==next and c.power()==26,"swapped back, no growth")
				verify(c.receipts.size()==count+1 and not g.choose_charm(id),"claim once")
			"forge":
				if g.build.level==1:
					await press("确认锻造")
				else:
					await press("稳定精炼")
					await press(g.build.catalog()[g.choices[0]][0])
			"style": await press("选择延迟爆发")
			"trait":
				var pick := 0
				for id in ["mortar","siphon","guard","echo","weight","haste","sharp","blast"]:
					if id in g.choices:
						pick = g.choices.find(id)
						break
				click(room.hud.actions[pick].get_global_rect().get_center())
				await ticks(18)
			"talent": await press("习得"+g.build.Traits.NAMES[g.choices[0]])
		if n<10:
			verify(g.phase=="doors" and room.player.position==feet and not paused and room.arena.visible,"same arena "+str(n))
		if failures:
			return
	verify(g.phase=="won" and g.earned==11 and g.tickets==11 and g.kills==204,"ten rooms once")
	await capture("055-won-"+g.build.model)
	await press("直接回到当铺")
	verify(room.game.phase=="home" and counter.saved.is_empty() and counter.profile.tickets==11,"settle once")
	frames.sort()
	print("TOUR 418 ",g.build.model," play=",play," steps=",frames.size()," p95_us=",frames[floori(frames.size()*0.95)]," p99_us=",frames[floori(frames.size()*0.99)]," max_us=",frames[-1])
	frames.clear()
	room.pause_screen.back()
	await scene_changed
	await ticks(8)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--check"):
		quit(2)
		return
	play = args.has("--play")
	pictures = args.has("--pictures")
	pure_brick = args.has("--pure-brick")
	normal = args.has("--normal")
	root.content_scale_size = Vector2i(1280,720)
	if not pure_brick:
		await tour(false)
	if not failures and (not normal or pure_brick):
		await tour(true)
