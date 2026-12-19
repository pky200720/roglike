extends CanvasLayer

const Paper := preload("res://ui/paper.gd")
var hp: Label
var wave: Label
var score: Label
var tip: Label
var dash: Label
var info: Label
var last_cd := -1
var cached_info := false
var end_screen: Control
@onready var room := get_parent()

func _ready() -> void:
	hp = Paper.label(self,"",Rect2(58,10,195,40),19,Paper.JADE)
	wave = Paper.label(self,"",Rect2(268,10,236,40),19,Paper.GOLD)
	score = Paper.label(self,"",Rect2(520,10,230,40),18)
	dash = Paper.label(self,"",Rect2(762,10,176,40),17,Paper.JADE)
	Paper.button(self,"重开  R",Rect2(961,10,119,38),room.reset_room).focus_mode = Control.FOCUS_NONE
	Paper.button(self,"暂停  Esc",Rect2(1094,10,127,38),room.pause_room).focus_mode = Control.FOCUS_NONE
	tip = Paper.label(self,"",Rect2(224,67,832,37),17,Paper.GOLD)
	info = Paper.label(self,"",Rect2(0,665,1280,48),16,Color("dfd6c3"))
	end_screen = Paper.veil(self,Rect2(386,163,508,400))
	end_screen.hide()
	Paper.label(end_screen,"",Rect2(394,194,492,62),40,Paper.GOLD,true).name="Title"
	Paper.label(end_screen,"",Rect2(400,287,480,44),20).name="Stats"
	Paper.label(end_screen,"",Rect2(400,340,480,40),17,Paper.JADE).name="Detail"
	Paper.button(end_screen,"再试一次",Rect2(444,421,181,56),room.reset_room,true).name="Retry"
	Paper.button(end_screen,"返回标题",Rect2(655,421,181,56),room.pause_screen.back)
	Paper.label(end_screen,"R  重新开始       Esc  返回标题",Rect2(397,487,486,48),15,Paper.GOLD)

func update_battle() -> void:
	var fight = room.fight
	hp.text = "生命   %d / 100" % room.player.hp
	hp.add_theme_color_override("font_color",Color("ff957c") if room.player.hp<=30 else Paper.JADE)
	wave.text = "第 %d / 3 波    剩余 %d" % [fight.wave+1,fight.living]
	score.text = "击破  %d     命中  %d" % [room.kills,room.hits]
	if fight.stage==fight.Stage.REST:
		tip.text = "本波清空    ·    下一波即将从院中开始"
	else:
		tip.text = ["纸扎脚夫    /    内圈扩满前离开红圈","引路幡    /    锁定后横向移动，避开飞符","混合来袭    /    先避红圈，留意远处直线"][fight.wave]
	if not fight.finished():
		end_screen.hide()
	if not cached_info:
		cached_info = true
		info.text = "WASD  移动     左键  射击     右键  归珠     空格  闪避      /      手柄  左摇杆移动 · 右摇杆射击 · B 闪避 · RB 归珠 · Start 暂停"

func _process(_delta: float) -> void:
	var cd := ceili(room.player.recharge*10)
	if cd!=last_cd:
		last_cd = cd
		dash.text = "闪避   就绪" if cd==0 else "闪避   %.1f 秒" % (cd/10.0)
		dash.modulate = Color.WHITE if cd==0 else Color("9ba1a0")

func finish(win: bool) -> void:
	var f = room.fight
	update_battle()
	end_screen.get_node("Title").text = "三波尽破" if win else "掌柜倒下了"
	end_screen.get_node("Stats").text = "用时 %.1f 秒       击破 %d / 12       命中 %d 次" % [f.elapsed,room.kills,room.hits]
	var note := "全程无伤" if f.first_hurt<0 else "首次受伤 %.1f 秒" % f.first_hurt
	end_screen.get_node("Detail").text = "%s      剩余生命 %d" % [note,room.player.hp]
	end_screen.show()
	end_screen.get_node("Retry").grab_focus()
