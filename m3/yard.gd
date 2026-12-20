extends "res://rooms/night.gd"
## Scenery only. Node selection happens on the cleared-room screen.
var home := false
var depth := 0
var elite := false

func display(game) -> void:
	home = game.phase=="home"
	depth = game.trail.size()
	elite = game.place() in game.Route.ELITES or depth==7
	queue_redraw()

func _draw() -> void:
	if not home:
		draw_rect(Rect2(80,60,1120,600),Color("c4573623") if elite else Color("23617d14"))
		for x in [228,1052]:
			draw_rect(Rect2(x-65,60,130,27),INK)
			for i in 9:
				draw_rect(Rect2(x-62+i*14,60,11,24),Color("683528") if elite else Color("3c514c"))
			draw_line(Vector2(x-63,76),Vector2(x+63,76),BRASS,2)
		for i in 7:
			draw_circle(Vector2(565+i*25,641),5,LIGHT if i<depth else INK)
		return
	draw_rect(Rect2(80,60,1120,600),Color("35201ab0"))
	for i in 19:
		draw_rect(Rect2(82+59*i,62,57,594),Color("76492c44"))
	for x in [150,1130]:
		lantern(Vector2(x,120),1.03)
	for x in [130,875]:
		draw_rect(Rect2(x-9,205,292,311),INK)
		for i in 4:
			for j in 5:
				var p := Vector2(x+i*70,214+j*59)
				draw_rect(Rect2(p,Vector2(65,54)),Color("72402b"))
				draw_rect(Rect2(p+Vector2(4,4),Vector2(57,46)),Color("522e25"))
				draw_circle(p+Vector2(32,28),4,BRASS)
		draw_rect(Rect2(x-14,504,304,20),Color("915434"))
		draw_line(Vector2(x-14,505),Vector2(x+290,505),LIGHT,2)
	for x in [471,784]:
		draw_rect(Rect2(x,72,26,214),Color("703120"))
		draw_rect(Rect2(x-4,259,34,28),INK)
	draw_rect(Rect2(455,80,370,79),INK)
	draw_rect(Rect2(460,85,360,69),BRASS,false,2)
	for y in [557,580,603]:
		draw_rect(Rect2(492,y,296,18),Color("b6875355"))
	for x in [465,811]:
		lantern(Vector2(x,546),0.73)
