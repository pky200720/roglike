extends Node2D

const Paper := preload("res://ui/paper.gd")
const Options := preload("res://ui/settings_panel.gd")
var options := Options.new()

func _ready() -> void:
	if OS.get_cmdline_user_args().has("--bench"):
		add_child(options)
		if OS.get_cmdline_user_args().has("--m2"):
			night.call_deferred()
		elif OS.get_cmdline_user_args().has("--stress"):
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
	Paper.label(menu,"甩手掌柜", Rect2(80,76,514,124),108,Paper.WHITE,true)
	Paper.label(menu,"夜  半  开  铺     ·     算  珠  试  武",Rect2(92,198,470,40),21,Paper.GOLD,true)
	var counter = get_node("/root/Counter")
	var label := "进入当铺" if counter.saved.is_empty() else "继续收账"
	if counter.saved.get("phase") in counter.Journey.END:
		label = "查看结算"
	if counter.blocked:
		label = "查看存档问题"
	var begin := Paper.button(menu,label,Rect2(193,260,268,54),journey,true)
	var night_label := "五波开铺" if get_node("/root/NightBook").saved.is_empty() else "继续五波"
	Paper.button(menu,night_label,Rect2(193,326,268,54),night)
	begin.name = "Begin"
	var brick = get_node("/root/BrickCounter")
	var caption := "M4   ·   板砖试武" if brick.saved.is_empty() else "M4   ·   继续试武"
	var trial := Paper.button(menu,caption,Rect2(786,573,308,54),brick_night,true)
	trial.name = "Brick"
	Paper.label(menu,"按住左键蓄力，松开落砸    ·    独立进度",Rect2(702,632,476,38),17,Paper.JADE)
	Paper.button(menu,"三波实战",Rect2(193,388,268,54),battle)
	Paper.button(menu,"木桩练习",Rect2(193,450,268,54),start)
	Paper.button(menu,"设  置",Rect2(193,512,268,54),options.open)
	Paper.button(menu,"退  出",Rect2(193,574,268,54),get_tree().quit)
	Paper.label(menu,"当铺夜行   /   "+ProjectSettings.get_setting("application/config/version"),Rect2(44,656,260,32),15,Color("89a8a7"))
	add_child(options)
	begin.grab_focus()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and options.visible:
		options.close()
		get_viewport().set_input_as_handled()

func brick_night() -> void:
	get_tree().change_scene_to_file("res://m4/Run.tscn")

func journey() -> void:
	get_tree().change_scene_to_file("res://m3/Run.tscn")

func night() -> void:
	get_tree().change_scene_to_file("res://m2/Night.tscn")

func battle() -> void:
	get_tree().change_scene_to_file("res://rooms/Battle.tscn")

func start() -> void:
	get_tree().change_scene_to_file("res://dev/TestRoom.tscn")
