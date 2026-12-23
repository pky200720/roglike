extends SceneTree
## Export the engine's built-in license and dependency acknowledgements.
func _initialize() -> void:
	var folder := "res://build/M4-0.5.5-fix2/" if OS.get_cmdline_user_args().has("--m4") else "res://build/"
	var output := FileAccess.open(folder+"GODOT-NOTICES.txt",FileAccess.WRITE)
	if not output:
		quit(1)
		return
	output.store_string("Godot Engine\nhttps://godotengine.org/license/\n\n")
	output.store_string(Engine.get_license_text())
	output.store_string("\n\nThird-party components\n")
	for entry in Engine.get_copyright_info():
		output.store_line("\n" + entry.name)
		for part in entry.parts:
			for copyright in part.copyright:
				output.store_line(copyright)
			output.store_line("License: "+part.license)
	var licenses := Engine.get_license_info()
	for key in licenses:
		output.store_line("\n"+key+"\n"+licenses[key])
	output.close()
	quit()
