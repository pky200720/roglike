extends StaticBody2D

signal health_changed(current: int, cast_id: int, target_id: int)
signal defeated

const MAX_HP := 100
const TARGET_ID := 1
var hp := MAX_HP
var last_cast := 0
var flash := 0.0

func receive_hit(amount: int, cast_id: int) -> void:
	if hp <= 0 or amount <= 0 or cast_id == last_cast:
		return
	last_cast = cast_id
	hp = maxi(0, hp - amount)
	flash = 0.18
	health_changed.emit(hp, cast_id, TARGET_ID)
	if hp == 0:
		hide()
		$Target.set_deferred("disabled", true)
		defeated.emit()

func reset() -> void:
	hp = MAX_HP
	last_cast = 0
	flash = 0
	modulate = Color.WHITE
	show()
	$Target.set_deferred("disabled", false)
	queue_redraw()

func _process(delta: float) -> void:
	if flash > 0:
		flash = maxf(flash - delta, 0)
		modulate = Color.WHITE.lerp(Color(2.6,1.7,1.3),flash/0.18)
		queue_redraw()

func _draw() -> void:
	var edge := Color("201e20")
	var wood := Color("a56b47")
	var c := Vector2(sin(flash*35)*2,-39)
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.35))
	draw_circle(Vector2.ZERO,34,Color("08161ac0"))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-24,-9,48,10),edge)
	draw_rect(Rect2(-11,-56,22,50),wood)
	draw_rect(Rect2(-9,-52,7,45),Color("d59155"))
	draw_line(Vector2(-37,-37),Vector2(37,-37),edge,13)
	draw_line(Vector2(-36,-37),Vector2(36,-37),wood,8)
	draw_circle(c,27,edge)
	draw_circle(c,24,Color("e7bf84"))
	draw_circle(c,19,Color("a13729"))
	draw_circle(c,13,Color("fce1ae"))
	draw_circle(c,7,Color("d24c32"))
	draw_rect(Rect2(-32,-80,64,6),edge)
	for i in range(hp/20):
		draw_rect(Rect2(-31+i*12.5,-79,11,4),Color("ec8662"))
