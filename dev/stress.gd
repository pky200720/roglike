extends Node
## Only mounted for --bench --stress. Keep population stable for comparable runs.
const BEAD := preload("res://combat/Bead.tscn")
var room
var fight
var extreme := false
var goal := 80
var tick := 0
var serial := 0
var queries := 0
var echoes := 0
var splits := 0
var pending: Array = []
var sources := {}
var exploded := {}
var rng := RandomNumberGenerator.new()

func configure(owner_room, is_extreme: bool) -> void:
	room = owner_room
	fight = room.fight
	extreme = is_extreme
	goal = 240 if extreme else 80
	tick = 0
	serial = 0
	queries = 0
	echoes = 0
	splits = 0
	sources.clear()
	exploded.clear()
	pending.clear()
	rng.seed = 418
	var total := 60 if extreme else 24
	for i in total:
		var theta := TAU * (i%12)/12.0 + (i/12)*0.19
		var at := Vector2(640,360)+Vector2.from_angle(theta)*Vector2(232+(i/12)*58,142+(i/12)*32)
		var foe = fight.spawn(at,i>=total*2/3)
		foe.struck.connect(_react)
	room.hud.update_battle()

func _react(foe, _amount: int, id: int, direction: Vector2) -> void:
	if not sources.has(id):
		return
	var group: int = sources[id]
	sources.erase(id)
	var at: Vector2 = foe.position
	# Run after physics has finished dispatching body_entered.
	pending.append([tick+1,at,direction,group,foe.number])

func _emit(at: Vector2, direction: Vector2, damage: int, group := -1) -> void:
	serial += 1
	var bead := BEAD.instantiate()
	bead.launch(room.player,direction,serial,damage)
	bead.position = at + room.player.HAND
	if group>=0:
		sources[serial] = group
	room.weapon.add_child(bead)

func _process_events() -> void:
	while not pending.is_empty() and pending.front()[0]<=tick:
		var event: Array = pending.pop_front()
		var p: Vector2 = event[1]
		var direction: Vector2 = event[2]
		var group: int = event[3]
		for side in [-1,1]:
			_emit(p,direction.rotated(0.56*side),5)
			splits += 1
		if not exploded.has(group):
			exploded[group] = true
			queries += 1
			var left := 4
			for foe in fight.foes.get_children():
				if foe.number!=event[4] and p.distance_squared_to(foe.position)<=72*72:
					serial += 1
					foe.receive_bead(10,serial,p.direction_to(foe.position))
					left -= 1
					if not left:
						break

func _fan(at_tick: int, is_echo: bool) -> void:
	var heading := Vector2.from_angle(at_tick*0.028)
	for n in [-1,0,1]:
		_emit(room.player.position,heading.rotated(deg_to_rad(18.0*n)),7 if is_echo else 14,-1 if is_echo else at_tick)

func _physics_process(_delta: float) -> void:
	if not room:
		return
	tick += 1
	room.player.position = Vector2(640+sin(tick*0.022)*134,360+sin(tick*0.039)*97)
	if extreme:
		_process_events()
		if tick%9==1:
			room.weapon.shots += 1
			_fan(tick,false)
		if tick>30 and (tick-30)%9==1:
			echoes += 3
			_fan(tick-30,true)
		if tick%120==0:
			for key in sources.keys():
				if sources[key]<tick-96:
					sources.erase(key)
			for key in exploded.keys():
				if key<tick-96:
					exploded.erase(key)
	elif tick%30==1:
		room.weapon.try_fire(room.player,Vector2.from_angle(tick*0.018))
	# Supplemental emitters use the same speed and collision as enemy shots.
	for i in maxi(0,goal-count()):
		var origin := Vector2(rng.randf_range(104,1176),rng.randf_range(120,625))
		var heading := origin.direction_to(Vector2(640,360)).rotated(rng.randf_range(-1.2,1.2))
		fight._shoot(origin,heading)

func count() -> int:
	return room.weapon.get_child_count()+fight.bolts.get_child_count()
