extends "res://m2/session.gd"
## Quality is stored as build.level (1..4). Only a smith can raise it after departure.
const Route = preload("res://m3/route.gd")
const Abacus = preload("res://m3/abacus.gd")
const Smith = preload("res://m3/smith.gd")
const Charms = preload("res://m3/charms.gd")
var trial := ""
var materials := 0
const EXTRA_KEYS := ["number","graph","trail","easy","plain","stock","redeemed","storage"]
const PHASES := ["charm","draw","ready","redeem","fight","talent","reward","replace","style","legacy_style","forge","contract","sign","doors","market","tea","won","lost","abandoned"]
const END := ["won","lost","abandoned"]
var route_version := Route.CURRENT
var number := 0
var graph := {}
var trail := []
var easy := false
var plain := false
var model_chosen := false
var stock := ""
var redeemed := false
var storage := ""
# Foot position at the clear event. Never turn a live fight into a mid-room save.
var cleared_at := Vector2.INF

func _init(seed_value: int = 418, wallet: int = 0) -> void:
	super(seed_value,wallet)
	build = Abacus.new()
	opening_rng.seed = seed_id
	opening = build.roll(opening_rng)

func prepare(serial: int, relaxed: bool, blank: bool) -> void:
	number = serial
	easy = relaxed
	plain = blank
	build.charms.run_seed = seed_id
	graph = Route.create(seed_id) if route_version==Route.CURRENT else Route.create_legacy(seed_id)
	if plain:
		opening = {"grade":0,"items":[]}

func snapshot() -> Dictionary:
	var data := super.snapshot()
	for key in EXTRA_KEYS:
		data[key] = get(key)
	data.route_version = route_version
	if materials:
		data.materials = materials
	if phase=="fight" and trial!="":
		data.trial = trial
	if phase=="forge" or data.has("trial"):
		data.smith_heals = build.heals_left
	if route_version==Route.CURRENT:
		data.charms = build.charms.snapshot()
	data.stats.model = build.model
	data.stats.talents = build.talents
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
	var version = data.get("route_version",Route.LEGACY)
	if version!=Route.CURRENT and version!=Route.LEGACY:
		return false
	route_version = int(version)
	if route_version==Route.CURRENT and (not data.graph.get("00") is Dictionary or not data.graph["00"].has("room")):
		return false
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
	elif route_version==Route.LEGACY and data.graph.get("11") is Dictionary and not data.graph["11"].has("layout"):
		# 0.4.1 saved the forge screen immediately on entering the smithy.
		Route.assign_layouts(data.graph,data.seed_id)
		if data.phase=="forge":
			data.phase = "fight"
	if not Route.valid(data.graph) or data.phase not in PHASES:
		return false
	if data.graph["00"].has("room")!=(route_version==Route.CURRENT):
		return false
	if route_version==Route.CURRENT:
		for node in data.graph.values():
			node.chapter = int(node.chapter)
			node.room = int(node.room)
	var options: Array = data.graph["00"].doors
	for id in data.trail:
		if id not in options:
			return false
		options = data.graph[id].doors
	if data.trail.is_empty() and data.phase not in ["draw","ready","redeem","doors","abandoned"]:
		return false
	if data.phase=="ready" and not data.trail.is_empty():
		return false
	if not data.get("stats") is Dictionary or not data.stats.get("slots") is Dictionary:
		return false
	var legacy = data.stats.get("talent","")
	var learned = data.stats.get("talents",[] if legacy=="" else [legacy])
	if not learned is Array or learned.size()>3 or not learned.all(func(id):
		return id is String and build.Traits.available(id,build.TOOL) and learned.count(id)==1):
		return false
	if data.phase=="talent":
		if data.graph[data.trail.back()].kind!="talent" or learned.size()>=3:
			return false
		var picks = data.get("choices")
		if not picks is Array or picks.size()!=3 or not picks.all(func(id):
			return id is String and build.Traits.available(id,build.TOOL) and id not in learned and picks.count(id)==1):
			return false
	for value in [data.get("hp"),data.stats.get("shield"),data.stats.get("level")]+data.stats.slots.values():
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(value) or value!=floor(value):
			return false
	if data.stats.get("deal") not in ["","life","legs"] or data.stats.level<1 or data.stats.level>4:
		return false
	data.hp = clampi(int(data.hp),0,50 if data.stats.deal=="life" else 100)
	data.stats.shield = clampi(int(data.stats.shield),0,build.Traits.MAX_SHIELD)
	if not data.get("choices") is Array or not super.restore(data):
		return false
	build.talents = learned
	build.model = data.stats.get("model","plain") if data.stats.get("model","plain") in build.MODELS else build.MODELS.keys()[0]
	cleared_at = Vector2.INF
	var feet = data.get("cleared_at")
	if feet is Array and feet.size()==2 and feet.all(func(n): return typeof(n) in [TYPE_INT,TYPE_FLOAT]):
		cleared_at = Vector2(feet[0],feet[1])
	for id in build.slots:
		build.slots[id] = int(build.slots[id])
	for key in EXTRA_KEYS:
		set(key,data[key])
	if not valid_smith(data):
		return false
	build.charms = Charms.new()
	if route_version==Route.CURRENT:
		if phase in ["contract","sign","legacy_style","market","tea"] or build.deal!="" or contracts:
			return false
		if not data.get("charms") is Dictionary:
			return false
		if kind()=="guard" and phase not in ["fight","charm","won","lost","abandoned"]:
			return false
		if phase=="won" and kind()!="guard":
			return false
		build.charms.run_seed = seed_id
		if not build.charms.restore(data.charms,graph,trail,phase):
			return false
		if phase=="charm" and (kind() not in ["guard","charm"] or choices!=build.charms.offers(kind()=="guard")):
			return false
		if phase not in ["talent","reward","replace","charm"] and choices:
			return false
	elif phase=="charm":
		return false
	elif trail.size()<3:
		Route.add_pawn_to_older_route(graph)
	adapt_forges()
	return true

