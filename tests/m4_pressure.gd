extends "res://tests/m3_flow.gd"
## Two equally funded guard-room fixtures use the same route, movement and aim.
const Trip = preload("res://m3/journey.gd")
const Combat = preload("res://m3/combat.gd")
const Bricks = preload("res://m4/brick.gd")
const Shot = preload("res://m2/shot.gd")
const Hammer = preload("res://m4/hammer.gd")
const Enemy = preload("res://actors/Foe.tscn")
const Abacus = preload("res://m3/abacus.gd")
const Yard = preload("res://m3/arena.gd")
const Player = preload("res://actors/Player.tscn")
const MOVES := ["move_right","move_down","move_left","move_up"]

func rewards() -> void:
	var valid := true
	var seen := {}
	for seed_id in range(1,121):
		for stats in [Abacus.new(),Bricks.new()]:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_id
			if seed_id%2==0:
				stats.deal = "legs"
			for k in 3:
				var offers: Array = stats.Traits.offers(stats,rng)
				valid = valid and offers.size()==3
				for id in offers:
					seen[id] = true
					valid = valid and offers.count(id)==1 and id not in stats.talents and stats.Traits.available(id,stats.TOOL) and not stats.Traits.frozen(id,stats.deal)
				stats.talents.append(offers[k])
	verify(valid and seen.size()==11,"three distinct affordable offers, family restrictions and legs")
	var g := Trip.new(423)
	g.route_version = g.Route.LEGACY
	g.prepare(1,false,true)
	g.take_opening()
	g.depart(false,"")
	for kind in ["talent","coins","style","talent","market","talent"]:
		var gate = g.exits().filter(func(id):return g.graph[id].kind==kind)[0]
		g.enter(gate)
		if kind=="market":
			g.leave_stop()
			continue
		verify(g.phase=="fight" and not g.choose_talent("wrist"),"locked until clear")
		g.clear_wave(100,0,true)
		if kind=="style":
			g.select_style("fan")
		if kind!="talent":
			continue
		var saved: Dictionary = JSON.parse_string(JSON.stringify(g.snapshot()))
		var copy := Trip.new()
		verify(copy.restore(saved) and copy.choices==g.choices and copy.phase=="talent","pending offer survives save")
		saved.choices[2]="kiln"
		verify(not Trip.new().restore(saved),"reject wrong school")
		var pick := str(g.choices[0])
		verify(g.choose_talent(pick) and not g.choose_talent(pick) and g.phase=="doors","claimed once")
	verify(g.build.talents.size()==3 and g.build.slots.is_empty(),"stack independently")
	var old := g.snapshot()
	old.stats.erase("talents")
	old.stats.talent="stride"
	var loaded := Trip.new()
	verify(loaded.restore(old) and loaded.build.dash_capacity()==2,"legacy choice")
	old.stats.talents=["stride","stride"]
	verify(not Trip.new().restore(old),"reject duplicate talents")
	verify(Abacus.new().catalog().has_all(["ward","finish","ricochet","borer"]) and not Abacus.new().eligible("quake") and not Bricks.new().eligible("borer"),"catalog isolation")
	for i in range(2,8):
		verify(Combat.damage(i,false)>Combat.damage(i-1,false) and Combat.health(i,"porter",false)>Combat.health(i-1,"porter",false) and g.Route.ENEMIES[i-1]<=36 and g.Route.ENEMIES[i-1]>g.Route.ENEMIES[i-2],"rising threat")
	profile("drafts, progression and saves")

