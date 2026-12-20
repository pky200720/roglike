extends "res://m2/waves.gd"

func coin_value(_number: int) -> int:
	# The promised room amount is paid once, on clear.
	return 0

func prepare_field() -> void:
	var node: Dictionary = game.graph[game.trail.back()]
	room.arena.enter(node.layout,player,game.place() in game.Route.ELITES or game.kind()=="guard")

var total := 0
var limit := 0

func start_encounter() -> void:
	var index: int = game.trail.size()-1
	total = game.Route.ENEMIES[index]
	limit = 4 if game.easy else game.Route.ON_FIELD[index]
	delay = 2.0
	bring_in(mini(5,limit-1))

func bring_in(count: int) -> void:
	for i in mini(count,mini(total-spawned,limit-living)):
		var ranged := (spawned+1)%4==0
		if game.place()=="引幡街":
			ranged = spawned%3==1
		elif game.place()=="脚夫巷":
			ranged = false
		if not spawn(Vector2.ZERO,ranged):
			break

func reinforce(delta: float) -> void:
	if spawned>=total or player.hp<=0:
		return
	delay -= delta
	if living==0 or (living<limit and delay<=0):
		bring_in(2 if living==0 else 1)
		delay = 1.85 if game.easy else 1.45

func enemies_left() -> int:
	return total-spawned+living

func clear_encounter() -> void:
	# Ability pawning is its own stop and checks the remaining arenas on entry.
	if game.clear_wave(player.hp,0,false) and game.phase!="won":
		game.cleared_at = player.position

func _physics_process(delta: float) -> void:
	if stage==Stage.FIGHT and game:
		room.arena.follow(player.position)
	super._physics_process(delta)

func _shoot(origin: Vector2, heading: Vector2) -> void:
	if stage!=Stage.FIGHT:
		return
	super._shoot(origin,heading)
	bolts.get_child(-1).arena = room.arena

func spawn(_at: Vector2, ranged: bool):
	var place: String = game.place()
	var at: Vector2 = room.arena.entrance(spawned,foes.get_children(),room.arena.view(),game.build.deal=="legs")
	if not at.is_finite() or foes.get_children().any(func(f): return f.active and at.distance_to(f.position)<40):
		return null
	var foe = super.spawn(at,ranged)
	foe.arena = room.arena
	foe.collision_mask |= room.arena.WALL
	var feet := CircleShape2D.new()
	feet.radius = 18
	foe.get_node("Body").shape = feet
	foe.get_node("Body").position = Vector2.ZERO
	if place in game.Route.ELITES or game.trail.size()==7:
		foe.max_hp = roundi(foe.max_hp*(1.5 if game.trail.size()==7 else 1.25))
		foe.hp = foe.max_hp
		foe.modulate = Color("ffc19b")
	return foe
