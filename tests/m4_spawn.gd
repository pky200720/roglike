extends "res://tests/m2_base.gd"
## Compare identical reinforcements at the production cap and a future crowd.
var room
var fight

func stats(values: Array) -> String:
	values.sort()
	return "n=%d p50=%d p95=%d p99=%d max=%d"%[values.size(),values[values.size()>>1],values[floori(values.size()*0.95)],values[floori(values.size()*0.99)],values[-1]]

func populate(count: int) -> void:
	fight.total = 10000
	fight.limit = count
	fight.delay = 10000
	fight.station = 8
	var initial := Time.get_ticks_usec()
	for i in count-fight.living:
		var enemy = fight.spawn(Vector2.ZERO,(fight.spawned+1)%4==0)
		if not enemy:
			break
		enemy.position = room.player.position+Vector2(85*((i%8)-3.5),85*(floori(i/8.0)-2))
	print("FILL alive=",fight.living," us=",Time.get_ticks_usec()-initial)
	verify(fight.living==count,"crowd filled")

func exercise(count: int) -> void:
	var calls := []
	var frames := []
	var ordinary := []
	var deaths := []
	var invalid := 0
	var reused := {}
	var occupied := {}
	var bolts := 0
	populate(count)
	await ticks(40)
	for frame in 720:
		var start := Time.get_ticks_usec()
		var phase := frame%9
		if phase==0:
			var e = fight.foes.get_child(0)
			occupied[e.get_instance_id()] = true
			e.receive_bead(99999,50000+frame,Vector2.RIGHT)
			if frame==0:
				print("FIRST_HIT_CALL_US ",Time.get_ticks_usec()-start)
		elif phase==3:
			var t := Time.get_ticks_usec()
			var enemy = fight.spawn(Vector2.ZERO,(fight.spawned+1)%4==0)
			calls.append(Time.get_ticks_usec()-t)
			if not enemy:
				invalid += 1
			else:
				if occupied.has(enemy.get_instance_id()):
					reused[enemy.get_instance_id()] = true
				if not enemy.active or enemy.hp!=enemy.max_hp or enemy.last_cast!=-1 or enemy.attacks or enemy.rays or enemy.lanes or enemy.state!=enemy.State.APPROACH or not enemy.visible or enemy.get_node("Body").disabled:
					invalid += 1
				if room.arena.view().grow(64).has_point(enemy.position):
					invalid += 1
		bolts = maxi(bolts,fight.bolts.get_child_count())
		await physics_frame
		var dt := Time.get_ticks_usec()-start
		if phase==3:
			frames.append(dt)
		elif phase==0:
			deaths.append(dt)
		else:
			ordinary.append(dt)
	verify(reused.size()>0,"reuse across kills")
	verify(fight.living==count and not invalid and room.game.phase=="fight" and room.game.kills==(80 if count==10 else 160),"replacements and accounting")
	print("CROWD ",count," reused=",reused.size()," invalid=",invalid," peak_bolts=",bolts)
	print("SPAWN_CALL_US ",stats(calls))
	print("SPAWN_STEP_US ",stats(frames))
	print("DEATH_STEP_US first=",deaths[0]," ",stats(deaths))
	print("OTHER_STEP_US ",stats(ordinary))

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	root.content_scale_size = Vector2i(1280,720)
	change_scene_to_file("res://m4/Run.tscn")
	await scene_changed
	room = current_scene
	if root.focus_exited.is_connected(room._lost_focus):
		root.focus_exited.disconnect(room._lost_focus)
	room.prefs.effects = true
	room.game.seed_id = 418
	room.choose_weapon("stamp")
	room.launch()
	room.game.graph["11"].layout = "court"
	room.game.enter("11")
	room.transition()
	fight = room.fight
	room.player.protected_time = 200.0
	await ticks(20)
	await exercise(10)
	await exercise(40)
	room.pause_screen.back()
	await scene_changed
	await ticks(8)
