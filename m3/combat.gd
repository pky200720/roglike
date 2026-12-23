extends "res://m2/waves.gd"

# The detached reserve owns no live colliders, timers or physics callbacks.
# Only the regular limit is prewarmed. Larger test waves grow on demand.
const RESERVE_LIMIT := 48
var reserve := []
var feet := CircleShape2D.new()

func _ready() -> void:
	super._ready()
	feet.radius = preload("res://actors/foe.gd").FOOT_RADIUS
	for i in preload("res://m3/route.gd").CHAPTER_FIELD.max():
		reserve.append(create_foe())

func _exit_tree() -> void:
	for foe in reserve:
		foe.free()
	reserve.clear()

func create_foe():
	var foe = super.create_foe()
	foe.arena = get_parent().arena
	foe.collision_mask |= foe.arena.WALL
	var body: CollisionShape2D = foe.get_node("Body")
	body.shape = feet
	body.position = Vector2.ZERO
	foe.recycle = retire
	foe.fire.disconnect(_shoot)
	foe.fire.connect(_shoot.bind(foe))
	return foe

func retire(foe) -> void:
	# A retry or room change can run before the deferred death callback.
	if not is_instance_valid(foe) or foe.active or foe.get_parent()!=foes:
		return
	if foe==commander:
		commander = null
	foes.remove_child(foe)
	if reserve.size()<RESERVE_LIMIT:
		reserve.append(foe)
	else:
		foe.queue_free()

func acquire_foe():
	var foe = create_foe() if not reserve else reserve.pop_back()
	foe.reset_for_pool()
	return foe

func clean() -> void:
	for foe in foes.get_children():
		foe.active = false
		retire(foe)
	if furnace:
		furnace.queue_free()
		furnace = null
	super.clean()

func hit_source(id: int) -> String:
	return weapon.charm_source if id>0 and id==weapon.charm_hit_id else ""

func _struck(foe, amount: int, id: int, direction: Vector2) -> void:
	super._struck(foe,amount,id,direction)
	if stage==Stage.FIGHT and foe.hp==0:
		weapon.charm_kill()

func _hurt(amount: int) -> void:
	weapon.spend_repair()
	super._hurt(amount)

func coin_value(_number: int) -> int:
	# The promised room amount is paid once, on clear.
	return 0

func prepare_field() -> void:
	var node: Dictionary = game.graph[game.trail.back()]
	room.arena.enter(node.layout,player,game.place() in game.Route.ELITES or game.kind()=="guard")
	if game.trial in [Smith.KILN,Smith.GOLD]:
		furnace = preload("res://m3/furnace.gd").new()
		furnace.setup(player.position,game.easy)
		furnace.broken.connect(retarget_attackers)
		add_child(furnace)
		move_child(furnace,0)
		player.position.x += 84
		room.arena.follow(player.position)

func retarget_attackers() -> void:
	for foe in foes.get_children():
		if not foe.active or foe.target!=furnace:
			continue
		# Cancel the old telegraph before picking a new target.
		foe.target = player
		foe.state = foe.State.APPROACH
		foe.timer = 0.25
		foe.rays.clear()
		foe.lanes.clear()

var total := 0
var limit := 0
var commander
var furnace
const Smith = preload("res://m3/smith.gd")
const MAX_BOLTS := 64
const VITALITY := [42,50,58,68,78,88,100]
const POWER := [7,8,9,10,11,12,14]
const INTERVAL := [1.55,1.38,1.24,1.12,1.02,0.94,0.86]

const CHAPTER_VITALITY := [42,47,52,58,64,70,77,84,92,100]
const CHAPTER_POWER := [7,8,8,9,10,10,11,12,13,14]
const CHAPTER_INTERVAL := [1.55,1.44,1.34,1.24,1.16,1.09,1.02,0.96,0.91,0.86]
var station := 0
var chapter := false

static func role_for(room_number: int, number: int, ranged: bool, boss: bool) -> String:
	if boss and number==30:
		return "captain"
	if ranged:
		return "fan" if room_number>=3 and number%8==0 else "banner"
	return "spear" if room_number>=2 and number%3==0 else "porter"

