extends SceneTree
## The two modes run in separate processes. Only a disposable file is used.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--check"):
		quit(2)
		return
	var prefs = root.get_node("Settings")
	prefs.path = "res://.godot/restart-check.cfg"
	var ok := false
	if args.has("--write"):
		prefs.volume = 39
		prefs.fullscreen = true
		prefs.effects = false
		ok = prefs.save_values() == OK
		print("WRITE ",ok)
	else:
		prefs.load_values()
		ok = prefs.volume == 39 and prefs.fullscreen and not prefs.effects
		print("RESTART ",ok)
	quit(0 if ok else 1)
