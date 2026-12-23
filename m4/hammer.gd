extends "res://m3/charm_weapon.gd"
## Foot coordinates for aiming and collision. Delayed impacts keep the original
## shape and damage; secondary impacts never start another chain.
const MAX_FALLS := 12
const MAX_TARGETS := 8
const DROP := 6
const FOOT_RADIUS := preload("res://actors/foe.gd").FOOT_RADIUS
var charging := false
var manual_swing := false
var windup := 0.0
var charge_period := 0.65
var focus_point := Vector2.ZERO
var direction := Vector2.RIGHT
var falls: Array[Dictionary] = []
var full_swings := 0
var last_thud := -100

func _ready() -> void:
	# A landing uses the positions displayed at the end of this physics step.
	# The weapon precedes the enemy container in scene order.
	process_physics_priority = 1

func clear() -> void:
	cancel_charge()
	falls.clear()
	full_swings = 0
	super.clear()

func cancel_charge() -> void:
	windup = 0.0
	charging = false
	manual_swing = false
	lock_id = 0
	if is_instance_valid(player):
		player.brick_lift = 0.0
		player.queue_redraw()
	queue_redraw()

func aim_at(at: Vector2) -> void:
	var delta: Vector2 = at-player.position
	direction = delta.normalized() if delta.length()>0.1 else player.aim
	var reach: float = minf(build.reach(),maxf(0,arena.warning_length(player.position,direction)-2))
	focus_point = player.position+direction*minf(delta.length(),reach)
	player.aim = direction

func charge_at(at: Vector2, by_hand := true) -> bool:
	if not live or not player.active or player.hp<=0 or player.dash_left>0.00001 or cooldown>0.00001:
		return false
	if charging and manual_swing!=by_hand:
		cancel_charge()
	if not charging:
		charge_period = build.charge_time()
		if build.shield>0 and "kiln" in build.talents:
			charge_period = maxf(0.15,charge_period/1.25)
	charging = true
	manual_swing = by_hand
	aim_at(at)
	return true

func auto_fire() -> void:
	if not live or not build.automatic() or not player.active or manual_swing or cooldown>0.00001:
		return
	var foe = target()
	if not foe:
		cancel_charge()
		return
	if charge_at(foe.position,false):
		lock_id = foe.number
		player.auto_heading = direction
		if windup>=1.0:
			release_at(foe.position)

func release_at(at: Vector2) -> bool:
	if not charging or not live or not player.active or player.hp<=0 or player.dash_left>0.00001:
		cancel_charge()
		return false
	if falls.size()>=MAX_FALLS:
		denied += 1
		cancel_charge()
		return false
	aim_at(at)
	shots += 1
	serial += 1
	if manual_swing:
		manual += 1
	else:
		auto_count += 1
	var full := windup>=1.0
	if full:
		full_swings += 1
	var batch := Shot.new(build,serial,epoch)
	batch.model = build.model
	batch.tier = build.level
	batch.tint = build.COLORS[build.level-1]
	batch.scale = build.force_at(windup)
	batch.heavy = full
	batch.commit(build,shots)
	if full and batch.ranks.has("hammering") and full_swings%2==0:
		batch.base *= 1.8
		batch.tint = Color("ffaf52")
	var dimensions: Vector2 = build.footprint(full)
	var main := {"b":batch,"at":focus_point,"d":direction,"size":dimensions,"row":build.model=="sweep",
		"kind":"main","power":1.0,"due":tick+DROP,"end":tick+DROP+15}
	falls.append(main)
	if build.rank("echo"):
		schedule_impact(main,"echo",30,0.5)
	if full and batch.ranks.has("quake"):
		schedule_impact(main,"quake",15,0.55,focus_point,148)
	if full and build.path=="meteor":
		schedule_impact(main,"meteor",21,0.70,focus_point,133)
	if full and build.path=="bastion" and build.shield>=2:
		if schedule_impact(main,"bastion",1,0.90,player.position,146):
			build.shield -= 2
	if full and build.level==4:
		if build.model=="sweep" and full_swings%3==0:
			schedule_impact(main,"street",15,0.70)
		elif build.model=="stamp" and build.shield>=1:
			if schedule_impact(main,"house",9,0.60,focus_point,155):
				build.shield -= 1
	peak = maxi(peak,falls.size())
	cooldown = build.interval()
	cancel_charge()
	cast.emit(serial)
	return true

func schedule_impact(main: Dictionary, kind: String, delay: int, power: float, at := Vector2.INF, radius := 0.0) -> bool:
	if falls.size()>=MAX_FALLS:
		denied += 1
		return false
	var repeat := main.duplicate()
	repeat.kind = kind
	repeat.power = power
	repeat.due += delay
	repeat.end += delay
	if radius>0:
		repeat.at = at
		repeat.size = Vector2.ONE*radius
		repeat.row = false
	falls.append(repeat)
	return true

func contains(impact: Dictionary, at: Vector2) -> bool:
	var offset: Vector2 = at-impact.at
	var size: Vector2 = impact.size
	if impact.row:
		# Circle versus oriented rectangle. A point near the diagonal still
		# has to reach the corner, not just the two expanded axes.
		var local := Vector2(offset.dot(impact.d.orthogonal()),offset.dot(impact.d))
		var gap := (local.abs()-size).max(Vector2.ZERO)
		if gap.length_squared()>FOOT_RADIUS*FOOT_RADIUS:
			return false
	elif offset.length_squared()>(size.x+FOOT_RADIUS)*(size.x+FOOT_RADIUS):
		return false
	return arena.clear_line(impact.at,at)

