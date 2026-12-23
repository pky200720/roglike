extends "res://tests/m2_base.gd"
const C = preload("res://m3/charms.gd")
const Shot = preload("res://m2/shot.gd")
const Journey = preload("res://m3/journey.gd")
var p = preload("res://actors/Player.tscn").instantiate()
var w = preload("res://m3/beads.gd").new()
var a = preload("res://m3/arena.gd").new()
var enemies := Node2D.new()
var b
var cast_number := 0

func equip(ids: Array, population := 1):
	for enemy in enemies.get_children():
		enemy.free()
	b = preload("res://m3/abacus.gd").new()
	b.model = "plain"
	b.charms.worn = ids.duplicate()
	b.charms.receipts.resize(5) # 20 power for isolated, integer examples.
	p.loadout = b
	p.reset()
	p.position = Vector2(410,180)
	a.configure("court")
	w.arena = a
	w.reset_metrics()
	w.start(p,enemies,b)
	for i in population:
		var enemy = preload("res://actors/Foe.tscn").instantiate()
		enemy.setup(p,false,i+1,Vector2(590+i*20,180))
		enemies.add_child(enemy)
		enemy.set_physics_process(false)
		enemy.hp = 100000
	return enemies.get_child(0)

func main(enemy, repeats := 1) -> void:
	for i in repeats:
		cast_number += 1
		var batch := Shot.new(b,cast_number,w.epoch)
		w.main_hit({"b":batch,"out":{enemy.number:true},"d":Vector2.RIGHT},enemy)

func step(count: int) -> void:
	for i in count:
		w._physics_process(1.0/60)

func hits() -> void:
	var f = equip([C.BAMBOO,C.LAMP,C.COMB])
	b.charms.receipts.resize(29)
	for i in 42:
		main(f)
		step(7)
	verify(w.valid_casts==42 and w.bamboo_hits==14 and w.impacts[C.COMB]==10 and w.impacts[C.LAMP]==10,"three chapter theoretical triggers")
	verify(w.damage_total==840+14*68+10*95+10*51,"rounded independently")
	print("SINGLE 42 plain power=68 damage=",w.damage_total," triggers=",w.impacts)
	f = equip([C.LAMP],6)
	main(f,4)
	verify(w.impacts[C.LAMP]==4 and f.hp==99905 and enemies.get_child(4).hp==100000,"lamp includes primary and three nearest")
	f = equip([C.SHELL])
	main(f,5)
	verify(b.shield==2 and w.damage_total==100,"shell grants shield")
	b.shield = 24
	main(f,5)
	verify(b.shield==24 and w.impacts[C.SHELL]==1 and w.damage_total==210,"full shield ripple only")
	f = equip([C.COMB],2)
	main(f,3)
	main(enemies.get_child(1))
	main(f,3)
	verify(not w.impacts,"comb restarts on switch")
	main(f)
	verify(w.impacts[C.COMB]==1 and w.damage_total==188,"comb fourth")
	f = equip([C.FANG],2)
	f.role = "captain"
	f.armor = 3
	main(f,4)
	main(enemies.get_child(1))
	main(f,4)
	verify(f.armor==3 and not w.impacts,"no early strip")
	main(f)
	verify(f.armor==0 and f.hp==100000-9*17-36,"strip before fang damage")
	var other = enemies.get_child(1)
	main(other,5)
	verify(w.impacts[C.FANG]==1,"ordinary enemies never trigger fang")
	other.elite = true
	main(other,5)
	verify(w.impacts[C.FANG]==2,"elite trigger")
	f = equip([C.RING],2)
	other = enemies.get_child(1)
	main(f)
	main(other)
	main(f)
	verify(w.impacts[C.RING]==1 and f.hp==99949,"ring hits previous only and has cooldown")
	step(60)
	main(other)
	verify(w.impacts[C.RING]==2,"ring resumes")
	f = equip([C.HOPPER],4)
	p.walked = 1
	main(f,2)
	p.walked = 0
	main(f)
	p.walked = 1
	main(f,2)
	verify(not w.impacts,"stationary hit resets hopper")
	main(f)
	verify(w.impacts[C.HOPPER]==2 and enemies.get_child(1).hp==99987 and enemies.get_child(3).hp==100000,"two neighbors only")
	f = equip([C.HOPPER])
	p.walked = 1
	main(f,3)
	verify(w.impacts[C.HOPPER]==1 and f.hp==99927,"single target hopper")
	f = equip([C.BAMBOO])
	b.charms.charge = 2
	f.hp = 15
	main(f)
	verify(w.bamboo_triggers==1 and w.bamboo_lethal==1 and not w.followups,"killing blow has no surviving target")
	f = equip([C.BAMBOO])
	main(f,3)
	f.number += 10
	step(6)
	verify(w.bamboo_lost==1 and w.bamboo_hits==0,"pool reuse cannot retarget")
	f = equip([C.BAMBOO])
	main(f,3)
	a.blocks.append(Rect2(482,100,30,180))
	step(6)
	verify(w.bamboo_blocked==1 and w.bamboo_hits==0,"wall interruption")

