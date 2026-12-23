extends "res://m3/run.gd"

var charge_cursor := Vector2.ZERO

func _ready() -> void:
	player.brick_equipped = true
	setup_shop(get_node("/root/BrickCounter"),preload("res://m4/overlay.gd").new())

func cast_pitch() -> int:
	return 155

func cancel_swing() -> void:
	held = false
	weapon.cancel_charge()

func pause_room() -> void:
	cancel_swing()
	super.pause_room()

func aim_point() -> Vector2:
	# Keep the cursor in viewport coordinates while the camera follows the player.
	return get_canvas_transform().affine_inverse()*charge_cursor-player.HAND

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and held:
		charge_cursor = event.position
	if event.is_action_released("attack"):
		# The pause layer also clears held on button-up. Only a manual wind-up
		# belongs to this release, regardless of which handler ran first.
		held = false
		if not weapon.manual_swing:
			return
		if game.phase=="fight" and not get_tree().paused:
			charge_cursor = event.position if event is InputEventMouseButton else get_viewport().get_mouse_position()
			weapon.release_at(aim_point())
		else:
			weapon.cancel_charge()

func _unhandled_input(event: InputEvent) -> void:
	if game.phase=="fight" and player.active:
		if event.is_action_pressed("attack"):
			held = true
			charge_cursor = event.position if event is InputEventMouseButton else get_viewport().get_mouse_position()
			player.interrupt_tea()
			weapon.charge_at(aim_point())
			return
		if event.is_action_pressed("recall"):
			cancel_swing()
			return
		if event.is_action_pressed("dash") and game.build.deal!="legs" and player.can_dash():
			cancel_swing()
	super._unhandled_input(event)

func _physics_process(delta: float) -> void:
	if game.phase!="fight":
		super._physics_process(delta)
		return
	if not player.active or player.hp<=0:
		return
	clock += delta
	weapon.effects = prefs.effects
	player.auto_heading = Vector2.ZERO
	if held:
		player.interrupt_tea()
		if weapon.charge_at(aim_point()):
			player.auto_heading = weapon.direction
	else:
		weapon.auto_fire()
	hud.update_battle()
