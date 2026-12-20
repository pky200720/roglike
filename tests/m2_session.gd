extends "res://tests/m2_base.gd"
const Session = preload("res://m2/session.gd")
func run() -> void:
	var white = Session.new(18)
	white.opening = {"grade":0,"items":[]}
	verify(not white.redraw() and white.take_opening() and white.build.rerolls==1,"white benefit")
	white.clear_wave(95,15,true)
	var old = white.choices
	verify(white.reroll() and old!=white.choices and not white.reroll(),"once")
	var test = Session.new(418,7)
	verify(test.redraw() and not test.redraw() and test.tickets==5,"paid once")
	test.opening = {"grade":3,"items":["refund","echo","guard"]}
	verify(test.take_opening("echo") and test.build.slots=={"echo":1} and not test.take_opening(),"dismantle")
	for n in [3,4,5,6,8]:
		var sum := 0
		for i in n:
			sum += Session.share(n,i)
		verify(sum==15,"exact 15 per wave")
	verify(Session.share(4,0)==4 and Session.share(4,3)==3,"odd split")
	profile("opening, cash split and reroll")
	var auto_run := Session.new()
	auto_run.opening = {"grade":2,"items":["seek","guard"]}
	verify(not auto_run.build.automatic() and auto_run.take_opening("guard") and not auto_run.build.automatic(),"discarded seek stays manual")
	for item in ["sharp","echo","split","haste","blast"]:
		auto_run.build.equip(item)
	auto_run.clear_wave(100,15,true)
	auto_run.choices = ["seek","cash","shield"]
	verify(auto_run.choose("seek") and not auto_run.build.automatic(),"preview does not unlock")
	verify(auto_run.replace("") and not auto_run.build.automatic(),"cancel stays manual")
	auto_run.choose("seek")
	verify(auto_run.replace("guard") and auto_run.build.automatic(),"equip unlocks before level four")
	auto_run = reload_step(auto_run)
	verify(auto_run.build.automatic(),"equipped seek restored")
	auto_run.clear_wave(100,15,true)
	auto_run.choices = ["guard","cash","shield"]
	verify(auto_run.choose("guard") and auto_run.replace("seek") and not auto_run.build.automatic(),"remove returns to manual")
	auto_run = reload_step(auto_run)
	verify(not auto_run.build.automatic(),"removed seek stays removed")
	auto_run = Session.new()
	auto_run.opening = {"grade":1,"items":["seek"]}
	verify(auto_run.take_opening() and auto_run.build.automatic(),"equipped from opening")
	profile("seek opening, replacement and reload")
	for contract in ["life","legs",""]:
		var game = Session.new(418)
		game.take_opening()
		for i in range(1,6):
			verify(game.clear_wave(mini(72,game.build.max_hp()),15,contract!="life"),"wave cleared")
			verify(not game.clear_wave(71,15,true) and game.build.level==i+1,"cannot re-clear")
			if i==3:
				verify(game.phase=="evolve" and game.build.automatic()==game.build.slots.has("seek"),"evolution independent of auto")
				game = reload_step(game)
				verify(game.evolve("fan") and not game.evolve("ledger"),"only one path")
			game = reload_step(game)
			verify(game.phase=="reward" and game.choices.size()==3,"reward")
			if i==4:
				verify(game.choices[0] in ["shield","siphon","guard"],"defense guaranteed")
			verify(game.choose(game.choices[0]),"reward pick")
			if game.phase=="replace":
				game = reload_step(game)
				verify(game.replace("") and game.phase=="reward","cancel keeps original")
				game.choose(game.choices[0])
				verify(game.replace(game.build.slots.keys()[0]),"commit replacement")
			if i==3:
				game = reload_step(game)
				verify(game.phase=="contract","offer after choice")
				if contract=="life":
					verify(not game.offer("legs"),"bad layout excluded")
				game.offer(contract)
				if contract!="":
					game = reload_step(game)
					verify(game.sign(false) and game.build.deal=="","preview cancel")
					game.offer(contract)
					verify(game.sign(true) and not game.sign(true),"signed once")
				verify(game.hp==(50 if contract=="life" else 72),"life clamp")
				verify(game.build.deal==contract and game.build.reach()==(720.0 if contract=="legs" else 360.0),"contract result")
		verify(game.phase=="won" and game.earned==7 and game.tickets==7 and game.build.coins==75,"five wave tally")
	profile("3 routes including reload")
	var a := Session.new(777)
	var backup := a.snapshot()
	var b := Session.new()
	b.restore(backup)
	verify(a.opening==b.opening and a.reward_rng.randi()==b.reward_rng.randi(),"rng resume")
	verify(not b.restore({"schema":99}),"unknown rejected")
	for i in 1000:
		var g := Session.new(i)
		g.take_opening()
		g.clear_wave(100,15,true)
		b.restore(g.snapshot())
	profile("1000 roundtrips")

func reload_step(g):
	var copy := Session.new()
	verify(copy.restore(g.snapshot()) and copy.snapshot()==g.snapshot(),"resume "+g.phase)
	return copy
