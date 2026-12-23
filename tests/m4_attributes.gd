extends "res://tests/m2_base.gd"

const Stats = preload("res://actors/attributes.gd")
const Journey = preload("res://m3/journey.gd")
const Abacus = preload("res://m3/abacus.gd")
const Brick = preload("res://m4/brick.gd")
const Shot = preload("res://m2/shot.gd")
const Beads = preload("res://m3/beads.gd")
const Arena = preload("res://m3/arena.gd")
const STEP := 1.0/60.0

func bounds(method: Callable, low: float, mid: float, high: float, fallback: float) -> void:
	var checks := [[low-1,low],[low,low],[mid,mid],[high,high],[high+1,high],[INF,fallback],[-INF,fallback],[NAN,fallback],[null,fallback],["bad",fallback]]
	verify(checks.all(func(pair): return is_equal_approx(method.call(pair[0]),pair[1])),str(method))

func numbers() -> void:
	bounds(Stats.walk,90,240,420,240)
	bounds(Stats.capacity,1,2,2,1)
	bounds(Stats.distance,48,96,144,96)
	bounds(Stats.refill,0.40,0.80,2,0.80)
	bounds(Stats.protection,0,0.12,0.14,0.12)
	bounds(Stats.factor,0,1,5,1)
	verify(Stats.interval(0.5,-1)==1 and Stats.interval(0.5,-0.5)==1 and Stats.interval(0.5,0)==0.5,"negative bonus floor")
	verify(Stats.interval(0.6,3)==Stats.interval(0.6,2) and Stats.interval(0.4,2)==0.15 and Stats.interval(8,0)==2,"speed and period caps")
	verify(Stats.interval(null,INF)==0.5 and Stats.interval(NAN,"bad")==0.5,"invalid rates")
	var cast := Shot.new(Abacus.new(),1,1)
	verify(cast.damage(1)==20 and cast.damage(0.001)==1 and cast.damage(1000)==9999 and cast.damage(0)==0 and cast.damage(-1)==0,"damage boundaries")
	cast.base = 0
	verify(cast.damage(2)==0 and Stats.segment(NAN)==0 and Stats.segment(INF)==0,"no phantom damage")
	for b in [Abacus.new(),Brick.new()]:
		var period: float = b.interval()
		b.talents = ["wrist"]
		verify(is_equal_approx(b.interval(),period/1.2) and not b.automatic(),"manual attack faster")
		b.equip("haste")
		verify(is_equal_approx(b.interval(),period/1.32) and "%.2f"%b.interval() in b.summary(1),"additive speed reflected in preview")
		if b is Brick:
			verify(is_equal_approx(b.charge_time(),0.38/1.32),"short wind-up")
			b.model = "stamp"
			verify(is_equal_approx(b.charge_time(),0.65/1.32),"long wind-up")
		b.talents = []
		verify(is_equal_approx(b.interval(),period/1.12),"unequip talent")
	profile("numeric bounds and rate stacking")

func records() -> void:
	var g := Journey.new(423,0)
	g.phase = "home"
	verify(not g.choose_talent("swift") and g.choose_model("double") and not g.choose_talent("unknown"),"weapon first, valid choices")
	g.build.slots = {"haste":1,"sharp":1,"guard":1,"balance":1,"siphon":1,"blast":1}
	verify(not g.choose_talent("coat") and g.build.slots.size()==6 and not g.build.automatic(),"independent of all six slots")
	g.route_version = g.Route.LEGACY
	g.prepare(1,false,true)
	g.phase = "draw"
	g.take_opening()
	g.depart(false,"")
	g.build.talents = ["coat"] # Existing 0.5.2 run
	g.build.shield = 22
	verify(g.enter("11") and g.build.shield==24 and not g.choose_talent("swift"),"cap and lock")
	var copy := Journey.new()
	var snap := g.snapshot()
	verify(copy.restore(snap) and copy.build.shield==24 and copy.build.talents==["coat"],"resume keeps talent")
	snap.stats.erase("talents")
	verify(copy.restore(snap) and copy.build.talents.is_empty() and copy.build.shield==24,"older saved run stays neutral")
	snap.stats.talent = "unknown"
	verify(not copy.restore(snap),"reject unknown talent")
	snap.stats.talent = "swift"
	snap.stats.shield = NAN
	verify(not copy.restore(snap),"reject invalid shield")
	snap.stats.shield = 99
	snap.stats.deal = "life"
	snap.hp = 999
	verify(copy.restore(snap) and copy.build.shield==24 and copy.hp==50,"clamp restored health and shield")
	snap.stats.shield = -20
	verify(copy.restore(snap) and copy.build.shield==0,"negative shield floor")
	g.build.shield = 2
	g.phase = "doors"
	g.trail = ["11","21"]
	var gate: String = g.exits().filter(func(id):return g.graph[id].kind=="pawn")[0]
	verify(g.enter(gate) and g.build.shield==2,"no coat in contract room")
	verify(g.offer("legs") and g.sign(true) and g.build.walk_speed()==0 and g.build.dash_capacity()==0,"contract overrides movement")
	verify(Stats.frozen("swift","legs") and Stats.frozen("stride","legs") and not Stats.frozen("coat","legs") and not Stats.frozen("wrist","legs"),"only movement talents stop")
	var forge: String = g.exits().filter(func(id):return g.graph[id].kind=="forge")[0]
	verify(g.enter(forge) and g.build.shield==8 and not g.enter(forge),"one shield grant per battle")
	profile("run boundaries and contract")