func room_count() -> int:
	return 10 if route_version==Route.CURRENT else 7

func depth() -> int:
	return 0 if not trail else Route.depth(trail.back(),graph[trail.back()])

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
		if graph[id].kind=="forge" and Route.depth(id,graph[id])>depth():
			if route_version==Route.CURRENT:
				graph[id].kind = "trait"
				graph[id].place = "兵器坊"
				continue
			var rest: bool = Route.depth(id,graph[id])<=2
			graph[id].kind = "tea" if rest else "coins"
			graph[id].place = "茶棚" if rest else "钱庄巷"

func prize(id: String) -> String:
	var node: Dictionary = graph[id]
	match node.kind:
		"charm":
			var left: int = build.charms.ORDINARY.size()-build.charms.worn.size()-build.charms.spare.size()
			return "饰品 · 三选一" if left>=3 else ("饰品 · 二选一" if left==2 else "饰品 · 余一件")
		"coins": return "铜钱 × %d"%payout(node)
		"talent": return "掌柜能力 · 三选一"
		"trait": return "武器特性 · 三选一"
		"style": return build.TOOL+"招式 · 二选一"
		"forge":
			match smith_offer(id):
				Smith.GREEN: return "精炼 / 直升绿品"
				Smith.ELITE: return "精炼 / 胜精英升蓝"
				Smith.KILN: return "精炼 / 守炉升紫"
				Smith.GOLD: return "精炼 / 试炼升金"
			return "铁匠铺 · 稳定精炼"
		"pawn": return "能力典当 · 自选契约"
		"market": return "夜市 · 铜钱换补给"
		"tea": return "休息 · 生命 +12  盾 +4"
	return "蓝品饰品 · 三选一" if route_version==Route.CURRENT else "镇街统领 · 当票 +2"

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
	if phase!="draw" or paid or tickets<2 or plain:
		return false
	paid = true
	tickets -= 2
	opening = build.roll(opening_rng)
	return true

func choose_model(id: String) -> bool:
	if phase not in ["home","draw"] or id not in build.MODELS:
		return false
	build.model = id
	model_chosen = true
	return true

func choose_talent(id: String) -> bool:
	if phase!="talent" or kind()!="talent" or id not in choices or id in build.talents or build.talents.size()>=3:
		return false
	build.talents.append(id)
	finish_reward()
	return true

func equip_draw(single := "") -> bool:
	if not take_opening(single):
		return false
	phase = "ready"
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
	# M2 still serializes its five combat bands. Route depth is independent.
	wave = [1,2,3,4,4,5,5,5,5,5][depth()-1]
	match kind():
		"market","tea":
			phase = kind()
		"pawn":
			contracts = ["legs","life"] if Route.safe_for_legs(graph,trail.size()) else ["life"]
			phase = "contract"
		_:
			# The saved entry snapshot includes this grant. Resume and retry
			# only restore it, never call enter a second time.
			build.charms.begin_room()
			if "coat" in build.talents:
				build.add_shield(6)
			phase = "fight"
	return true

func clear_wave(current_hp: int, remaining: int, _can_stand: bool) -> bool:
	if phase!="fight" or trial!="" or current_hp<=0 or remaining>0:
		return false
	hp = current_hp
	tallies.append(snappedf(time-wave_time,0.01))
	wave_time = time
	if kind()=="guard":
		if route_version==Route.CURRENT:
			choices = build.charms.offers(true)
			phase = "charm"
		else:
			complete_guard()
		return true
	tickets += 1
	earned += 1
	if easy:
		hp = mini(build.max_hp(),hp+10)
		build.charms.healed(build,current_hp,hp)
	match kind():
		"charm":
			choices = build.charms.offers(false)
			phase = "charm"
		"coins":
			build.coins += income()
			finish_reward()
		"talent":
			phase = "talent"
			choices = build.Traits.offers(build,reward_rng)
		"trait":
			phase = "reward"
			reward()
		"forge": phase = "forge"
		"style": phase = "style"
	return true

