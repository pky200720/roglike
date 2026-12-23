extends Node2D

const FOE := preload("res://actors/Foe.tscn")
const BOLT := preload("res://combat/bolt.gd")
const SPAWNS := [
	[Vector2(940,360),Vector2(320,288),Vector2(801,606),Vector2(473,148)],
	[Vector2(335,220),Vector2(945,504)],
	[Vector2(320,356),Vector2(960,356),Vector2(577,155),Vector2(710,595),Vector2(1000,192),Vector2(272,565)]
]
const MELEE := [4,0,4]
enum Stage { FIGHT, REST, WON, LOST }
var wave := 0
var stage := Stage.FIGHT
var timer := 0.0
var elapsed := 0.0
var first_hurt := -1.0
var living := 0
var spawned := 0
var last_wave_shots := 0
var remaining := 0
var foes := Node2D.new()
var bolts := Node2D.new()
var pressure := false
var stress_limit := 0
var projectile_peak := 0
var attacks := 0
var damage_taken := 0
var pending_end := false
@onready var room := get_parent()
@onready var player := room.get_node("Player")
@onready var weapon := room.get_node("Weapon")

func _ready() -> void:
	add_child(foes)
	add_child(bolts)
	foes.z_index = 1
	player.z_index = 2
	weapon.z_index = 3
	bolts.z_index = 4
	player.injured.connect(_hurt)

func restart() -> void:
	clean()
	wave = 0
	elapsed = 0.0
	first_hurt = -1
	attacks = 0
	damage_taken = 0
	spawned = 0
	last_wave_shots = 0
	pending_end = false
	projectile_peak = 0
	stage = Stage.FIGHT
	timer = 0
	if not pressure:
		_start_wave()

func clean() -> void:
	for container in [foes,bolts]:
		for obj in container.get_children():
			container.remove_child(obj)
			obj.queue_free()
	living = 0

func _start_wave() -> void:
	stage = Stage.FIGHT
	player.position = Vector2(640,360)
	player.dash_left = 0
	player.recharge = 0
	for i in SPAWNS[wave].size():
		spawn(SPAWNS[wave][i], i>=MELEE[wave])
	room.hud.update_battle()

func create_foe():
	var enemy = FOE.instantiate()
	enemy.struck.connect(_struck)
	enemy.fire.connect(_shoot)
	return enemy

func acquire_foe():
	return create_foe()

func spawn(at: Vector2, ranged: bool):
	var enemy = acquire_foe()
	spawned += 1
	living += 1
	enemy.setup(player,ranged,spawned,at)
	enemy.immortal = pressure
	enemy.name = "Foe%d" % spawned
	foes.add_child(enemy)
	return enemy

func _shoot(origin: Vector2, heading: Vector2) -> void:
	if stage!=Stage.FIGHT:
		return
	attacks += 1
	var projectile := BOLT.new()
	projectile.launch(player,origin,heading)
	bolts.add_child(projectile)

func _struck(foe, amount: int, id: int, direction: Vector2) -> void:
	if stage!=Stage.FIGHT:
		return
	room.hits += 1
	room.last_hit = Vector2i(id,foe.number)
	var lethal: bool = foe.hp==0
	room.fx.add_mark(foe.position+Vector2(0,-30),direction,amount,"break" if lethal else "hit")
	if lethal:
		living -= 1
		room.kills += 1
		if living==0:
			pending_end = true
	room.hud.update_battle()

func _hurt(amount: int) -> void:
	if first_hurt < 0:
		first_hurt = elapsed
	damage_taken += amount
	if pressure:
		player.hp = player.MAX_HP
	room.fx.add_mark(player.position+player.HAND,-player.aim,amount,"hurt")
	room.hud.update_battle()

func _physics_process(delta: float) -> void:
	if stage==Stage.WON or stage==Stage.LOST:
		return
	if stage==Stage.REST:
		timer -= delta
		if timer<=0:
			wave += 1
			_start_wave()
		return
	elapsed += delta
	projectile_peak = maxi(projectile_peak,bolts.get_child_count()+weapon.get_child_count())
	# Resolve outside the collision callback so physics can finish flushing all contacts.
	if pending_end or player.hp<=0:
		pending_end = false
		if player.hp<=0:
			end(false)
		elif wave==SPAWNS.size()-1:
			end(true)
		else:
			last_wave_shots += weapon.shots
			stage = Stage.REST
			timer = 1.65
			# Release events still clear held during the intermission.
			weapon.clear()
			clean()
			room.hud.update_battle()

func end(win: bool) -> void:
	stage = Stage.WON if win else Stage.LOST
	player.active = false
	room.held = false
	last_wave_shots += weapon.shots
	weapon.clear()
	clean()
	room.hud.finish(win)

func finished() -> bool:
	return stage==Stage.WON or stage==Stage.LOST