func mechanics() -> void:
	var p = Player.instantiate()
	var arena := Yard.new()
	var group := Node2D.new()
	var w := Hammer.new()
	for node in [p,arena,group,w]:
		root.add_child(node)
		node.set_physics_process(false)
	arena.configure("court")
	p.reset()
	p.position = Vector2(550,500)
	w.arena = arena
	var b := Bricks.new()
	p.loadout = b
	b.model = "stamp"
	b.talents = ["spark","kiln","quarry"]
	b.slots = {"quake":1,"hammering":1,"ward":1}
	w.start(p,group,b)
	var e = Enemy.instantiate()
	e.setup(p,false,1,p.position+Vector2.RIGHT*110)
	group.add_child(e)
	e.arena = arena
	e.hp = 5000
	e.max_hp = 5000
	e.set_physics_process(false)
	w.dash_burst(p.position,Vector2.RIGHT)
	w.dash_burst(p.position,Vector2.RIGHT)
	verify(e.hp==4949,"dash burst once within cooldown")
	w.charge_at(e.position)
	for i in 40:
		w._physics_process(1.0/60)
	w.release_at(e.position)
	for i in 6:
		w._physics_process(1.0/60)
	verify(b.shield==3 and e.hp==4949-155,"full center + kiln")
	for i in 24:
		w._physics_process(1.0/60)
	verify(e.hp==4949-155-50 and b.shield==3,"quake cannot duplicate shield")
	w.charge_at(e.position)
	for i in 32:
		w._physics_process(1.0/60)
	verify(w.windup==1,"kiln acceleration")
	w.release_at(e.position)
	verify(is_equal_approx(w.falls.back().b.base,32*1.45*1.8),"ward and every other full charge")
	w.clear()
	var ab := Abacus.new()
	ab.talents = ["count","pace","drum"]
	ab.mileage = 180
	ab.equip("borer")
	var shot := Shot.new(ab,12,1)
	ab.prepare_cast(shot,12)
	shot.commit(ab,12)
	verify(shot.ranks.pierce==3 and shot.drum and ab.mileage==0 and is_equal_approx(shot.base,68.4),"twelfth cast stacks count, movement, drill and drum")
	ab.talents = ["vault"]
	ab.slots = {"finish":1,"ricochet":1}
	var beads := preload("res://m3/beads.gd").new()
	root.add_child(beads)
	beads.set_physics_process(false)
	beads.arena = arena
	beads.start(p,group,ab)
	p.loadout = ab
	beads.try_fire(p,Vector2.LEFT)
	beads.recall()
	for i in 32:
		beads._physics_process(1.0/60)
	verify(ab.shield==0,"missed recall cannot farm vault")
	e.hp=1800
	var nearby = Enemy.instantiate()
	nearby.setup(p,false,2,e.position+Vector2(0,80))
	group.add_child(nearby)
	nearby.set_physics_process(false)
	beads.try_fire(p,Vector2.RIGHT)
	for i in 31:
		beads._physics_process(1.0/60)
	verify(ab.shield==1 and e.hp==1760 and nearby.hp==43,"execute and one non-recursive ricochet, vault after a hit")
	beads.free()
	ab.equip("siphon")
	ab.heals_left = 5
	var hp := 40
	for i in 10:
		ab.advance(3)
		hp = ab.regenerate(hp)
	verify(hp==50 and ab.heals_left==0,"ordinary room healing budget")
	p.loadout=null # Resolve unshielded enemy damage independently of kiln.
	e.role="spear"
	e.prime()
	var origin: Vector2 = p.position
	p.position.y += 48
	e.strike(120)
	verify(p.hp==100,"can sidestep thrust")
	p.position = origin
	e.prime()
	e.strike(110)
	verify(p.hp==92,"spear uses locked lane")
	p.protected_time=0
	e.role="fan"
	e.prime()
	verify(e.rays.size()==3,"fan warnings")
	e.role="captain"
	e.attacks=0
	e.prime()
	p.position.y+=120
	e.strike(165)
	verify(p.hp==92,"can evade a locked seal")
	e.prime()
	var emitted := []
	e.fire.connect(func(_at,dir):emitted.append(dir))
	e.strike(165)
	verify(emitted==e.rays and emitted.size()==10,"captain fires precisely the announced rays")
	for node in [w,group,p,arena]:
		node.free()
	profile("skills, counters, warnings")

func guard(strong: bool) -> Dictionary:
	var g := Trip.new(423)
	g.route_version = g.Route.LEGACY
	g.prepare(1,false,true)
	g.take_opening()
	g.depart(false,"")
	for kind in ["talent","trait","style","forge","trait","talent"]:
		var id: String = g.exits().filter(func(key):return g.graph[key].kind==kind)[0]
		g.trail.append(id)
	g.build.level = 2
	g.build.path = "fan"
	g.build.talents = ["pace","vault"] if strong else ["stride","coat"]
	g.build.equip("ricochet" if strong else "magnet")
	g.build.equip("ward" if strong else "haste")
	room.game = g
	g.enter("71")
	room.transition()
	var peak_bolts := 0
	var peak_living := 0
	var captains := {}
	var roles := {}
	var pictured := false
	for tick in 11000:
		if g.phase!="fight":
			break
		if tick%96==0:
			Input.action_press(MOVES[floori(tick/96.0)%4])
		if tick%96==80:
			Input.action_release(MOVES[floori(tick/96.0)%4])
		aim()
		peak_living=maxi(peak_living,room.fight.living)
		peak_bolts=maxi(peak_bolts,room.fight.bolts.get_child_count())
		for foe in room.fight.foes.get_children():
			roles[foe.role] = true
			if foe.role=="captain":
				captains[foe.number]=true
				if pictures and strong and not pictured and foe.state==foe.State.WINDUP and foe.timer<0.52:
					pictured=true
					await capture("captain")
		var began := Time.get_ticks_usec()
		await physics_frame
		frames.append(Time.get_ticks_usec()-began)
		heap_peak = maxi(heap_peak,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
	for action in MOVES:
		Input.action_release(action)
	print("GUARD strong=",strong," outcome=",g.phase," hp=",g.hp," kills=",g.kills," damage=",g.damage," shots=",g.shots," seconds=",snappedf(g.time,0.1)," actors=",peak_living," bolts=",peak_bolts," roles=",roles)
	verify(peak_living<=10 and peak_bolts<=64 and room.weapon.denied==0 and g.phase in ["won","lost"],"bounded fight")
	if strong:
		verify(captains.size()==1 and roles.size()==5 and g.kills==36 and g.phase=="won","combined build defeats the captain")
	return {"kills":g.kills,"hp":g.hp,"phase":g.phase}

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	pictures = OS.get_cmdline_user_args().has("--pictures")
	root.content_scale_size = Vector2i(1280,720)
	rewards()
	mechanics()
	counter = root.get_node("Counter")
	verify(not counter.disk,"no disk access")
	change_scene_to_file("res://m3/Run.tscn")
	await scene_changed
	room = current_scene
	if pictures:
		root.focus_exited.disconnect(room._lost_focus)
	await ticks(10)
	counter.profile.active=1
	var basic := await guard(false)
	var combined := await guard(true)
	verify(basic.kills<combined.kills or basic.hp<combined.hp,"reward synergies improve identical inputs")
	frames.sort()
	print("PERF samples=",frames.size()," p95_us=",frames[floori(frames.size()*0.95)]," max_us=",frames[-1]," heap=",heap_peak)
	room.pause_screen.back()
	await scene_changed
	await ticks(25)
