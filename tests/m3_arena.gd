extends "res://tests/m2_base.gd"
const Arena = preload("res://m3/arena.gd")
const Abacus = preload("res://m3/abacus.gd")
const Shot = preload("res://m2/shot.gd")

func check_weapon() -> void:
	var stats := Abacus.new()
	for tier in range(1,5):
		stats.level = tier
		var normal := Shot.new(stats,1,1)
		var third := Shot.new(stats,3,1)
		stats.prepare_cast(normal,1)
		stats.prepare_cast(third,3)
		verify(normal.damage(1)==[20,25,29,34][tier-1] and normal.tint==stats.COLORS[tier-1],"base and tint")
		verify(is_equal_approx(stats.interval(),0.5 if tier==1 else 0.4),"tempo")
		verify(normal.reach==(360.0 if tier<3 else 440.0) and normal.ranks.get("pierce",0)==int(tier>=3),"reach and through")
		verify(not normal.heavy and third.heavy==(tier==4) and third.damage(1)==(61 if tier==4 else normal.damage(1)),"purple pulse")
		verify(not stats.automatic() and stats.slots.is_empty(),"no innate auto or slots")
	stats.equip("pierce")
	var combined := Shot.new(stats,1,1)
	stats.prepare_cast(combined,1)
	verify(combined.ranks.pierce==2 and stats.rank("pierce")==1,"quality stacks without changing slots")
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var roles := true
	for i in 100:
		var choices := stats.trait_choices(rng)
		roles = roles and choices.size()==3 and choices[0] in stats.ATTACK and choices[1] in stats.SUPPORT and choices[2] in stats.PRIVATE_TRAITS
	verify(roles,"trait roles")
	stats.slots = {"guard":2,"siphon":2,"seek":1,"magnet":1,"interest":2,"balance":2}
	var fallback := stats.trait_choices(rng)
	verify(fallback.size()==3 and fallback.all(func(id):return fallback.count(id)==1 and stats.eligible(id)),"exhausted role")
	profile("quality and trait pool")

func check_spawn(arena) -> void:
	var bad := 0
	var cases := 0
	for layout in Arena.SIZES:
		arena.configure(layout)
		for col in 9:
			for row in 7:
				var point: Vector2 = Vector2(30,30)+(arena.field.size-Vector2(60,60))*Vector2(col/8.0,row/6.0)
				if not arena.inside(point,18):
					continue
				arena.follow(point)
				var screen: Rect2 = arena.view()
				var occupied := []
				for i in 8:
					var spawn: Vector2 = arena.entrance(i,occupied,screen)
					if not screen.has_point(point) or screen.grow(94).has_point(spawn) or not arena.inside(spawn,30):
						bad += 1
					for other in occupied:
						if other.position.distance_to(spawn)<40:
							bad += 1
					occupied.append({"position":spawn})
					cases += 1
	verify(bad==0,"all camera positions and delayed waves")
	print("SPAWNS ",cases," bad=",bad)
	profile("offscreen positions")

func check_paths(arena) -> void:
	arena.configure("chain")
	var failures := 0
	for x in [55,810,1100,1850,2150,2860]:
		for y in [55,470,1000]:
			for destination in [Vector2(70,1000),Vector2(1450,50),Vector2(2870,80),Vector2(960,530),Vector2(1888,170),Vector2(900,390)]:
				var at := Vector2(x,y)
				for i in 800:
					if at.distance_to(destination)<40:
						break
					at = at.move_toward(arena.chase(at,destination),6)
					if not arena.inside(at,18):
						break
				if at.distance_to(destination)>=40:
					failures += 1
	verify(failures==0,"passages traversable both ways, misses %d"%failures)
	verify(is_equal_approx(arena.warning_length(Vector2(810,120),Vector2.RIGHT),50.0),"warning stops at wall")
	verify(not arena.clear_line(Vector2(810,120),Vector2(1100,120)) and arena.clear_line(Vector2(810,530),Vector2(1100,530)),"walls and openings")
	profile("chase and sight lines")