func defense() -> void:
	var f = equip([C.MIRROR])
	b.shield = 5
	b.shield -= 5
	verify(not w.impacts,"spending shield never reflects")
	for i in 3:
		p.protected_time = 0
		b.shield = 4
		p.hurt(4,f)
		if i==1:
			step(180)
	verify(w.impacts[C.MIRROR]==2 and f.hp==99952,"mirror cooldown and attacker")
	f = equip([C.CUFF],3)
	f.position.x -= 60
	b.shield = 4
	p.hurt(4,f)
	verify(w.shards==2 and f.hp==99984 and enemies.get_child(1).hp==100000,"only nearby enemies use shards")
	var bolt = preload("res://combat/bolt.gd").new()
	root.add_child(bolt)
	bolt.launch(p,p.position+Vector2.LEFT,Vector2.RIGHT)
	bolt.intercept = w.intercept_bolt
	p.protected_time = 0
	bolt._physics_process(1.0/60)
	verify(w.shards==1 and p.hp==100,"one shard intercepts one projectile")
	step(60)
	verify(not w.intercept_bolt(),"shards expire after one second")
	f = equip([C.SWALLOW])
	w.walk(449)
	verify(b.shield==0,"below distance")
	w.walk(1)
	verify(b.shield==2,"distance reached")
	b.shield = 24
	w.walk(450)
	w.walk(450)
	b.shield -= 7
	w.spend_repair()
	w.spend_repair()
	verify(b.shield==19 and not b.charms.repair,"only one reserved repair")
	f = equip([C.SCENT,C.GOURD])
	p.hp = 50
	f.role = "captain"
	for i in 6:
		w.charm_kill()
	main(f,16)
	verify(p.hp==56 and b.shield==3,"shared three heals and actual recovery")
	for i in 6:
		w.charm_kill()
	verify(p.hp==56 and b.charms.perfumes==3,"kill and captain share room cap")
	p.hp = 100
	for i in 6:
		b.charms.healed(b,100,100)
	verify(b.shield==9 and b.charms.tonics==3,"full treatment and actual healing share cap")
	b.charms.begin_room()
	b.equip("siphon")
	b.heals_left = 5
	main(f)
	main(f)
	verify(b.shield==9 and b.charms.full_heals==1,"cooldown rejects duplicate treatment")
	b.advance(2.1)
	main(f)
	verify(b.shield==12 and b.heals_left==3,"two full-health regenerations")

func inventory() -> void:
	var g := Journey.new(418,0)
	g.prepare(1,false,true)
	g.choose_model("plain")
	g.take_opening()
	g.depart(false,"")
	var c = g.build.charms
	for i in 9:
		var dest: String = g.exits().filter(func(id): return g.graph[id].kind=="charm")[0]
		g.enter(dest)
		verify(not g.change_kit(C.BAMBOO,""),"never swap during battle")
		g.clear_wave(100,0,false)
		if i==0:
			var earlier := g.snapshot()
			earlier.charms = {"receipts":[],"charge":0}
			earlier.choices = C.ORDINARY.slice(0,3)
			var migrated := Journey.new()
			verify(migrated.restore(earlier) and migrated.choices==earlier.choices and migrated.choose_charm(C.LAMP),"old pending offer honored")
			verify(Journey.new().restore(migrated.snapshot()),"migrated choice saved")
		if i==7:
			var earlier := g.snapshot()
			var rows := []
			for j in 7:
				rows.append({"at":earlier.trail[j],"id":C.ORDINARY[j],"out":"" if j<6 else C.COMB})
			earlier.charms = {"receipts":rows,"charge":2}
			earlier.choices = [C.COMB,C.GOURD,C.RING]
			var migrated := Journey.new()
			verify(migrated.restore(earlier) and migrated.build.charms.charge==2 and not migrated.build.charms.spare,"old full replacement stays discarded")
			verify(migrated.choose_charm(C.GOURD,"","spare") and Journey.new().restore(migrated.snapshot()),"old ten-room to new spare")
		var pick: String = g.choices[0]
		verify(not g.change_kit(pick,"") and not g.choose_charm(pick,"","bogus"),"reward preview immutable")
		if i==0:
			verify(g.choose_charm(pick,"","spare") and not c.worn and c.power()==12,"store directly")
			verify(g.change_kit(pick,"") and c.worn==[pick],"equip from spare")
			c.charge = 2
			g.change_kit(pick,"")
			verify(c.charge==0 and c.power()==12 and g.change_kit(pick,""),"unequip clears meter without losing receipt")
		elif i<6:
			g.choose_charm(pick)
		elif i==6:
			verify(g.choose_charm(pick,c.worn[1]) and c.spare.size()==1,"replaced goes to spare")
		elif i==7:
			verify(g.choose_charm(pick,"","spare"),"second reserve")
		else:
			var old: String = c.spare[0]
			verify(g.choices.size()==1 and g.choose_charm(pick,old,"spare") and old not in c.spare,"one remaining offer, replace reserve")
		var before := g.snapshot()
		var loaded := Journey.new()
		verify(loaded.restore(before) and loaded.snapshot()==before,"kit and receipt round trip")
	var invalid := g.snapshot()
	invalid.charms.kit[1][0] = c.worn[0]
	verify(not Journey.new().restore(invalid),"no duplicates")
	invalid = g.snapshot()
	invalid.charms.receipts.back().before[0][0] = "E056"
	verify(not Journey.new().restore(invalid),"reject forged ownership")
	invalid = g.snapshot()
	invalid.charms.meters[C.BAMBOO] = 3
	verify(not Journey.new().restore(invalid),"reject invalid charge")
	var pulls := {}
	for seed_id in 120:
		var sample := C.new()
		sample.run_seed = seed_id
		var picks := sample.offers(false)
		for id in picks:
			pulls[id] = true
		if picks[0]!=C.BAMBOO or picks[1] not in [C.SHELL,C.MIRROR,C.SCENT,C.GOURD] or picks!=sample.offers(false):
			verify(false,"seeded groups")
			break
	verify(pulls.size()==9,"all ordinary items reachable")

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	for node in [a,p,enemies,w]:
		root.add_child(node)
		node.set_physics_process(false)
	p.ward_broken.connect(w.shield_break)
	hits()
	defense()
	inventory()
	for node in [w,p,enemies,a]:
		node.free()
	await ticks(2)
