extends "res://tests/m4_brick.gd"
## Shorten only the route to the smithy. Trial enemies run with normal physics.
const Journey = preload("res://m3/journey.gd")
const Smith = preload("res://m3/smith.gd")

func arrive(brick: bool, grade: int, at: int, save := false):
	var g = Trip.new(418) if brick else Journey.new(418)
	g.prepare(1,false,grade==0)
	g.choose_model("stamp" if brick else "plain")
	g.opening = {"grade":grade,"items":["sharp","haste"].slice(0,grade)}
	if save:
		verify(counter.store_step(g),"save opening")
	g.take_opening()
	g.depart(false,"")
	for n in range(1,at+1):
		var kind := "forge" if n==at else "charm"
		for id in g.exits():
			if g.graph[id].kind==kind:
				g.enter(id)
				break
		g.clear_wave(94,0,false)
		if g.phase=="charm":
			g.choose_charm(g.choices[0],"","discard")
	g.build.heals_left = 2
	return g

func rules() -> void:
	for cls in [Journey,Trip]:
		var counts := [0,0,0,0]
		for seed_id in range(1,601):
			var run = cls.new(seed_id,2)
			counts[run.opening.grade] += 1
			run.redraw()
			counts[run.opening.grade] += 1
		verify(counts[3]==0 and counts[2]>0 and counts[1]>0 and counts[0]>0 and counts[0]+counts[1]+counts[2]==1200,"first draw and reroll capped at blue")
		print("SMITH draws ",counts)
		var old = cls.new(418)
		old.prepare(1,false,false)
		old.opening = {"grade":3,"items":["guard","sharp","haste"]}
		var copy = cls.new()
		verify(copy.restore(old.snapshot()) and copy.take_opening() and copy.build.level==4 and copy.build.slots.size()==3,"legacy purple retained")
		var g = arrive(cls==Trip,0,4)
		verify(g.forge(false) and g.choices.size()==3 and not g.reroll() and copy.restore(g.snapshot()) and copy.choose(copy.choices[0]) and copy.build.level==1 and copy.build.slots.size()==1,"blank fallback")
		g = arrive(cls==Trip,2,4)
		verify(not g.forge() and g.phase=="forge" and g.forge(false) and g.choices==["sharp","haste"] and not g.choose("guard"),"blue room four")
		var bad: Dictionary = g.snapshot()
		bad.choices = ["guard"]
		verify(not copy.restore(bad),"reject unowned choice")
		g = arrive(cls==Trip,0,4)
		for id in ["sharp","haste","guard","siphon","echo","blast"]:
			while g.build.eligible(id):
				g.build.equip(id)
		verify(g.forge(false) and g.choices.size()==3 and g.choose(g.choices[0]) and g.phase=="replace" and copy.restore(g.snapshot()),"six maxed slots")
		verify(copy.replace("") and copy.phase=="reward" and copy.choose(copy.choices[0]) and copy.replace("echo") and copy.phase=="doors" and copy.build.slots.size()==6,"cancel and replace")
		g = arrive(cls==Trip,2,8)
		verify(g.forge() and not g.clear_wave(94,0,false) and not g.finish_trial(0,0,true) and not g.finish_trial(94,1,true),"no early or duplicate trial reward")
		bad = g.snapshot()
		bad.trial = Smith.ELITE
		verify(not copy.restore(bad),"reject wrong trial")
		bad.erase("trial")
		verify(not copy.restore(bad),"cannot replay the paid wave in a trial slot")
	var easy = arrive(false,1,4)
	easy.easy = true
	easy.build.heals_left = -1
	easy.build.add_shield(6)
	verify(easy.forge() and easy.finish_trial(71,0,true) and easy.hp==71 and easy.build.shield==6 and easy.tickets==4 and easy.build.heals_left==-1,"no second heal, ticket or coat")
	var boss := Journey.new(418)
	boss.prepare(1,false,true)
	boss.take_opening()
	boss.depart(false,"")
	for n in range(1,11):
		for id in boss.exits():
			if boss.graph[id].kind in ["guard","charm"]:
				boss.enter(id)
				break
		boss.clear_wave(80,0,false)
		boss.choose_charm(boss.choices[0],"","discard")
	var saved := Journey.new()
	verify(boss.phase=="won" and boss.materials==1 and not boss.choose_charm("E025") and saved.restore(boss.snapshot()) and saved.materials==1,"single chapter boss material")
	verify(Smith.offer(3,1,7)=="" and Smith.offer(3,1,8)==Smith.KILN and Smith.offer(3,2,1)==Smith.KILN,"kiln room gate")
	verify(Smith.offer(4,1,10,1)=="" and Smith.offer(4,2,1,0)=="" and Smith.offer(4,2,1,1)==Smith.GOLD and Smith.cost(Smith.GOLD)==1,"chapter and boss material gates")
	verify(Smith.result(4,Smith.GOLD,true,true)==5 and Smith.result(4,Smith.GOLD,false,true)==4 and Smith.result(4,Smith.GOLD,true,false)==4,"gold requires victory")
	var beads := ["S002","S004","W002","W004"]
	var stamp := ["S013","S014","W001","W025"]
	verify(Smith.awakening("珠盘",5,beads,["P009"])=="B1-23" and Smith.awakening("重印",5,stamp,["P017"])=="B2-23","catalogue recipes")
	verify(Smith.awakening("珠盘",4,beads,["P009"])=="" and Smith.awakening("重印",5,beads,["P017"])=="" and Smith.awakening("重印",5,stamp,[])=="" and Smith.awakening("珠盘",5,["S002","S002","W002","W004"],["P009"])=="","distinct traits and matching talent")
	profile("rules")