func complete_guard() -> void:
	if route_version==Route.CURRENT:
		materials += 1
	tickets += 2
	earned += 2
	phase = "won"

func change_kit(id: String, other: String) -> bool:
	return phase=="doors" and route_version==Route.CURRENT and build.charms.exchange(id,other)

func choose_charm(id: String, out := "", to := "wear") -> bool:
	if phase!="charm" or id not in choices or kind() not in ["charm","guard"]:
		return false
	if not build.charms.claim(trail.back(),kind()=="guard",id,out,to):
		return false
	choices.clear()
	if kind()=="guard":
		complete_guard()
	else:
		following()
	return true

func choose(id: String) -> bool:
	var before := hp
	var picked := super.choose(id)
	if picked and kind()=="forge" and phase=="doors":
		record_refinement(id)
	if picked and id=="heal":
		build.charms.healed(build,before,hp)
	return picked

func replace(out: String) -> bool:
	var id := pending
	var changed := super.replace(out)
	if changed and out!="" and kind()=="forge":
		record_refinement(id)
	return changed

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

func smith_offer(id: String) -> String:
	# Later catalogue tiers have rules but no playable stats in chapter one.
	if build.level>=build.POWER.size():
		return ""
	var node: Dictionary = graph[id]
	return Smith.offer(build.level,int(node.get("chapter",1)),int(node.get("room",Route.depth(id,node))),materials)

func refinable() -> Array:
	return build.slots.keys().filter(build.eligible)

func valid_smith(data: Dictionary) -> bool:
	if not data.get("trial","") is String:
		return false
	trial = data.get("trial","")
	if data.has("materials") and not Charms.bounded(data.materials,3):
		return false
	materials = int(data.get("materials",0))
	if trial!="" and (phase!="fight" or kind()!="forge" or trial not in [Smith.ELITE,Smith.KILN] or trial!=smith_offer(trail.back())):
		return false
	if kind()=="forge" and phase in ["fight","forge"]:
		var current: Dictionary = graph[trail.back()]
		if current.has("smith_result") or current.has("smith_path"):
			return false
		if phase=="fight" and (trial!="")!=data.has("smith_heals"):
			return false
	if phase=="forge" or trial!="":
		if kind()!="forge":
			return false
		var left = data.get("smith_heals",-1 if easy else 5)
		if left!=-1 and not Charms.bounded(left,5):
			return false
		build.heals_left = int(left)
	if phase not in ["reward","replace"]:
		return true
	if kind()!="forge":
		return kind()=="trait"
	var node: Dictionary = graph[trail.back()]
	if node.get("smith_path") not in ["refine","broken"] or node.has("smith_result"):
		return false
	if node.smith_path=="broken" and smith_offer(trail.back())!=Smith.KILN:
		return false
	var owned := refinable()
	if owned:
		return phase=="reward" and choices==owned
	if choices.size()!=3 or not choices.all(func(id): return id is String and build.eligible(id) and choices.count(id)==1):
		return false
	return phase=="reward" or (pending in choices and not build.has_room(pending))

func reroll() -> bool:
	return kind()!="forge" and super.reroll()

func begin_refinement(broken: bool) -> void:
	graph[trail.back()].smith_path = "broken" if broken else "refine"
	choices = refinable()
	if not choices:
		choices = build.trait_choices(reward_rng)
	phase = "reward"

func record_refinement(id: String) -> void:
	var node: Dictionary = graph[trail.back()]
	var prefix := "炉火熄灭，保底精炼" if node.smith_path=="broken" else "精炼"
	node.smith_result = "%s · %s ×%d"%[prefix,build.catalog()[id][0],build.rank(id)]

func resolve_smith(method: String, intact: bool) -> void:
	var next := Smith.result(build.level,method,true,intact)
	if next==build.level:
		begin_refinement(true)
		return
	var old := quality()
	build.level = next
	graph[trail.back()].smith_result = "锻造成功    "+old+" → "+quality()
	adapt_forges()
	finish_reward()

func forge(promote_weapon := true) -> bool:
	if phase!="forge" or kind()!="forge" or graph[trail.back()].has("smith_result"):
		return false
	if not promote_weapon:
		begin_refinement(false)
		return true
	var method := smith_offer(trail.back())
	if method==Smith.GREEN:
		resolve_smith(method,true)
		return true
	if method not in [Smith.ELITE,Smith.KILN,Smith.GOLD]:
		return false
	materials -= Smith.cost(method)
	trial = method
	phase = "fight"
	return true

func finish_trial(current_hp: int, remaining: int, intact: bool) -> bool:
	if phase!="fight" or trial=="" or current_hp<=0 or remaining!=0:
		return false
	hp = current_hp
	# A challenge extends the same room. No second ticket, heal, or room count.
	if tallies:
		tallies[-1] = snappedf(tallies[-1]+time-wave_time,0.01)
	wave_time = time
	var method := trial
	trial = ""
	resolve_smith(method,intact)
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
