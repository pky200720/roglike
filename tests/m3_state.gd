extends "res://tests/m2_base.gd"

const Journey = preload("res://m3/journey.gd")
const Books = preload("res://m3/counter.gd")
const Route = preload("res://m3/route.gd")
var path := ""
var book = Books.new()

func reopen():
	book.free()
	book = Books.new()
	book.root = path
	book.load_saved()
	verify(not book.blocked,"read latest complete pair")
	return book.open()

func enter_type(g, kind: String) -> bool:
	for id in g.exits():
		if g.graph[id].kind==kind:
			return g.enter(id)
	return false

func check_legacy() -> void:
	var initial := Journey.new(213)
	initial.route_version = initial.Route.LEGACY
	initial.prepare(1,false,true)
	initial.take_opening()
	initial.depart(false,"")
	var old := initial.snapshot()
	old.graph = {"11":{"place":"南街","doors":["21","22"]},"21":{"place":"脚夫巷","doors":["31"]},"31":{"place":"石桥","doors":["41"]}}
	old.trail = ["11","21","31"]
	old.stats.level = 4
	old.stats.slots = {"haste":2,"seek":1}
	old.stats.coins = 45
	old.wave = 3
	old.tickets = 3
	old.phase = "evolve"
	var migrated := Journey.new()
	verify(migrated.restore(old) and migrated.place()=="石桥" and migrated.build.level==1,"legacy white stays white")
	verify(migrated.phase=="legacy_style" and migrated.select_style("ledger") and migrated.phase=="reward","legacy outstanding choice")
	var checkpoint := migrated.snapshot()
	var copy := Journey.new()
	verify(copy.restore(checkpoint) and copy.choices==migrated.choices and copy.build.automatic(),"offers and seek preserved")
	verify(copy.choose(copy.choices[0]) and copy.phase=="doors" and copy.build.coins==45 and copy.tickets==3,"old rewards only once")
	verify(enter_type(copy,"forge") and not copy.forge() and copy.clear_wave(80,0,true) and copy.forge() and copy.build.level==2,"legacy joins new map")

func check_upgrades() -> void:
	var g := Journey.new(518)
	g.route_version = g.Route.LEGACY
	g.prepare(1,false,true)
	g.take_opening()
	g.depart(false,"")
	for kind in ["coins","forge","style","forge","trait","forge"]:
		var tier := g.build.level
		var slots := g.build.slots.duplicate()
		verify(enter_type(g,kind) and g.phase=="fight" and not g.forge(),"enter "+kind)
		if kind=="forge":
			var older := g.snapshot()
			for node in older.graph.values():
				node.erase("layout")
			older.phase = "forge"
			var copy := Journey.new()
			verify(copy.restore(older) and copy.phase=="fight" and not copy.forge() and copy.build.level==tier,"0.4.1 unpaid forge")
		verify(g.clear_wave(100,0,true) and g.build.level==tier and g.build.slots==slots,"no automatic upgrades")
		if kind=="forge":
			if tier<3:
				verify(g.forge() and (tier==1 or g.finish_trial(100,0,true)) and g.build.level==tier+1 and not g.forge() and g.build.slots==slots,"one quality gain")
			else:
				verify(not g.forge() and g.forge(false) and g.choose(g.choices[0]),"early blue must refine")
		elif kind=="trait":
			verify(g.choose(g.choices[0]) and g.build.level==tier,"only one trait")
		elif kind=="style":
			verify(g.select_style("fan") and g.phase=="doors","style ends without forced contract")
	verify(g.build.level==3 and g.build.slots.size()>=1 and g.earned==6,"seven rooms cannot skip the kiln gate")
	var purple := Journey.new(518)
	purple.route_version = purple.Route.LEGACY
	purple.prepare(1,false,false)
	purple.opening = {"grade":3,"items":["interest","guard","magnet"]}
	purple.take_opening()
	purple.depart(false,"")
	verify(purple.graph.values().all(func(n):return n.kind!="forge"),"no capped forge")
	verify(enter_type(purple,"coins") and purple.income()==20 and purple.clear_wave(100,0,true) and purple.build.coins==20,"magnet extra cash once")
	profile("two upgrades and legacy refinement")