func land(impact: Dictionary) -> void:
	var batch = impact.b
	if batch.epoch!=epoch:
		return
	if tick-last_thud>=3:
		get_node("/root/Sounds").play_tone(76 if batch.heavy else 112)
		last_thud = tick
	if impact.kind=="echo":
		echoes += 1
	var victims := []
	for foe in targets.get_children():
		if foe.active and contains(impact,foe.position):
			victims.append(foe)
	victims.sort_custom(func(a,b):
		var first: float = a.position.distance_squared_to(impact.at)
		var second: float = b.position.distance_squared_to(impact.at)
		return a.number<b.number if is_equal_approx(first,second) else first<second)
	var primary: bool = impact.kind=="main"
	for i in mini(victims.size(),MAX_TARGETS if primary else 4):
		var foe = victims[i]
		if not foe.active:
			continue
		var dir: Vector2 = impact.at.direction_to(foe.position)
		if dir.is_zero_approx():
			dir = impact.d
		if primary:
			if batch.heavy and not batch.used:
				build.add_shield(2*batch.ranks.get("mortar",0))
			main_hit({"b":batch,"d":dir,"out":{},"center":impact.at.distance_squared_to(foe.position)<=3025},foe)
			if batch.heavy and batch.tier>=3 and batch.model=="stamp" and foe.active and foe.state!=foe.State.WINDUP:
				foe.push = dir*420
		else:
			hit(foe,batch,batch.scale*impact.power,dir)

func _physics_process(delta: float) -> void:
	if not live or player.hp<=0:
		return
	super._physics_process(delta)
	if charging:
		windup = minf(1.0,windup+delta/charge_period)
		player.brick_lift = windup
	for impact in falls:
		if impact.due==tick:
			land(impact)
	for i in range(falls.size()-1,-1,-1):
		if falls[i].end<=tick:
			falls.remove_at(i)

func mark(at: Vector2, dir: Vector2, size: Vector2, row: bool, ink: Color, alpha: float) -> void:
	draw_set_transform(at,dir.angle()+PI/2)
	if row:
		draw_rect(Rect2(-size,size*2),Color(ink,alpha*0.13))
		draw_rect(Rect2(-size,size*2),Color(ink,alpha),false,2,true)
		draw_line(Vector2(-size.x,0),Vector2(size.x,0),Color(ink,alpha*0.5),2)
	else:
		draw_circle(Vector2.ZERO,size.x,Color(ink,alpha*0.12))
		draw_arc(Vector2.ZERO,size.x,0,TAU,56,Color(ink,alpha),2,true)
		draw_arc(Vector2.ZERO,size.x-6,0,TAU,56,Color(ink,alpha*0.4),1,true)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	super._draw()
	if not live:
		return
	if charging:
		var ink := Color("ffdb79") if windup>=1 else Color("97ecdf")
		mark(focus_point,direction,build.footprint(windup>=1),build.model=="sweep",ink,0.85)
		draw_dashed_line(player.position,focus_point,Color(ink,0.55),1.5,9)
		draw_arc(focus_point,24,-PI/2,TAU*windup-PI/2,38,ink,5,true)
		draw_circle(focus_point,5,ink)
		if windup>=1 and "quarry" in build.talents:
			draw_arc(focus_point,55,0,TAU,40,Color("ffaf52"),2)
		var bar: Vector2 = player.position-Vector2(32,110)
		draw_rect(Rect2(bar-Vector2(2,2),Vector2(68,10)),Color("071d21"))
		draw_rect(Rect2(bar,Vector2(64*windup,6)),ink)
	for impact in falls:
		var age: int = tick-impact.due
		var pos: Vector2 = impact.at
		var size: Vector2 = impact.size
		var ink: Color = impact.b.tint if impact.kind=="main" else Color("ffbf64")
		if age<0:
			mark(pos,impact.d,size,impact.row,ink,0.58)
			if age>=-DROP:
				var t := 1.0+float(age)/DROP
				draw_set_transform(pos-Vector2(0,135*(1-t*t)),impact.d.angle()+PI/2+(1-t)*0.45)
				var box := Vector2(46,18) if impact.row else Vector2(32,22)
				draw_rect(Rect2(-box,box*2),Color("5e2922"))
				draw_rect(Rect2(-box,box*2),ink,false,3)
				draw_rect(Rect2(-box,Vector2(2*box.x,10)),Color("dc8453"))
				for i in [-1,0,1]:
					draw_rect(Rect2(i*box.x*0.57-5,-2,10,11),Color("2e2526"))
				draw_set_transform(Vector2.ZERO)
		elif effects:
			var t := age/15.0
			# Only the contact frame has a solid footprint. Debris is cosmetic.
			if age==0:
				mark(pos,impact.d,size,impact.row,ink,1.0)
			var span := 1.0-(1-t)*(1-t)
			for i in 12:
				var ray := Vector2.from_angle(TAU*i/12)
				if impact.row:
					ray = (ray*size).rotated(impact.d.angle()+PI/2)
				else:
					ray *= size.x
				draw_line(pos+ray*0.23,pos+ray*(0.45+0.48*span),Color(ink,1-t),3,true)
				var fleck := pos+ray*span-Vector2(0,24*sin(t*PI))
				draw_rect(Rect2(fleck,Vector2(6,4)*(1-t)),Color("ed9558"))
