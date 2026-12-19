extends SceneTree

var passed := 0
var total := 0
var room
var player

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	total += 1
	if ok:
		passed += 1
	print("PASS " if ok else "FAIL ", label)

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func run() -> void:
	room = load("res://dev/TestRoom.tscn").instantiate()
	root.add_child(room)
	player = room.player
	await ticks(3)
	await movement()
	await enemies()
	room.queue_free()
	await ticks(2)
	await battle()
	print("M1 ",passed,"/",total)
	quit(0 if passed==total else 1)

func movement() -> void:
	var t := Time.get_ticks_usec()
	var start: Vector2 = player.position
	Input.action_press("move_right")
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	root.push_input(space,true)
	await ticks(1)
	Input.action_release("move_right")
	expect(player.dash_left>0 and not player.hurt(8),"dash and safe start")
	await ticks(7)
	expect(not player.hurt(8),"safe through 0.116 seconds")
	await ticks(1)
	expect(player.hurt(8) and player.hp==92,"vulnerable after 0.12 seconds")
	await ticks(1)
	expect(absf(player.position.distance_to(start)-96)<0.1,"exact dash 96 px")
	player.dash_requested = true
	await ticks(3)
	expect(player.dash_left<0.0001 and not player.hurt(8),"no repeat dash or damage")
	await ticks(18)
	expect(player.hurt(6) and player.hp==86,"0.35s damage protection expires")
	await ticks(18)
	player.dash_requested = true
	Input.action_press("aim_left")
	await ticks(1)
	expect(player.dash_direction==Vector2.LEFT and player.dash_left>0,"dash fallback to right stick")
	expect(player.protected_time<=0.1201,"safety intervals never add")
	await ticks(11)
	expect(room.weapon.shots==1,"stick firing")
	Input.action_release("aim_left")
	room.reset_room()
	player.position = Vector2(1180,350)
	Input.action_press("move_right")
	player.dash_requested = true
	await ticks(11)
	Input.action_release("move_right")
	expect(player.position.x <=1188.1,"dash blocked by wall")
	room.reset_room()
	expect(player.hp==100 and player.recharge==0 and player.protected_time==0,"reset health and cooldown")
	print("PROFILE dash/health us ",Time.get_ticks_usec()-t)

func spawn_test(at: Vector2, ranged := false):
	var enemy = load("res://actors/Foe.tscn").instantiate()
	enemy.setup(player,ranged,2,at)
	room.add_child(enemy)
	return enemy

func enemies() -> void:
	room.dummy.position = Vector2(1140,600)
	var t := Time.get_ticks_usec()
	var foe = spawn_test(Vector2(740,360))
	await ticks(20)
	expect(absf(foe.position.x-711.667)<0.1,"porter at 85 px/s")
	await ticks(15)
	expect(foe.state==foe.State.WINDUP and player.hp==100,"porter warning in range")
	await ticks(24)
	expect(player.hp==100,"no early strike")
	await ticks(4)
	expect(player.hp==92 and foe.attacks==1,"8 damage after 0.45s")
	await ticks(44)
	expect(foe.state==foe.State.RECOVER and player.hp==92,"recovery cannot repeat hit")
	foe.queue_free()
	await ticks(2)
	room.reset_room()
	foe = spawn_test(Vector2(690,360))
	await ticks(5)
	Input.action_press("move_left")
	await ticks(28)
	Input.action_release("move_left")
	expect(player.hp==100 and foe.attacks==1,"walking out of telegraph avoids strike")
	foe.queue_free()
	await ticks(2)
	room.reset_room()
	foe = spawn_test(Vector2(690,360))
	await ticks(23)
	player.dash_requested = true
	Input.action_press("move_right")
	await ticks(7)
	Input.action_release("move_right")
	expect(player.hp==100 and foe.attacks==1,"dash through active attack")
	foe.queue_free()
	await ticks(2)
	room.reset_room()
	foe = spawn_test(Vector2(690,360))
	await ticks(2)
	foe.receive_bead(20,1,Vector2.RIGHT)
	foe.receive_bead(20,1,Vector2.RIGHT)
	expect(foe.hp==40,"deduplicate same projectile")
	foe.receive_bead(40,2,Vector2.RIGHT)
	await ticks(35)
	expect(not is_instance_valid(foe) and player.hp==100,"death cancels committed strike")
	foe = spawn_test(Vector2(880,360))
	room.weapon.try_fire(player,Vector2.RIGHT)
	await ticks(18)
	expect(room.dummy.hp==100,"no stray damage to dummy")
	expect(foe.hp==40 and foe.flash>0,"actual bead hit and hit flash")
	var hit_position: Vector2 = foe.position
	await ticks(6)
	expect(foe.position.x>hit_position.x,"brief recoil away from shooter")
	foe.queue_free()
	await ticks(2)
	room.reset_room()
	print("PROFILE melee us ",Time.get_ticks_usec()-t)
	t = Time.get_ticks_usec()
	foe = spawn_test(Vector2(850,360),true)
	foe.timer=0
	var bolts := Node2D.new()
	room.add_child(bolts)
	foe.fire.connect(func(origin,heading):
		var bolt = load("res://combat/bolt.gd").new()
		bolt.launch(player,origin,heading)
		bolts.add_child(bolt))
	await ticks(2)
	expect(foe.lock==Vector2.LEFT and foe.hp==48,"ranged lock and 48 HP")
	player.position.y += 70
	await ticks(37)
	expect(bolts.get_child_count()==0 and foe.lock==Vector2.LEFT,"0.65 s warning; no tracking")
	await ticks(2)
	expect(bolts.get_child_count()==1,"one launched talisman")
	var bolt = bolts.get_child(0)
	var start: Vector2 = bolt.position
	await ticks(20)
	expect(absf(bolt.position.distance_to(start)-70)<0.1 and bolt.position.y==360,"210 px/s straight bolt")
	await ticks(60)
	expect(player.hp==100,"sidestep avoids shot")
	await ticks(40)
	expect(foe.attacks==2,"second shot two seconds later")
	await ticks(75)
	expect(player.hp==94,"ranged hit deducts 6")
	foe.queue_free()
	bolts.queue_free()
	room.reset_room()
	print("PROFILE ranged us ",Time.get_ticks_usec()-t)

