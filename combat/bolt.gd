extends Node2D

const SPEED := 210.0
const HIT_RADIUS := 17.0
var target: CharacterBody2D
var direction := Vector2.RIGHT
var age := 0.0
var arena

func launch(player: CharacterBody2D, start: Vector2, heading: Vector2) -> void:
	target = player
	direction = heading.normalized()
	position = start
	rotation = direction.angle()

func _physics_process(delta: float) -> void:
	if not target.active:
		return
	var previous := position
	position += direction*SPEED*delta
	age += delta
	if arena and not arena.inside(position):
		queue_free()
		return
	var closest := Geometry2D.get_closest_point_to_segment(target.position,previous,position)
	if closest.distance_squared_to(target.position) <= HIT_RADIUS*HIT_RADIUS:
		target.hurt(6)
		queue_free()
	elif age>=6.0 or (not arena and not Rect2(80,60,1120,600).has_point(position)):
		queue_free()

func _draw() -> void:
	draw_line(Vector2(-20,0),Vector2.ZERO,Color("ef5549aa"),4)
	draw_colored_polygon(PackedVector2Array([Vector2(-10,0),Vector2(0,-7),Vector2(11,0),Vector2(0,7)]),Color("ff483a"))
	draw_circle(Vector2.ZERO,3,Color("ffe2b1"))
