extends CharacterBody2D
## Body position is the foot point. The warning and the attack use the same lock.
signal struck(foe, amount: int, cast_id: int, direction: Vector2)
signal fire(origin: Vector2, heading: Vector2)

enum State { APPROACH, WINDUP, RECOVER, DEAD }
const MELEE_TIME := 0.45
const RANGED_TIME := 0.65
const REACH := 76.0
const FOOT_RADIUS := 18.0
const STEP_SPEED := 85.0
const RED := Color("ff634e")
const PINK := Color("ffaf8a")
const VIOLET := Color("c09eff")
var state := State.APPROACH
var target: CharacterBody2D
var ranged := false
var role := ""
var power := 8
var stride := STEP_SPEED
var warning_time := MELEE_TIME
var mark := Vector2.ZERO
var rays: Array[Vector2] = []
var lanes: Array[float] = []
const THRUST := 226.0
const STOMP := 116.0
const GOLD := Color("ffbf52")
const Paper = preload("res://ui/paper.gd")

func attack_range() -> float:
	match role:
		"spear": return 186.0
		"captain": return 315.0
	return 300.0 if ranged else 54.0

func prime() -> void:
	state = State.WINDUP
	mark = target.position
	lock = position.direction_to(mark)
	if lock.is_zero_approx():
		lock = Vector2.RIGHT
	warning_time = RANGED_TIME if ranged else MELEE_TIME
	rays.clear()
	lanes.clear()
	match role:
		"spear":
			warning_time = 0.52
			rays.append(lock)
		"fan":
			warning_time = 0.78
			for angle in [-0.29,0.0,0.29]:
				rays.append(lock.rotated(angle))
		"captain":
			warning_time = 0.9
			if attacks%2==1:
				for i in 10:
					rays.append(lock.rotated(i*TAU/10))
	for ray in rays:
		var length: float = arena.warning_length(position,ray) if arena else 1260.0
		lanes.append(minf(length,THRUST if role=="spear" else 1260.0))
	timer = warning_time

func strike(distance: float) -> void:
	state = State.RECOVER
	attacks += 1
	release = 1.0
	timer = 0.8
	var clear: bool = not arena or arena.clear_line(position,target.position)
	if role=="spear":
		var to_player := target.position-position
		if clear and to_player.dot(lock)>=0 and to_player.dot(lock)<=lanes[0] and absf(to_player.cross(lock))<=26:
			target.hurt(power,self)
	elif role=="captain" and rays.is_empty():
		timer = 1.05
		if clear and mark.distance_to(target.position)<=STOMP and (not arena or arena.clear_line(mark,target.position)):
			target.hurt(power,self)
	elif rays:
		timer = 1.25 if role=="captain" else 1.60
		for ray in rays:
			fire.emit(position,ray)
	elif ranged:
		timer = 2.0 - RANGED_TIME - 1.0/Engine.physics_ticks_per_second
		fire.emit(position,lock)
	elif clear and distance<=REACH:
		target.hurt(power,self)

var elite := false
var armor := 0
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
var recycle: Callable
var arena
var gait := preload("res://actors/gait.gd").new()
var facing := 1.0
var release := 0.0
@onready var prefs := get_node("/root/Settings")

