extends Node2D

@onready var player := $Player
@onready var dummy := $Dummy
@onready var weapon := $Weapon
var hits := 0
var kills := 0
var last_hit := Vector2i.ZERO
var held := false
var automatic_test := false
var benchmark := OS.get_cmdline_user_args().has("--bench")
var hud := preload("res://ui/hud.gd").new()
var pause_screen := preload("res://ui/pause.gd").new()
@onready var sounds := get_node("/root/Sounds")

func _ready() -> void:
	dummy.health_changed.connect(_hit)
	dummy.defeated.connect(_defeated)
	add_child(hud)
	add_child(pause_screen)
	weapon.cast.connect(func(_id: int): sounds.play_tone(410))
	get_window().focus_exited.connect(_lost_focus)
	if benchmark:
		add_child(preload("res://dev/frame_probe.gd").new())

func _lost_focus() -> void:
	held = false
	if not benchmark and not get_tree().paused:
		pause_room()

func pause_room() -> void:
	if benchmark:
		return
	pause_screen.open()

func _unhandled_input(event: InputEvent) -> void:
	if benchmark:
		return
	if event.is_action_pressed("attack"):
		held = true
		var heading: Vector2 = player.global_position + player.HAND
		heading = heading.direction_to(get_global_mouse_position())
		weapon.try_fire(player, heading if not heading.is_zero_approx() else player.aim)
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
	sounds.play_tone(740 if _hp > 0 else 1040)
	hud.refresh(_hp,hits)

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
	hud.refresh(dummy.hp,0)
