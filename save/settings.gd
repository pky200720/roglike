extends Node

const DEFAULT_VOLUME := 70
var volume := DEFAULT_VOLUME
var fullscreen := false
var effects := true
var path := "user://settings.cfg"
var testing := false

func _ready() -> void:
	testing = OS.get_cmdline_user_args().has("--check") or OS.get_cmdline_user_args().has("--bench")
	if testing:
		path = "user://test_settings.cfg"
	if not OS.get_cmdline_user_args().has("--bench"):
		load_values()
	apply()

func load_values() -> void:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	var v = config.get_value("audio","volume",DEFAULT_VOLUME)
	var f = config.get_value("display","fullscreen",false)
	volume = clampi(v,0,100) if v is int else DEFAULT_VOLUME
	fullscreen = f if f is bool else false
	var e = config.get_value("display","effects",true)
	effects = e if e is bool else true

func apply() -> void:
	AudioServer.set_bus_mute(0,volume == 0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(volume * 0.01,0.0001)))
	if DisplayServer.get_name() == "headless":
		return
	var desired := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != desired:
		DisplayServer.window_set_mode(desired)

func save_values() -> Error:
	var config := ConfigFile.new()
	config.set_value("audio","volume",volume)
	config.set_value("display","fullscreen",fullscreen)
	config.set_value("display","effects",effects)
	return config.save(path)