func battle() -> void:
	room = load("res://rooms/Battle.tscn").instantiate()
	root.add_child(room)
	player = room.player
	var f = room.fight
	await ticks(4)
	expect(room.combat_mode and f.living==4 and not room.dummy.visible,"4 porters on entry")
	var before: Vector2 = f.foes.get_child(0).position
	room.pause_room()
	await ticks(60)
	expect(before==f.foes.get_child(0).position and player.hp==100,"pause freezes enemy")
	room.pause_screen.resume()
	await ticks(365)
	expect(player.hp<100 and f.first_hurt>0, "standing takes damage")
	await ticks(1500)
	expect(f.stage==f.Stage.LOST and player.hp==0 and room.hud.end_screen.visible,"defeat screen")
	room.reset_room()
	await ticks(3)
	expect(f.living==4 and player.hp==100 and f.wave==0 and room.kills==0,"defeat restart")
	var t := Time.get_ticks_usec()
	var counters := []
	for mode in [true,false]:
		room.prefs.effects = mode
		room.reset_room()
		var seen := []
		var rest_checks := 0
		for i in 4500:
			if f.finished():
				break
			if f.stage==f.Stage.FIGHT:
				if not f.wave in seen:
					seen.append(f.wave)
					expect(f.living==[4,2,6][f.wave],"wave %d population" % (f.wave+1))
				# The test chooses an aim direction, then uses the actual weapon and collision.
				var best: float = INF
				var aim := Vector2.ZERO
				for foe in f.foes.get_children():
					if foe.hp<=0:
						continue
					var delta: Vector2 = foe.position-player.position
					if delta.length() < best:
						best = delta.length()
						aim = delta.normalized()
				if best<363:
					room.weapon.try_fire(player,aim)
			elif f.stage==f.Stage.REST and f.bolts.get_child_count()==0 and room.weapon.get_child_count()==0:
				rest_checks += 1
			await ticks(1)
		print("PLAY effects=",mode," hp=",player.hp," shots=",f.last_wave_shots," kills=",room.kills," hits=",room.hits," time=",f.elapsed," first_hurt=",f.first_hurt)
		expect(f.stage==f.Stage.WON and room.kills==12 and room.hits==36,"three waves via real hits")
		expect(rest_checks>160 and f.bolts.get_child_count()==0,"clear projectiles between waves")
		expect(room.hud.end_screen.visible and not player.active,"win and combat locked")
		counters.append([room.hits,room.kills,f.last_wave_shots,player.hp,f.elapsed])
	expect(counters[0]==counters[1],"identical gameplay with effects on/off")
	print("PROFILE two games us ",Time.get_ticks_usec()-t)
	room.prefs.effects = true
	var count := 0
	for i in 10:
		room.reset_room()
		await ticks(3)
		room.weapon.try_fire(player,Vector2.RIGHT)
		f._shoot(Vector2(100,300),Vector2.RIGHT)
		await ticks(7)
		room.reset_room()
		await ticks(2)
		if i==0:
			count = get_node_count()
	expect(count==get_node_count() and f.foes.get_child_count()==4 and f.bolts.get_child_count()==0 and room.weapon.get_child_count()==0,"ten battle resets stable")
	room.queue_free()
	await ticks(3)
	expect(root.canvas_transform==Transform2D.IDENTITY,"camera restored")
