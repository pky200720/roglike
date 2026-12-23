extends Node2D
## One physics driver owns the cast queue and the two hit lists per projectile.
const Shot = preload("res://m2/shot.gd")
const MAX_ACTIVE := 256
const MAX_QUEUED := 64
const MAIN_RESERVE := 96
const FIELD := Rect2(85,65,1110,590)
signal cast(id: int)
var player
var targets
var build
var arena
var shots := 0
var serial := 0
var hit_serial := 0
var cause := 0
var cooldown := 0.0
var epoch := 0
var tick := 0
var queue := []
var balls := []
var rings := []
var tracked := 0
var ledger_count := 0
var interest_count := 0
var lock_id := 0
var search_after := 0
var emitted := 0
var echoes := 0
var splits := 0
var denied := 0
var peak := 0
var queue_peak := 0
var oldest := 0
var overdue := 0
var blasts := 0
var festivals := 0
var shocks := 0
var valid_casts := 0
var damage_total := 0
var manual := 0
var auto_count := 0
var live := false
var effects := true
var spark_ready := 0
var next_cast_floor := 0

func reset_metrics() -> void:
	emitted = 0
	echoes = 0
	splits = 0
	denied = 0
	peak = 0
	queue_peak = 0
	oldest = 0
	overdue = 0
	blasts = 0
	festivals = 0
	shocks = 0
	valid_casts = 0
	damage_total = 0
	manual = 0
	auto_count = 0

func start(owner_player, enemies, stats) -> void:
	clear()
	player = owner_player
	targets = enemies
	build = stats
	build.mileage = 0.0
	spark_ready = tick
	next_cast_floor = tick
	live = true

func clear() -> void:
	epoch += 1
	live = false
	cooldown = 0
	shots = 0
	queue.clear()
	balls.clear()
	rings.clear()
	clear_target()
	lock_id = 0
	search_after = 0
	queue_redraw()

func clear_target() -> void:
	tracked = 0
	ledger_count = 0
	interest_count = 0

func target():
	var best = null
	var score := INF
	var reach: float = build.reach()
	for foe in targets.get_children():
		if not foe.active:
			continue
		var distance: float = player.position.distance_to(foe.position)
		if distance>reach or (arena and not arena.clear_line(player.position,foe.position)):
			continue
		if build.path=="ledger" and foe.number==lock_id:
			return foe
		var key := distance - (2000.0 if build.rank("seek") and foe.ranged else 0.0)
		if key<score or (key==score and foe.number<best.number):
			score = key
			best = foe
	return best

func auto_fire() -> void:
	if not live or not build.automatic() or not player.active:
		return
	if tick>=search_after:
		var chosen = target()
		lock_id = chosen.number if chosen else 0
		search_after = tick+6
	if lock_id==0:
		return
	for foe in targets.get_children():
		if foe.number==lock_id and foe.active and foe.position.distance_to(player.position)<=build.reach():
			if arena and not arena.clear_line(player.position,foe.position):
				break
			var dir: Vector2 = player.position.direction_to(foe.position)
			if dir.is_zero_approx():
				dir = Vector2.RIGHT
			player.aim = dir
			try_fire(player,dir,false)
			return
	lock_id = 0

func try_fire(source, heading: Vector2, by_hand := true) -> bool:
	if not live or cooldown>0.00001 or heading.is_zero_approx() or not source.active or source.hp<=0:
		return false
	var batch := Shot.new(build,serial+1,epoch)
	if arena:
		build.prepare_cast(batch,shots+1)
	var repeats: int = batch.angles.size() if batch.repeat_ticks else 0
	var required: int = batch.angles.size()+repeats
	if required>16 or balls.size()+queue.size()+required>MAX_ACTIVE or queue.size()+repeats>MAX_QUEUED:
		denied += 1
		return false
	cooldown = build.interval()
	shots += 1
	batch.commit(build,shots)
	next_cast_floor = tick+9
	serial += 1
	if by_hand:
		manual += 1
		lock_id = 0
		search_after = 0
	else:
		auto_count += 1
	var origin: Vector2 = source.position + source.HAND
	for angle in batch.angles:
		var dir := heading.normalized().rotated(deg_to_rad(angle))
		spawn_ball(batch,origin,dir,"main")
		if batch.repeat_ticks:
			schedule(batch,batch.repeat_ticks,origin,dir,"main")
	if batch.ranks.has("echo"):
		for angle in batch.angles:
			var dir := heading.normalized().rotated(deg_to_rad(angle))
			schedule(batch,30,origin,dir,"echo")
			if batch.repeat_ticks:
				schedule(batch,30+batch.repeat_ticks,origin,dir,"echo")
	cast.emit(serial)
	return true

