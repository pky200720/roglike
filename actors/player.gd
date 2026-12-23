extends CharacterBody2D

const SPEED := 240.0
const Attributes = preload("res://actors/attributes.gd")
const HAND := Vector2(0, -30)
signal injured(amount: int)
signal ward_broken
var attacker
var walked := 0.0
var loadout
var brick_equipped := false
var weapon_visible := true
var brick_lift := 0.0
var bead_color := Color("ffdd91")
var tea := false
var rest_time := 0.0
var auto_heading := Vector2.ZERO
signal dashed(from: Vector2, direction: Vector2)
const DASH_TIME := 0.16
const DASH_SPEED := 96.0 / DASH_TIME
const DASH_COOLDOWN := 0.80
const DASH_SAFE := 0.12
const HIT_SAFE := 0.35
const MAX_HP := 100
var hp := MAX_HP
var hp_lost := 0
var shield_lost := 0
var shield_cracked := false
var hurt_left := 0.0
const HIT_FEEDBACK := 0.5
@onready var hit_prefs := get_node("/root/Settings")
var protected_time := 0.0
var dash_left := 0.0
var recharge := 0.0
var dash_stock := 1
var dash_gap := 0.0
var dash_direction := Vector2.ZERO
var dash_requested := false
var stick := Vector2.ZERO
var aim := Vector2.RIGHT
var active := true
var gait := preload("res://actors/gait.gd").new()
var kick := 0.0
var landing := 0.0
var scarf := Vector2.LEFT
var facing := 1.0
var benchmark := OS.get_cmdline_user_args().has("--bench")

func interrupt_tea() -> void:
	rest_time = 0.0
	tea = false

func throw_bead(_id: int) -> void:
	kick = 1.0

func reset() -> void:
	gait.reset()
	kick = 0
	landing = 0
	scarf = Vector2.LEFT
	interrupt_tea()
	auto_heading = Vector2.ZERO
	walked = 0.0
	hp = MAX_HP
	hp_lost = 0
	shield_lost = 0
	shield_cracked = false
	hurt_left = 0
	dash_left = 0
	recharge = 0
	dash_stock = loadout.dash_capacity() if loadout else 1
	dash_gap = 0
	protected_time = 0
	dash_requested = false
	velocity = Vector2.ZERO
	position = Vector2(640,360)
	active = true
	stick = Vector2.ZERO
	queue_redraw()

func hurt(amount: int, source = null) -> bool:
	if not active or amount <= 0 or hp <= 0 or protected_time > 0.00001:
		return false
	shield_lost = 0
	shield_cracked = false
	if loadout:
		var before: int = loadout.shield
		amount = loadout.absorb(amount)
		shield_lost = before-loadout.shield
		shield_cracked = before>0 and loadout.shield==0
		if shield_cracked:
			attacker = source
			ward_broken.emit()
			attacker = null
	hp_lost = mini(amount,hp)
	hp -= hp_lost
	hurt_left = HIT_FEEDBACK
	queue_redraw()
	protected_time = maxf(protected_time,HIT_SAFE)
	injured.emit(amount)
	return true

func refill_dash(delta: float, capacity: int) -> void:
	dash_stock = clampi(dash_stock,0,capacity)
	if capacity==0:
		dash_left = 0.0
		return
	dash_gap = maxf(0,dash_gap-delta)
	if dash_stock==capacity:
		recharge = 0.0
		return
	recharge = maxf(0,recharge-delta)
	if recharge<=0.00001:
		dash_stock += 1
		recharge = Attributes.refill(DASH_COOLDOWN) if dash_stock<capacity else 0.0

func can_dash() -> bool:
	return dash_stock>0 and dash_gap<=0.00001 and dash_left<=0.00001 and not benchmark

