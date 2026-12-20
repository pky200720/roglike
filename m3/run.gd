extends "res://m2/night.gd"

var decor := preload("res://m3/yard.gd").new()
var loading := true
var saving_failed := false
var confirm_quit := false

func _ready() -> void:
	book = get_node("/root/Counter")
	add_child(decor)
	setup_night(preload("res://m3/combat.gd").new(),preload("res://m3/overlay.gd").new())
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
	decor.display(game)
	present()
	if game.phase=="home":
		player.loadout = null
		player.reset()
		player.visible = true
		player.position = Vector2(640,425)
		get_tree().paused = false

func launch() -> void:
	if game.phase!="home" or book.blocked:
		return
	weapon.reset_metrics()
	game.phase = "draw"
	game.prepare(book.profile.last+1,game.easy,game.plain)
	transition()

func reset_room() -> void:
	if game.phase=="fight" and not saving_failed:
		game = book.open()
		present()

func _physics_process(delta: float) -> void:
	if game.phase=="home":
		player.position = player.position.clamp(Vector2(448,330),Vector2(835,513))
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
		game.phase = "abandoned"
		transition()
	else:
		hud.refresh()
		if game.phase=="fight":
			get_tree().paused = false

func leave_choice() -> void:
	if saving_failed:
		return
	if confirm_quit:
		answer_abandon(false)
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
	if game.phase=="home":
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_E and hud.ready_for_input:
			launch()
		return
	super._unhandled_input(event)