func check_smith_and_pawn() -> void:
	var g := Journey.new(424)
	g.route_version = g.Route.LEGACY
	g.prepare(2,false,true)
	g.take_opening()
	g.depart(false,"")
	for tier in range(1,5):
		verify(g.Smith.offer(tier,1,4)==["green","elite","",""][tier-1],"early forge options")
	g.build.level=2
	g.build.equip("seek")
	g.build.equip("haste")
	g.build.equip("haste")
	g.build.equip("siphon")
	var traits := g.build.slots.duplicate()
	var combined := g.build.combos.duplicate()
	enter_type(g,"coins")
	g.clear_wave(99,0,true)
	enter_type(g,"forge")
	g.clear_wave(98,0,true)
	var checkpoint := g.snapshot()
	var copy := Journey.new()
	verify(copy.restore(checkpoint) and copy.forge(false) and copy.choose("haste") and copy.build.level==2 and copy.build.rank("haste")==3 and not copy.forge(),"refine once")
	verify(g.forge() and copy.restore(g.snapshot()) and copy.trial=="elite" and g.finish_trial(98,0,true) and g.build.slots==traits,"elite preserves traits")
	verify(enter_type(g,"pawn") and g.phase=="contract" and g.tickets==2 and g.contracts==["legs","life"],"independent pawn")
	verify(g.offer("legs") and g.sign(false) and g.phase=="contract" and g.build.deal=="","cancel signing")
	verify(copy.restore(g.snapshot()) and copy.offer("") and copy.phase=="doors" and copy.tickets==2,"decline on resume")
	verify(g.offer("life") and g.sign(true) and g.hp==50 and g.phase=="doors" and g.tickets==2,"life deal without clearing a fight")
	enter_type(g,"forge")
	g.clear_wave(40,0,true)
	traits.haste = 3
	verify(not g.forge() and g.forge(false) and g.choose("haste") and g.build.level==3 and g.build.automatic() and g.build.slots==traits and g.build.combos==combined,"refine retains automatic and combinations")
	verify(g.build.deal=="life" and g.hp==40 and g.earned==3,"no lost contract or duplicate payout")
	var old := checkpoint.duplicate(true)
	for node in old.graph.values():
		if node.kind=="pawn":
			node.kind = "coins"
			node.place = "巡夜队"
	verify(copy.restore(old) and copy.forge(false) and copy.choose("haste") and enter_type(copy,"pawn"),"add pawn to old map")
	profile("refinement, signed and declined pawn, save restoration")

