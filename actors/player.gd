extends CharacterBody2D

const SPEED := 240.0
const HAND := Vector2(0, -30)
var aim := Vector2.RIGHT
var stride := 0.0
var facing := 1.0
var benchmark := OS.get_cmdline_user_args().has("--bench")

func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = Vector2.ZERO if benchmark else direction * SPEED
	move_and_slide()
	var cursor := get_global_mouse_position() - global_position - HAND
	if benchmark:
		aim = Vector2.LEFT
	elif cursor.length_squared() > 1:
		aim = cursor.normalized()
	if absf(aim.x) > 0.05:
		facing = signf(aim.x)
	stride = stride + delta * 15.0 if velocity.length_squared() > 1 else 0.0
	queue_redraw()

func _draw() -> void:
	var ink := Color("0b1b20")
	var silk := Color("f1e5c7")
	var red := Color("da4e35")
	var step := sin(stride) * 4
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.35))
	draw_circle(Vector2.ZERO, 25, Color("091b21a0"))
	draw_arc(Vector2.ZERO, 22, 0, TAU, 40, Color("83d8cb"), 2, true)
	draw_set_transform(Vector2(0, -absf(step)*0.5), 0, Vector2(facing, 1))
	for side in [-1, 1]:
		draw_line(Vector2(side * 7, -17), Vector2(side * 8 + step * side, -2), ink, 8)
	draw_colored_polygon(PackedVector2Array([Vector2(-6,-41),Vector2(-28,-34),Vector2(-40,-36+step),Vector2(-52,-23+step),Vector2(-38,-29+step),Vector2(-23,-27)]), red)
	draw_colored_polygon(PackedVector2Array([Vector2(-10,-48),Vector2(9,-49),Vector2(16,-10),Vector2(-19,-10)]), silk)
	draw_colored_polygon(PackedVector2Array([Vector2(-10,-46),Vector2(5,-37),Vector2(-6,-11),Vector2(-18,-11)]), Color("a2b6ac"))
	draw_line(Vector2(7,-43),Vector2(-5,-24),ink,3)
	draw_line(Vector2(-13,-26),Vector2(13,-26),Color("913b30"),6)
	draw_line(Vector2(5,-39),Vector2(18,-31),silk,10)
	draw_circle(Vector2(1,-53),13,ink)
	draw_circle(Vector2(6,-52),8,Color("d3a67d"))
	draw_set_transform(Vector2(0, -57-absf(step)*0.5), 0, Vector2(1,0.42))
	draw_circle(Vector2.ZERO,28,ink)
	draw_arc(Vector2.ZERO,26,0,TAU,40,Color("d9b36f"),3,true)
	draw_set_transform(Vector2(0,-absf(step)*0.5),0,Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(-27,-57),Vector2(-3,-75),Vector2(27,-57),Vector2(0,-51)]),Color("564736"))
	draw_line(Vector2(-27,-57),Vector2(-3,-75),Color("f0c981"),2)
	draw_line(Vector2(-3,-75),Vector2(27,-57),Color("ce9356"),2)
	draw_line(Vector2(-21,-59),Vector2(17,-59),red,3)
	# Keep the abacus clear of the hat when aiming up.
	var reach := 35.0 + 27.0 * maxf(-aim.y,0)
	draw_set_transform(HAND + aim * reach, aim.angle() + PI/2)
	draw_rect(Rect2(-15,-9,30,18),ink)
	draw_rect(Rect2(-15,-9,30,18),Color("efb45f"),false,2)
	for x in [-10,-5,0,5,10]:
		draw_line(Vector2(x,-7),Vector2(x,7),Color("c39753"),1)
		draw_circle(Vector2(x,-4),2,Color("ffdd91"))
		draw_circle(Vector2(x,3),2,Color("ffdd91"))
