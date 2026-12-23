extends "res://tests/m2_base.gd"
## Matched 30-second windows on the same stationary, high-health captain.
const WHITE := ["E025","E026","E028","E031","E032","E033"]

func window(model: String, full: bool) -> void:
	var heavy := model=="stamp"
	var w = preload("res://m4/hammer.gd").new() if heavy else preload("res://m3/beads.gd").new()
	var b = preload("res://m4/brick.gd").new() if heavy else preload("res://m3/abacus.gd").new()
	var a := preload("res://m3/arena.gd").new()
	var p = preload("res://actors/Player.tscn").instantiate()
	var foes := Node2D.new()
	var captain = preload("res://actors/Foe.tscn").instantiate()
	for node in [a,p,w,foes]:
		root.add_child(node)
		node.set_physics_process(false)
	a.configure("court")
	w.arena = a
	b.model = model
	b.charms.worn = WHITE.duplicate() if full else ["E025"]
	b.charms.receipts.resize(9)
	p.reset()
	p.loadout = b
	p.position = Vector2(410,180)
	captain.setup(p,false,1,Vector2(590,180))
	foes.add_child(captain)
	captain.set_physics_process(false)
	captain.hp = 1000000
	captain.role = "captain"
	w.start(p,foes,b)
	var samples := []
	var lethal := 0
	for i in 1800:
		var start := Time.get_ticks_usec()
		if heavy:
			if w.charge_at(captain.position) and w.windup>=1:
				w.release_at(captain.position)
		else:
			w.try_fire(p,Vector2.RIGHT)
		w._physics_process(1.0/60)
		samples.append(Time.get_ticks_usec()-start)
		if lethal==0 and w.damage_total>=540:
			lethal = i+1
	samples.sort()
	verify(w.valid_casts>0 and w.bamboo_hits==floori(w.valid_casts/3.0) and w.damage_total==1000000-captain.hp,"single victim and one count per attack")
	print("WINDOW ",model," six=",full," valid=",w.valid_casts," bamboo=",w.bamboo_hits," damage=",w.damage_total," frames_to_540=",lethal," taken=",100-p.hp," p95/p99_us=",samples[1710],"/",samples[1782])
	for node in [w,foes,p,a]:
		node.free()

func run() -> void:
	for model in ["plain","double","stamp"]:
		window(model,false)
		window(model,true)
