extends "res://m3/overlay.gd"

func path_name() -> String:
	match build.path:
		"meteor": return "天外陨石"
		"bastion": return "不动如山"
	return "板砖"

func weapon_name() -> String:
	return game.quality()+build.MODELS[build.model]+"砖"+(" · "+path_name() if build.path!="" else "")

func style_cards() -> void:
	card(164,462,"天外陨石","满蓄后 0.35 秒，原落点再震一圈，造成 70% 伤害","选择延迟爆发",game.select_style.bind("meteor"))
	card(654,462,"不动如山","满蓄消耗 2 盾，另在脚下震击，造成 90% 伤害","选择近身冲击",game.select_style.bind("bastion"))

func update_battle() -> void:
	var old = previous
	super.update_battle()
	if previous==old:
		return
	if build.slots:
		gear.text = "蓄力松手落砸，右键取消    ｜    "+gear.text
	gear.add_theme_font_size_override("font_size",14 if gear.text.length()>73 else 16)

func legs_hint() -> String:
	return "不能移动、不能闪避，仍可瞄准、蓄力和落砸"

func home() -> void:
	super.home()
	line("M4    ·    板砖试武",270,24,Paper.GOLD)
	line("断巷横拍    /    镇门落砸",306,17,Paper.JADE)
