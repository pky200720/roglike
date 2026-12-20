extends "res://tests/m2_base.gd"
const Build = preload("res://m2/build.gd")
const Shot = preload("res://m2/shot.gd")
const Weapon = preload("res://m2/arsenal.gd")
const Foe = preload("res://actors/Foe.tscn")
var w := Weapon.new()
var b := Build.new()
var player = preload("res://actors/Player.tscn").instantiate()
var foes := Node2D.new()

func dummy(x: float, y := 0.0, ranged := false):
	var foe = Foe.instantiate()
	foe.setup(player,ranged,foes.get_child_count()+1,player.position+Vector2(x,y))
	foes.add_child(foe)
	foe.hp = 5000
	foe.set_physics_process(false)
	return foe

func setup(items: Array, mode := "") -> void:
	for child in foes.get_children():
		child.free()
	b = Build.new()
	b.level = 4
	b.path = mode
	for id in items:
		b.equip(id)
	player.reset()
	player.loadout = b
	w.start(player,foes,b)
	w.set_physics_process(false)

func advance(n := 60) -> void:
	for i in n:
		b.advance(1.0/60)
		w._physics_process(1.0/60)

func fire(n := 1) -> void:
	for i in n:
		w.try_fire(player,Vector2.RIGHT)
		advance()

func run() -> void:
	root.add_child(w)
	root.add_child(player)
	root.add_child(foes)
	player.ward_broken.connect(w.shield_break)
	setup([],"fan")
	var shot := Shot.new(b,1,1)
	for i in 20:
		shot.reserve(0 if i<3 else 1)
	verify(shot.count==16 and shot.denied.count==4,"budget 3+17")
	var depth := Shot.new(b,2,1)
	verify(depth.reserve(2) and not depth.reserve(3),"depth")
	verify(shot.damage(0.55)==14 and shot.damage(0.55*0.35)==5,"round once")
	verify(shot.damage(0)==0 and shot.damage(0.0001)==1,"low damage")
	var f = dummy(40)
	fire(3)
	verify(f.hp==5000-126,"three fan casts full contact")
	setup([],"fan")
	f = dummy(200)
	fire(3)
	verify(f.hp==5000-42,"three fan casts single contact")
	setup(["interest"],"ledger")
	f = dummy(110)
	fire(3)
	verify(f.hp==5000-146,"ledger and interest separate")
	var other = dummy(-130)
	fire(2)
	w.try_fire(player,Vector2.LEFT)
	advance()
	verify(other.hp==4974 and w.ledger_count==1 and w.interest_count==1,"target switch")
	profile("budget, three paths and ledger")
	setup(["refund","balance","pierce","guard","siphon"])
	player.hp=60
	f=dummy(90)
	other=dummy(180)
	var last=dummy(270)
	fire()
	verify(f.hp==4964 and other.hp==4964 and last.hp==5000,"pierce + separate return")
	verify(b.shield==1 and player.hp==62,"one return, one heal")
	fire(2)
	verify(b.shield==7 and player.hp==64,"3 casts and cooldown")
	verify(player.hurt(7) and player.hp==64 and b.shield==0 and w.shocks==1,"exact shield break")
	verify(not player.hurt(8),"full block grants protection")
	player.protected_time=0
	b.add_shield(1)
	player.hurt(8)
	verify(w.shocks==1 and player.hp==57,"bell cooldown")
	advance(120)
	player.protected_time=0
	b.add_shield(2)
	player.hurt(2)
	verify(w.shocks==2,"bell recovery")
	setup(["balance","balance"])
	w.try_fire(player,Vector2.RIGHT)
	w.recall()
	advance(1)
	verify(b.shield==2,"early recall")
	advance()
	w.try_fire(player,Vector2.RIGHT)
	w.balls[0].age=1.49
	advance(2)
	verify(b.shield==2,"timeout not recovery")
	profile("return, support and shield break")
	var baseline := []
	for fx in [true,false]:
		setup(["split","blast","echo","guard","siphon","balance"],"fan")
		w.effects=fx
		for i in 9:
			dummy(41.0,i-4.0)
		var count := w.emitted
		var blasts := w.blasts
		var festivals := w.festivals
		var valid := w.valid_casts
		w.try_fire(player,Vector2.RIGHT)
		var cast = w.balls[0].b
		advance(95)
		verify(w.emitted-count==12 and cast.count==12 and w.denied==0,"12 balls")
		verify(w.valid_casts-valid==1 and w.blasts-blasts==1 and w.festivals-festivals==1,"first only")
		verify(w.queue.is_empty() and w.balls.is_empty() and w.overdue==0,"no backlog")
		var losses := []
		for foe in foes.get_children():
			losses.append(5000-foe.hp)
		if fx:
			baseline = losses
		else:
			verify(losses==baseline,"effects invariant")
	var prev := w.damage_total
	w.burst(player.position,1,Shot.new(b,1,w.epoch),72,4,0.4)
	verify(w.damage_total-prev==40,"blast cap")
	prev=w.damage_total
	w.burst(player.position,0,Shot.new(b,1,w.epoch),120,6,1)
	verify(w.damage_total-prev==156,"shock cap")
	w.try_fire(player,Vector2.RIGHT)
	var old = w.balls[0].b
	w.clear()
	prev=w.damage_total
	w.hit(foes.get_child(0),old,1,Vector2.RIGHT)
	verify(w.damage_total==prev and w.queue.is_empty() and w.balls.is_empty(),"epoch")
	profile("chained shots and effects")
	setup([])
	f=dummy(180)
	other=dummy(240)
	for level in range(1,7):
		b.level=level
		w.auto_fire()
		verify(w.shots==0 and w.lock_id==0,"no auto without seek at level "+str(level))
	b.level=1
	b.equip("seek")
	w.auto_fire()
	verify(w.shots==1 and w.lock_id==f.number and not w.try_fire(player,Vector2.UP),"level one seek and shared cooldown")
	other.ranged=true
	advance(30)
	w.auto_fire()
	verify(w.lock_id==other.number,"prefer ranged")
	b.path="ledger"
	other.ranged=false
	verify(w.target()==other,"preserve ledger lock")
	other.active=false
	verify(w.target()==f,"reacquire")
	f.active=false
	advance(30)
	w.auto_fire()
	verify(w.shots==2,"empty room safe")
	setup(["sharp"])
	b.deal="life"
	verify(is_equal_approx(b.base(),26.0*2.15),"additive life")
	b.deal="legs"
	Input.action_press("move_right")
	player.dash_requested=true
	await ticks(182)
	Input.action_release("move_right")
	verify(player.position==Vector2(640,360) and player.tea and player.dash_left==0,"rooted and tea")
	advance(120)
	verify(b.shield==4,"legs shield")
	b.deal=""
	Input.action_press("move_left")
	await ticks(2)
	Input.action_release("move_left")
	verify(not player.tea,"stand up")
	profile("auto, contracts and idle incl 184 ticks")
