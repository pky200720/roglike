extends Area2D

const SPEED := 720.0
const MAX_RANGE := 360.0
const MAX_AGE := 1.5
var returning := false
var distance := 0.0
var age := 0.0
var direction := Vector2.RIGHT
var source: CharacterBody2D
var cast_id: int
var damage: int

func launch(player: CharacterBody2D, heading: Vector2, id: int, amount: int) -> void:
	source = player
	position = source.position + source.HAND
	direction = heading.normalized()
	cast_id = id
	damage = amount
	body_entered.connect(_contact)

func _contact(body: Node2D) -> void:
	if returning or is_queued_for_deletion():
		return
	returning = true
	if body.has_method("receive_bead"):
		body.receive_bead(damage,cast_id,direction)
	elif body.has_method("receive_hit"):
		body.receive_hit(damage, cast_id)

func _physics_process(delta: float) -> void:
	age += delta
	if age >= MAX_AGE or not is_instance_valid(source):
		queue_free()
		return
	var step := SPEED * delta
	if returning:
		var target: Vector2 = source.position + source.HAND
		if position.distance_to(target) <= step:
			queue_free()
			return
		direction = position.direction_to(target)
	else:
		step = minf(step, MAX_RANGE-distance)
		distance += step
		# Leave the last outgoing step available for the physics overlap signal.
		if step <= 0.0001:
			returning = true
	position += direction * step
	rotation = direction.angle()
	queue_redraw()

func _draw() -> void:
	var gold := Color("ffd67d") if not returning else Color("93e6d1")
	draw_line(Vector2(-29,0),Vector2.ZERO,Color(gold,0.24),6,true)
	draw_line(Vector2(-20,0),Vector2.ZERO,gold,2,true)
	draw_circle(Vector2.ZERO,11,Color(gold,0.22))
	draw_circle(Vector2.ZERO,7,gold)
	draw_circle(Vector2.ZERO,4,Color("855026"))
	draw_circle(Vector2(-1,-2),2,Color("fff6d8"))
