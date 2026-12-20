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
	for seed_id in 1000:
		var map := Route.create(seed_id)
		if not Route.valid(map) or map!=Route.create(seed_id):
			bad += 1
	verify(bad==0,"1000 reproducible maps, all nodes reachable both ways")
	var broken := Route.create(9)
	broken["31"].doors.clear()
	verify(not Route.valid(broken),"dead end detected")
	profile("1000 maps and reverse validation")
	var demo := Journey.new(13,3)
	demo.prepare(1,false,false)
	demo.opening={"grade":2,"items":["guard","haste"]}
	demo.take_opening()
	verify(demo.depart(true,"seek") and demo.build.automatic() and demo.tickets==0,"redeem seek at level one")
	demo.phase="market"
	demo.replenish()
	var original: String=demo.stock
	verify(not demo.buy("refresh") and demo.stock==original and not demo.buy("upgrade"),"no negative prices")
	demo.build.coins=40
	verify(demo.buy("refresh") and demo.build.coins==32 and demo.stock!=original,"paid change")
	var target: String=demo.stock
	verify(demo.buy("upgrade") and demo.build.rank(target)==2 and demo.build.coins==12,"upgrade equipped")
	demo.hp=68
	verify(demo.buy("heal") and demo.hp==88 and demo.build.coins==0 and not demo.buy("heal"),"heal price")
	var full := Journey.new(3,3)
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
	g.prepare(1,false,false)
	verify(book.store_step(g),"first draw")
	verify(g.redraw() and book.store_step(g),"redraw with fee")
	g = reopen()
	verify(g.tickets==5 and g.paid and not g.redraw() and g.opening.items==["balance","haste"],"one paid redraw")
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
	for i in range(1,4):
		verify(g.clear_wave(90,15,true) and not g.clear_wave(90,15,true),"clear only once")
		if i==3:
			verify(g.evolve("ledger"),"evolution before reward")
		verify(book.store_step(g),"save candidates")
		var choices: Array = g.choices.duplicate()
		g = reopen()
		verify(g.choices==choices and g.choose(choices[0]),"stable reward")
		if i==3:
			g.offer("")
		verify(g.enter(g.graph[g.trail.back()].doors[0]),"next room")
	if g.phase=="tea":
		verify(g.leave_stop() and not g.leave_stop(),"rest once")
	else:
		verify(g.buy("heal") and not g.buy("heal"),"buy once to full")
		verify(g.leave_stop(),"shop exit")
	g.enter(g.graph[g.trail.back()].doors[0])
	g.phase="lost"
	g.hp=0
	verify(g.tickets==5 and book.store_step(g),"pending death")
	profile("redraw, interrupted redemption and three clears")
	book.free()

func read_back() -> void:
	var g = reopen()
	verify(g.phase=="lost" and g.tickets==5 and g.hp==0 and "split" in g.keepable(),"death before settlement")
	verify(not g.settle("balance") and g.settle("split") and book.store_step(g),"store one common affix")
	verify(not book.store_step(g),"no double settlement")
	g = reopen()
	verify(g.phase=="home" and g.tickets==5 and book.profile.cabinet=="split" and book.profile.last==1,"failure still pays once")
	g.prepare(2,false,true)
	g.phase="draw"
	verify(book.store_step(g) and g.take_opening() and g.depart(true,book.profile.cabinet) and book.store_step(g),"redeem next run")
	g = reopen()
	verify(g.phase=="fight" and g.tickets==2 and g.build.rank("split")==1 and book.profile.cabinet=="","redeemed across sessions")
	var latest: String = book.folder(book.generation)
	var earlier: String = book.folder(book.generation+1)
	book.write_checked(latest+"run.json",{})
	g = reopen()
	verify(g.phase=="draw" and g.tickets==5 and book.profile.cabinet=="split","bad current falls back to previous")
	book.write_checked(earlier+"run.json",{})
	book.load_saved()
	verify(book.blocked and not book.store_step(g),"both damaged, preserve")
	book.write_checked(latest+"complete.json",{"version":99,"generation":100,"run_id":0,"profile":"","run":""})
	book.load_saved()
	verify(book.blocked and not book.store_step(g),"future version stays untouched")
	profile("cross-process settlement and fallback")
