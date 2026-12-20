extends "res://m2/session.gd"
## Five paid combat rooms, a choice of stop, then a separate closing fight.
const Route = preload("res://m3/route.gd")
const EXTRA_KEYS := ["number","graph","trail","easy","plain","stock","redeemed","storage"]
const PHASES := ["draw","redeem","fight","reward","replace","evolve","contract","sign","doors","market","tea","won","lost","abandoned"]
const END := ["won","lost","abandoned"]
var number := 0
var graph := {}
var trail := []
var easy := false
var plain := false
var stock := ""
var redeemed := false
var storage := ""

func prepare(serial: int, relaxed: bool, blank: bool) -> void:
	number = serial
	easy = relaxed
	plain = blank
	graph = Route.create(seed_id)
	if plain:
		opening = {"grade":0,"items":[]}

func snapshot() -> Dictionary:
	var data := super.snapshot()
	for key in EXTRA_KEYS:
		data[key] = get(key)
	for key in ["seed_id","open_state","reward_state"]:
		data[key] = str(data[key])
	return data.duplicate(true)

func valid_phase(value: String) -> bool:
	return value in PHASES

func restore(source: Dictionary) -> bool:
	if not source.has_all(EXTRA_KEYS) or source.get("phase") not in PHASES:
		return false
	if not source.graph is Dictionary or not Route.valid(source.graph) or not source.trail is Array:
		return false
	var options := ["11"]
	for id in source.trail:
		if id not in options:
			return false
		options = source.graph[id].doors
	if source.trail.is_empty() and source.phase not in ["draw","redeem","abandoned"]:
		return false
	var data := source.duplicate(true)
	# Godot parses JSON numbers as floats, while Array.has compares the exact type.
	if typeof(data.get("wave")) not in [TYPE_INT,TYPE_FLOAT] or int(data.wave)!=data.wave:
		return false
	data.wave = int(data.wave)
	if not data.get("opening") is Dictionary or not data.opening.has_all(["grade","items"]):
		return false
	data.opening.grade = int(data.opening.grade)
	for key in ["seed_id","open_state","reward_state"]:
		if not data.get(key) is String or not data[key].is_valid_int():
			return false
		data[key] = int(data[key])
	if not super.restore(data):
		return false
	for id in build.slots:
		build.slots[id] = int(build.slots[id])
	for key in EXTRA_KEYS:
		set(key,data[key])
	return true

func place() -> String:
	return "当铺" if trail.is_empty() else graph[trail.back()].place

func income() -> int:
	return 25 if place() in Route.ELITES else (0 if trail.size()==7 else 15)

func redraw() -> bool:
	return not plain and super.redraw()

func take_opening(single := "") -> bool:
	if not super.take_opening(single):
		return false
	phase = "redeem"
	return true

func depart(with_item: bool, held_item: String) -> bool:
	if phase!="redeem":
		return false
	if with_item:
		if held_item in Build.EXCLUSIVE or tickets<3 or not build.equip(held_item):
			return false
		tickets -= 3
		redeemed = true
	phase = "doors"
	return enter("11")

func enter(id: String) -> bool:
	if phase!="doors" or id not in (["11"] if trail.is_empty() else graph[trail.back()].doors):
		return false
	trail.append(id)
	links_note = ""
	wave = [1,2,3,3,4,5,5][trail.size()-1]
	match place():
		"夜市":
			phase = "market"
			replenish()
		"茶棚":
			phase = "tea"
		_:
			phase = "fight"
	return true

func clear_wave(current_hp: int, remaining: int, can_stand: bool) -> bool:
	if phase!="fight" or current_hp<=0:
		return false
	if trail.size()==7:
		hp = current_hp
		tickets += 2
		earned += 2
		phase = "won"
		return true
	return super.clear_wave(mini(build.max_hp(),current_hp+(10 if easy else 0)),remaining,can_stand)

func following() -> void:
	phase = "doors"

func replenish() -> void:
	var pool := build.slots.keys().filter(func(id): return build.eligible(id))
	if pool.size()>1:
		pool.erase(stock)
	stock = Build.take_random(pool,reward_rng) if pool else ""

func buy(id: String) -> bool:
	if phase!="market":
		return false
	match id:
		"heal":
			if build.coins<12 or hp>=build.max_hp():
				return false
			hp = mini(hp+20,build.max_hp())
			build.coins -= 12
		"upgrade":
			if build.coins<20 or stock=="" or not build.equip(stock):
				return false
			build.coins -= 20
			replenish()
		"refresh":
			if build.coins<8 or not build.slots.keys().any(func(k): return k!=stock and build.eligible(k)):
				return false
			build.coins -= 8
			replenish()
		_: return false
	return true

func leave_stop() -> bool:
	if phase not in ["market","tea"]:
		return false
	if phase=="tea":
		hp = mini(hp+12,build.max_hp())
		build.add_shield(4)
	stock = ""
	phase = "doors"
	return true

func keepable() -> Array:
	if phase not in ["won","lost"]:
		return []
	return build.slots.keys().filter(func(id): return id not in Build.EXCLUSIVE)

func settle(id: String) -> bool:
	if phase not in END or (id!="" and id not in keepable()):
		return false
	storage = id
	phase = "settled"
	return true
