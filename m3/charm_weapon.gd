extends "res://m2/arsenal.gd"
## Only the first main contact of an accepted attack may advance accessories.
## Accessory damage enters the ordinary kill path, never the weapon hit path.
const C = preload("res://m3/charms.gd")
const FLIGHT := 6
var followups := []
var bamboo_hits := 0
var bamboo_triggers := 0
var bamboo_sent := 0
var bamboo_lethal := 0
var bamboo_lost := 0
var bamboo_blocked := 0
var charm_hit_id := -1
var charm_source := ""
var impacts := {}
var streaks := {}
var last_victim
var last_number := -1
var ring_ready := 0
var mirror_ready := 0
var shards := 0
var shard_end := 0

func clear() -> void:
	followups.clear()
	streaks.clear()
	last_victim = null
	last_number = -1
	ring_ready = 0
	mirror_ready = 0
	shards = 0
	super.clear()

func reset_metrics() -> void:
	super.reset_metrics()
	impacts.clear()
	bamboo_hits = 0
	bamboo_triggers = 0
	bamboo_sent = 0
	bamboo_lethal = 0
	bamboo_lost = 0
	bamboo_blocked = 0

func heal_on_hit() -> void:
	var c = build.charms
	if C.GOURD not in c.worn:
		super.heal_on_hit()
		return
	var before: int = player.hp
	var old_cd: float = build.heal_cd
	player.hp = build.regenerate(before,c.tonics<3 and build.shield<build.Traits.MAX_SHIELD)
	if build.heal_cd>old_cd:
		c.healed(build,before,player.hp)

func scent() -> void:
	var c = build.charms
	if c.perfumes>=3 or player.hp<=0:
		return
	c.perfumes += 1
	var before: int = player.hp
	player.hp = mini(before+2,build.max_hp())
	c.healed(build,before,player.hp)

func charm_kill() -> void:
	if live and C.SCENT in build.charms.worn and build.charms.advance(C.SCENT):
		scent()

func strike(id: String, foe, percent: int, origin: Vector2, cast_id: int) -> void:
	if not is_instance_valid(foe) or not foe.active:
		return
	if arena and not arena.clear_line(origin,foe.position):
		return
	var amount := roundi(build.charms.power()*percent/100.0)
	hit_serial += 1
	cause = cast_id
	charm_hit_id = hit_serial
	charm_source = C.NAMES[id]
	impacts[id] = impacts.get(id,0)+1
	damage_total += mini(foe.hp,maxi(1,amount-foe.armor))
	foe.receive_bead(amount,hit_serial,origin.direction_to(foe.position))
	charm_hit_id = -1
	charm_source = ""
	if not foe.active and foe.number==tracked:
		clear_target()

func nearby(origin: Vector2, radius: float, exclude = null) -> Array:
	var found := []
	for enemy in targets.get_children():
		if not enemy.active or enemy==exclude or origin.distance_squared_to(enemy.position)>radius*radius:
			continue
		if not arena or arena.clear_line(origin,enemy.position):
			found.append(enemy)
	found.sort_custom(func(a,b):
		var da := origin.distance_squared_to(a.position)
		var db := origin.distance_squared_to(b.position)
		return a.number<b.number if da==db else da<db)
	return found

func pulse(origin: Vector2, radius: int) -> void:
	if effects and rings.size()<64:
		rings.append({"at":origin+player.HAND,"radius":radius,"age":0.0,"special":true})

func consecutive(id: String, threshold: int, valid: bool) -> bool:
	var value: int = streaks.get(id,0)+1 if valid else 0
	streaks[id] = value%threshold
	return value==threshold

