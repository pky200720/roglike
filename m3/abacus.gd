extends "res://m2/build.gd"
## M3 uses level only for quality. Opening traits and forging are independent.
const COLORS := [Color("f3e8d2"),Color("72efad"),Color("72c8ff"),Color("dc99ff")]
const POWER := [20,22,24,26]
const PERIOD := [0.50,0.40,0.40,0.40]
const RANGE_PX := [360,360,440,440]
const TOOL := "算盘"
const PRIVATE_TRAITS := EXCLUSIVE
const STYLES := ["fan","ledger"]
const LABELS := ["  单发","  连射","  散射"]
const SPECIAL := "紫品重珠"
const GUIDE := "按住左键手动连射，装入「自作主张」才会自动攻击。"
const INPUT := "按住左键连射，右键归珠"
const CAPTIONS := ["白品  50%   本色","绿品  30%   快拨","蓝品  15%   贯穿","紫品  5%   重珠"]
const MODELS := {"plain":"正珠","double":"双响","bloom":"散花"}
const NOTES := {"plain":"单发 100%","double":"隔 0.10 秒再发一轮，各 55%","bloom":"扇射三珠，各 40%"}
const SEALS := {"plain":"金印","double":"连环","bloom":"花开"}
var model := "plain"
const FEATURES := ["本色","快拨","快拨、贯穿 +1","快拨、贯穿 +1、每第三发重珠"]
const GAINS := ["白板","连射间隔缩短至 0.40 秒","射程 +80，每枚主珠多穿一人","每第三次出手为重珠，伤害 ×1.8"]
const ATTACK := ["sharp","haste","split","echo","pierce","blast"]
const SUPPORT := ["guard","siphon","magnet","seek"]

static func summary(tier: int) -> String:
	var i := tier-1
	return "威力 %d    间隔 %.2f 秒    射程 %d    %s"%[POWER[i],PERIOD[i],RANGE_PX[i],FEATURES[i]]

static func group_name(id: String) -> String:
	if id in EXCLUSIVE:
		return "算盘专属"
	return "攻势" if id in ATTACK else "辅助"

func interval() -> float:
	return maxf(0.15,PERIOD[level-1]/(1+rank("haste")*0.12))

func reach() -> float:
	return 720.0 if deal=="legs" else float(RANGE_PX[level-1])

func base() -> float:
	return POWER[level-1]*(1+rank("sharp")*0.15+float(deal=="life"))

func technique() -> String:
	match model:
		"double": return "两轮各三珠，偏转 18°，每珠约 30% 伤害"
		"bloom": return "扇面扩大到 60°，五珠各 40% 伤害"
	return "每次扇射三枚，各 55% 伤害，左右偏转 18°"

func prepare_cast(batch, number: int) -> void:
	batch.model = model
	batch.tier = level
	match model:
		"double":
			batch.repeat_ticks = 6
			batch.scale *= 0.55
		"bloom":
			batch.angles = [-30,-15,0,15,30] if batch.fan else [-14,0,14]
			batch.scale = 0.4
	batch.tint = COLORS[level-1]
	if level>=3:
		batch.ranks["pierce"] = rank("pierce")+1
	if level==4 and number%3==0:
		batch.heavy = true
		batch.base *= 1.8

func trait_choices(rng: RandomNumberGenerator) -> Array:
	# Pick one of each role. If a role is maxed, fill from remaining valid traits.
	var result := []
	var rest := []
	for group in [ATTACK,SUPPORT,EXCLUSIVE]:
		var pool: Array = group.filter(eligible)
		if pool:
			result.append(take_random(pool,rng))
			rest.append_array(pool)
	while result.size()<3 and rest:
		result.append(take_random(rest,rng))
	return result