func run() -> void:
	var file := "res://.godot/m3-test-dir.txt"
	if not OS.get_cmdline_user_args().has("--write"):
		path = FileAccess.get_file_as_string(file)
		if not path.begins_with("res://.godot/m3-test-") or ".." in path or not path.trim_prefix("res://.godot/m3-test-").trim_suffix("/").is_valid_int():
			verify(false,"missing isolated write")
			book.free()
			return
		read_back()
		book.free()
		return
	var bad := 0
	var triples := 0
	for seed_id in 1000:
		var map := Route.create_legacy(seed_id)
		for layer in range(6):
			var from := "00" if layer==0 else str(layer)+"1"
			var rewards := {}
			var layouts := {}
			for dest in map[from].doors:
				rewards[map[dest].kind] = true
				layouts[map[dest].layout] = true
			if rewards.size()!=map[from].doors.size() or layouts.size()!=map[from].doors.size():
				bad += 1
			if layer==2 and not rewards.has("pawn"):
				bad += 1
			if rewards.has("pawn")!=(layer==2):
				bad += 1
			if layer in [1,3,5] and not rewards.has("forge"):
				bad += 1
			if (layer in [0,3,5])!=rewards.has("talent"):
				bad += 1
			if map[from].doors.size()==3 and layer not in [0,3,5]:
				triples += 1
		if not Route.valid(map) or map!=Route.create_legacy(seed_id):
			bad += 1
	verify(bad==0,"1000 reproducible maps, all nodes reachable both ways")
	verify(triples>240 and triples<360,"random third door outside training stops")
	print("CHECK extra exits ",triples,"/3000; invalid ",bad)
	var broken := Route.create_legacy(9)
	broken["31"].doors.clear()
	verify(not Route.valid(broken),"dead end detected")
	profile("1000 maps and reverse validation")
	check_legacy()
	check_upgrades()
	check_smith_and_pawn()
	var white := Journey.new(300)
	white.route_version = white.Route.LEGACY
	white.prepare(1,false,true)
	white.take_opening()
	for id in ["haste","sharp","echo","guard","siphon","split"]:
		white.build.equip(id)
	verify(white.build.level==1 and white.build.slots.size()==6 and not white.forge(),"six traits never advance quality")
	var stripped = Journey.new(44)
	stripped.route_version = stripped.Route.LEGACY
	stripped.prepare(1,false,false)
	stripped.opening={"grade":2,"items":["seek","echo"]}
	verify(stripped.take_opening("seek") and stripped.build.automatic() and stripped.build.level==1,"dismantle to plain")
	var demo := Journey.new(13,3)
	demo.route_version = demo.Route.LEGACY
	demo.prepare(1,false,false)
	demo.opening={"grade":2,"items":["guard","haste"]}
	demo.take_opening()
	verify(demo.depart(true,"seek") and demo.build.automatic() and demo.tickets==0,"redeem seek on entry")
	demo.phase="market"
	verify(not demo.buy("shield") and not demo.buy("reroll"),"no negative prices")
	demo.build.coins=44
	var equipped: Dictionary = demo.build.slots.duplicate()
	verify(not demo.buy("upgrade") and not demo.buy("refresh"),"no trait or quality from market")
	verify(demo.buy("reroll") and not demo.buy("reroll") and demo.build.coins==24,"one reroll")
	verify(demo.buy("shield") and demo.build.shield==8 and demo.build.coins==12,"shield price")
	verify(demo.build.level==3 and demo.build.slots==equipped,"supplies only")
	demo.hp=68
	verify(demo.buy("heal") and demo.hp==88 and demo.build.coins==0 and not demo.buy("heal"),"heal price")
	var full := Journey.new(3,3)
	full.route_version = full.Route.LEGACY
	full.prepare(1,false,false)
	full.opening={"grade":1,"items":["seek"]}
	full.take_opening()
	verify(not full.depart(true,"seek") and full.tickets==3 and full.phase=="redeem","max rank cannot redeem")
	verify(full.depart(false,"seek") and full.tickets==3 and not full.redeemed,"leave in cabinet")
	profile("shop and redemption")
	path = "res://.godot/m3-test-%d/"%int(Time.get_unix_time_from_system()*1000000)
	var marker := FileAccess.open(file,FileAccess.WRITE)
	marker.store_string(path)
	marker.close()
	book.root = path
	book.profile.tickets=7
	book.profile.cabinet="split"
	var g = Journey.new(424,7)
	g.route_version = g.Route.LEGACY
	g.prepare(1,false,false)
	verify(book.store_step(g),"first draw")
	verify(g.redraw() and book.store_step(g),"redraw with fee")
	var redrawn: Dictionary = g.opening.duplicate(true)
	g = reopen()
	verify(g.tickets==5 and g.paid and not g.redraw() and g.opening==redrawn,"one paid redraw")
	verify(g.take_opening() and book.store_step(g),"ready")
	var before: Dictionary = g.snapshot()
	verify(g.depart(true,book.profile.cabinet) and g.tickets==2,"prepare redemption")
	g = reopen()
	verify(g.snapshot()==before and book.profile.cabinet=="split","unsaved payment ignored")
	var dir: String = book.folder(book.generation+1)
	verify(book.write_checked(dir+"profile.json",{"version":1,"generation":4,"data":{"tickets":2}}),"interrupt half pair")
	g = reopen()
	verify(g.phase=="redeem" and g.tickets==5 and book.profile.cabinet=="split","half pair ignored")
	verify(g.depart(true,book.profile.cabinet) and book.store_step(g),"complete redemption")
	g = reopen()
	verify(g.tickets==2 and book.profile.cabinet=="" and g.build.rank("split")==1 and not g.depart(true,"split"),"no second redemption")
	for kind in ["trait","coins","style"]:
		verify(enter_type(g,kind),"choose by door")
		var quoted: String = g.prize(g.trail.back())
		var before_cash: int = g.build.coins
		var expected: int = g.income()
		verify(book.store_step(g),"save entry")
		g = reopen()
		verify(g.prize(g.trail.back())==quoted and g.kind()==kind,"saved promise")
		verify(g.clear_wave(90,0,true) and not g.clear_wave(90,0,true),"clear only once")
		verify(g.build.coins==before_cash+expected,"coins exactly once")
		if kind=="trait":
			verify(book.store_step(g),"save candidates")
			var choices: Array = g.choices.duplicate()
			g = reopen()
			verify(g.choices==choices and g.choose(choices[0]),"stable reward")
		elif kind=="style":
			verify(g.select_style("ledger") and g.phase=="doors" and g.choices.is_empty(),"style only")
		else:
			verify(g.phase=="doors" and g.choices.is_empty(),"coins only")
	if not g.build.rank("haste"):
		g.build.equip("haste")
	verify(enter_type(g,"forge") and g.build.level==3 and book.store_step(g),"arrive without upgrading")
	g = reopen()
	verify(g.phase=="fight" and not g.forge() and not g.clear_wave(0,0,true) and g.build.level==3,"forge requires a win")
	verify(g.clear_wave(90,0,true) and not g.clear_wave(90,0,true) and book.store_step(g),"forge pending once")
	g = reopen()
	verify(g.phase=="forge" and not g.forge() and g.forge(false) and g.choose("haste") and g.build.level==3 and book.store_step(g),"blue refines")
	g = reopen()
	verify(g.phase=="doors" and g.build.level==3 and not g.forge() and g.build.rank("split")==1 and g.build.path=="ledger","no repeat or trait loss after refinement")
	verify(enter_type(g,"trait"),"continue after forge")
	g.phase="lost"
	g.hp=0
	verify(g.tickets==6 and book.store_step(g),"pending death")
	profile("redraw, interrupted redemption and four clears")
	book.free()

