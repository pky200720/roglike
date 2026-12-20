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
var arena
var gait := preload("res://actors/gait.gd").new()
var facing := 1.0
var release := 0.0
@onready var prefs := get_node("/root/Settings")

func setup(player: CharacterBody2D, is_ranged: bool, id: int, spawn: Vector2) -> void:
	target = player
	ranged = is_ranged
	max_hp = 48 if ranged else 60
	hp = max_hp
	number = id
	gait.phase = fposmod(id*0.381966,1.0)
	gait.clock = id*1.67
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
	var before := position
	release = maxf(0,release-delta*4.3)
	var distance := position.distance_to(target.position)
	match state:
		State.APPROACH:
			if flash > 0.055:
				# Local hit pause. All other actors keep their own timers.
				pass
			elif push.length_squared() > 9:
				_move(push)
				push *= exp(-delta*15.0)
			elif distance > (300.0 if ranged else 54.0) or (arena and not arena.clear_line(position,target.position)):
				var goal: Vector2 = arena.chase(position,target.position) if arena else target.position
				_move(position.direction_to(goal)*STEP_SPEED)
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
				release = 1.0
				if ranged:
					timer = 2.0 - RANGED_TIME - 1.0/Engine.physics_ticks_per_second
					fire.emit(position,lock)
				else:
					timer = 0.8
					if distance <= REACH and (not arena or arena.clear_line(position,target.position)):
						target.hurt(8)
		State.RECOVER:
			if flash <= 0.055 and push.length_squared() > 9:
				_move(push)
				push *= exp(-delta*15.0)
			if timer < 0.00001:
				state = State.APPROACH
	var travel := position-before
	if flash>0 or push.length_squared()>9:
		travel = Vector2.ZERO
	gait.advance(travel,delta,STEP_SPEED,46.0,0.52)
	var look := lock.x if state!=State.APPROACH else (travel.x if absf(travel.x)>0.1 else target.position.x-position.x)
	if absf(look)>0.05:
		facing = signf(look)
	queue_redraw()

func _move(speed: Vector2) -> void:
	velocity = speed
	move_and_slide()
	if not arena:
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
			if arena:
				limit = arena.warning_length(position,lock)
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
	var charge := 0.0
	if state==State.WINDUP:
		charge = smoothstep(0,1,1.0-timer/(RANGED_TIME if ranged else MELEE_TIME))
	if ranged:
		banner_pose(color,offset,charge)
	else:
		porter_pose(color,offset,charge)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-21,-74,42,5),Color("152022"))
	draw_rect(Rect2(-20,-73,40.0*hp/max_hp,3),color)

func porter_pose(color: Color, offset: Vector2, charge: float) -> void:
	var swing := gait.swing()
	var step := gait.rise()*3.5
	var force := release*release
	var lean := gait.heading*gait.amount*4+lock*(force*13-charge*6)
	var hip := Vector2(swing*2,-18+step+charge*5)+lean*0.35
	var chest := hip+Vector2(0,-15)+lean+offset
	var tilt := lean.x*0.025+swing*0.085
	var ink := Color("492327")
	gait.legs(self,hip,facing,Color("85362c"),ink,color)
	var rear := chest+Vector2(-facing*16,11)+gait.heading*swing*12
	draw_line(chest,rear,Color("a34133"),9)
	draw_circle(rear,5,color)
	draw_set_transform(chest,tilt,Vector2(facing,1))
	draw_colored_polygon(PackedVector2Array([Vector2(-16,-8),Vector2(14,-9),Vector2(19,18),Vector2(-17,19)]),color)
	draw_rect(Rect2(-19,9,38,6),Color("913a30"))
	draw_line(Vector2(-12,-6),Vector2(7,10),ink,3)
	draw_rect(Rect2(-14,-22,29,20),color)
	draw_rect(Rect2(-12,-17,29,9),ink)
	draw_rect(Rect2(6,-16,8,6),RED if charge==0 else Color("fff5c3"))
	draw_rect(Rect2(-16,-23,32,5),Color("a34835"))
	draw_set_transform(Vector2.ZERO)
	var shoulder := chest+Vector2(facing*12,0)
	var hand := shoulder+Vector2(facing*5,12)-gait.heading*swing*12
	hand = hand.lerp(shoulder-lock*9+Vector2(0,-19),charge)
	hand = hand.lerp(chest+lock*33+Vector2(0,6),force)
	var elbow := shoulder.lerp(hand,0.5)+Vector2(-facing*4,5)
	draw_line(shoulder,elbow,ink,9)
	draw_line(elbow,hand,color,9)
	draw_circle(hand,6,ink)
	draw_circle(hand,4,Color("ffce94"))

func banner_pose(color: Color, offset: Vector2, charge: float) -> void:
	var t := gait.clock
	var glide := gait.heading*gait.amount
	var center := Vector2(0,-34+sin(t*4.6)*4-charge*5)+glide*4+offset-lock*release*9
	var tilt := sin(t*3.2)*0.14+glide.x*0.2-lock.x*charge*0.32
	var stem := Vector2(0,25).rotated(tilt)
	var fringe := center+stem*0.48
	for side in [-1,1]:
		var a := fringe+Vector2(side*9,0)
		var b := a+Vector2(sin(t*6+side)*6,13)-glide*7
		var c := b+Vector2(sin(t*6-1.2+side)*8,9)-glide*7
		draw_line(a,b,color,4)
		draw_line(b,c,Color("9164c9"),3)
	draw_set_transform(center,tilt)
	draw_line(Vector2(0,26),Vector2(0,-29),Color("e4c6fa"),4)
	var width := 22.0-5*charge+release*6
	draw_colored_polygon(PackedVector2Array([Vector2(0,-25),Vector2(width,0),Vector2(0,24),Vector2(-width,0)]),color)
	draw_line(Vector2(-12,-12),Vector2(0,-24),Color("f3ddfe"),2)
	draw_line(Vector2(0,-24),Vector2(12,-12),Color("f3ddfe"),2)
	draw_circle(Vector2.ZERO,9+charge*3,Color("432e59"))
	draw_circle(lock.rotated(-tilt)*charge*3,3+charge*4,Color("fff1b0"))
	if release>0:
		draw_arc(Vector2.ZERO,12+(1-release)*16,0,TAU,20,Color(1.0,0.8,0.9,release),2)