func schedule(batch, delay: int, origin: Vector2, dir: Vector2, kind: String, exclude := 0) -> void:
	var used := balls.size()+queue.size()
	if queue.size()>=MAX_QUEUED or used>=MAX_ACTIVE or (kind!="main" and used>=MAX_ACTIVE-MAIN_RESERVE):
		denied += 1
		return
	if batch.epoch!=epoch or not batch.reserve(0 if kind=="main" else 1):
		denied += 1
		return
	var event := {"due":tick+delay,"at":tick,"b":batch,"p":origin,"d":dir,"kind":kind,"skip":exclude}
	# Insert after equal deadlines. This keeps emission order deterministic.
	var slot := queue.size()
	while slot>0 and queue[slot-1].due>event.due:
		slot -= 1
	queue.insert(slot,event)
	queue_peak = maxi(queue_peak,queue.size())

func spawn_ball(batch, origin: Vector2, direction: Vector2, kind: String, skip := 0, reserved := false) -> void:
	if kind=="main" and not reserved and not batch.reserve(0):
		denied += 1
		return
	emitted += 1
	if kind=="echo":
		echoes += 1
	elif kind=="split":
		splits += 1
	balls.append({"id":emitted,"b":batch,"p":origin,"d":direction,"kind":kind,
		"back":false,"out":{},"again":{},"distance":0.0,"age":0.0,"skip":skip})
	peak = maxi(peak,balls.size())

func recall() -> void:
	for ball in balls:
		if ball.kind=="main":
			ball.back = true

func _physics_process(delta: float) -> void:
	if not live or player.hp<=0:
		return
	tick += 1
	cooldown = maxf(0,cooldown-delta)
	var count := 0
	while count<queue.size() and queue[count].due<=tick:
		var event: Dictionary = queue[count]
		count += 1
		if event.b.epoch!=epoch:
			continue
		oldest = maxi(oldest,tick-event.at)
		overdue = maxi(overdue,tick-event.due)
		var start: Vector2 = player.position+player.HAND if event.kind!="split" else event.p
		spawn_ball(event.b,start,event.d,event.kind,event.skip,true)
	if count:
		queue = queue.slice(count)
	if not balls.is_empty():
		# Targets cannot walk in the middle of this physics callback. Capture
		# centers once, but still test active on every hit in case a foe died.
		var enemies: Array = targets.get_children()
		var centers := PackedVector2Array()
		for foe in enemies:
			centers.append(foe.position+player.HAND)
		for i in range(balls.size()-1,-1,-1):
			if not step(balls[i],delta,enemies,centers):
				balls.remove_at(i)
	for i in range(rings.size()-1,-1,-1):
		rings[i].age += delta
		if rings[i].age>=0.20:
			rings.remove_at(i)
	queue_redraw()

func step(ball: Dictionary, delta: float, enemies: Array, centers: PackedVector2Array) -> bool:
	var batch = ball.b
	ball.age += delta
	if ball.age>=batch.expiry or batch.epoch!=epoch:
		return false
	var before: Vector2 = ball.p
	var length := 720.0*delta
	var home: Vector2 = player.position+player.HAND
	var arrive := false
	if ball.back:
		ball.d = before.direction_to(home)
		arrive = before.distance_to(home)<=length
		ball.p = before.move_toward(home,length)
	else:
		length = minf(length,batch.reach-ball.distance)
		ball.distance += length
		ball.p = before+ball.d*length
	if arena and not arena.inside(ball.p-player.HAND):
		if ball.back or ball.kind!="main":
			return false
		ball.p = before
		ball.back = true
		return true
	if not ball.back or batch.ranks.has("refund"):
		contacts(ball,before,enemies,centers)
	if arrive:
		if not batch.returned:
			batch.returned = true
			var banked: bool = batch.vault and batch.used
			build.add_shield(batch.ranks.get("balance",0)+int(banked))
			if banked and build.shield>=8:
				cooldown = maxf(maxf(0,(next_cast_floor-tick)/60.0),cooldown-0.12)
		return false
	if not ball.back and (ball.distance>=batch.reach-0.001 or (not arena and not FIELD.has_point(ball.p))):
		ball.back = true
	if ball.back and ball.kind!="main":
		return false
	return true

func contacts(ball: Dictionary, before: Vector2, enemies: Array, centers: PackedVector2Array) -> void:
	var hits := []
	var radius := before.distance_to(ball.p)+25.001
	for i in centers.size():
		var center := centers[i]
		if before.distance_squared_to(center)>radius*radius:
			continue
		var foe = enemies[i]
		var id: int = foe.number
		if not foe.active or id==ball.skip:
			continue
		if ball.back:
			if not ball.out.has(id) or ball.again.has(id):
				continue
		elif ball.out.has(id):
			continue
		var closest := Geometry2D.get_closest_point_to_segment(center,before,ball.p)
		if closest.distance_squared_to(center)<=25*25:
			hits.append(foe)
	if hits.size()>1:
		hits.sort_custom(func(a,b): return before.distance_squared_to(a.position+player.HAND)<before.distance_squared_to(b.position+player.HAND))
	for foe in hits:
		if not foe.active:
			continue
		var batch = ball.b
		if ball.back:
			ball.again[foe.number]=true
			hit(foe,batch,batch.scale*0.4,ball.d)
			continue
		ball.out[foe.number]=true
		if ball.kind=="main":
			main_hit(ball,foe)
			if ball.out.size()>batch.ranks.get("pierce",0):
				ball.back = true
				break
		else:
			hit(foe,batch,batch.scale*(0.50 if ball.kind=="echo" else 0.35),ball.d)
			if ball.kind=="echo" and batch.lights and not batch.echo_hit:
				batch.echo_hit = true
				festivals += 1
				burst(foe.position,foe.number,batch,72,4,0.4,true)
			ball.back = true
			break

