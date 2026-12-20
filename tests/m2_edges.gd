extends "res://tests/m2_base.gd"
const Session = preload("res://m2/session.gd")
var room
var book
var g

func menu() -> void:
	room.pause_screen.back()
	await scene_changed
	await ticks(5)

func enter() -> void:
	current_scene.night()
	await scene_changed
	await ticks(16)
	room = current_scene
	g = room.game

func check_return(label: String) -> void:
	room.transition()
	var snapshot = g.snapshot()
	await menu()
	await enter()
	verify(g.snapshot()==snapshot,label)

func run() -> void:
	book = root.get_node("NightBook")
	book.store_step(Session.new(418,7))
	change_scene_to_file("res://app/Main.tscn")
	await scene_changed
	await enter()
	verify(g.redraw() and g.tickets==5,"paid")
	await check_return("remember paid")
	verify(not g.redraw(),"no duplicate fee")
	g.take_opening()
	g.wave = 3
	g.build.level = 3
	g.clear_wave(72,15,true)
	await check_return("restore evolve")
	g.evolve("ledger")
	await check_return("restore reward")
	g.choose(g.choices[0])
	await check_return("restore contract")
	g.offer("life")
	await check_return("restore preview")
	g.sign(true)
	room.transition()
	await ticks(10)
	verify(g.build.max_hp()==50 and room.player.hp==50,"apply once")
	room.player.hurt(8)
	room.reset_room()
	g=room.game
	verify(room.player.hp==50 and g.wave==4 and g.tickets==6 and g.build.level==4,"restart same wave")
	profile("resume at 5 decision points")
	var f = room.fight
	verify(f.safe_for_legs(),"normal layout")
	var unreachable = f.LAYOUTS.duplicate(true)
	unreachable[4][-1] = Vector2(1260,700)
	verify(not f.safe_for_legs(unreachable),"last wave outside field")
	var wall := StaticBody2D.new()
	var collider := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(30,80)
	collider.shape = box
	wall.add_child(collider)
	wall.position=Vector2(818,354)
	room.add_child(wall)
	await ticks(4)
	verify(not f.safe_for_legs(),"wall blocks ranged line")
	wall.queue_free()
	await ticks(3)
	verify(f.safe_for_legs(),"open line restored")
	f.drops = [{"p":room.player.position+Vector2(180,0),"value":4}]
	var balance: int = g.build.coins
	f.collect()
	verify(g.build.coins==balance,"default pickup distance")
	g.build.slots["magnet"]=1
	f.collect()
	f.collect(true)
	verify(g.build.coins==balance+4,"extended pickup no repeat")
	profile("raycast and coin cases")
	g = Session.new(418)
	g.take_opening()
	g.wave=4
	g.build.level=4
	g.build.path="fan"
	for item in ["split","echo","blast","guard","balance","seek"]:
		g.build.equip(item)
	room.game=g
	room.transition()
	await ticks(3)
	var count := 0
	var stable := true
	var first_mem := 0
	var end_mem := 0
	for j in 30:
		await ticks(12)
		room.reset_room()
		await ticks(2)
		if j==0:
			count=get_node_count()
			first_mem=int(Performance.get_monitor(Performance.MEMORY_STATIC))
		end_mem=int(Performance.get_monitor(Performance.MEMORY_STATIC))
		stable = stable and count==get_node_count() and f.foes.get_child_count()==6 and room.weapon.shots==1 and room.weapon.queue.size()==3 and room.weapon.balls.size()==3
	verify(stable,"30 re-entries stable")
	print("AUDIT nodes=",count," memory_delta=",end_mem-first_mem)
	profile("thirty resets")
	var player = room.player
	player.hurt(999)
	await ticks(4)
	verify(paused and room.game.phase=="lost" and book.saved.is_empty() and room.weapon.queue.is_empty(),"defeat cleanup")
	room.new_game()
	verify(room.game.phase=="draw" and room.game.build.slots.is_empty() and room.game.build.deal=="" and room.game.build.level==1,"clean new game")
	await menu()
	await enter()
	g = Session.new(418)
	g.take_opening()
	g.wave=4
	g.build.level=4
	g.build.path="ledger"
	g.build.equip("guard")
	g.build.equip("siphon")
	g.build.equip("seek")
	room.game=g
	room.transition()
	f = room.fight
	var w = room.weapon
	player = room.player
	for foe in f.foes.get_children():
		foe.free()
	f.living=0
	f.spawn(Vector2(880,360),false)
	f.spawn(Vector2(350,350),true)
	var tea_seen := false
	var danger := 0
	var spawned := 2
	var held_at := 0
	for i in 1800:
		if g.phase!="fight":
			break
		if f.living<2:
			var angle := spawned*1.7
			f.spawn(Vector2(640,360)+Vector2.from_angle(angle)*210,spawned%3==0)
			spawned += 1
		danger = maxi(danger,100-player.hp)
		if player.tea:
			tea_seen = true
		elif not tea_seen:
			held_at=i
		await physics_frame
	print("AUDIT idle time=",g.time," tea_tick=",held_at+1," HP=",player.hp," lowest=",100-danger," damage=",w.damage_total," casts=",w.auto_count," manual=",w.manual," kills=",g.kills," peak=",g.peak)
	verify(tea_seen and player.tea and g.time>29.9 and player.hp>0 and w.manual==0 and w.damage_total>0,"idle 30 seconds")
	room.held=true
	var before_auto: int = w.auto_count
	await ticks(32)
	verify(not player.tea and w.manual>0 and w.auto_count==before_auto,"manual takes over and cancels rest")
	room.held=false
	await ticks(5)
	profile("idle 1800 ticks")
	g.build.deal="legs"
	room.transition()
	# Keep two ranged threats alive for 30 seconds by replacing actual kills.
	for foe in f.foes.get_children():
		foe.free()
	f.living=0
	var nests := [Vector2(140,360),Vector2(1120,410)]
	for at in nests:
		f.spawn(at,true)
	var start_time: float = g.time
	var replaced := 0
	var max_age := 0.0
	var max_shield := 0
	for i in 1800:
		if g.phase!="fight":
			break
		if f.living<2:
			f.spawn(nests[replaced%2],true)
			replaced+=1
		for ball in w.balls:
			max_age=maxf(max_age,ball.age)
		max_shield=maxi(max_shield,g.build.shield)
		await physics_frame
	print("AUDIT legs hp=",player.hp," shield_max=",max_shield," age=",max_age," live=",w.balls.size()," timer=",g.time-start_time," replaced=",replaced)
	verify(g.phase=="fight" and g.time-start_time>29.9 and player.position==Vector2(640,360) and max_shield<=24 and max_age<=2.2 and replaced>0,"rooted 30 seconds")
	profile("rooted 1800 ticks")
	await menu()
