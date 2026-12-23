extends RefCounted
## One cycle is two strides. During support a foot moves back by the distance
## travelled, then swings forward with a raised toe. Never moves the physics body.
var phase := 0.0
var amount := 0.0
var clock := 0.0
var heading := Vector2.RIGHT
var span := 0.0
var support := 0.5

func reset() -> void:
	phase = 0
	amount = 0
	heading = Vector2.RIGHT

func advance(travel: Vector2, delta: float, speed: float, length: float, stance: float) -> void:
	clock += delta
	var distance := travel.length()
	if distance>speed*delta*1.8:
		distance = 0
	if distance>0.01:
		heading = travel.normalized()
		phase = fposmod(phase+distance/length,1.0)
	amount = move_toward(amount,minf(1.0,distance/(speed*delta)),delta*12.0)
	support = stance
	span = length*stance

func swing() -> float:
	return cos(phase*TAU)*amount

func rise() -> float:
	return sin(phase*TAU*2.0)*amount

func foot(side: int) -> Vector2:
	var t := fposmod(phase+(0.5 if side<0 else 0.0),1.0)
	var lift := 0.0
	var along := 0.5-t/support
	if t>support:
		var u := (t-support)/(1.0-support)
		lift = sin(u*PI)
		along = smoothstep(0.0,1.0,u)-0.5
	return Vector2(side*7,-2)+amount*(heading*along*span+Vector2(0,-8*lift))

func legs(canvas: CanvasItem, hip: Vector2, face: float, cloth: Color, boot: Color, sole: Color, dash := Vector2.ZERO) -> void:
	for side in [-1,1]:
		var ankle: Vector2 = foot(side)+dash*side*12.0
		var thigh := hip+Vector2(side*6,0)
		var knee := thigh.lerp(ankle,0.49)
		knee.x += face*clampf(5.5-(ankle.y-thigh.y)*0.17,1,6)
		canvas.draw_line(thigh,knee,cloth,8.0)
		preload("res://ui/paper.gd").dot(canvas,knee,3.9,cloth)
		canvas.draw_line(knee,ankle,boot,6.5)
		var toe: Vector2 = ankle+Vector2(face*6,1)
		canvas.draw_line(ankle-Vector2(face*2,0),toe,boot,5.6)
		canvas.draw_line(ankle+Vector2(0,2),toe+Vector2(0,2),sole,1.6)
