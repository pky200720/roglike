extends Node2D

func _draw() -> void:
	draw_rect(Rect2(0,0,1280,720),Color("0e2027"))
	draw_rect(Rect2(80,60,1120,600),Color("2b4349"))
	draw_rect(Rect2(80,60,1120,600),Color("cbab70"),false,2)
