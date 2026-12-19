extends Node2D

const Paper := preload("res://ui/paper.gd")
const INK := Color("091a21")
const BRASS := Color("bb8955")
const LIGHT := Color("ffd287")
const RED := Color("b43f2a")

func lantern(p: Vector2, factor: float) -> void:
	draw_set_transform(p,0,Vector2.ONE*factor)
	draw_line(Vector2(0,-56),Vector2.ZERO,BRASS,2)
	for i in 5:
		draw_circle(Vector2.ZERO,35+i*12,Color("ff5c2211"))
	draw_rect(Rect2(-5,25,10,38),RED)
	draw_rect(Rect2(-6,36,12,4),LIGHT)
	draw_rect(Rect2(-13,-33,26,66),BRASS)
	draw_set_transform(p,0,Vector2(1,1.22)*factor)
	draw_circle(Vector2.ZERO,24,Color("ca3823"))
	draw_circle(Vector2.ZERO,19,Color("ed6730"))
	draw_circle(Vector2.ZERO,12,LIGHT)
	for y in [-15,-8,0,8,15]:
		draw_line(Vector2(-18,y),Vector2(18,y),Color("af342678"),1)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 418
	for i in 90:
		draw_rect(Rect2(0,i*8,1280,8),Color("102730").lerp(Color("68918d"),i/72.0))
	var moon := Vector2(1000,195)
	for i in 6:
		draw_circle(moon,130+22*i,Color("f5cf7110"))
	draw_circle(moon,123,Color("f2d9a1"),true,-1,true)
	for i in 54:
		var origin := Vector2(rng.randf_range(250,1250),rng.randf_range(20,365))
		draw_line(origin,origin+Vector2(rng.randf_range(40,220),0),Color("c1d9cd1b"),rng.randf_range(1,5))
	for level in 3:
		var ridge := PackedVector2Array([Vector2(0,600)])
		for n in 66:
			ridge.append(Vector2(n*20,270+level*65+cos(n*0.18+level*4)*61+sin(n*0.47)*24+rng.randf_range(-14,14)))
		ridge.append(Vector2(1300,600))
		draw_colored_polygon(ridge,[Color("3e6266"),Color("284850"),Color("17343d")][level])
	for i in 15:
		var x := rng.randi_range(490,1280)
		var y := rng.randi_range(389,480)
		draw_rect(Rect2(x-45,y,90,165),Color("142d35"))
		draw_colored_polygon(PackedVector2Array([Vector2(x-73,y+3),Vector2(x,y-39),Vector2(x+73,y+3)]),INK)
		for j in 4:
			draw_rect(Rect2(x-35+19*j,y+23,9,19),Color("e6944940"))
	draw_rect(Rect2(0,525,1280,195),Color("132b34"))
	for i in 350:
		var origin := Vector2(rng.randi_range(0,1280),rng.randi_range(530,720))
		draw_line(origin,origin+Vector2(rng.randf_range(7,80),0),Color("94d8cf1b"),rng.randf_range(0.5,2.5))
	# Timber facade and warm lattice windows
	draw_rect(Rect2(733,321,418,222),Color("241f21"))
	for x in [761,1020]:
		draw_rect(Rect2(x,403,104,95),Color("e0944e"))
		for col in 9:
			draw_rect(Rect2(x+12*col,403,5,95),Color("4e3023"))
		for row in 7:
			draw_rect(Rect2(x,403+15*row,104,5),Color("4e3023"))
	draw_rect(Rect2(890,384,100,152),INK)
	for x in [741,875,1002,1136]:
		draw_rect(Rect2(x,333,12,207),Color("8b3929"))
		draw_rect(Rect2(x,333,3,207),BRASS)
	for i in 3:
		draw_rect(Rect2(875-13*i,530+10*i,135+26*i,10),Color("526067").darkened(i*0.23))
	# Curved roof with raised corners and individual tile ridges
	var profile := PackedVector2Array()
	for i in 65:
		var u := i/32.0-1
		var tip := Vector2(940+288*u,349-45*pow(absf(u),7))
		profile.append(tip)
	profile.append_array(PackedVector2Array([Vector2(1105,291),Vector2(991,239),Vector2(940,197),Vector2(887,239),Vector2(775,291)]))
	draw_colored_polygon(profile,INK)
	for i in 65:
		var t := i/32.0-1
		draw_line(Vector2(940+153*t,216+absf(t)*67),profile[i],Color("34484b"),3)
		draw_circle(profile[i],4,BRASS)
	draw_polyline(PackedVector2Array([Vector2(642,292),Vector2(767,288),Vector2(889,232),Vector2(940,193),Vector2(991,232),Vector2(1113,288),Vector2(1238,292)]),Color("cf9d62"),4,true)
	draw_rect(Rect2(890,297,100,100),INK)
	draw_rect(Rect2(897,304,86,86),BRASS,false,2)
	draw_string(Paper.font(true),Vector2(899,372),"當",HORIZONTAL_ALIGNMENT_CENTER,82,64,LIGHT)
	for x in [717,1163]:
		lantern(Vector2(x,390),1.1)
		for i in 50:
			var spot := Vector2(x+rng.randf_range(-38,38),rng.randf_range(544,705))
			draw_line(spot,spot+Vector2(rng.randf_range(6,38),0),Color("ed792339"),rng.randf_range(1,3))
	for i in 112:
		draw_rect(Rect2(i*6,0,6,720),Color(INK,clampf((111-i)/43.0,0,1)))
	draw_line(Vector2(134,337),Vector2(521,337),Color("ab8754"),1)
	draw_rect(Rect2(320,330,14,14),RED)
	for i in 130:
		var drop := Vector2(rng.randf_range(430,1280),rng.randf_range(0,720))
		draw_line(drop,drop+Vector2(-5,24),Color("c0eddf2c"),1,true)