static func health(at: int, role: String, easy: bool, current := false) -> int:
	var scale: float = {"porter":1.0,"banner":0.76,"spear":0.85,"fan":0.90,"captain":5.4}[role]
	return roundi((CHAPTER_VITALITY if current else VITALITY)[at-1]*scale*(0.68 if easy else 1.0))

static func damage(at: int, easy: bool, current := false) -> int:
	return roundi((CHAPTER_POWER if current else POWER)[at-1]*(0.60 if easy else 1.0))

func start_encounter() -> void:
	var id: String = game.trail.back()
	var node: Dictionary = game.graph[id]
	station = game.depth()
	chapter = game.route_version==game.Route.CURRENT
	commander = null
	if game.trial!="":
		total = Smith.DEFEND_COUNT if furnace else 1
		limit = 4 if game.easy else 6
		delay = 1.8 if game.easy else 0.9
		bring_in(3 if game.easy else 5)
		return
	game.build.heals_left = -1 if game.easy else 5
	total = game.Route.enemy_count(id,node)
	limit = 4 if game.easy else game.Route.field_limit(id,node)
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
		if furnace:
			delay = 2.0 if game.easy else 0.95
		else:
			delay = 1.70 if game.easy else (CHAPTER_INTERVAL if chapter else INTERVAL)[station-1]

func enemies_left() -> int:
	return total-spawned+living

func encounter_done() -> bool:
	return enemies_left()==0

func clear_encounter() -> void:
	var cleared: bool
	if game.trial!="":
		cleared = game.finish_trial(player.hp,enemies_left(),not furnace or furnace.active)
	else:
		cleared = game.clear_wave(player.hp,enemies_left(),false)
	if cleared and game.phase!="won":
		game.cleared_at = player.position

func _physics_process(delta: float) -> void:
	if stage==Stage.FIGHT and game:
		room.arena.follow(player.position)
	super._physics_process(delta)

func _shoot(origin: Vector2, heading: Vector2, source = null) -> void:
	if stage!=Stage.FIGHT or bolts.get_child_count()>=MAX_BOLTS:
		return
	super._shoot(origin,heading)
	var bolt = bolts.get_child(-1)
	bolt.arena = room.arena
	bolt.intercept = weapon.intercept_bolt
	if source:
		bolt.shooter = source
		bolt.shooter_number = source.number
	bolt.damage = maxi(3,damage(station,game.easy,chapter)-2)
	bolt.speed = 208+station*(6 if chapter else 9)

func spawn(_at: Vector2, ranged: bool):
	var place: String = game.place()
	var occupied := foes.get_children()
	var at: Vector2 = room.arena.entrance(spawned,occupied,room.arena.view(),game.build.deal=="legs")
	if not at.is_finite():
		return null
	for other in occupied:
		if other.active and at.distance_squared_to(other.position)<1600:
			return null
	var foe = super.spawn(at,ranged)
	var role := role_for(station,spawned,ranged,game.kind()=="guard")
	if game.trial==Smith.ELITE:
		role = "spear"
	elif furnace and not ranged:
		role = "porter"
		if furnace.active:
			foe.target = furnace
			foe.modulate = Color("ffd17c")
	foe.role = role
	foe.max_hp = health(station,role,game.easy,chapter)
	foe.power = damage(station,game.easy,chapter)
	foe.stride = (80+(3.5 if chapter else 5.0)*station)*(0.9 if game.easy else 1.0)
	if furnace and not ranged and not game.easy:
		foe.stride *= 1.15
		foe.max_hp = roundi(foe.max_hp*1.30)
	if role=="spear":
		foe.stride *= 1.25
	if role=="captain":
		commander = foe
		foe.ranged = false
		foe.power += 5
	if game.trial==Smith.ELITE:
		commander = foe
		foe.elite = true
		foe.max_hp = roundi(foe.max_hp*(4.0 if game.easy else 6.5))
		foe.power += 4
		foe.stride *= 1.25
		foe.modulate = Color("ffc19b")
	elif place in game.Route.ELITES:
		foe.elite = true
		foe.max_hp = roundi(foe.max_hp*1.20)
		foe.modulate = Color("ffc19b")
	foe.hp = foe.max_hp
	return foe
