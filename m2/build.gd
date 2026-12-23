extends RefCounted
const Traits = preload("res://actors/attributes.gd")
var talents := []
# Unsaved distance since the previous empowered attack. Reset on room entry.
var mileage := 0.0
## The v0.2 M2 abacus catalogue. Keep IDs stable in saved choices.
const AFFIX := {
	"sharp":["磨刃",3,"每级伤害 +15%"],
	"haste":["快手",3,"每级攻速 +12%"],
	"echo":["回响",1,"半秒后重放，伤害 50%"],
	"split":["分裂",1,"主珠首击分两珠，各 35%"],
	"pierce":["贯穿",2,"每级多穿过一名敌人"],
	"blast":["爆裂",1,"首击波及至多 4 人，伤害 40%"],
	"guard":["护身",2,"每 3 次有效出手，每级 +4 盾"],
	"siphon":["回春",2,"主珠命中每级回 2 血，冷却 2 秒"],
	"magnet":["招财",1,"拾取半径提升至 240 像素"],
	"seek":["自作主张",1,"松开左键自动攻击，优先远程敌人"],
	"refund":["有借有还",1,"返程再打原目标，伤害 40%"],
	"balance":["盘盈",2,"每次首枚归珠，每级 +1 盾"],
	"interest":["利钱",2,"同目标连中三次，每级追加 60%"],
}
const EXCLUSIVE := ["refund","balance","interest"]
const RECIPES := {
	"万家灯火":["split","echo","blast"],
	"金钟罩":["guard","balance"],
	"生生不息":["siphon","haste"],
}
const EFFECTS := {"万家灯火":"回响首击也会爆炸","金钟罩":"破盾冲击周围敌人","生生不息":"回春溢出转为护盾"}
const GRADES := ["白","绿","蓝","紫"]
const EXTRA := {"heal":["气血散","立即恢复 20 生命"],"cash":["钱袋","立即得到 10 铜钱"],"shield":["护心符","立即得到 8 护盾"]}
var slots := {}
var combos := []
var found := []
var level := 1
var path := ""
var deal := ""
var shield := 0:
	set(value):
		shield = clampi(value,0,Traits.MAX_SHIELD)
var coins := 0
var rerolls := 0
var guard_count := 0
var heal_cd := 0.0
var heals_left := -1 # Unrestricted in legacy modes and on relaxed routes.
var bell_cd := 0.0
var legs_time := 0.0

func rank(id: String) -> int:
	return slots.get(id,0)

func has_room(id: String) -> bool:
	return slots.size()<6 or slots.has(id)

func catalog() -> Dictionary:
	return AFFIX

func eligible(id: String) -> bool:
	return catalog().has(id) and rank(id)<catalog()[id][1]

func equip(id: String, remove := "") -> bool:
	if not eligible(id):
		return false
	if not has_room(id):
		if not slots.has(remove):
			return false
		slots.erase(remove)
	elif not remove.is_empty():
		return false
	slots[id] = rank(id)+1
	combos = active(slots)
	for name in combos:
		if name not in found:
			found.append(name)
	return true

static func active(items: Dictionary) -> Array:
	var result := []
	for name in RECIPES:
		if RECIPES[name].all(func(id): return items.has(id)):
			result.append(name)
	return result

func preview(id: String, remove: String) -> Dictionary:
	var copy := slots.duplicate()
	copy.erase(remove)
	copy[id] = 1
	var future := active(copy)
	return {"lost":combos.filter(func(k): return k not in future),
		"new":future.filter(func(k): return k not in combos)}

func automatic() -> bool:
	return rank("seek")>0

func reach() -> float:
	return 720.0 if deal=="legs" else 360.0

func max_hp() -> int:
	return 50 if deal=="life" else 100

func walk_speed() -> float:
	return 0.0 if deal=="legs" else Traits.walk(288 if "swift" in talents else 240)

func dash_capacity() -> int:
	return 0 if deal=="legs" else Traits.capacity(2 if "stride" in talents else 1)

func speed_bonus() -> float:
	return 0.12*rank("haste")+(0.20 if "wrist" in talents else 0.0)

func damage_factor() -> float:
	return Traits.factor(1.0+rank("sharp")*0.15+float(deal=="life"))

func base() -> float:
	return (20+2*(level-1))*(1+rank("sharp")*0.15+float(deal=="life"))

func interval() -> float:
	return maxf(0.15,0.5/(1+rank("haste")*0.12))

func add_shield(value: int) -> void:
	shield = clampi(shield+value,0,24)

func advance(delta: float) -> void:
	bell_cd = maxf(0,bell_cd-delta)
	heal_cd = maxf(0,heal_cd-delta)
	if deal=="legs":
		legs_time += delta
		if legs_time>=1.999999:
			legs_time -= 2
			add_shield(4)

func regenerate(hp: int, accept_full := false) -> int:
	if heal_cd>0.00001 or not rank("siphon") or heals_left==0:
		return hp
	if heals_left>0:
		if hp>=max_hp() and not accept_full and ("生生不息" not in combos or shield>=Traits.MAX_SHIELD):
			return hp
		heals_left -= 1
	heal_cd = 2
	var result := hp+rank("siphon")*2
	if result>max_hp() and "生生不息" in combos:
		add_shield(result-max_hp())
	return mini(result,max_hp())

func absorb(amount: int) -> int:
	var paid := mini(amount,shield)
	shield -= paid
	return amount-paid

static func take_random(pool: Array, rng: RandomNumberGenerator):
	return pool.pop_at(rng.randi_range(0,pool.size()-1))

static func draw(rng: RandomNumberGenerator) -> Dictionary:
	var roll := rng.randi_range(1,100)
	var grade := int(roll>50)+int(roll>80)+int(roll>95)
	var pool := AFFIX.keys()
	var items := []
	if grade==3:
		var special = EXCLUSIVE[rng.randi_range(0,2)]
		items.append(special)
		pool.erase(special)
	while items.size()<grade:
		items.append(take_random(pool,rng))
	return {"grade":grade,"items":items}

func offers(rng: RandomNumberGenerator, sustain: bool, allow_heal := true, allow_cash := true, pool := AFFIX.keys()) -> Array:
	var options := pool.filter(func(id): return eligible(id) and (allow_heal or id!="siphon"))
	var result := []
	if sustain:
		var safety := options.filter(func(id): return id in ["guard","siphon"])
		var pick = take_random(safety,rng) if safety else "shield"
		result.append(pick)
		options.erase(pick)
	while options and result.size()<3:
		result.append(take_random(options,rng))
	for extra in ["heal","cash","shield"]:
		if result.size()==3:
			break
		if extra=="heal" and not allow_heal or extra=="cash" and not allow_cash or extra in result:
			continue
		result.append(extra)
	while result.size()<3:
		result.append("shield")
	return result
