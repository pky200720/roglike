extends "res://tests/m2_base.gd"
## Same deterministic targets and clock on both sides of the attribute change.
const Arena = preload("res://m3/arena.gd")
const Foe = preload("res://actors/Foe.tscn")
const Beads = preload("res://m3/beads.gd")
const Player = preload("res://actors/Player.tscn")
const ROOMS := 30
const STEPS := 1200

class FastAbacus extends "res://m3/abacus.gd":
	func interval() -> float:
		return Traits.interval(PERIOD[level-1],2.0)

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	var a := Arena.new()
	var p = Player.instantiate()
	var w := Beads.new()
	var foes := Node2D.new()
	for node in [a,p,w,foes]:
		root.add_child(node)
		node.set_physics_process(false)
	a.configure("court")
	w.arena = a
	p.dashed.connect(w.dash_burst)
	for i in 6:
		var f = Foe.instantiate()
		f.setup(p,false,i+1,Vector2(790+(i%2)*80,360+(i/2-1)*65))
		foes.add_child(f)
		f.set_physics_process(false)
	for moving in [false,true]:
		var prior := []
		for enabled in [false,true]:
			var stats := FastAbacus.new()
			stats.level = 4
			stats.model = "double"
			stats.talents = ["stride","spark","pace"] if moving else ["count","drum","vault"]
			stats.path = "fan"
			stats.slots = {"split":1,"echo":1,"sharp":3,"pierce":2,"haste":3,"blast":1}
			stats.combos = stats.active(stats.slots)
			p.loadout = stats
			w.effects = enabled
			w.reset_metrics()
			var samples := PackedInt64Array()
			var cap := 0
			var memory := 0
			var clean := true
			for j in ROOMS:
				p.reset()
				for f in foes.get_children():
					f.hp = 10000000
				w.start(p,foes,stats)
				for i in STEPS:
					await physics_frame
					if moving and i%48==0:
						var up := (i/48)%2==0
						Input.action_release("move_down" if up else "move_up")
						Input.action_press("move_up" if up else "move_down")
						p.dash_requested = true
					var begin := Time.get_ticks_usec()
					p._physics_process(1.0/60)
					w.try_fire(p,p.position.direction_to(Vector2(790,360)))
					w._physics_process(1.0/60)
					samples.append(Time.get_ticks_usec()-begin)
					cap = maxi(cap,w.balls.size()+w.queue.size())
					if i%120==0:
						memory = maxi(memory,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
				w.clear()
				clean = clean and not w.balls and not w.queue and not w.rings and not w.stamps
				Input.action_release("move_up")
				Input.action_release("move_down")
			samples.sort()
			var counts := [w.manual,w.damage_total,w.denied]
			verify(w.manual>0 and w.damage_total>0 and cap<=256 and w.queue_peak<=64 and clean,"active and bounded")
			if enabled:
				verify(prior==counts,"identical with ornaments")
			prior = counts
			print("LOAD moving=",moving," effects=",enabled," steps=",samples.size()," p95_us=",samples[samples.size()*95/100]," p99_us=",samples[samples.size()*99/100]," combined=",cap," live=",w.peak," queue=",w.queue_peak," casts/damage/denied=",counts," memory=",memory)
	for node in [a,p,w,foes]:
		node.free()
