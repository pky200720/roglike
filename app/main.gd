extends Node2D

const Paper := preload("res://ui/paper.gd")
const Options := preload("res://ui/settings_panel.gd")
var options := Options.new()
var menu: Control
var begin: Button
var resume: Button
var picker: ColorRect
var return_focus: Button
@onready var books := [get_node("/root/Counter"),get_node("/root/BrickCounter")]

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
	menu = Control.new()
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	begin = entry("新游戏",new_game,true)
	resume = entry("继续游戏",continue_game)
	resume.disabled = vacant(0) and vacant(1)
	if resume.disabled:
		resume.focus_mode = Control.FOCUS_NONE
		resume.add_theme_stylebox_override("disabled",Paper.box(Color("142c33db"),Color("455e62")))
		resume.add_theme_color_override("font_disabled_color",Color("829897"))
	entry("设置",options.open)
	entry("退出",get_tree().quit)
	add_child(options)
	begin.grab_focus()

func entry(title: String, action: Callable, primary := false) -> Button:
	var bounds := Rect2(172,202+menu.get_child_count()*84,310,64)
	var button := Paper.button(menu,title,bounds,action,primary)
	button.add_theme_font_override("font",Paper.font(true))
	button.add_theme_font_size_override("font_size",31)
	return button

func vacant(index: int) -> bool:
	return not books[index].blocked and books[index].saved.is_empty()

func play(index: int) -> void:
	get_tree().change_scene_to_file("res://m3/Run.tscn" if index==0 else "res://m4/Run.tscn")

func new_game() -> void:
	# The vacant family opens the shared shop. It cannot overwrite the other save.
	for i in books.size():
		if vacant(i):
			play(i)
			return
	show_runs(true)

func continue_game() -> void:
	if not vacant(0) and not vacant(1):
		show_runs(false)
	elif not resume.disabled:
		play(1 if vacant(0) else 0)

func run_title(index: int) -> String:
	var book = books[index]
	var family = preload("res://m3/abacus.gd") if index==0 else preload("res://m4/brick.gd")
	if book.blocked:
		return family.TOOL+"    ·    查看存档问题"
	var data: Dictionary = book.saved
	var model: String = family.MODELS.get(data.stats.get("model",""),"")
	var progress := "当铺"
	if data.phase in book.Journey.END:
		progress = "待结算"
	elif data.phase=="doors":
		progress = "第 %d 房选门"%(data.trail.size()+1)
	elif data.trail:
		progress = "第 %d 房"%data.trail.size()
	return "%s  %s      ·      %s      ·      %s"%[family.TOOL,model,"轻松" if data.easy else "普通",progress]

func show_runs(full: bool) -> void:
	return_focus = begin if full else resume
	menu.hide()
	picker = Paper.veil(menu.get_parent(),Rect2(346,145,588,430))
	Paper.label(picker,"暂无空位" if full else "继续游戏",Rect2(380,175,520,55),36,Paper.GOLD,true)
	var hint := "请先继续一局，在局内结算或放弃后再开新局。" if full else "选择要继续的进度"
	if books[0].blocked or books[1].blocked:
		hint = "异常存档已保留，可选择对应武器查看详情。"
	Paper.label(picker,hint,Rect2(365,233,550,38),18,Paper.JADE)
	for i in books.size():
		var button := Paper.button(picker,run_title(i),Rect2(396,296+i*75,488,56),play.bind(i))
		if i==0:
			button.grab_focus()
	Paper.button(picker,"返回",Rect2(523,474,234,48),close_picker)

func close_picker() -> void:
	picker.hide()
	picker.queue_free()
	picker = null
	menu.show()
	return_focus.grab_focus()

func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if options.visible:
		options.close()
	elif picker:
		close_picker()
	else:
		return
	get_viewport().set_input_as_handled()

# Legacy scenes remain available to the benchmark harness only.
func night() -> void:
	get_tree().change_scene_to_file("res://m2/Night.tscn")

func battle() -> void:
	get_tree().change_scene_to_file("res://rooms/Battle.tscn")

func start() -> void:
	get_tree().change_scene_to_file("res://dev/TestRoom.tscn")
