extends "res://tests/m4_brick.gd"
const Route = preload("res://m3/route.gd")
const Abacus = preload("res://m3/abacus.gd")
const Beads = preload("res://m3/beads.gd")
const Journey = preload("res://m3/journey.gd")
const PLAN := ["trait","talent","trait","forge","style","trait","talent","forge","trait","guard"]

func maps() -> void:
	var bad := []
	var extra := 0
	for seed_id in 1000:
		var graph := Route.create(seed_id)
		var ok := Route.valid(graph) and graph==Route.create(seed_id)
		for id in graph:
			var node: Dictionary = graph[id]
			var n := Route.depth(id,node)
			var kinds: Array = node.doors.map(func(key): return graph[key].kind)
			ok = ok and node.id==id and node.chapter==1 and n==node.room and node.kind!="pawn"
			if n<9:
				ok = ok and "charm" in kinds and PLAN[n] in kinds
			elif n==9:
				ok = ok and kinds==["guard"]
			else:
				ok = ok and n==10 and node.kind=="guard" and not kinds
			if n==3 and node.kind=="coins":
				extra += 1
			if n>0:
				ok = ok and Route.enemy_count(id,node)==Route.CHAPTER_ENEMIES[n-1] and Route.field_limit(id,node)<=10
		if not ok:
			bad.append(seed_id)
	verify(not bad and extra>0,"1000 maps, bad seeds "+str(bad))
	print("MAPS 1000 bad=",bad.size()," extra=",extra)
	for n in [1,10,20,30]:
		var node := {"chapter":ceili(n/10.0),"room":(n-1)%10+1}
		verify(Route.depth("opaque",node)==n and Route.enemy_count("opaque",node)==(8 if n==1 else 36),"layer "+str(n))
	var broken := Route.create(418)
	broken["101"].room = 1
	verify(not Route.valid(broken),"boss is never first")
	broken = Route.create(418)
	broken["91"].doors.clear()
	verify(not Route.valid(broken),"dead exit")
	var g := Journey.new()
	g.prepare(1,false,true)
	g.build.level = 4
	g.adapt_forges()
	verify(Route.valid(g.graph) and not g.graph.values().any(func(n): return n.kind=="forge"),"replace capped smiths")
	profile("generated and checked 1000 ten-room maps twice")

func old_runs() -> void:
	for family in [3,4]:
		var cls = Journey if family==3 else Trip
		var original = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/m%d_053.json"%family))
		var g = cls.new()
		verify(g.restore(original) and g.graph==original.graph and g.build.deal=="life" and g.build.talents==["stride"],"restore 053 signed contract and forge")
		verify(g.room_count()==7 and g.build.charms.receipts.is_empty() and g.restore(g.snapshot()) and g.graph==original.graph,"repeat 053 restore")
		for n in range(4,8):
			var id: String = g.exits()[0]
			g.enter(id)
			if g.phase=="fight":
				g.clear_wave(g.hp,0,false)
			match g.phase:
				"forge":
					g.forge(false)
					g.choose(g.choices[0])
				"talent": g.choose_talent(g.choices[0])
				"reward": g.choose(g.choices[0])
				"tea","market": g.leave_stop()
		verify(g.phase=="won" and g.kind()=="guard" and g.depth()==7 and not g.build.charms.receipts,"finish original seven")
	profile("original 053 abacus and brick")

func same_save(book,g,label: String) -> void:
	var before: Dictionary = g.snapshot()
	for attempt in 2:
		book.load_saved()
		var copy = book.open()
		verify(not book.blocked and copy.snapshot()==before and copy.build.charms.worn==g.build.charms.worn,label+" load "+str(attempt))
	print("RESTORE x2 ",label," phase=",g.phase," choices=",g.choices," receipts=",g.build.charms.receipts.size()," tickets=",g.tickets," exits=",g.exits())