func _physics_process(delta: float) -> void:
	if not active:
		return
	var capacity: int = loadout.dash_capacity() if loadout else 1
	refill_dash(delta,capacity)
	var speed: float = loadout.walk_speed() if loadout else SPEED
	protected_time = maxf(0,protected_time-delta)
	hurt_left = maxf(0,hurt_left-delta)
	stick = Vector2.ZERO if benchmark else Input.get_vector("aim_left","aim_right","aim_up","aim_down")
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if loadout:
		if loadout.deal=="legs":
			direction = Vector2.ZERO
			dash_requested = false
		if not direction.is_zero_approx() or dash_left>0 or (dash_requested and can_dash()):
			interrupt_tea()
		else:
			rest_time += delta
			tea = rest_time>=2.99999
	var cursor := get_global_mouse_position() - global_position - HAND
	if benchmark:
		aim = Vector2.LEFT
	elif not stick.is_zero_approx():
		aim = stick.normalized()
	elif not auto_heading.is_zero_approx():
		aim = auto_heading
	elif cursor.length_squared() > 1:
		aim = cursor.normalized()
	if dash_requested and can_dash():
		dash_direction = aim if direction.is_zero_approx() else direction.normalized()
		dash_left = DASH_TIME
		protected_time = maxf(protected_time,Attributes.protection(DASH_SAFE))
		if dash_stock==capacity:
			recharge = Attributes.refill(DASH_COOLDOWN)
		dash_stock -= 1
		dash_gap = Attributes.MIN_GAP
		dashed.emit(position,dash_direction)
	dash_requested = false
	var walking := dash_left<=0.00001 and not direction.is_zero_approx()
	velocity = Vector2.ZERO if benchmark else direction * speed
	if dash_left > 0.00001:
		var slice := minf(delta,dash_left)
		velocity = dash_direction * (Attributes.distance(DASH_SPEED*DASH_TIME)/DASH_TIME) * slice / delta
		dash_left -= slice
	var before := position
	if move_and_slide() and dash_left>0:
		dash_left = 0.0
	walked = minf(speed*delta,before.distance_to(position)) if walking and loadout and loadout.deal!="legs" else 0.0
	if walked>0 and "pace" in loadout.talents:
		loadout.mileage = minf(180,loadout.mileage+walked)
	if absf(aim.x) > 0.05:
		facing = signf(aim.x)
	kick = maxf(0,kick-delta*5.8)
	landing = 1.0 if dash_left>0 else maxf(0,landing-delta*6.5)
	gait.advance(position-before,delta,maxf(speed,1.0),76,0.40)
	var tail := Vector2(-facing,0.2)
	if dash_left>0:
		tail = -dash_direction
	elif gait.amount>0.15:
		tail = -gait.heading
	scarf = scarf.lerp(tail,minf(1,delta*12))
	queue_redraw()

