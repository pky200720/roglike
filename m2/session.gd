extends RefCounted
## M2 only. A checkpoint holds the last decision or start of a wave, never live nodes.
const Build = preload("res://m2/build.gd")
const KEYS := ["seed_id","phase","opening","paid","tickets","earned","choices","wave","hp","pending","contracts","kills","hits","shots","time","damage","first_hurt","links_note","peak","wave_time","tallies"]
const STATS := ["slots","level","path","deal","shield","coins","rerolls","found","guard_count","legs_time","bell_cd","heal_cd"]
var build := Build.new()
var seed_id := 418
var opening_rng := RandomNumberGenerator.new()
var reward_rng := RandomNumberGenerator.new()
var phase := "draw"
var opening := {}
var paid := false
var tickets := 0
var earned := 0
var choices := []
var wave := 1
var hp := 100
var pending := ""
var contracts := []
var kills := 0
var hits := 0
var shots := 0
var peak := 0
var time := 0.0
var damage := 0
var first_hurt := -1.0
var links_note := ""
var wave_time := 0.0
var tallies := []

func _init(seed_value: int = 418, wallet: int = 0) -> void:
	seed_id = seed_value
	opening_rng.seed = seed_id
	reward_rng.seed = seed_id ^ 0x27f1
	tickets = wallet
	opening = Build.draw(opening_rng)

func snapshot() -> Dictionary:
	var data := {"schema":2,"open_state":opening_rng.state,"reward_state":reward_rng.state,"stats":{}}
	for key in KEYS:
		data[key] = get(key)
	for key in STATS:
		data.stats[key] = build.get(key)
	return data.duplicate(true)

func valid_phase(value: String) -> bool:
	return value in ["draw","fight","evolve","reward","replace","contract","sign"]

func restore(source: Dictionary) -> bool:
	if source.get("schema",0)!=2 or not source.has_all(KEYS) or not source.has_all(["stats","open_state","reward_state"]):
		return false
	var data := source.duplicate(true)
	if not data.stats is Dictionary or not data.stats.has_all(STATS) or not data.phase is String or not valid_phase(data.phase):
		return false
	if not data.stats.slots is Dictionary or data.stats.slots.size()>6 or data.wave not in [1,2,3,4,5]:
		return false
	for id in data.stats.slots:
		if id not in build.catalog() or data.stats.slots[id]<1 or data.stats.slots[id]>build.catalog()[id][1]:
			return false
	for key in KEYS:
		set(key,data[key])
	for key in STATS:
		build.set(key,data.stats[key])
	build.combos = Build.active(build.slots)
	opening_rng.seed = seed_id
	reward_rng.seed = seed_id ^ 0x27f1
	opening_rng.state = data.open_state
	reward_rng.state = data.reward_state
	return true

func redraw() -> bool:
	if phase!="draw" or paid or tickets<2:
		return false
	paid = true
	tickets -= 2
	opening = Build.draw(opening_rng)
	return true

func take_opening(single := "") -> bool:
	if phase!="draw" or (single!="" and not single in opening.items):
		return false
	for id in opening.items:
		if single=="" or single==id:
			build.equip(id)
	if build.slots.is_empty():
		build.rerolls = 1
	announce([])
	phase = "fight"
	return true

func clear_wave(current_hp: int, remaining: int, can_stand: bool) -> bool:
	if phase!="fight" or current_hp<=0:
		return false
	hp = current_hp
	build.coins += remaining
	tickets += 1
	earned += 1
	build.level = mini(build.level+1,6)
	tallies.append(snappedf(time-wave_time,0.01))
	wave_time = time
	if wave==3:
		contracts = ["legs","life"] if can_stand else ["life"]
		phase = "evolve"
	else:
		reward()
	return true

func evolve(id: String) -> bool:
	if phase!="evolve" or id not in ["fan","ledger"]:
		return false
	build.path = id
	reward()
	return true

func reward() -> void:
	choices = build.offers(reward_rng,wave==4)
	phase = "reward"

func reroll() -> bool:
	if phase!="reward" or build.rerolls<=0:
		return false
	build.rerolls -= 1
	var original := choices
	for attempt in 8:
		reward()
		if choices!=original:
			break
	return true

func choose(id: String) -> bool:
	if phase!="reward" or id not in choices:
		return false
	var before := build.combos.duplicate()
	match id:
		"heal": hp = mini(build.max_hp(),hp+20)
		"shield": build.add_shield(8)
		"cash": build.coins += 10
		_:
			if not build.eligible(id):
				return false
			if not build.has_room(id):
				pending = id
				phase = "replace"
				return true
			if not build.equip(id):
				return false
	announce(before)
	finish_reward()
	return true

func announce(before: Array) -> void:
	var added := build.combos.filter(func(c): return not c in before)
	var lost := before.filter(func(c): return not c in build.combos)
	links_note = ""
	if added:
		links_note = "天机已现 · "+"、".join(added)
		if added.size()==1:
			links_note += "    /    "+Build.EFFECTS[added[0]]
	if lost:
		links_note += "   失去 "+"、".join(lost)

func replace(out: String) -> bool:
	if phase!="replace":
		return false
	var before := build.combos.duplicate()
	if out=="":
		pending = ""
		phase = "reward"
		return true
	if not build.equip(pending,out):
		return false
	pending = ""
	announce(before)
	finish_reward()
	return true

func finish_reward() -> void:
	choices.clear()
	if wave==3:
		phase = "contract"
	else:
		following()

func offer(id: String) -> bool:
	if phase!="contract" or (not id.is_empty() and id not in contracts):
		return false
	if id=="":
		following()
	else:
		pending = id
		phase = "sign"
	return true

func sign(accept: bool) -> bool:
	if phase!="sign" or pending not in contracts or build.deal!="":
		return false
	if not accept:
		pending = ""
		phase = "contract"
		return true
	build.deal = pending
	hp = mini(hp,build.max_hp())
	pending = ""
	following()
	return true

func following() -> void:
	if wave==5:
		phase = "won"
		tickets += 2
		earned += 2
	else:
		wave += 1
		phase = "fight"

static func share(count: int, index: int) -> int:
	return floori(15.0/count)+int(index<15%count)