func travel(family: int, pure: bool) -> void:
	var book = BrickBook.new() if family==4 else preload("res://m3/counter.gd").new()
	book.root = "user://tests/054-%d-%d/"%[family,int(Time.get_unix_time_from_system()*1000000)]
	var g = book.new_journey(418,0)
	g.prepare(1,false,true)
	g.choose_model("stamp" if family==4 else "double")
	g.take_opening()
	g.depart(false,"")
	verify(book.store_step(g),"start")
	var label := "418 m%d pure=%s "%[family,pure]
	for n in range(1,11):
		if n==9:
			same_save(book,g,label+"before 9")
		var kind: String = "charm" if pure and n!=10 else PLAN[n-1]
		var dest: String = g.exits().filter(func(id): return g.graph[id].kind==kind)[0]
		var count: int = g.build.charms.receipts.size()
		verify(g.enter(dest) and not g.choose_charm("E025") and g.depth()==n and g.build.charms.receipts.size()==count,label+"enter "+str(n))
		verify(not g.clear_wave(85,1,false) and g.clear_wave(85,0,false) and not g.clear_wave(85,0,false) and book.store_step(g),label+"clear "+str(n))
		if n==10:
			verify(g.phase=="charm" and g.choices==["E051","E054","E056"] and g.tickets==9 and not g.settle(""),label+"not yet won")
			same_save(book,g,label+"pending boss")
			var bad: Dictionary = g.snapshot()
			bad.choices[1]="sharp"
			verify(not book.new_journey(0,0).restore(bad),"reject foreign charm")
			bad = g.snapshot()
			bad.route_version=99
			verify(not book.new_journey(0,0).restore(bad),"reject future route")
		var c = g.build.charms
		match kind:
			"charm","guard":
				var legal: Array = c.BOSS if n==10 else c.ORDINARY.filter(func(key): return key not in c.worn+c.spare)
				verify(g.choices.size()==mini(3,legal.size()) and g.choices.all(func(key): return key in legal and g.choices.count(key)==1) and not g.choose_charm("seek") and not g.choose(g.choices[0]),"isolated charm pool, no owned or repeated items")
				var pick: String = g.choices[0]
				if c.worn.size()==6:
					verify(not g.choose_charm(pick) and c.receipts.size()==count,"must select outgoing item")
				var out: String = c.worn[1] if c.worn.size()==6 else ""
				verify(g.choose_charm(pick,out) and not g.choose_charm(pick,out) and c.receipts.size()==count+1 and c.power()==12+2*count,"one receipt")
			"talent": g.choose_talent(g.choices[0])
			"trait": g.choose(g.choices[0])
			"style": g.select_style(g.build.STYLES[0])
			"forge":
				g.forge()
				if g.trial!="":
					g.finish_trial(g.hp,0,true)
		if n==1 and pure:
			c.charge=2
		verify(book.store_step(g) and g.phase==("doors" if n<10 else "won"),label+"end "+str(n))
		if n==10:
			same_save(book,g,label+"claimed")
			var bad: Dictionary = g.snapshot()
			bad.charms.receipts.append(bad.charms.receipts.back())
			verify(not book.new_journey(0,0).restore(bad),"reject duplicate receipt")
	verify(g.earned==11 and g.tickets==11 and g.build.charms.receipts.size()==(10 if pure else 1),"unique payout")
	var copy = book.open()
	verify(copy.settle("") and book.store_step(copy) and g.settle("") and not book.store_step(g),"stale settlement blocked")
	book.load_saved()
	verify(book.open().phase=="home" and book.profile.last==1 and book.profile.tickets==11 and not book.saved,"return home once")
	book.free()
	profile(label+"disk and receipts")

func bead_test(brick: bool, equipped: bool) -> void:
	var b = Stats.new() if brick else Abacus.new()
	b.model = "stamp" if brick else "double"
	b.equip("echo")
	if equipped:
		b.charms.claim("11",false,"E025","")
	var w = Hammer.new() if brick else Beads.new()
	var a := Arena.new()
	var p = preload("res://actors/Player.tscn").instantiate()
	var enemies := Node2D.new()
	for node in [a,w,p,enemies]:
		root.add_child(node)
		node.set_physics_process(false)
	a.configure("court")
	w.arena = a
	p.reset()
	p.position = Vector2(410,180)
	p.loadout = b
	var center := Vector2(590,180)
	for i in 2:
		var foe = Foe.instantiate()
		foe.setup(p,false,i+1,center+Vector2(0,58*i))
		enemies.add_child(foe)
		foe.hp = 500000
		foe.set_physics_process(false)
	w.start(p,enemies,b)
	var samples := []
	var before: int = w.damage_total
	for i in 42:
		if brick:
			w.charge_at(center)
			step_hammer(w,45)
			w.release_at(center)
		else:
			w.try_fire(p,Vector2.RIGHT)
		for frame in 78:
			var t := Time.get_ticks_usec()
			w._physics_process(1.0/60)
			samples.append(Time.get_ticks_usec()-t)
		if i==0:
			before = w.damage_total
		verify(w.damage_total==(i+1)*before+(floori((i+1)/3.0)*12 if equipped else 0),"third hit damage "+str(i))
	samples.sort()
	verify(w.valid_casts==42 and w.bamboo_hits==(14 if equipped else 0) and not w.followups and w.denied==0,"no echo, multi-target or double counting")
	print("BAMBOO ",b.model," enabled=",equipped," casts=",w.valid_casts," hits=",w.bamboo_hits," damage=",w.damage_total," peak=",w.peak," queue=",w.queue_peak," delay=",w.overdue," p95_us=",samples[3112]," p99_us=",samples[3243])
	for node in [w,p,a,enemies]:
		node.free()

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	maps()
	old_runs()
	for family in [3,4]:
		for pure in [true,false]:
			travel(family,pure)
		for enabled in [false,true]:
			bead_test(family==4,enabled)
