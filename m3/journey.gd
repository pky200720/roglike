extends "res://m2/session.gd"
## Quality is stored as build.level (1..4). Only a smith can raise it after departure.
const Route = preload("res://m3/route.gd")
const Abacus = preload("res://m3/abacus.gd")
const EXTRA_KEYS := ["number","graph","trail","easy","plain","stock","redeemed","storage"]
const PHASES := ["draw","redeem","fight","reward","replace","style","legacy_style","forge","contract","sign","doors","market","tea","won","lost","abandoned"]
const END := ["won","lost","abandoned"]
var number := 0
var graph := {}
var trail := []
var easy := false
var plain := false
var stock := ""
var redeemed := false
var storage := ""
# Foot position at the clear event. Never turn a live fight into a mid-room save.
var cleared_at := Vector2.INF

func _init(seed_value: int = 418, wallet: int = 0) -> void:
	super(seed_value,wallet)
	build = Abacus.new()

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
	data.stats.model = build.model
	if cleared_at.is_finite():
		data.cleared_at = [cleared_at.x,cleared_at.y]
	for key in ["seed_id","open_state","reward_state"]:
		data[key] = str(data[key])
	return data.duplicate(true)

func valid_phase(value: String) -> bool:
	return value in PHASES

func restore(source: Dictionary) -> bool:
	if not source.has_all(EXTRA_KEYS) or not source.graph is Dictionary or not source.trail is Array:
		return false
	var data := source.duplicate(true)
	# Godot reads JSON numbers as floats. The base session compares wave as an int.
	if typeof(data.get("wave")) not in [TYPE_INT,TYPE_FLOAT] or int(data.wave)!=data.wave:
		return false
	data.wave = int(data.wave)
	if not data.get("opening") is Dictionary or not data.opening.get("items") is Array:
		return false
	if typeof(data.opening.get("grade")) not in [TYPE_INT,TYPE_FLOAT] or int(data.opening.grade) not in [0,1,2,3]:
		return false
	data.opening.grade = int(data.opening.grade)
	for key in ["seed_id","open_state","reward_state"]:
		if not data.get(key) is String or not data[key].is_valid_int():
			return false
		data[key] = int(data[key])
	# Version 0.4.0 used combat count as level. Never infer quality from earned traits.
	if not data.graph.has("00"):
		data.graph = Route.migrate(data)
		if not data.get("stats") is Dictionary or not data.stats.get("slots") is Dictionary:
			return false
		var retained: bool = data.opening.items.all(func(id): return data.stats.slots.has(id))
		data.stats.level = data.opening.grade+1 if retained else 1
		if data.phase=="evolve":
			data.phase = "legacy_style"
	elif data.graph.get("11") is Dictionary and not data.graph["11"].has("layout"):
		# 0.4.1 saved the forge screen immediately on entering the smithy.
		Route.assign_layouts(data.graph,data.seed_id)
		if data.phase=="forge":
			data.phase = "fight"
	if not Route.valid(data.graph) or data.phase not in PHASES:
		return false
	var options: Array = data.graph["00"].doors
	for id in data.trail:
		if id not in options:
			return false
		options = data.graph[id].doors
	if data.trail.is_empty() and data.phase not in ["draw","redeem","doors","abandoned"]:
		return false
	if not super.restore(data) or build.level<1 or build.level>4:
		return false
	build.model = data.stats.get("model","plain") if data.stats.get("model","plain") in build.MODELS else build.MODELS.keys()[0]
	cleared_at = Vector2.INF
	var feet = data.get("cleared_at")
	if feet is Array and feet.size()==2 and feet.all(func(n): return typeof(n) in [TYPE_INT,TYPE_FLOAT]):
		cleared_at = Vector2(feet[0],feet[1])
	for id in build.slots:
		build.slots[id] = int(build.slots[id])
	for key in EXTRA_KEYS:
		set(key,data[key])
	if phase=="forge" and (kind()!="forge" or build.level>=4):
		return false
	if phase in ["reward","replace"] and kind()!="trait":
		return false
	if trail.size()<3:
		Route.add_pawn_to_older_route(graph)
	adapt_forges()
	return true

func place() -> String:
	return "当铺" if trail.is_empty() else graph[trail.back()].place

func kind() -> String:
	return "home" if trail.is_empty() else graph[trail.back()].kind

func exits() -> Array:
	return graph["00" if trail.is_empty() else trail.back()].doors

func quality() -> String:
	return Build.GRADES[build.level-1]+"品"

func adapt_forges() -> void:
	if build.level<4:
		return
	for id in graph:
		if graph[id].kind=="forge" and int(id[0])>trail.size():
			var rest: bool = id[0] in ["1","2"]
			graph[id].kind = "tea" if rest else "coins"
			graph[id].place = "茶棚" if rest else "钱庄巷"

