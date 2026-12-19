extends Node2D

@onready var player := $Player
@onready var dummy := $Dummy
@onready var weapon := $Weapon
var hits := 0
var kills := 0
var last_hit := Vector2i.ZERO
var held := false
var automatic_test := false

func _ready() -> void:
	dummy.health_changed.connect(_hit)
	dummy.defeated.connect(_defeated)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		held = true
		weapon.try_fire(player, player.aim)
	if event.is_action_pressed("recall"):
		weapon.recall()
	if event.is_action_pressed("reset_room"):
		reset_room()

func _input(event: InputEvent) -> void:
	if event.is_action_released("attack"):
		held = false

func _physics_process(_delta: float) -> void:
	if automatic_test:
		weapon.try_fire(player, Vector2.LEFT)
	elif held:
		weapon.try_fire(player, player.aim)

func _hit(_hp: int, id: int, target: int) -> void:
	hits += 1
	last_hit = Vector2i(id,target)

func _defeated() -> void:
	kills += 1

func reset_room() -> void:
	held = false
	weapon.clear()
	hits = 0
	kills = 0
	last_hit = Vector2i.ZERO
	player.position = Vector2(640,360)
	player.velocity = Vector2.ZERO
	dummy.reset()