func main_hit(ball: Dictionary, foe) -> void:
	var first: bool = not ball.b.used and ball.b.epoch==epoch and foe.active
	super.main_hit(ball,foe)
	var c = build.charms
	if not first or not c.worn:
		return
	var origin: Vector2 = foe.position
	var cast_id: int = ball.b.id
	var same: bool = last_number==foe.number and last_victim==foe
	# Resolve counters before damage, then use a fixed order independent of slots.
	if not same:
		streaks[C.COMB] = 0
		streaks[C.FANG] = 0
	if C.BAMBOO in c.worn and c.advance(C.BAMBOO):
		bamboo_triggers += 1
		if foe.active:
			bamboo_sent += 1
			followups.append({"foe":foe,"number":foe.number,"at":player.position,"due":tick+FLIGHT,"cast":cast_id})
		else:
			bamboo_lethal += 1
	if C.SCENT in c.worn and foe.role=="captain" and consecutive(C.SCENT,8,true):
		scent()
	if C.FANG in c.worn and consecutive(C.FANG,5,foe.elite or foe.role=="captain") and foe.active:
		foe.armor = 0
		strike(C.FANG,foe,180,origin,cast_id)
	if C.COMB in c.worn and consecutive(C.COMB,4,true):
		strike(C.COMB,foe,140,origin,cast_id)
	if C.LAMP in c.worn and c.advance(C.LAMP):
		pulse(origin,112)
		var victims := nearby(origin,112,foe)
		if foe.active:
			victims.push_front(foe)
		for victim in victims.slice(0,4):
			strike(C.LAMP,victim,75,origin,cast_id)
	if C.SHELL in c.worn and c.advance(C.SHELL):
		if build.shield<build.Traits.MAX_SHIELD:
			build.add_shield(2)
		else:
			pulse(origin,45)
			strike(C.SHELL,foe,50,origin,cast_id)
	if C.HOPPER in c.worn and consecutive(C.HOPPER,3,player.walked>0):
		var neighbors := nearby(origin,180,foe)
		if not neighbors:
			neighbors.append(foe)
		for other in neighbors.slice(0,2):
			strike(C.HOPPER,other,65,origin,cast_id)
	if C.RING in c.worn and not same and tick>=ring_ready and is_instance_valid(last_victim) and last_victim.active and last_victim.number==last_number:
		ring_ready = tick+60
		strike(C.RING,last_victim,55,player.position,cast_id)
	last_number = foe.number
	last_victim = foe

func shield_break() -> void:
	super.shield_break()
	if not live:
		return
	var worn: Array = build.charms.worn
	if C.MIRROR in worn and tick>=mirror_ready and is_instance_valid(player.attacker) and player.attacker.active:
		mirror_ready = tick+180
		strike(C.MIRROR,player.attacker,120,player.position,-tick-1)
	if C.CUFF in worn:
		var close := nearby(player.position,180).slice(0,3)
		shards = 3-close.size()
		shard_end = tick+60
		pulse(player.position,180)
		for enemy in close:
			strike(C.CUFF,enemy,80,player.position,-tick-1)

func intercept_bolt() -> bool:
	if not live or shards<=0 or tick>=shard_end:
		return false
	shards -= 1
	pulse(player.position,35)
	return true

func spend_repair() -> void:
	if live and build.charms.repair and build.shield<build.Traits.MAX_SHIELD:
		build.charms.repair = false
		build.add_shield(2)

func walk(distance: float) -> void:
	var c = build.charms
	if C.SWALLOW not in c.worn:
		return
	spend_repair()
	if distance<=0:
		return
	var progress: float = c.meters.get(C.SWALLOW,0.0)+distance
	if progress>=450:
		if build.shield>=build.Traits.MAX_SHIELD:
			c.repair = true
		else:
			build.add_shield(2)
	c.meters[C.SWALLOW] = fmod(progress,450.0)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not live or player.hp<=0:
		return
	walk(player.walked)
	for i in range(followups.size()-1,-1,-1):
		var bead: Dictionary = followups[i]
		var foe = bead.foe
		if not is_instance_valid(foe) or not foe.active or foe.number!=bead.number:
			bamboo_lost += 1
			followups.remove_at(i)
			continue
		var origin: Vector2 = bead.at
		var next := origin.lerp(foe.position,1.0/(1+bead.due-tick))
		if arena and not arena.clear_line(origin,next):
			bamboo_blocked += 1
			followups.remove_at(i)
			continue
		bead.at = next
		if tick==bead.due:
			followups.remove_at(i)
			bamboo_hits += 1
			strike(C.BAMBOO,foe,100,origin,bead.cast)

func _draw() -> void:
	super._draw()
	if effects:
		if live and shards>0 and tick<shard_end:
			for i in shards:
				var spot: Vector2 = player.position+player.HAND+Vector2.from_angle(tick*0.07+TAU*i/shards)*32
				draw_circle(spot,5,Color("a8edff"))
		for bead in followups:
			var at: Vector2 = bead.at+player.HAND
			draw_circle(at,12,Color("78eca54d"))
			draw_circle(at,8,Color("7eed94"))
			draw_arc(at,6,0,TAU,16,Color("193e32"),2)
			draw_circle(at-Vector2(2,2),2,Color("fffec6"))