func prize(id: String) -> String:
	var node: Dictionary = graph[id]
	match node.kind:
		"coins": return "铜钱 × %d"%payout(node)
		"trait": return "武器特性 · 三选一"
		"style": return build.TOOL+"招式 · 二选一"
		"forge": return "锻造 · 升品 %d%%"%forge_odds()[0]
		"pawn": return "能力典当 · 自选契约"
		"market": return "夜市 · 铜钱换补给"
		"tea": return "休息 · 生命 +12  盾 +4"
	return "守关 · 当票 +2"

func payout(node: Dictionary) -> int:
	return (25 if node.place in Route.ELITES else 15)+5*build.rank("magnet")

func income() -> int:
	if kind()!="coins":
		return 0
	return payout(graph[trail.back()])

func reward() -> void:
	if kind()=="trait" and phase in ["reward","legacy_style"]:
		choices = build.trait_choices(reward_rng)
		phase = "reward"

func redraw() -> bool:
	return not plain and super.redraw()

func choose_model(id: String) -> bool:
	if phase!="draw" or id not in build.MODELS:
		return false
	build.model = id
	return true

func take_opening(single := "") -> bool:
	if not super.take_opening(single):
		return false
	build.level = int(opening.grade)+1 if single=="" else 1
	adapt_forges()
	phase = "redeem"
	return true

func depart(with_item: bool, held_item: String) -> bool:
	if phase!="redeem":
		return false
	if with_item:
		if held_item in build.PRIVATE_TRAITS or tickets<3 or not build.equip(held_item):
			return false
		tickets -= 3
		redeemed = true
	following()
	return true

func enter(id: String) -> bool:
	if phase!="doors" or id not in exits():
		return false
	cleared_at = Vector2.INF
	trail.append(id)
	links_note = ""
	wave = [1,2,3,4,4,5,5][trail.size()-1]
	match kind():
		"market","tea":
			phase = kind()
		"pawn":
			contracts = ["legs","life"] if Route.safe_for_legs(graph,trail.size()) else ["life"]
			phase = "contract"
		_:
			phase = "fight"
	return true

func clear_wave(current_hp: int, _remaining: int, _can_stand: bool) -> bool:
	if phase!="fight" or current_hp<=0:
		return false
	hp = current_hp
	tallies.append(snappedf(time-wave_time,0.01))
	wave_time = time
	if kind()=="guard":
		tickets += 2
		earned += 2
		phase = "won"
		return true
	tickets += 1
	earned += 1
	if easy:
		hp = mini(build.max_hp(),hp+10)
	match kind():
		"coins":
			build.coins += income()
			finish_reward()
		"trait":
			phase = "reward"
			reward()
		"forge": phase = "forge"
		"style": phase = "style"
	return true

func select_style(id: String) -> bool:
	if phase not in ["style","legacy_style"] or id not in build.STYLES:
		return false
	build.path = id
	if phase=="legacy_style":
		reward()
	else:
		finish_reward()
	return true

func finish_reward() -> void:
	choices.clear()
	following()

func following() -> void:
	phase = "doors"

# Percentages are ordered as promotion, unchanged, demotion.
const SMITH := [[85,15,0],[70,20,10],[55,25,20],[0,100,0]]

func forge_odds() -> Array:
	return SMITH[build.level-1]

func forge_delta(roll: int) -> int:
	var odds := forge_odds()
	if roll<odds[0]:
		return 1
	return 0 if roll<odds[0]+odds[1] else -1

func forge(accept := true) -> bool:
	if phase!="forge" or kind()!="forge" or build.level>=4:
		return false
	var node: Dictionary = graph[trail.back()]
	if node.has("smith_result"):
		return false
	var outcome := "放弃锻造"
	if accept:
		# Same run and doorway always produce the same draw, independent of reward rerolls.
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_id ^ (int(trail.back())*0x51c7)
		var change := forge_delta(rng.randi_range(0,99))
		outcome = ["降品","品质不变","升品"][change+1]+"    "+quality()
		build.level += change
		if change:
			outcome += " → "+quality()
		adapt_forges()
	node.smith_result = outcome
	finish_reward()
	return true

func buy(id: String) -> bool:
	if phase!="market":
		return false
	match id:
		"heal":
			if build.coins<12 or hp>=build.max_hp():
				return false
			hp = mini(hp+20,build.max_hp())
			build.coins -= 12
		"shield":
			if build.coins<12 or build.shield>=24:
				return false
			build.add_shield(8)
			build.coins -= 12
		"reroll":
			if build.coins<20 or build.rerolls>0:
				return false
			build.rerolls = 1
			build.coins -= 20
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
	return build.slots.keys().filter(func(id): return id not in build.PRIVATE_TRAITS)

func settle(id: String) -> bool:
	if phase not in END or (id!="" and id not in keepable()):
		return false
	storage = id
	phase = "settled"
	return true
