extends "res://rooms/night.gd"
## The pawnshop and rest stops use the fixed yard. Combat exits live in the arena.
var steps: Array[Vector2] = []
var home := false
var depth := 0
var count := 10
var elite := false
var open := false
var gates := []
const TINT := {"charm":"68e9a0","talent":"a9ef7e","trait":"75d9c9","coins":"ffca62","forge":"ff9064","pawn":"e9a4e4","market":"eabd82","tea":"91d499","style":"c4a2ff","guard":"ff755c"}

func center(index: int) -> float:
	return 640.0+(index-(gates.size()-1)*0.5)*(364 if gates.size()==3 else 510)

func gate(index: int) -> void:
	var x := center(index)
	var accent := Color(TINT[gates[index]]) if open else BRASS
	var h := 112 if open else 42
	var y := 60
	draw_rect(Rect2(x-98,y,196,h),INK)
	if open:
		for i in 4:
			draw_rect(Rect2(x-78+i*6,y+5+i*5,156-12*i,h-5-i*5),accent.darkened(0.60+i*0.09))
		for i in 3:
			draw_rect(Rect2(x-74-7*i,166+i*7,148+14*i,6),accent.darkened(0.43+0.10*i))
		for side in [-1,1]:
			var post: float = x+side*86
			draw_rect(Rect2(post-9,70,18,101),Color("733c29"))
			draw_line(Vector2(post+side*4,75),Vector2(post+side*4,169),BRASS,2)
			lantern(Vector2(x+side*111,128),0.49)
		draw_polyline(PackedVector2Array([Vector2(x-14,142),Vector2(x,130),Vector2(x+14,142)]),accent,3,true)
	else:
		for i in 12:
			draw_rect(Rect2(x-89+i*15,y+3,14,h-6),Color("643a2d"))
		draw_rect(Rect2(x-88,y+18,176,6),INK)
		draw_rect(Rect2(x-9,72,18,17),BRASS)
	draw_line(Vector2(x-101,y),Vector2(x+101,y),accent,3)


func field_gate(index: int) -> void:
	var at := steps[index]
	var tint := Color(TINT[gates[index]])
	draw_circle(at-Vector2(0,42),81,Color(tint,0.065))
	draw_rect(Rect2(at-Vector2(74,103),Vector2(148,98)),INK)
	for i in 4:
		draw_rect(Rect2(at-Vector2(63-i*7,98-i*5),Vector2(126-14*i,92-i*5)),tint.darkened(0.53+i*0.11))
	for side in [-1,1]:
		var post := at+Vector2(68*side,-99)
		draw_rect(Rect2(post-Vector2(7,0),Vector2(14,93)),Color("843e29"))
		draw_line(post,post+Vector2(0,91),BRASS,2)
		lantern(post+Vector2(side*20,35),0.39)
	draw_rect(Rect2(at-Vector2(83,100),Vector2(166,6)),tint)
	for i in 3:
		draw_rect(Rect2(at-Vector2(67+6*i,15-i*6),Vector2(134+12*i,5)),tint.darkened(0.32+0.15*i))
	draw_polyline(PackedVector2Array([at+Vector2(-14,-39),at+Vector2(0,-52),at+Vector2(14,-39)]),tint,3,true)

func display(game, arena) -> void:
	steps.clear()
	modulate.a = 1.0
	home = game.phase in ["home","draw","ready","redeem"]
	depth = game.depth()
	count = game.room_count()
	open = game.phase=="doors"
	gates.clear()
	if not home:
		for id in game.exits():
			gates.append(game.graph[id].kind)
	if arena and open:
		steps = arena.gate_row(game.cleared_at,gates.size())
		modulate.a = 0.0
		create_tween().tween_property(self,"modulate:a",1.0,0.20)
	elite = game.place() in game.Route.ELITES or game.kind()=="guard"
	queue_redraw()

func _draw() -> void:
	if steps:
		for i in steps.size():
			field_gate(i)
		return
	if not home:
		draw_rect(Rect2(80,60,1120,600),Color("c4573623") if elite else Color("23617d14"))
		for index in gates.size():
			gate(index)
		for i in count:
			draw_circle(Vector2(640+(i-(count-1)*0.5)*25,641),5,LIGHT if i<depth else INK)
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
