extends "res://m2/night.gd"

@onready var decor := preload("res://m3/yard.gd").new()
@onready var arena := preload("res://m3/arena.gd").new()
var loading := true
var saving_failed := false
var confirm_quit := false

func _ready() -> void:
	setup_shop(get_node("/root/Counter"),preload("res://m3/overlay.gd").new())

func setup_shop(store, interface_layer) -> void:
	book = store
	add_child(arena)
	add_child(decor)
	weapon.arena = arena
	player.dashed.connect(weapon.dash_burst)
	setup_night(preload("res://m3/combat.gd").new(),interface_layer)
	loading = false
	preload("res://ui/paper.gd").button(pause_screen.get_child(0),"放弃本局",Rect2(503,527,274,42),ask_abandon)

func transition() -> void:
	if not loading and game.phase!="home" and not book.blocked:
		saving_failed = not book.store_step(game)
	if not saving_failed and game.phase=="settled":
		game = book.open()
	if book.blocked or saving_failed:
		get_tree().paused = true
		hud.refresh()
		return
	var cleared: bool = game.phase in ["charm","talent","reward","replace","style","legacy_style","forge","doors"] and game.kind() in ["guard","charm","coins","trait","forge","style","talent"]
	player.weapon_visible = game.phase!="home" or game.model_chosen
	player.bead_color = game.Abacus.COLORS[game.build.level-1]
	if cleared:
		show_cleared_room()
		return
	var fighting: bool = game.phase=="fight"
	$Floor.visible = not fighting
	decor.visible = not fighting
	if not fighting:
		arena.leave(player)
	decor.display(game,null)
	present()
	if game.phase in ["home","ready","doors"]:
		player.loadout = null
		player.reset()
		player.visible = true
		player.position = Vector2(640,425)
		if game.phase!="doors":
			player.auto_heading = Vector2.RIGHT
		player.active = game.build.deal!="legs"
		get_tree().paused = false

func movement_released() -> bool:
	return Input.get_vector("move_left","move_right","move_up","move_down").is_zero_approx()

func show_cleared_room() -> void:
	# Only a loaded checkpoint needs scenery. Live reward changes merely update
	# the overlay and reveal doors, without running the room presentation again.
	if not arena.visible:
		$Floor.hide()
		arena.enter(game.graph[game.trail.back()].layout,player,game.place() in game.Route.ELITES or game.kind()=="guard")
		if game.cleared_at.is_finite() and arena.inside(game.cleared_at,11):
			player.position = game.cleared_at
		else:
			game.cleared_at = player.position
		arena.follow(player.position)
	if fight.stage==fight.Stage.FIGHT:
		fight.stage = fight.Stage.REST
		held = false
		tapped = Vector2.ZERO
		weapon.clear()
		fight.clean()
		fx.clear()
		player.dash_requested = false
		player.dash_left = 0.0
		player.hurt_left = 0.0
		player.auto_heading = Vector2.ZERO
		player.velocity = Vector2.ZERO
	player.visible = true
	player.loadout = null
	player.hp = game.hp
	var open: bool = game.phase=="doors" and not hud.managing
	decor.visible = game.phase=="doors"
	if open:
		decor.display(game,arena)
	player.active = open and game.build.deal!="legs" and movement_released()
	get_tree().paused = not open
	hud.refresh()

func other_book():
	return get_node("/root/Counter" if player.brick_equipped else "/root/BrickCounter")

func choose_weapon(id: String) -> void:
	if game.phase!="home" or book.blocked:
		return
	if game.choose_model(id):
		player.weapon_visible = true
		hud.refresh()
		return
	# Different weapon families use their own scene, account and save slots.
	var target = other_book()
	if target.blocked or not target.saved.is_empty():
		hud.refresh()
		return
	target.pending_home = {"model":id,"easy":game.easy}
	var scene := "res://m3/Run.tscn" if player.brick_equipped else "res://m4/Run.tscn"
	if get_tree().change_scene_to_file(scene)!=OK:
		target.pending_home.clear()
		hud.refresh()

func prepare_weapon(blank: bool) -> bool:
	if game.phase!="home" or not game.model_chosen or book.blocked:
		return false
	weapon.reset_metrics()
	game.phase = "draw"
	game.prepare(book.profile.last+1,game.easy,blank)
	return true

func draw_weapon() -> void:
	if prepare_weapon(false):
		transition()

func launch() -> void:
	if book.blocked or saving_failed or confirm_quit:
		return
	if game.phase=="ready":
		game.phase = "redeem"
	elif not prepare_weapon(true) or not game.take_opening():
		return
	if book.profile.cabinet=="":
		game.depart(false,"")
	transition()

func reset_room() -> void:
	if game.phase=="fight" and not saving_failed:
		game = book.open()
		present()

func _physics_process(delta: float) -> void:
	if game.phase in ["home","ready"]:
		player.position = player.position.clamp(Vector2(448,330),Vector2(835,513))
		return
	if game.phase=="doors":
		if arena.visible:
			# A key held through the last hit or reward must not move the player.
			if not player.active and game.build.deal!="legs" and movement_released():
				player.active = true
			arena.follow(player.position)
		hud.mark_nearby()
		return
	super._physics_process(delta)

func ask_abandon() -> void:
	pause_screen.hide()
	confirm_quit = true
	get_tree().paused = true
	hud.refresh()

func answer_abandon(ok: bool) -> void:
	confirm_quit = false
	if ok:
		game.choices.clear()
		game.phase = "abandoned"
		transition()
	else:
		hud.refresh()
		if game.phase in ["fight","doors","home","ready"]:
			get_tree().paused = false

func leave_choice() -> void:
	if saving_failed:
		return
	if confirm_quit:
		answer_abandon(false)
	elif hud.managing:
		hud.toggle_kit()
	elif hud.pending_loss!="":
		hud.ask_loss("")
	elif hud.charm_pick!="":
		hud.preview_charm("")
	elif hud.deposit!="":
		hud.deposit = ""
		hud.refresh()
	elif game.phase in ["replace","sign"]:
		super.leave_choice()
	else:
		pause_screen.back()

func pause_room() -> void:
	if game.phase=="fight" and not confirm_quit and not saving_failed:
		super.pause_room()

func _unhandled_input(event: InputEvent) -> void:
	if game.phase in ["home","ready"]:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_E and hud.ready_for_input:
			launch()
		return
	if game.phase=="doors":
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_E:
			hud.enter_nearby()
		return
	super._unhandled_input(event)