func read_back() -> void:
	var g = reopen()
	verify(g.phase=="lost" and g.tickets==6 and g.hp==0 and "split" in g.keepable(),"death before settlement")
	verify(not g.settle("balance") and g.settle("split") and book.store_step(g),"store one common affix")
	verify(not book.store_step(g),"no double settlement")
	g = reopen()
	verify(g.phase=="home" and g.tickets==6 and book.profile.cabinet=="split" and book.profile.last==1,"failure still pays once")
	g.route_version = g.Route.LEGACY
	g.prepare(2,false,true)
	g.phase="draw"
	verify(book.store_step(g) and g.take_opening() and g.depart(true,book.profile.cabinet) and book.store_step(g),"redeem next run")
	g = reopen()
	verify(g.phase=="doors" and g.tickets==3 and g.build.rank("split")==1 and book.profile.cabinet=="","redeemed across sessions")
	var latest: String = book.folder(book.generation)
	var earlier: String = book.folder(book.generation+1)
	book.write_checked(latest+"run.json",{})
	g = reopen()
	verify(g.phase=="draw" and g.tickets==6 and book.profile.cabinet=="split","bad current falls back to previous")
	book.write_checked(earlier+"run.json",{})
	book.load_saved()
	verify(book.blocked and not book.store_step(g),"both damaged, preserve")
	book.write_checked(latest+"complete.json",{"version":99,"generation":100,"run_id":0,"profile":"","run":""})
	book.load_saved()
	verify(book.blocked and not book.store_step(g),"future version stays untouched")
	profile("cross-process settlement and fallback")
