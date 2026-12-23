extends "res://m2/build.gd"
var charms := preload("res://m3/charms.gd").new()
## M3 uses level only for quality. Opening traits and forging are independent.
const COLORS := [Color("f3e8d2"),Color("72efad"),Color("72c8ff"),Color("dc99ff")]
const POWER := [20,25,29,34]
const PERIOD := [0.50,0.40,0.40,0.40]
const RANGE_PX := [360,360,440,440]
const TOOL := "算盘"
const PRIVATE_TRAITS := EXCLUSIVE+["ricochet","borer"]
const COMMON := {
	"ward":["借势",1,"有盾时出手，整次威力 +45%"],
	"finish":["断账",1,"敌人剩余生命不超 40% 时伤害翻倍"]
}
var entries := AFFIX.merged(COMMON).merged({
	"ricochet":["跳珠",1,"首击弹向附近 3 人，各受 85% 威力"],
	"borer":["穿心",1,"多穿 1 人，贯穿后主珠伤害 +75%"]
})

func catalog() -> Dictionary:
	return entries

func roll(rng: RandomNumberGenerator) -> Dictionary:
	return roll_weapon(rng,entries)

static func roll_weapon(rng: RandomNumberGenerator, options: Dictionary) -> Dictionary:
	var r := rng.randi_range(1,100)
	var grade := int(r>50)+int(r>80)
	var pool := options.keys()
	var items := []
	while items.size()<grade:
		items.append(take_random(pool,rng))
	return {"grade":grade,"items":items}

const STYLES := ["fan","ledger"]
const LABELS := ["  单发","  连射","  散射"]
const SPECIAL := "紫品重珠"
const GUIDE := "按住左键手动连射，装入「自作主张」才会自动攻击。"
const INPUT := "按住左键连射，右键归珠"
const CAPTIONS := ["白品  50%   本色","绿品  30%   快拨","蓝品  20%   贯穿","紫品  锻造解锁"]
const MODELS := {"plain":"正珠","double":"双响","bloom":"散花"}
const NOTES := {"plain":"单发 100%","double":"隔 0.10 秒再发一轮，各 55%","bloom":"扇射三珠，各 40%"}
const SEALS := {"plain":"金印","double":"连环","bloom":"花开"}
var model := "plain"
const FEATURES := ["本色","快拨","快拨、贯穿 +1","快拨、贯穿 +1、每第三发重珠"]
const GAINS := ["白板","连射间隔缩短至 0.40 秒","射程 +80，每枚主珠多穿一人","每第三次出手为重珠，伤害 ×1.8"]
const ATTACK := ["sharp","haste","split","echo","pierce","blast","finish"]
const SUPPORT := ["guard","siphon","magnet","seek","ward"]

func summary(tier: int, extra_speed := 0.0) -> String:
	var i := tier-1
	var actual := Traits.interval(PERIOD[i],speed_bonus()+extra_speed)
	return "基础威力 %d    间隔 %.2f 秒    射程 %d    %s"%[POWER[i],actual,720 if deal=="legs" else RANGE_PX[i],FEATURES[i]]

static func group_name(id: String) -> String:
	if id in PRIVATE_TRAITS:
		return "算盘专属"
	return "攻势" if id in ATTACK else "辅助"

func interval() -> float:
	return Traits.interval(PERIOD[level-1],speed_bonus())

func reach() -> float:
	return 720.0 if deal=="legs" else float(RANGE_PX[level-1])

func base() -> float:
	return POWER[level-1]*damage_factor()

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
	var boosted := "count" in talents and number%3==0
	var bonus := int(level>=3)+rank("borer")+2*int(boosted)
	if bonus:
		batch.ranks["pierce"] = rank("pierce")+bonus
	if boosted:
		batch.base *= 1.8
		batch.tint = Color("7bf6d0")
	if level==4 and number%3==0:
		batch.heavy = true
		batch.base *= 1.8

func trait_choices(rng: RandomNumberGenerator) -> Array:
	# Pick one of each role. If a role is maxed, fill from remaining valid traits.
	var result := []
	var rest := []
	for group in [ATTACK,SUPPORT,PRIVATE_TRAITS]:
		var pool: Array = group.filter(eligible)
		if pool:
			result.append(take_random(pool,rng))
			rest.append_array(pool)
	while result.size()<3 and rest:
		result.append(take_random(rest,rng))
	return result