func hit(foe, batch, multiplier: float, dir: Vector2) -> void:
	if not foe.active or batch.epoch!=epoch:
		return
	hit_serial += 1
	cause = batch.id
	if batch.ranks.has("finish") and foe.hp*5<=foe.max_hp*2:
		multiplier *= 2.0
	var amount: int = batch.damage(multiplier)
	if amount<=0:
		return
	damage_total += mini(foe.hp,maxi(1,amount-foe.armor))
	foe.receive_bead(amount,hit_serial,dir)
	if not foe.active and foe.number==tracked:
		clear_target()

func heal_on_hit() -> void:
	player.hp = build.regenerate(player.hp)

func main_hit(ball: Dictionary, foe) -> void:
	var batch = ball.b
	var first: bool = not batch.used
	batch.used = true
	var direct: float = batch.scale
	if batch.ranks.has("borer") and ball.out.size()>1:
		direct *= 1.75
	if batch.quarry and batch.heavy and ball.get("center",false):
		direct *= 1.70
	hit(foe,batch,direct,ball.d)
	heal_on_hit()
	if ball.out.size()==1 and batch.ranks.has("split"):
		for side in [-1,1]:
			schedule(batch,1,ball.p,ball.d.rotated(0.55*side),"split",foe.number)
	if not first:
		return
	valid_casts += 1
	if batch.drum:
		burst(foe.position,0,batch,155,6,1.50,true)
	if batch.ranks.has("ricochet"):
		burst(foe.position,foe.number,batch,170,3,0.85,true)
	if batch.kiln and batch.heavy:
		build.add_shield(3)
	if batch.ranks.has("guard"):
		build.guard_count += 1
		if build.guard_count>=3:
			build.guard_count = 0
			build.add_shield(4*batch.ranks.guard)
	if tracked!=foe.number or not foe.active:
		clear_target()
	if foe.active:
		tracked = foe.number
		if batch.ledger:
			ledger_count += 1
			if ledger_count==3:
				ledger_count = 0
				hit(foe,batch,2.0,ball.d)
		if foe.active and batch.ranks.has("interest"):
			interest_count += 1
			if interest_count==3:
				interest_count = 0
				hit(foe,batch,0.6*batch.ranks.interest,ball.d)
	if batch.ranks.has("blast"):
		blasts += 1
		burst(foe.position,foe.number,batch,72,4,0.4)

func dash_burst(at: Vector2, _heading: Vector2) -> void:
	if not live or tick<spark_ready or "spark" not in build.talents or build.deal=="legs":
		return
	spark_ready = tick+30
	burst(at,0,Shot.new(build,-tick-1,epoch),150,6,1.60,true)

func shield_break() -> void:
	if not live or "金钟罩" not in build.combos or build.bell_cd>0.00001:
		return
	build.bell_cd = 2.0
	shocks += 1
	burst(player.position,0,Shot.new(build,-shocks,epoch),120,6,1.0,true)

func burst(at: Vector2, skip: int, batch, radius: int, limit: int, scale: float, special := false) -> void:
	if effects and rings.size()<64:
		rings.append({"at":at+player.HAND,"radius":radius,"age":0.0,"special":special})
	for foe in targets.get_children():
		if not foe.active or foe.number==skip or at.distance_squared_to(foe.position)>radius*radius:
			continue
		if arena and not arena.clear_line(at,foe.position):
			continue
		hit(foe,batch,scale,at.direction_to(foe.position))
		limit -= 1
		if limit==0:
			break

func _draw() -> void:
	for ball in balls:
		var color: Color = ball.b.tint
		if ball.back:
			color = Color("89e5d3")
		elif ball.kind=="echo":
			color = Color("dbb4ff")
		elif ball.kind=="split":
			color = Color("ffa870")
		if ball.b.heavy and ball.kind=="main":
			draw_line(ball.p,ball.p-ball.d*35,Color(color,0.48),10)
			draw_circle(ball.p,12,Color("ffda78"))
			draw_circle(ball.p,10,Color("702f82"))
		draw_line(ball.p,ball.p-ball.d*19,Color(color,0.58),3)
		draw_circle(ball.p,7 if ball.kind=="main" else 5,color)
		draw_circle(ball.p,3,Color("805334"))
	for ring in rings:
		var fade: float = ring.age/0.20
		var shade := Color("88ffe2") if ring.special else Color("ffc664")
		draw_arc(ring.at,ring.radius*sqrt(fade),0,TAU,32,Color(shade,1-fade),3)
		if ring.special:
			draw_arc(ring.at,ring.radius*fade*0.7,0,TAU,32,Color(shade,1-fade),2)
