extends Node2D

const Paper := preload("res://ui/paper.gd")
const Options := preload("res://ui/settings_panel.gd")
var options := Options.new()

func _ready() -> void:
	if OS.get_cmdline_user_args().has("--bench"):
		add_child(options)
		if OS.get_cmdline_user_args().has("--stress"):
			battle.call_deferred()
		else:
			start.call_deferred()
		return
	var menu_layer := CanvasLayer.new()
	add_child(menu_layer)
	# A shared Control gives keyboard and gamepad navigation a common focus root.
	var menu := Control.new()
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Paper.label(menu,"甩手掌柜", Rect2(80,146,514,124),108,Paper.WHITE,true)
	Paper.label(menu,"夜  半  开  铺     ·     算  珠  试  武",Rect2(92,272,470,40),21,Paper.GOLD,true)
	var begin := Paper.button(menu,"三波实战",Rect2(193,350,268,54),battle,true)
	begin.name = "Begin"
	Paper.button(menu,"木桩练习",Rect2(193,414,268,54),start)
	Paper.button(menu,"设  置",Rect2(193,478,268,54),options.open)
	Paper.button(menu,"退  出",Rect2(193,542,268,54),get_tree().quit)
	Paper.label(menu,"实战测试   /   0.2.0",Rect2(44,656,190,32),15,Color("89a8a7"))
	add_child(options)
	begin.grab_focus()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and options.visible:
		options.close()
		get_viewport().set_input_as_handled()

func battle() -> void:
	get_tree().change_scene_to_file("res://rooms/Battle.tscn")

func start() -> void:
	get_tree().change_scene_to_file("res://dev/TestRoom.tscn")
