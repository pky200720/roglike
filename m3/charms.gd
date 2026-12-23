extends RefCounted
## Receipts count rewards. Reordering and unequipping never create a receipt.
const BAMBOO := "E025"
const LAMP := "E026"
const SHELL := "E028"
const COMB := "E031"
const SCENT := "E032"
const MIRROR := "E033"
const HOPPER := "E034"
const GOURD := "E039"
const RING := "E041"
const CUFF := "E051"
const FANG := "E054"
const SWALLOW := "E056"
const ORDINARY := [BAMBOO,LAMP,SHELL,COMB,SCENT,MIRROR,HOPPER,GOURD,RING]
const BOSS := [CUFF,FANG,SWALLOW]
const NAMES := {
	BAMBOO:"竹节珠",LAMP:"灯芯坠",SHELL:"贝壳哨",COMB:"鱼骨梳",
	SCENT:"桂花囊",MIRROR:"碎镜片",HOPPER:"草编蚱蜢",GOURD:"药葫芦",
	RING:"同心环",CUFF:"青瓷袖扣",FANG:"虎牙佩",SWALLOW:"燕子哨"
}
const DETAILS := {
	BAMBOO:"每 3 次有效出手追击首击目标\n造成 100% 伤害，目标死则停",
	LAMP:"每 4 次有效出手在首击处爆开\n最多 4 人各受 75% 伤害",
	SHELL:"每 5 次有效出手得 2 盾\n满盾改为水纹，造成 50% 伤害",
	COMB:"连续主击同一人 4 次补刺\n造成 140% 伤害，转火重计",
	SCENT:"击杀 6 人或主击统领 8 次\n回 2 生命，每房共 3 次",
	MIRROR:"敌人破盾时向来源反光\n造成 120% 伤害，冷却 3 秒",
	HOPPER:"走动中连续主击 3 次跳向两人\n各受 65% 伤害，独处弹回一次",
	GOURD:"实疗满 6 点或满血受疗 2 次\n得 3 盾，每房最多 3 次",
	RING:"主击转火时补击前一名敌人\n造成 55% 伤害，冷却 1 秒",
	CUFF:"敌人破盾时射向近处 3 人\n各受 80% 伤害，余片挡弹 1 秒",
	FANG:"连续主击同一精英或统领 5 次\n剥甲并追加 180% 伤害",
	SWALLOW:"步行 450 像素修复 2 盾\n满盾可存 1 次，失盾兑现"
}
const CAPACITY := 6
const RESERVE := 2
const LIMITS := {BAMBOO:3,LAMP:4,SHELL:5,SCENT:6,GOURD:6,SWALLOW:450}
var receipts := []
var worn := []
var spare := []
var run_seed := 0
var legacy_pending := false
var meters := {}
var full_heals := 0
var repair := false
var perfumes := 0
var tonics := 0
var charge: int:
	get: return int(meters.get(BAMBOO,0))
	set(value): meters[BAMBOO] = value

func power() -> int:
	return 10+2*receipts.size()

func offers(boss: bool) -> Array:
	if boss:
		return BOSS.duplicate()
	var pool := ORDINARY.filter(func(id): return id not in worn and id not in spare)
	if legacy_pending:
		return pool.slice(0,3)
	# Separate deterministic stream. Opening always has a simple damage source.
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed ^ (0x55ad+receipts.size()*733)
	var result := []
	for group in [[BAMBOO] if not receipts else [BAMBOO,LAMP,COMB,HOPPER,RING],[SHELL,SCENT,MIRROR,GOURD],ORDINARY]:
		var valid := pool.filter(func(id): return id in group)
		if valid:
			var pick: String = valid[rng.randi_range(0,valid.size()-1)]
			result.append(pick)
			pool.erase(pick)
	while pool and result.size()<3:
		result.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	return result

func unwear(id: String) -> void:
	meters.erase(id)
	if id==SWALLOW:
		repair = false
	if id==GOURD:
		full_heals = 0

func exchange(id: String, other: String) -> bool:
	if id not in worn and id not in spare:
		return false
	var source := worn if id in worn else spare
	var dest := spare if id in worn else worn
	if other=="":
		if dest.size()>=(RESERVE if id in worn else CAPACITY):
			return false
		source.erase(id)
		dest.append(id)
	elif other in dest:
		source[source.find(id)] = other
		dest[dest.find(other)] = id
	else:
		return false
	unwear(id if id in spare else other)
	return true

