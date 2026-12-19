extends CharacterBody2D
## Body position is the foot point. The warning and the attack use the same lock.
signal struck(foe, amount: int, cast_id: int, direction: Vector2)
signal fire(origin: Vector2, heading: Vector2)

enum State { APPROACH, WINDUP, RECOVER, DEAD }
const MELEE_TIME := 0.45
const RANGED_TIME := 0.65
const REACH := 76.0
const STEP_SPEED := 85.0
const RED := Color("ff634e")
const PINK := Color("ffaf8a")
const VIOLET := Color("c09eff")
var state := State.APPROACH
var target: CharacterBody2D
var ranged := false
var number := 0
var hp := 60
var max_hp := 60
var timer := 0.0
var lock := Vector2.RIGHT
var last_cast := -1
var push := Vector2.ZERO
var flash := 0.0
var impact := Vector2.ZERO
var attacks := 0
var active := true
var immortal := false
@onready var prefs := get_node("/root/Settings")

func setup(player: CharacterBody2D, is_ranged: bool, id: int, spawn: Vector2) -> void:
	target = player
	ranged = is_ranged
	max_hp = 48 if ranged else 60
	hp = max_hp
	number = id
	position = spawn
	if ranged:
		timer = 0.35 + (id%3)*0.12

func receive_bead(amount: int, id: int, direction: Vector2) -> void:
	if not active or state==State.DEAD or id==last_cast or amount<=0:
		return
	last_cast = id
	var loss := mini(hp,amount)
	hp -= loss
	if hp == 0 and immortal:
		hp = max_hp
	if hp==0:
		state = State.DEAD
		active = false
		hide()
		$Body.set_deferred("disabled",true)
	else:
		flash = 0.10
		impact = direction
		# Never displace the advertised strike zone once a warning has started.
		if state!=State.WINDUP:
			push = direction * 225.0
	struck.emit(self,loss,id,direction)
	if hp==0:
		queue_free()

func _physics_process(delta: float) -> void:
	if not active or not target.active:
		return
	timer = maxf(0,timer-delta)
	flash = maxf(0,flash-delta)
	var distance := position.distance_to(target.position)
	match state:
		State.APPROACH:
			if flash > 0.055:
				# Local hit pause. All other actors keep their own timers.
				pass
			elif push.length_squared() > 9:
				_move(push)
				push *= exp(-delta*15.0)
			elif distance > (300.0 if ranged else 54.0):
				_move(position.direction_to(target.position)*STEP_SPEED)
			elif timer < 0.00001:
				state = State.WINDUP
				lock = position.direction_to(target.position)
				if lock.is_zero_approx():
					lock = Vector2.RIGHT
				timer = RANGED_TIME if ranged else MELEE_TIME
		State.WINDUP:
			if timer < 0.00001:
				state = State.RECOVER
				attacks += 1
				if ranged:
					timer = 2.0 - RANGED_TIME - 1.0/Engine.physics_ticks_per_second
					fire.emit(position,lock)
				else:
					timer = 0.8
					if distance <= REACH:
						target.hurt(8)
		State.RECOVER:
			if flash <= 0.055 and push.length_squared() > 9:
				_move(push)
				push *= exp(-delta*15.0)
			if timer < 0.00001:
				state = State.APPROACH
	queue_redraw()

func _move(speed: Vector2) -> void:
	velocity = speed
	move_and_slide()
	position = position.clamp(Vector2(100,138),Vector2(1180,640))

func _draw() -> void:
	if state==State.DEAD:
		return
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.42))
	draw_circle(Vector2.ZERO,19,Color("0b151aa0"))
	draw_set_transform(Vector2.ZERO)
	var color := VIOLET if ranged else PINK
	if state==State.WINDUP:
		if ranged:
			var limit := 1300.0
			if absf(lock.x)>0.001:
				limit = minf(limit,((1200 if lock.x>0 else 80)-position.x)/lock.x)
			if absf(lock.y)>0.001:
				limit = minf(limit,((647 if lock.y>0 else 80)-position.y)/lock.y)
			var end := lock*limit
			draw_line(Vector2.ZERO,end,Color("ff52383b"),34)
			draw_line(Vector2.ZERO,end,RED,2)
			var d := lock.orthogonal()*17
			draw_line(d,end+d,Color("ffc489ae"),1.5)
			draw_line(-d,end-d,Color("ffc489ae"),1.5)
			draw_line(Vector2.ZERO,end*(1.0-timer/RANGED_TIME),Color("ffcfa8"),3)
		else:
			draw_circle(Vector2.ZERO,REACH,Color("ff473143"))
			draw_arc(Vector2.ZERO,REACH,0,TAU,40,RED,2)
			draw_arc(Vector2.ZERO,REACH*(1-timer/MELEE_TIME),0,TAU,40,Color("ffb096"),3)
	elif not ranged and state==State.RECOVER and timer>0.68:
		draw_arc(Vector2.ZERO,REACH,0,TAU,32,Color("ffdfbd"),4)
	var offset := Vector2.ZERO
	if prefs.effects and flash>0:
		if flash>0.035:
			color = Color.WHITE
		offset = impact * (flash*52)
	draw_set_transform(offset)
	if ranged:
		draw_line(Vector2(0,0),Vector2(0,-60),Color("e4c6fa"),5)
		draw_colored_polygon(PackedVector2Array([Vector2(0,-57),Vector2(23,-32),Vector2(0,-7),Vector2(-23,-32)]),color)
		draw_circle(Vector2(0,-32),8,Color("432e59"))
		draw_circle(Vector2(0,-32),3,Color("fcf1be"))
	else:
		draw_rect(Rect2(-17,-52,34,47),color)
		draw_rect(Rect2(-12,-42,24,10),Color("4b2021"))
		draw_rect(Rect2(-4,-42,8,10),RED)
		draw_rect(Rect2(-21,-20,42,6),Color("913a30"))
	draw_rect(Rect2(-21,-69,42,5),Color("152022"))
	draw_rect(Rect2(-20,-68,40.0*hp/max_hp,3),color)
