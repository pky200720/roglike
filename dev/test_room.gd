extends Node2D

@export var combat_mode := false
var fight
@onready var fx := preload("res://combat/impact.gd").new()
@onready var prefs := get_node("/root/Settings")
@onready var player := $Player
@onready var dummy := $Dummy
@onready var weapon := $Weapon
var hits := 0
var kills := 0
var last_hit := Vector2i.ZERO
var held := false
var automatic_test := false
var benchmark := OS.get_cmdline_user_args().has("--bench")
var hud
@onready var pause_screen := preload("res://ui/pause.gd").new()
@onready var sounds := get_node("/root/Sounds")

func _ready() -> void:
	add_child(fx)
	player.dashed.connect(func(at,heading): fx.add_mark(at,heading,0,"dash"))
	if combat_mode:
		dummy.hide()
		dummy.collision_layer = 0
		fight = preload("res://rooms/waves.gd").new()
		fight.pressure = benchmark
		add_child(fight)
		hud = preload("res://ui/combat_hud.gd").new()
	else:
		dummy.health_changed.connect(_hit)
		dummy.defeated.connect(_defeated)
		hud = preload("res://ui/hud.gd").new()
	add_child(hud)
	add_child(pause_screen)
	if combat_mode:
		fight.restart()
	weapon.cast.connect(player.throw_bead)
	weapon.cast.connect(func(_id: int): sounds.play_tone(410))
	get_window().focus_exited.connect(_lost_focus)
	if not benchmark:
		Input.joy_connection_changed.connect(_joy_changed)
	if benchmark:
		add_child(preload("res://dev/frame_probe.gd").new())

func _joy_changed(_device: int, connected: bool) -> void:
	if not connected:
		player.stick = Vector2.ZERO
		player.dash_requested = false
		_lost_focus()

func _lost_focus() -> void:
	held = false
	if not benchmark and not get_tree().paused:
		pause_room()

func pause_room() -> void:
	if benchmark or (combat_mode and fight.finished()):
		return
	pause_screen.open()

func _unhandled_input(event: InputEvent) -> void:
	if benchmark:
		return
	if event.is_action_pressed("reset_room"):
		reset_room()
		return
	if combat_mode and fight.stage!=fight.Stage.FIGHT:
		if fight.stage==fight.Stage.REST and event.is_action_pressed("attack"):
			held = true
		return
	if event.is_action_pressed("attack"):
		held = true
		var heading: Vector2 = player.global_position + player.HAND
		heading = heading.direction_to(get_viewport().get_mouse_position())
		weapon.try_fire(player, heading if not heading.is_zero_approx() else player.aim)
	if event.is_action_pressed("dash"):
		player.dash_requested = true
	if event.is_action_pressed("recall"):
		weapon.recall()

func _input(event: InputEvent) -> void:
	if event.is_action_released("attack"):
		held = false

func _physics_process(_delta: float) -> void:
	if combat_mode and fight.stage!=fight.Stage.FIGHT:
		return
	if automatic_test:
		weapon.try_fire(player, Vector2.LEFT)
	elif held or not player.stick.is_zero_approx():
		weapon.try_fire(player, player.aim)

func _hit(_hp: int, id: int, target: int) -> void:
	hits += 1
	last_hit = Vector2i(id,target)
	fx.add_mark(dummy.position+player.HAND,player.aim,20,"hit" if _hp>0 else "break")
	hud.refresh(_hp,hits)

func _defeated() -> void:
	kills += 1

func reset_room() -> void:
	held = false
	weapon.clear()
	hits = 0
	kills = 0
	last_hit = Vector2i.ZERO
	player.reset()
	fx.clear()
	if combat_mode:
		fight.restart()
	else:
		dummy.reset()
		hud.refresh(dummy.hp,0)
