extends "res://dev/test_room.gd"
const Session = preload("res://m2/session.gd")
var game
var tapped := Vector2.ZERO
var clock := 0.0
@onready var book := get_node("/root/NightBook")

func _ready() -> void:
	setup_night(preload("res://m2/waves.gd").new(),preload("res://m2/overlay.gd").new())

func setup_night(battle, interface_layer) -> void:
	dummy.hide()
	dummy.collision_layer = 0
	add_child(fx)
	fight = battle
	add_child(fight)
	hud = interface_layer
	add_child(hud)
	add_child(pause_screen)
	player.dashed.connect(func(at,dir): fx.add_mark(at,dir,0,"dash"))
	player.ward_broken.connect(weapon.shield_break)
	weapon.cast.connect(player.throw_bead)
	weapon.cast.connect(func(_id): sounds.play_tone(cast_pitch()))
	get_window().focus_exited.connect(_lost_focus)
	game = book.open()
	if benchmark:
		add_child(preload("res://dev/frame_probe.gd").new())
	else:
		transition()

func cast_pitch() -> int:
	return 410

func transition() -> void:
	book.store_step(game)
	present()

func present() -> void:
	held = false
	tapped = Vector2.ZERO
	weapon.clear()
	fight.clean()
	fx.clear()
	player.active = false
	player.dash_requested = false
	player.loadout = game.build
	player.hp = game.hp
	player.visible = game.phase=="fight"
	fight.stage = fight.Stage.REST
	if game.phase=="fight":
		get_tree().paused = false
		clock = 0
		fight.begin(game)
	else:
		if game.phase=="won":
			fight.stage = fight.Stage.WON
		elif game.phase=="lost":
			fight.stage = fight.Stage.LOST
		get_tree().paused = true
	hud.refresh()

func reset_room() -> void:
	# Replay only this wave, with exactly the same opening stats and wallet.
	game = book.open()
	transition()

func new_game() -> void:
	weapon.reset_metrics()
	game = Session.new(randi(),book.wallet)
	transition()

func leave_choice() -> void:
	if game.phase=="replace":
		game.replace("")
		transition()
	elif game.phase=="sign":
		game.sign(false)
		transition()
	else:
		pause_screen.back()

func pause_room() -> void:
	if game.phase=="fight" and not benchmark:
		tapped = Vector2.ZERO
		player.dash_requested = false
		pause_screen.open()

func _unhandled_input(event: InputEvent) -> void:
	if game.phase!="fight" or not player.active:
		return
	if event.is_action_pressed("reset_room"):
		reset_room()
		return
	if event.is_action_pressed("attack"):
		held = true
		tapped = (player.position+player.HAND).direction_to(get_global_mouse_position())
		if tapped.is_zero_approx():
			tapped = player.aim
	if event.is_action_pressed("dash"):
		player.dash_requested = true
	if event.is_action_pressed("recall"):
		weapon.recall()
		player.interrupt_tea()

func _physics_process(delta: float) -> void:
	if not game or game.phase!="fight" or not player.active or player.hp<=0:
		return
	clock += delta
	weapon.effects = prefs.effects
	player.auto_heading = Vector2.ZERO
	if benchmark:
		hud.update_battle()
		return
	if held or not tapped.is_zero_approx() or not player.stick.is_zero_approx():
		var heading: Vector2 = player.stick.normalized()
		if heading.is_zero_approx():
			heading = (player.position+player.HAND).direction_to(get_global_mouse_position())
		if not tapped.is_zero_approx():
			heading = tapped
		tapped = Vector2.ZERO
		player.interrupt_tea()
		weapon.try_fire(player,heading)
	else:
		weapon.auto_fire()
		if weapon.lock_id:
			player.auto_heading = player.aim
	hud.update_battle()