func setup_room(brick: bool, grade: int, at: int) -> void:
	counter = root.get_node("BrickCounter" if brick else "Counter")
	counter.root = "user://tests/smith-%d/"%Time.get_ticks_usec()
	counter.disk = true
	counter.saved = {}
	counter.profile = {"active":0,"tickets":0,"last":0,"cabinet":""}
	change_scene_to_file("res://m4/Run.tscn" if brick else "res://m3/Run.tscn")
	await scene_changed
	room = current_scene
	if pictures:
		root.focus_exited.disconnect(room._lost_focus)
	await ticks(12)
	room.game = arrive(brick,grade,at,true)
	room.transition()
	await ticks(18)
	verify(room.game.phase=="forge" and not room.saving_failed and counter.saved.phase=="forge","smith UI and save")

func fight_trial(brick: bool, break_it: bool) -> void:
	var g = room.game
	var w = room.weapon
	var broken := false
	var targets_valid := true
	var left := -1
	frames.clear()
	for step in 2700:
		if g.phase!="fight":
			break
		var stove = room.fight.furnace
		if stove:
			left = stove.hp
			if not stove.active:
				broken = true
				for foe in room.fight.foes.get_children():
					if foe.active and foe.target!=room.player:
						targets_valid = false
		if step==240 and not brick and not break_it:
			await capture("055b-kiln")
		if not break_it or broken:
			if brick:
				var target = w.target()
				if target and w.cooldown<=0.00001:
					var cursor: Vector2 = room.get_canvas_transform()*(target.position+room.player.HAND)
					if not room.held:
						swing_button(true,cursor)
					elif w.windup>=1:
						swing_button(false,cursor)
			else:
				aim()
		var started := Time.get_ticks_usec()
		await physics_frame
		frames.append(Time.get_ticks_usec()-started)
	await ticks(18)
	frames.sort()
	print("SMITH ",g.build.model," broken=",broken," kiln=",left," hp=",g.hp," kills=",g.kills," shots=",g.shots," phase=",g.phase," steps=",frames.size()," p95_us=",frames[floori(frames.size()*0.95)]," p99_us=",frames[floori(frames.size()*0.99)]," max_us=",frames[-1]," peak_B=",OS.get_static_memory_peak_usage())
	verify(broken==break_it and targets_valid and g.shots>0 and w.auto_count==0,"manual fight and target switch")

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	pictures = OS.get_cmdline_user_args().has("--pictures")
	root.content_scale_size = Vector2i(1280,720)
	rules()
	if failures:
		return
	await setup_room(false,2,4)
	var g = room.game
	for id in ["siphon","guard","pierce","balance"]:
		g.build.equip(id)
	await press("稳定精炼")
	await capture("055b-refine")
	verify(counter.open().choices.size()==6 and room.hud.actions.filter(func(b): return "→" in b.text).size()==6 and room.hud.mode=="refine","all refinable traits")
	await press("磨刃")
	verify(g.phase=="doors" and g.build.rank("sharp")==2 and g.build.level==3 and g.earned==4,"stable choice")
	await setup_room(true,1,4)
	room.game.build.talents = ["coat"]
	room.game.build.add_shield(6)
	await press("挑战精英")
	verify(room.game.trial==Smith.ELITE and room.fight.commander.elite and room.fight.total==1 and room.game.build.shield==6,"elite duel")
	await fight_trial(true,false)
	g = room.game
	verify(g.phase=="doors" and g.build.level==3 and g.kills==1 and g.tickets==4 and g.build.rank("sharp")==1,"elite clear")
	for attempt in 3:
		var brick := attempt!=0
		var broken := attempt==2
		await setup_room(brick,2,8)
		if not brick:
			await capture("055b-smith")
		await press("开始护炉")
		var stove = room.fight.furnace
		verify(stove and stove.active and room.game.trial==Smith.KILN and room.fight.total==8,"kiln objective")
		stove.hurt(50,null)
		counter.load_saved()
		room.reset_room()
		await ticks(18)
		g = room.game
		verify(g.trial==Smith.KILN and g.build.heals_left==2 and g.hp==94 and g.tickets==8 and room.fight.furnace.hp==5 and room.fight.furnace!=stove,"reload trial at start, not ordinary wave")
		await fight_trial(brick,broken)
		verify(g.kills==8 and g.earned==8 and g.trail.size()==8 and g.tallies.size()==8 and g.tickets==8 and g.trial=="","one payout and room")
		if broken:
			verify(g.phase=="reward" and g.graph[g.trail.back()].smith_path=="broken" and g.build.level==3,"fallback only after clearing")
			if g.phase!="reward":
				return
			await capture("055b-broken")
			counter.load_saved()
			verify(counter.open().choices==g.choices and not g.reroll(),"resume fallback without reroll")
			await press("磨刃")
		verify(g.phase=="doors" and g.build.level==(3 if broken else 4) and g.build.rank("sharp")==(2 if broken else 1) and g.build.rank("haste")==1 and not g.forge() and counter.open().build.level==g.build.level,"single result and trait retention")
		var gate: String = g.exits()[0]
		verify(g.enter(gate),"enter next room")
		room.transition()
		await ticks(6)
		verify(not room.fight.furnace and not room.fight.commander and room.fight.total==32 and g.build.heals_left==5 and room.fight.foes.get_children().all(func(f): return f.target==room.player),"ordinary room after trial")
	await setup_room(false,1,4)
	await press("挑战精英")
	room.player.hurt(999)
	await ticks(22)
	verify(room.game.phase=="lost" and counter.open().phase=="lost" and room.game.build.level==2 and room.game.earned==4,"death ends run")
	room.pause_screen.back()
	await scene_changed
	await ticks(28)
	if pictures:
		# Let the last scene and audio finish before shutting down the renderer.
		var until := Time.get_ticks_msec()+450
		while Time.get_ticks_msec()<until:
			await process_frame