func reset_for_pool() -> void:
	active = true
	elite = false
	armor = 0
	state = State.APPROACH
	velocity = Vector2.ZERO
	timer = 0.0
	flash = 0.0
	push = Vector2.ZERO
	impact = Vector2.ZERO
	last_cast = -1
	lock = Vector2.RIGHT
	warning_time = MELEE_TIME
	mark = Vector2.ZERO
	rays.clear()
	lanes.clear()
	attacks = 0
	facing = 1.0
	release = 0.0
	modulate = Color.WHITE
	gait.reset()
	gait.span = 0
	gait.support = 0.5
	$Body.disabled = false
	show()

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
	var loss := mini(hp,maxi(1,amount-armor))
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
			push = direction * (38.0 if role=="captain" else 225.0)
	struck.emit(self,loss,id,direction)
	if hp==0:
		if recycle.is_valid():
			recycle.call_deferred(self)
		else:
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
			elif distance > attack_range() or (arena and not arena.clear_line(position,target.position)):
				var goal: Vector2 = arena.chase(position,target.position) if arena else target.position
				_move(position.direction_to(goal)*stride)
			elif timer < 0.00001:
				prime()
		State.WINDUP:
			if timer < 0.00001:
				strike(distance)
		State.RECOVER:
			if flash <= 0.055 and push.length_squared() > 9:
				_move(push)
				push *= exp(-delta*15.0)
			if timer < 0.00001:
				state = State.APPROACH
	var travel := position-before
	if flash>0 or push.length_squared()>9:
		travel = Vector2.ZERO
	gait.advance(travel,delta,stride,46.0,0.52)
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
	Paper.dot(self,Vector2.ZERO,19,Color("0b151aa0"))
	draw_set_transform(Vector2.ZERO)
	var color := VIOLET if ranged else PINK
	if role=="spear":
		color = Color("f5aa50")
	elif role=="captain":
		color = GOLD
	elif role=="fan":
		color = Color("ff88c5")
	if state==State.WINDUP:
		if rays:
			for i in rays.size():
				var end := rays[i]*lanes[i]
				draw_line(Vector2.ZERO,end,Color("ec3f383e"),52 if role=="spear" else 34)
				draw_line(Vector2.ZERO,end,RED,2)
				draw_line(Vector2.ZERO,end*(1.0-timer/warning_time),GOLD,4)
		elif role=="captain":
			stomp_warning(1.0-timer/warning_time)
		elif ranged:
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
	elif role=="captain" and state==State.RECOVER and not rays and timer>0.87:
		stomp_warning(1.0)
	elif role not in ["captain","spear"] and not ranged and state==State.RECOVER and timer>0.68:
		draw_arc(Vector2.ZERO,REACH,0,TAU,32,Color("ffdfbd"),4)
	var offset := Vector2.ZERO
	if prefs.effects and flash>0:
		if flash>0.035:
			color = Color.WHITE
		offset = impact * (flash*52)
	var charge := 0.0
	if state==State.WINDUP:
		charge = smoothstep(0,1,1.0-timer/warning_time)
	if ranged:
		if role=="fan":
			for side in [-1,1]:
				var tip := Vector2(29*side,-53)
				draw_line(Vector2(0,-18),tip,GOLD,4)
				Paper.dot(self,tip,7,color)
		banner_pose(color,offset,charge)
	else:
		if role=="spear":
			var dir := lock if state!=State.APPROACH else Vector2(facing,-0.35).normalized()
			var point := Vector2(0,-26)+dir*(63.0+release*85.0-charge*12)
			draw_line(Vector2(0,-26)-dir*24,point,Color("9a5732"),6)
			draw_line(point-dir*18,point,Color("ffedc9"),7)
		porter_pose(color,offset,charge)
		if role=="captain":
			var crown := PackedVector2Array([Vector2(-18,-65),Vector2(-7,-56),Vector2(0,-70),Vector2(7,-56),Vector2(18,-65),Vector2(15,-47),Vector2(-15,-47)])
			draw_colored_polygon(crown,GOLD)
			draw_line(Vector2(-16,-50),Vector2(16,-50),Color("a33122"),5)
			draw_arc(Vector2.ZERO,28,0,TAU,32,GOLD,3)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-21,-74,42,5),Color("152022"))
	draw_rect(Rect2(-20,-73,40.0*hp/max_hp,3),color)

func stomp_warning(progress: float) -> void:
	var center := mark-position
	draw_circle(center,STOMP,Color("ef391c5d"))
	draw_arc(center,STOMP,0,TAU,48,RED,3)
	draw_arc(center,STOMP*progress,0,TAU,48,GOLD,4)
	for i in 4:
		var dir := Vector2.from_angle(PI*0.5*i)
		draw_line(center+dir*8,center+dir*32,GOLD,3)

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
	Paper.dot(self,rear,5,color)
	draw_set_transform(chest,tilt,Vector2(facing,1))
	draw_primitive(PackedVector2Array([Vector2(-16,-8),Vector2(14,-9),Vector2(19,18),Vector2(-17,19)]),PackedColorArray([color]),PackedVector2Array())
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
	Paper.dot(self,hand,6,ink)
	Paper.dot(self,hand,4,Color("ffce94"))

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
	draw_primitive(PackedVector2Array([Vector2(0,-25),Vector2(width,0),Vector2(0,24),Vector2(-width,0)]),PackedColorArray([color]),PackedVector2Array())
	draw_line(Vector2(-12,-12),Vector2(0,-24),Color("f3ddfe"),2)
	draw_line(Vector2(0,-24),Vector2(12,-12),Color("f3ddfe"),2)
	Paper.dot(self,Vector2.ZERO,9+charge*3,Color("432e59"))
	Paper.dot(self,lock.rotated(-tilt)*charge*3,3+charge*4,Color("fff1b0"))
	if release>0:
		draw_arc(Vector2.ZERO,12+(1-release)*16,0,TAU,20,Color(1.0,0.8,0.9,release),2)