func claim(at: String, boss: bool, id: String, out: String, to := "wear") -> bool:
	if id not in offers(boss) or receipts.any(func(r): return r.at==at):
		return false
	var record := {"at":at,"id":id,"out":out,"to":to,"before":[worn.duplicate(),spare.duplicate()],"old_pool":legacy_pending}
	if to=="discard":
		if out!="":
			return false
	elif to in ["wear","spare"]:
		var slot := worn if to=="wear" else spare
		if out=="":
			if slot.size()>=(CAPACITY if to=="wear" else RESERVE):
				return false
			slot.append(id)
		elif out in slot:
			slot[slot.find(out)] = id
			if to=="wear":
				unwear(out)
				if spare.size()<RESERVE:
					spare.append(out)
		else:
			return false
	else:
		return false
	receipts.append(record)
	legacy_pending = false
	return true

func advance(id: String) -> bool:
	meters[id] = (int(meters.get(id,0))+1)%LIMITS[id]
	return meters[id]==0

func begin_room() -> void:
	perfumes = 0
	tonics = 0

func healed(build, before: int, after: int) -> void:
	if GOURD not in worn or tonics>=3:
		return
	if before>=build.max_hp():
		full_heals += 1
	elif after>before:
		meters[GOURD] = int(meters.get(GOURD,0))+after-before
	if full_heals>=2 or meters.get(GOURD,0)>=6:
		tonics += 1
		full_heals = 0
		meters[GOURD] = 0
		build.add_shield(3)

func snapshot() -> Dictionary:
	return {"receipts":receipts,"kit":[worn,spare],"meters":meters,"full":full_heals,"repair":repair,
		"old_pool":legacy_pending,"perfumes":perfumes,"tonics":tonics}

func layout(kit) -> bool:
	if not kit is Array or kit.size()!=2 or not kit[0] is Array or not kit[1] is Array:
		return false
	if kit[0].size()>CAPACITY or kit[1].size()>RESERVE:
		return false
	var owned := worn+spare
	var proposed: Array = kit[0]+kit[1]
	if proposed.size()!=owned.size() or not owned.all(func(id): return proposed.count(id)==1):
		return false
	worn = kit[0].duplicate()
	spare = kit[1].duplicate()
	return true

func replay(row: Dictionary, at: String, boss: bool) -> bool:
	if row.get("at")!=at or not row.get("id") is String or not row.get("out") is String:
		return false
	if not row.has("to"):
		# 0.5.4 replacements discarded their outgoing item, even with space.
		if receipts and receipts.back().has("to"):
			return false
		legacy_pending = true
		if not claim(at,boss,row.id,row.out):
			return false
		spare.clear()
		receipts[-1] = row
		return true
	if not row.to is String or not row.get("old_pool") is bool or not layout(row.get("before")):
		return false
	legacy_pending = row.old_pool
	return claim(at,boss,row.id,row.out,row.to)

static func bounded(n, maximum: int) -> bool:
	return typeof(n) in [TYPE_INT,TYPE_FLOAT] and is_finite(n) and n>=0 and n<=maximum and n==int(n)

func restore(data: Dictionary, graph: Dictionary, trail: Array, phase: String) -> bool:
	if not data.get("receipts") is Array:
		return false
	for at in trail:
		var boss: bool = graph[at].kind=="guard"
		if not boss and graph[at].kind!="charm":
			continue
		if at==trail.back() and phase in ["fight","charm","lost","abandoned"]:
			if phase!="abandoned" or receipts.size()==data.receipts.size():
				break
		if receipts.size()>=data.receipts.size():
			return false
		var row = data.receipts[receipts.size()]
		if not row is Dictionary or not replay(row,at,boss):
			return false
	if receipts.size()!=data.receipts.size():
		return false
	if not data.has("kit"):
		if not bounded(data.get("charge"),2) or (receipts and receipts.back().has("to")):
			return false
		legacy_pending = phase=="charm"
		if BAMBOO in worn:
			charge = int(data.charge)
		return data.charge==charge
	if not layout(data.kit) or not data.get("meters") is Dictionary or not data.get("old_pool") is bool:
		return false
	if not bounded(data.get("full"),1) or not data.get("repair") is bool or not bounded(data.get("perfumes"),3) or not bounded(data.get("tonics"),3):
		return false
	for id in data.meters:
		var value = data.meters[id]
		if id not in worn or id not in LIMITS:
			return false
		if id==SWALLOW:
			if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(value) or value<0 or value>=450:
				return false
			meters[id] = float(value)
		elif bounded(value,LIMITS[id]-1):
			meters[id] = int(value)
		else:
			return false
	legacy_pending = data.old_pool
	perfumes = int(data.perfumes)
	tonics = int(data.tonics)
	full_heals = int(data.full)
	repair = data.repair
	return (not repair or SWALLOW in worn) and (full_heals==0 or GOURD in worn)
