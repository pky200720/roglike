extends CanvasLayer

const Paper := preload("res://ui/paper.gd")
var hp_label: Label
var hit_label: Label
var bead_label: Label
var result: Label
var count := -1
var room

func _ready() -> void:
	room = get_parent()
	Paper.label(self,"当  /  试武院",Rect2(38,9,176,40),23,Paper.GOLD,true)
	hp_label = Paper.label(self,"",Rect2(264,9,202,40))
	hit_label = Paper.label(self,"",Rect2(499,9,150,40),18,Paper.JADE)
	bead_label = Paper.label(self,"",Rect2(679,9,154,40))
	Paper.button(self,"重置   R",Rect2(961,10,119,38),room.reset_room).focus_mode = Control.FOCUS_NONE
	Paper.button(self,"暂停   Esc",Rect2(1094,10,127,38),room.pause_room).focus_mode = Control.FOCUS_NONE
	Paper.label(self,"W A S D   移动        /        鼠标   瞄准        /        左键   连发        /        右键   归珠",Rect2(30,666,1220,46),17,Color("d7d4bd"))
	result = Paper.label(self,"五击破桩    ·    按 R 再练一次",Rect2(360,116,560,50),30,Paper.GOLD,true)
	refresh(100,0)

func refresh(hp: int, hits: int) -> void:
	hp_label.text = "木桩   %d / 100" % hp
	hit_label.text = "命中   %d / 5" % hits
	result.visible = hp <= 0

func _process(_delta: float) -> void:
	var now: int = room.weapon.get_child_count()
	if count != now:
		count = now
		bead_label.text = "在场算珠   %d" % count