func picture(label: String) -> void:
	if OS.get_cmdline_user_args().has("--pictures"):
		await RenderingServer.frame_post_draw
		verify(root.get_texture().get_image().save_png("res://reports/m3-"+label+".png")==OK,"picture")

func check_live() -> void:
	change_scene_to_file("res://m3/Run.tscn")
	await scene_changed
	var room = current_scene
	var g = room.game
	g.seed_id = 1
	while g.Route.create(g.seed_id)["11"].layout!="chain":
		g.seed_id += 1
	g.opening = {"grade":3,"items":["interest","sharp","guard"]}
	room.choose_weapon("plain")
	room.draw_weapon()
	await ticks(18)
	await picture("purple")
	g.take_opening()
	g.depart(false,"")
	room.transition()
	g.enter("11")
	room.transition()
	await ticks(3)
	var yard = room.arena
	verify(yard.shape=="chain" and room.fight.living==3 and room.player.position==yard.field.get_center(),"real chain room")
	Input.action_press("move_right")
	await ticks(120)
	var outside: bool = room.fight.living==4
	for foe in room.fight.foes.get_children():
		if foe.number>3:
			outside = outside and not yard.view().grow(70).has_point(foe.position)
	verify(outside,"late spawns use moved camera")
	await ticks(62)
	Input.action_release("move_right")
	verify(room.player.position.x>2100 and yard.view().position.x>1400,"walk into right chamber")
	await picture("chain")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	var cursor: Vector2 = yard.view().position+root.get_mouse_position()
	room._unhandled_input(press)
	verify(room.tapped.is_equal_approx((room.player.position+room.player.HAND).direction_to(cursor)),"aim in world coordinates")
	room.held = false
	room.tapped = Vector2.ZERO
	for i in 3:
		room.weapon.cooldown = 0
		room.weapon.try_fire(room.player,Vector2.RIGHT)
	verify(room.weapon.balls[2].b.heavy and room.weapon.balls[2].b.ranks.pierce==1,"heavy main shot")
	await ticks(5)
	verify(not room.weapon.balls[0].back and room.weapon.balls[0].p.x>2100,"beads beyond old arena")
	room.reset_room()
	await ticks(2)
	verify(room.game.phase=="fight" and room.weapon.shots==0 and room.game.build.level==4 and room.player.position==yard.field.get_center(),"restore room start")
	room.player.position = Vector2(1860,170)
	Input.action_press("move_right")
	room.player.dash_requested = true
	await ticks(14)
	Input.action_release("move_right")
	verify(room.player.position.x<=1888.1 and room.player.position.x>1880,"dash stops at partition")
	room.fight._shoot(Vector2(1860,170),Vector2.RIGHT)
	room.weapon.try_fire(room.player,Vector2.RIGHT)
	await ticks(15)
	verify(room.fight.bolts.get_child_count()==0 and room.weapon.balls.is_empty(),"wall stops both shot types")
	# Isolate the one pursuer; other waves can kill a stationary player first.
	room.fight.total = room.fight.spawned
	var pursuer = room.fight.foes.get_child(0)
	for foe in room.fight.foes.get_children():
		if foe!=pursuer:
			foe.free()
	room.fight.living = 1
	pursuer.position = Vector2(570,170)
	room.player.position = Vector2(2092,170)
	for frame in 1900:
		if pursuer.attacks>0:
			break
		await physics_frame
	verify(pursuer.attacks>0 and pursuer.position.x>2080,"physical pursuit through two passages to a wall-hugging player")
	room.pause_screen.back()
	await scene_changed
	await ticks(6)
	verify(root.canvas_transform.origin.is_zero_approx(),"no camera offset on title")
	profile("moving camera, walls, pursuit, restart")

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	check_weapon()
	root.content_scale_size = Vector2i(1280,720)
	var arena := Arena.new()
	root.add_child(arena)
	await physics_frame
	check_spawn(arena)
	check_paths(arena)
	arena.free()
	await check_live()