func mobility(p, b) -> void:
	b.talents = ["swift"]
	p.reset()
	p.position = Vector2(450,350)
	var start: Vector2 = p.position
	Input.action_press("move_right")
	Input.action_press("move_up")
	for i in 10:
		p._physics_process(STEP)
	verify(absf(start.distance_to(p.position)-48)<0.01,"diagonal is 288 pixels/sec")
	Input.action_release("move_up")
	start = p.position
	p.dash_requested = true
	for i in 10:
		p._physics_process(STEP)
	verify(absf(start.distance_to(p.position)-96)<0.01 and not p.can_dash(),"movement speed leaves dash distance unchanged")
	b.talents = ["stride"]
	p.reset()
	p.protected_time = 0.35
	p.dash_requested = true
	p._physics_process(STEP)
	verify(p.dash_stock==1 and is_equal_approx(p.protected_time,0.35-STEP),"one charge consumed, longer protection kept")
	for i in 14:
		p.dash_requested = true
		p._physics_process(STEP)
	verify(p.dash_stock==1 and p.dash_left<=0.00001,"too early, no buffered second input")
	p._physics_process(STEP)
	verify(p.dash_stock==1 and p.can_dash(),"15 ticks allow a new press")
	p.dash_requested = true
	p._physics_process(STEP)
	verify(p.dash_stock==0 and p.recharge<0.55,"second does not reset refill")
	for i in 32:
		p._physics_process(STEP)
	verify(p.dash_stock==1 and is_equal_approx(p.recharge,0.8),"first charge at 0.80 s")
	for i in 48:
		p._physics_process(STEP)
	verify(p.dash_stock==2 and p.recharge==0,"second charge at 1.60 s")
	p.dash_stock = 0
	p.recharge = 0.25
	p.refill_dash(5.0,2)
	verify(p.dash_stock==1 and p.recharge==0.8,"no multiple refills in a hitch")
	b.deal = "legs"
	start = p.position
	p.dash_requested = true
	p._physics_process(STEP)
	verify(p.position==start and p.dash_stock==0 and p.recharge==0.8 and not p.can_dash(),"rooted freezes recharge and movement")
	Input.action_release("move_right")
	b.deal = ""
	b.talents = ["swift"]
	p.reset()
	verify(p.dash_stock==1,"new loadout resets capacity")
	profile("movement, protection and two sequential charges")

func budgets(p, b, w, foes) -> void:
	b.talents = ["wrist"]
	b.model = "double"
	b.path = "fan"
	w.start(p,foes,b)
	verify(w.try_fire(p,Vector2.RIGHT) and not w.try_fire(p,Vector2.LEFT) and w.balls.size()==3 and w.queue.size()==3,"one cast with three scheduled primaries")
	for i in 5:
		w._physics_process(STEP)
	verify(w.balls.size()==3 and w.shots==1,"no early double")
	w._physics_process(STEP)
	verify(w.balls.size()==6 and w.shots==1 and w.queue.is_empty(),"double stays 0.10s")
	w.start(p,foes,b)
	var prior: int = w.serial
	w.balls.resize(251)
	verify(not w.try_fire(p,Vector2.RIGHT) and w.serial==prior and w.shots==0 and w.cooldown==0 and w.queue.is_empty(),"reject whole primary before spending")
	w.balls.resize(250)
	verify(w.try_fire(p,Vector2.RIGHT) and w.queue.size()+w.balls.size()==256,"accept exact primary cap")
	w.start(p,foes,b)
	w.balls.resize(160)
	var batch := Shot.new(b,1,w.epoch)
	w.schedule(batch,30,p.position,Vector2.RIGHT,"echo")
	verify(w.queue.is_empty() and batch.count==0 and w.try_fire(p,Vector2.RIGHT),"secondary leaves space for main")
	w.start(p,foes,b)
	for i in 65:
		w.schedule(Shot.new(b,i,w.epoch),6,p.position,Vector2.RIGHT,"main")
	verify(w.queue.size()==64 and not w.try_fire(p,Vector2.RIGHT) and w.shots==0,"queue ceiling without charge")
	w.clear()
	verify(w.queue.is_empty() and w.balls.is_empty() and not w.live,"no carry-over")
	profile("charge timing and forced excess")

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	numbers()
	records()
	var a := Arena.new()
	var p = preload("res://actors/Player.tscn").instantiate()
	var w := Beads.new()
	var foes := Node2D.new()
	for node in [a,p,w,foes]:
		root.add_child(node)
		node.set_physics_process(false)
	a.configure("court")
	w.arena = a
	var b := Abacus.new()
	p.loadout = b
	await physics_frame
	mobility(p,b)
	budgets(p,b,w,foes)
	for node in [a,p,w,foes]:
		node.free()
