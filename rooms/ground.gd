extends "res://rooms/night.gd"

func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 418
	draw_rect(Rect2(0,0,1280,720),Color("0e2027"))
	draw_rect(Rect2(80,60,1120,600),Color("1b3239"))
	for row in 12:
		for col in 11:
			var left := 80+112*col-56*(row%2)
			var tile := Rect2(maxi(80,left),60+row*50,56 if left<80 or left>1088 else 112,50)
			if left >= 1200:
				continue
			var tint := Color("324c51").darkened(rng.randf_range(0,0.11))
			draw_rect(tile.grow(-0.7),tint)
			draw_line(tile.position+Vector2(2,2),tile.position+Vector2(tile.size.x-2,2),Color("73918b33"),1)
	for i in 230:
		var p := Vector2(rng.randf_range(82,1162),rng.randf_range(63,651))
		draw_line(p,p+Vector2(rng.randf_range(3,32),0),Color("a9c8be1b"),1)
	for i in 17:
		var p := Vector2(rng.randf_range(115,1165),rng.randf_range(100,618))
		draw_set_transform(p,0,Vector2(1,0.42))
		draw_arc(Vector2.ZERO,15,0.8,4.9,22,Color("bfdbcf3b"),1,true)
		draw_arc(Vector2.ZERO,21,3.1,6.7,22,Color("bfdbcf22"),1,true)
	draw_set_transform(Vector2.ZERO)
	for radius in [121,127,154]:
		draw_arc(Vector2(640,360),radius,0,TAU,128,Color("c3b78645"),2,true)
	for i in 24:
		var v := Vector2.from_angle(i*TAU/24.0)
		draw_line(Vector2(640,360)+v*131,Vector2(640,360)+v*149,Color("c3b78644"),3 if i%3==0 else 1)
	for x in [6,1206]:
		for i in 20:
			draw_rect(Rect2(x,60+30*i,68,28),Color("1a343c"))
			draw_rect(Rect2(x+4,62+30*i,59,3),Color("335158"))
		for y in [139,360,568]:
			lantern(Vector2(x+34,y),0.78)
	for i in 4:
		draw_rect(Rect2(80,60,1120,600).grow(-i*3),Color("07161530"),false,3)
	draw_rect(Rect2(80,60,1120,600),Color("977951"),false,2)
	for corner in [Vector2(1,1),Vector2(1,-1),Vector2(-1,1),Vector2(-1,-1)]:
		draw_set_transform(Vector2(640,360)-corner*Vector2(540,280),0,corner)
		draw_polyline(PackedVector2Array([Vector2(0,58),Vector2(0,0),Vector2(58,0)]),BRASS,2)
		draw_rect(Rect2(5,5,12,12),BRASS,false,2)