func _draw() -> void:
	var ink := Color("0b1b20")
	var silk := Color("f1e5c7")
	var red := Color("da4e35")
	if hurt_left>0.2 and hit_prefs.effects:
		var strength := (hurt_left-0.2)/0.3
		var tint := Color("ff4b43") if hp_lost else Color("47dcff")
		var radius := 40.0+17.0*(1-strength)
		draw_circle(HAND,radius,Color(tint,0.28*strength))
		draw_arc(HAND,radius,0,TAU,36,Color(tint,strength),5)
		if strength>0.6:
			silk = Color.WHITE
			red = Color.WHITE
			ink = tint
	var dashing := dash_left>0
	var dash := dash_direction if dashing else Vector2.ZERO
	var swing := gait.swing()
	var bob := gait.rise()*3.8+sin(gait.clock*3.4)*1.15*(1.0-gait.amount)
	var lean := gait.heading*gait.amount*4.0+dash*9.0-aim*kick*3.0
	if tea:
		bob = 3
	elif landing>0:
		bob += 6*landing
	var hip := Vector2(1.8*swing,-20+bob)+lean*0.35
	var shoulder := hip+Vector2(0,-19)+lean
	var angle := lean.x*0.022+swing*0.07
	if tea:
		draw_rect(Rect2(-20,-14,40,10),Color("985737"))
		draw_rect(Rect2(11,-46,11,9),silk)
		draw_line(Vector2(12,-48),Vector2(21,-48),Color("b1e6e0"),2)
		draw_arc(Vector2(24,-56),6,PI*0.6,PI*1.25,8,Color("b1e6e0"),1.8)
	if protected_time > 0:
		var tint := Color("a7ffee") if dash_left > 0 else Color("ffc0a1")
		draw_arc(HAND,35,0,TAU,24,tint,2,true)
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.35))
	draw_circle(Vector2.ZERO, 25, Color("091b21a0"))
	draw_arc(Vector2.ZERO, 22, 0, TAU, 40, Color("83d8cb"), 2, true)
	draw_set_transform(Vector2.ZERO)
	gait.legs(self,hip,facing,Color("32474a"),ink,Color("bb965c"),dash)
	# Scarf lags a turn. Its loose end and the coat hem follow different phases.
	var neck := shoulder+Vector2(-facing*7,1)
	var tail := neck+scarf*(48+landing*14)+Vector2(0,10+5*sin(gait.clock*7.0))
	var fold := neck.lerp(tail,0.57)+Vector2(-swing*3,-4+3*cos(gait.clock*7.0))
	draw_line(neck,fold,red,9)
	draw_circle(fold,4,red)
	draw_line(fold,tail,red,7)
	draw_line(neck,fold,Color("ff9559"),1.5)
	var far_hand := shoulder+Vector2(-facing*12,15)+gait.heading*swing*10.0
	draw_line(shoulder,far_hand,Color("89a49d"),9)
	draw_circle(far_hand,4,Color("d3a67d"))
	draw_set_transform(hip,angle,Vector2(facing,1))
	var hem := swing*facing*4
	draw_colored_polygon(PackedVector2Array([Vector2(-11,-26),Vector2(9,-28),Vector2(16+hem,7),Vector2(-1,4),Vector2(-19+hem,9)]),silk)
	draw_colored_polygon(PackedVector2Array([Vector2(-11,-24),Vector2(4,-17),Vector2(-6+hem,6),Vector2(-17+hem,8)]),Color("a2b6ac"))
	draw_line(Vector2(8,-23),Vector2(-5,-5),ink,3)
	draw_line(Vector2(-13,-6),Vector2(13,-6),Color("913b30"),6)
	draw_rect(Rect2(2,-9,6,6),Color("d6ad62"))
	var head := shoulder+Vector2(0,-12+0.8*sin(gait.clock*3.4-0.6))
	draw_set_transform(head,angle*0.7,Vector2(facing,1))
	draw_circle(Vector2.ZERO,13,ink)
	draw_circle(Vector2(6,1),8,Color("d3a67d"))
	draw_line(Vector2(8,1),Vector2(12,1),ink,2)
	var brim := head+Vector2(0,-5)
	var tilt := angle*0.86+kick*0.09*facing
	draw_set_transform(brim,tilt,Vector2(1,0.42))
	draw_circle(Vector2.ZERO,28,ink)
	draw_arc(Vector2.ZERO,26,0,TAU,40,Color("d9b36f"),3,true)
	draw_set_transform(brim,tilt)
	draw_colored_polygon(PackedVector2Array([Vector2(-27,0),Vector2(-3,-18),Vector2(27,0),Vector2(0,6)]),Color("564736"))
	draw_line(Vector2(-27,0),Vector2(-3,-18),Color("f0c981"),2)
	draw_line(Vector2(-3,-18),Vector2(27,0),Color("ce9356"),2)
	draw_line(Vector2(-21,-2),Vector2(17,-2),red,3)
	# A quick wrist snap and spring-back accompany each real cast.
	draw_set_transform(Vector2.ZERO)
	if not weapon_visible:
		var rest := shoulder+Vector2(10*facing,15)
		draw_line(shoulder,rest,silk,9)
		draw_circle(rest,4,Color("dbac7e"))
		return
	var snap := sin(kick*PI*1.4)*kick
	if brick_equipped:
		var raise_by := Vector2(-facing*22,-38)*brick_lift
		var grip := shoulder+Vector2(12*facing,6)+aim*(17.0+kick*18)+raise_by
		draw_line(shoulder,grip,silk,10)
		draw_circle(grip,5,Color("dbac7e"))
		draw_set_transform(grip+Vector2(3*facing,-8),facing*(-0.23-brick_lift*0.80+kick*0.85))
		draw_rect(Rect2(-18,-10,36,20),ink)
		draw_rect(Rect2(-16,-8,32,15),Color("a54d32"))
		draw_rect(Rect2(-16,-8,32,5),bead_color)
		for x in [-10,0,10]:
			draw_rect(Rect2(x-2,-1,4,5),Color("59312b"))
		return
	var palm := shoulder+Vector2(6*facing,7)+aim*(14.0-5.0*snap)
	draw_line(shoulder+Vector2(5*facing,3),palm,silk,9)
	draw_circle(palm,4,Color("dbac7e"))
	var reach := 35.0+27.0*maxf(-aim.y,0)+kick*7.0
	draw_set_transform(HAND+aim*reach+Vector2(0,bob*0.6),aim.angle()+PI/2+snap*0.30)
	draw_rect(Rect2(-15,-9,30,18),ink)
	draw_rect(Rect2(-15,-9,30,18),Color("efb45f"),false,2)
	for x in [-10,-5,0,5,10]:
		draw_line(Vector2(x,-7),Vector2(x,7),Color("c39753"),1)
		var flick := snap*2.2*float(1 if x%2 else -1)
		draw_circle(Vector2(x,-4+flick),2,bead_color)
		draw_circle(Vector2(x,3+flick),2,bead_color)
