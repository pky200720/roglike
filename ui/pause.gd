extends CanvasLayer

const Paper := preload("res://ui/paper.gd")
const Options := preload("res://ui/settings_panel.gd")
var options := Options.new()
var resume_button: Button
var room

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	layer = 5
	room = get_parent()
	var pane := Paper.veil(self, Rect2(453,123,374,474))
	Paper.label(pane,"暂  歇",Rect2(453,158,374,55),36,Paper.GOLD,true)
	resume_button = Paper.button(pane,"继续战斗" if room.combat_mode else "继续练习",Rect2(503,241,274,54),resume,true)
	Paper.button(pane,"重打本房" if room.has_method("ask_abandon") else "重新开始",Rect2(503,314,274,54),restart)
	Paper.button(pane,"设  置",Rect2(503,387,274,54),options.open)
	Paper.button(pane,"返回标题",Rect2(503,460,274,54),back)
	add_child(options)
	hide()

func _input(event: InputEvent) -> void:
	if room.benchmark:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if room.has_method("leave_choice") and (room.game.phase!="fight" or (room.has_method("ask_abandon") and (room.confirm_quit or room.saving_failed))):
			room.leave_choice()
		elif room.combat_mode and room.fight.finished():
			back()
		elif options.visible:
			options.close()
		elif visible:
			resume()
		else:
			room.pause_room()
	if event.is_action_released("attack"):
		room.held = false

func open() -> void:
	get_tree().paused = true
	show()
	resume_button.grab_focus()

func resume() -> void:
	hide()
	if not Input.is_action_pressed("attack"):
		room.held = false
	get_tree().paused = false

func restart() -> void:
	room.reset_room()
	resume()

func back() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://app/Main.tscn")
