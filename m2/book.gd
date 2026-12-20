extends Node
## Only the prototype checkpoint survives a process restart, no permanent profile.
const Session = preload("res://m2/session.gd")
var saved := {}
var wallet := 0
var path := "user://m2-night.cfg"
var error := false
var disk := true

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	disk = not (args.has("--check") or args.has("--bench"))
	if disk:
		load_saved()

func load_saved() -> void:
	saved = {}
	var file := ConfigFile.new()
	if file.load(path)!=OK:
		return
	var data = file.get_value("night","step",{})
	if data is Dictionary and not data.is_empty() and Session.new().restore(data):
		saved = data

func store_step(game) -> void:
	if game.phase in ["won","lost"]:
		wallet = game.tickets
		saved = {}
	else:
		saved = game.snapshot()
	if disk:
		var config := ConfigFile.new()
		config.set_value("night","step",saved)
		error = config.save(path+".next")!=OK
		if not error:
			error = DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".next"),ProjectSettings.globalize_path(path))!=OK

func open():
	var game := Session.new(randi(),wallet)
	if not saved.is_empty():
		game.restore(saved)
	return game
