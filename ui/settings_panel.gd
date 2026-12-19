extends CanvasLayer

const Paper := preload("res://ui/paper.gd")
var slider: HSlider
var toggle: CheckButton
var effects: CheckButton
var readout: Label
var message: Label
var focus_before: Control
var prefs
var sounds

func _ready() -> void:
	layer = 10
	process_mode = PROCESS_MODE_ALWAYS
	prefs = get_node("/root/Settings")
	sounds = get_node("/root/Sounds")
	var pane := Paper.veil(self,Rect2(410,159,460,435))
	Paper.label(pane,"设  置",Rect2(410,194,460,50),34,Paper.GOLD,true)
	Paper.label(pane,"主音量",Rect2(431,266,130,38))
	slider = HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.position = Vector2(560,265)
	slider.size = Vector2(185,40)
	pane.add_child(slider)
	readout = Paper.label(pane,"",Rect2(747,266,95,38))
	slider.value_changed.connect(_volume)
	slider.drag_ended.connect(func(_changed: bool): sounds.play_tone(610))
	Paper.label(pane,"全屏显示",Rect2(431,332,130,38))
	toggle = CheckButton.new()
	toggle.position = Vector2(556,331)
	toggle.size = Vector2(244,40)
	toggle.add_theme_font_override("font",Paper.font())
	toggle.add_theme_font_size_override("font_size",17)
	toggle.toggled.connect(_mode)
	pane.add_child(toggle)
	Paper.label(pane,"打击特效",Rect2(431,385,130,38))
	effects = CheckButton.new()
	effects.position = Vector2(556,384)
	effects.size = Vector2(244,40)
	effects.add_theme_font_override("font",Paper.font())
	effects.add_theme_font_size_override("font_size",17)
	effects.toggled.connect(_effects)
	pane.add_child(effects)
	message = Paper.label(pane,"",Rect2(428,435,424,38),15,Paper.JADE)
	Paper.button(pane,"恢复默认",Rect2(451,491,175,54),defaults)
	Paper.button(pane,"保存并返回",Rect2(650,491,175,54),close,true)
	hide()

func open() -> void:
	focus_before = get_viewport().gui_get_focus_owner()
	slider.set_value_no_signal(prefs.volume)
	toggle.set_pressed_no_signal(prefs.fullscreen)
	readout.text = "%d%%" % prefs.volume
	toggle.text = "全屏" if prefs.fullscreen else "窗口"
	effects.set_pressed_no_signal(prefs.effects)
	_effects(prefs.effects)
	message.text = "设置立即生效，按 Esc 保存并返回"
	show()
	slider.grab_focus()

func _volume(value: float) -> void:
	prefs.volume = int(value)
	readout.text = "%d%%" % prefs.volume
	prefs.apply()

func _mode(on: bool) -> void:
	prefs.fullscreen = on
	toggle.text = "全屏" if on else "窗口"
	prefs.apply()

func _effects(on: bool) -> void:
	prefs.effects = on
	effects.text = "震动 / 闪白 / 飘字" if on else "精简"

func defaults() -> void:
	effects.button_pressed = true
	slider.value = prefs.DEFAULT_VOLUME
	toggle.button_pressed = false
	sounds.play_tone(610)

func close() -> void:
	if prefs.save_values() != OK:
		if message.text != "保存失败。再次返回仅本次生效":
			message.text = "保存失败。再次返回仅本次生效"
			return
	sounds.play_tone(610)
	hide()
	if is_instance_valid(focus_before):
		focus_before.grab_focus()
