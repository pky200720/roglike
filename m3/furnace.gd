extends CharacterBody2D
## A stationary melee target. The player may walk and shoot through it.
signal broken

var active := true
var max_hp := 5
var hp := 5
var clock := 0.0
var flash := 0.0

func setup(at: Vector2, easy: bool) -> void:
	collision_layer = 0
	collision_mask = 0
	position = at
	max_hp = 7 if easy else 5
	hp = max_hp

func hurt(_power: int, _source) -> void:
	if not active:
		return
	hp -= 1
	flash = 0.18
	if hp==0:
		active = false
		broken.emit()
	queue_redraw()

func _process(delta: float) -> void:
	if not active and flash<=0:
		return
	clock += delta
	flash = maxf(0,flash-delta)
	queue_redraw()

func _draw() -> void:
	var brass := Color("edb762") if active else Color("827462")
	var stone := Color("36404b") if active else Color("303036")
	var ink := Color("181f26")
	var heat := Color("ff8a37") if active else ink
	var flicker := sin(clock*9.0)*4.0
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.45))
	draw_circle(Vector2.ZERO,44,Color("08171ca8"))
	if active:
		draw_arc(Vector2.ZERO,55+flicker,0,TAU,40,Color("f5b952b0"),3,true)
		draw_arc(Vector2.ZERO,65,0,TAU,40,Color("f5b95270"),1.6,true)
	draw_set_transform(Vector2.ZERO)
	for side in [-1,1]:
		draw_line(Vector2(side*15,-18),Vector2(side*21,5),brass,8)
		draw_circle(Vector2(side*30,-33),9,brass,false,4,true)
	draw_circle(Vector2(0,-29),31,ink)
	draw_circle(Vector2(0,-29),28,stone)
	draw_arc(Vector2(0,-29),23,0,PI,22,brass,3,true)
	draw_rect(Rect2(-14,-37,28,21),ink)
	draw_rect(Rect2(-11,-34,22,15),heat)
	for x in [-5,5]:
		draw_line(Vector2(x,-36),Vector2(x,-17),ink,3)
	if active:
		draw_circle(Vector2(0,-53),37+flicker,Color("ff812430"))
		draw_colored_polygon(PackedVector2Array([Vector2(-19,-49),Vector2(-19,-73),Vector2(-9,-63),Vector2(4+flicker,-84),Vector2(9,-65),Vector2(19,-72),Vector2(16,-49)]),heat)
		draw_colored_polygon(PackedVector2Array([Vector2(-10,-48),Vector2(-3,-69-flicker),Vector2(9,-48)]),Color("ffed90"))
	else:
		draw_polyline(PackedVector2Array([Vector2(-4,-49),Vector2(5,-36),Vector2(-6,-26),Vector2(8,-8)]),Color("080e18"),4)
	draw_rect(Rect2(-30,-52,60,7),brass)
	if flash>0:
		draw_circle(Vector2(0,-30),37,Color(1,0.4,0.22,flash*3))
	for i in max_hp:
		draw_rect(Rect2((i-max_hp*0.5)*11,-96,9,6),brass if i<hp else ink)
