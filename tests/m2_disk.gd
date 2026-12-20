extends "res://tests/m2_base.gd"
const Session = preload("res://m2/session.gd")
func run() -> void:
	var book = root.get_node("NightBook")
	book.path = "res://.godot/night-m2-test.cfg"
	book.disk = true
	# Seed 424 offers seek first after the paid redraw and ledger evolution.
	var g := Session.new(424,7)
	g.redraw()
	g.take_opening()
	g.wave = 3
	g.build.level = 3
	g.clear_wave(72,15,true)
	if OS.get_cmdline_user_args().has("--write"):
		for i in 100:
			book.store_step(g)
		profile("100 real file saves")
		verify(not book.error and FileAccess.file_exists(book.path),"checkpoint exists")
		g.evolve("ledger")
		book.store_step(g)
		verify(not book.error,"second save")
		return
	g.evolve("ledger")
	for i in 100:
		book.load_saved()
	profile("100 real file loads")
	verify(book.saved==g.snapshot(),"same paid draw and pending reward")
	var resumed = book.open()
	verify(resumed.snapshot()==g.snapshot() and resumed.choices[0]=="seek" and not resumed.build.automatic(),"pending seek stays manual on reload")
	verify(resumed.tickets==6 and not resumed.evolve("fan"),"no replay")
	resumed.choose(resumed.choices[0])
	resumed.offer("life")
	book.store_step(resumed)
	book.load_saved()
	var signed_run = book.open()
	verify(signed_run.phase=="sign" and signed_run.sign(true) and signed_run.hp==50,"signature after reload")
	book.store_step(signed_run)
	book.load_saved()
	var battle = book.open()
	verify(battle.phase=="fight" and battle.build.deal=="life" and not battle.sign(true) and battle.hp==50 and battle.build.automatic(),"single application and seek restored")
	battle.phase = "lost"
	book.store_step(battle)
	book.load_saved()
	verify(book.saved.is_empty() and book.wallet==6,"settled once")
