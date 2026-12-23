extends "res://tests/m2_base.gd"
var room

func fire_three(count: int) -> void:
	var g = room.game
	var p = room.player
	var w = room.weapon
	var target = room.fight.foes.get_child(0)
	for enemy in room.fight.foes.get_children():
		enemy.set_physics_process(false)
	target.position = p.position+Vector2(185,0)
	target.max_hp = 1000
	target.hp = 1000
	room.fight.delay = 1000
	var power := 10+2*count
	verify(g.build.model=="plain" and g.build.slots.is_empty() and g.build.charms.power()==power and g.build.base()==20,"plain shot and separate power")
	var first: int = w.bamboo_hits
	var elapsed := []
	for attack in 3:
		var hp: int = target.hp
		verify(w.try_fire(p,Vector2.RIGHT),"shoot")
		for frame in 28:
			var began := Time.get_ticks_usec()
			await physics_frame
			elapsed.append(Time.get_ticks_usec()-began)
			if target.hp!=hp:
				break
		verify(hp-target.hp==20 and room.fx.marks.back().source=="","gold main hit")
		var main_hp: int = target.hp
		await ticks(7)
		var expected := power if count>0 and attack==2 else 0
		verify(main_hp-target.hp==expected,"pursuit amount")
		if expected:
			var mark: Dictionary = room.fx.marks.back()
			verify(mark.source=="竹节珠" and mark.n==power and w.bamboo_hits==first+1,"green identified pursuit")
			if count==6 and OS.get_cmdline_user_args().has("--pictures"):
				await ticks(2)
				await RenderingServer.frame_post_draw
				verify(root.get_texture().get_image().save_png("res://reports/054b-bamboo.png")==OK,"capture")
		await ticks(34)
	verify(target.hp==940-(power if count else 0),"sum over three attacks")
	elapsed.sort()
	print("CHARM count=",count," weapon=20 pursuit=",940-target.hp," total=",1000-target.hp," p95_us=",elapsed[floori(elapsed.size()*0.95)])

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	root.content_scale_size = Vector2i(1280,720)
	change_scene_to_file("res://m3/Run.tscn")
	await scene_changed
	room = current_scene
	if root.focus_exited.is_connected(room._lost_focus):
		root.focus_exited.disconnect(room._lost_focus)
	room.prefs.effects = true
	room.game.seed_id = 418
	room.choose_weapon("plain")
	room.launch()
	for count in [0,1,6,9]:
		var g = room.book.new_journey(418,0)
		g.prepare(1,false,true)
		g.choose_model("plain")
		g.take_opening()
		g.depart(false,"")
		var c = g.build.charms
		for i in count:
			var dest: String = g.exits().filter(func(id): return g.graph[id].kind=="charm")[0]
			g.enter(dest)
			g.clear_wave(100,0,false)
			g.choose_charm(g.choices[0],c.worn[1] if c.worn.size()==6 else "")
		g.enter(g.exits()[0])
		g.graph[g.trail.back()].layout = "court"
		room.game = g
		room.transition()
		room.reset_room()
		await ticks(6)
		verify(room.game.build.charms.receipts.size()==count and room.game.build.charms.worn.size()==mini(6,count),"restore receipts")
		await fire_three(count)
	room.pause_screen.back()
	await scene_changed
	await ticks(5)
