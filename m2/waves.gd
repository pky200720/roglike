extends "res://rooms/waves.gd"
## One room, five clear events. Each tuple ends in the number of ranged enemies.
const MID := Vector2(640,360)
const LAYOUTS := [
	[Vector2(925,360),Vector2(348,290),Vector2(772,595)],
	[Vector2(391,426),Vector2(794,153),Vector2(651,580),Vector2(996,340)],
	[Vector2(308,290),Vector2(843,216),Vector2(780,584),Vector2(322,535),Vector2(967,424)],
	[Vector2(860,360),Vector2(402,184),Vector2(310,401),Vector2(734,595),Vector2(940,196),Vector2(399,563)],
	[Vector2(335,350),Vector2(845,176),Vector2(490,555),Vector2(750,580),Vector2(542,157),Vector2(1000,348),Vector2(293,520),Vector2(981,571)]
]
const BACK := [0,1,2,2,3]
var game
var drops := []
var delay := 0.0
var hint := false

func safe_for_legs(layouts := LAYOUTS) -> bool:
	var world := get_world_2d().direct_space_state
	var center := PhysicsPointQueryParameters2D.new()
	center.position = MID
	center.collision_mask = 1
	if not world.intersect_point(center,1).is_empty():
		return false
	for index in [3,4]:
		for pos in layouts[index]:
			var dist := MID.distance_to(pos)
			if dist>720 or dist<110 or not Rect2(100,138,1080,504).has_point(pos):
				return false
			if not world.intersect_ray(PhysicsRayQueryParameters2D.create(MID,pos,1)).is_empty():
				return false
	return true

func prepare_field() -> void:
	pass

func begin(session) -> void:
	clean()
	game = session
	wave = game.wave-1
	stage = Stage.FIGHT
	spawned = 0
	pending_end = false
	hint = false
	player.loadout = game.build
	player.reset()
	player.hp = game.hp
	prepare_field()
	weapon.start(player,foes,game.build)
	start_encounter()

func start_encounter() -> void:
	delay = 2.0 if wave==0 else 0.0
	var layout: Array = LAYOUTS[wave]
	for i in (1 if wave==0 else layout.size()):
		spawn(layout[i],i>=layout.size()-BACK[wave])

func clean() -> void:
	super.clean()
	drops.clear()
	delay = 0
	queue_redraw()

func hit_source(_id: int) -> String:
	return ""

func _struck(foe, amount: int, id: int, direction: Vector2) -> void:
	if stage!=Stage.FIGHT:
		return
	game.hits += 1
	room.last_hit = Vector2i(weapon.cause,foe.number)
	var lethal: bool = foe.hp==0
	room.fx.add_mark(foe.position+player.HAND,direction,amount,"break" if lethal else "hit",foe,0,hit_source(id))
	if lethal:
		living -= 1
		game.kills += 1
		var value := coin_value(foe.number)
		if value>0:
			drops.append({"p":foe.position,"value":value})
			queue_redraw()

func coin_value(number: int) -> int:
	return game.share(LAYOUTS[wave].size(),number-1)

func _hurt(amount: int) -> void:
	if pressure:
		player.hp = game.build.max_hp()
	if amount>0 and game.first_hurt<0:
		game.first_hurt = game.time
	game.damage += amount
	room.fx.add_mark(player.position+player.HAND,-player.aim,player.hp_lost,"hurt",player,player.shield_lost)

func collect(all := false) -> void:
	var radius := 240 if game.build.rank("magnet") else 64
	for i in range(drops.size()-1,-1,-1):
		if all or player.position.distance_squared_to(drops[i].p)<=radius*radius:
			game.build.coins += drops[i].value
			drops.remove_at(i)
			queue_redraw()

func _physics_process(delta: float) -> void:
	if not game or stage!=Stage.FIGHT:
		return
	game.time += delta
	game.build.advance(delta)
	game.peak = maxi(game.peak,weapon.balls.size()+bolts.get_child_count())
	reinforce(delta)
	if not hint and wave==0:
		for foe in foes.get_children():
			if foe.state==foe.State.WINDUP:
				hint = true
	collect()
	if player.hp<=0 or encounter_done():
		if player.hp<=0:
			game.hp = 0
			game.phase = "lost"
		else:
			collect(true)
			clear_encounter()
		game.shots += weapon.shots
		room.transition()

func reinforce(delta: float) -> void:
	if delay>0:
		delay -= delta
		if delay<=0 or living==0:
			delay = 0
			for i in [1,2]:
				spawn(LAYOUTS[0][i],false)

func encounter_done() -> bool:
	return living==0

func clear_encounter() -> void:
	game.clear_wave(player.hp,0,wave!=2 or safe_for_legs())

func _draw() -> void:
	for coin in drops:
		draw_circle(coin.p,8,Color("f7c858"))
		draw_rect(Rect2(coin.p-Vector2(3,3),Vector2(6,6)),Color("944832"))
