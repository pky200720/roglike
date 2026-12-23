extends "res://m2/build.gd"
var charms := preload("res://m3/charms.gd").new()
## Brick attacks use the same six slots, quality, deals and damage snapshots.
const TOOL := "板砖"
const MODELS := {"sweep":"断巷","stamp":"镇门"}
const LABELS := ["  横拍","  落砸"]
const STYLES := ["meteor","bastion"]
const NOTES := {"sweep":"短蓄横拍，扫开一排","stamp":"长蓄落砸，震击一圈"}
const SEALS := {"sweep":"封街","stamp":"镇宅"}
const SPECIAL := "紫品满蓄"
const GUIDE := "左键按住蓄力，松开落砸。右键取消。仅「自作主张」可自动攻击。"
const INPUT := "按住左键蓄力，松开砸下，右键取消"
const COLORS := preload("res://m3/abacus.gd").COLORS
const POWER := [32,38,45,52]
const PERIOD := [0.48,0.40,0.40,0.40]
const CAPTIONS := ["白品  50%   起砖","绿品  30%   快收","蓝品  20%   震地","紫品  锻造解锁"]
const FEATURES := ["蓄力重击","收招加快","满蓄扩大范围","满蓄触发专属效果"]
const ATTACK := ["sharp","haste","echo","blast","finish"]
const SUPPORT := ["guard","siphon","magnet","seek","ward"]
const PRIVATE_TRAITS := ["weight","breadth","mortar","quake","hammering"]
const BRICK_TRAITS := {
	"quake":["余震",1,"满蓄后 0.25 秒，原地再震 55% 伤害"],
	"hammering":["连锤",1,"每第 2 次满蓄，整次威力 +80%"],
	"weight":["沉铁",2,"满蓄伤害每级提高 15%"],
	"breadth":["宽面",2,"每级扩大横拍半宽或砸地半径 12 像素"],
	"mortar":["垒墙",2,"满蓄命中时每级得 2 盾，每次只触发一次"]
}
var model := "sweep"
var entries := BRICK_TRAITS.duplicate(true)

func _init() -> void:
	entries.merge(preload("res://m3/abacus.gd").COMMON)
	for id in ATTACK+SUPPORT:
		if id in AFFIX:
			entries[id] = AFFIX[id]

func catalog() -> Dictionary:
	return entries

static func group_name(id: String) -> String:
	if id in PRIVATE_TRAITS:
		return "板砖专属"
	return "攻势" if id in ATTACK else "辅助"

func roll(rng: RandomNumberGenerator) -> Dictionary:
	return preload("res://m3/abacus.gd").roll_weapon(rng,entries)

func trait_choices(rng: RandomNumberGenerator) -> Array:
	var picks := []
	var rest := []
	for group in [ATTACK,SUPPORT,PRIVATE_TRAITS]:
		var pool: Array = group.filter(eligible)
		if pool:
			picks.append(take_random(pool,rng))
			rest.append_array(pool)
	while picks.size()<3 and rest:
		picks.append(take_random(rest,rng))
	return picks

func summary(tier: int, extra_speed := 0.0) -> String:
	var actual := Traits.interval(PERIOD[tier-1],speed_bonus()+extra_speed)
	return "基础威力 %d    收招 %.2f 秒    施放距离 %d    %s"%[POWER[tier-1],actual,reach(),FEATURES[tier-1]]

func base() -> float:
	return POWER[level-1]*damage_factor()

func interval() -> float:
	return Traits.interval(PERIOD[level-1],speed_bonus())

func charge_time() -> float:
	return Traits.interval(0.38 if model=="sweep" else 0.65,speed_bonus())

func footprint(full: bool) -> Vector2:
	var width := 12*rank("breadth")
	if model=="sweep":
		return Vector2(128+width,52+(44 if full and level>=3 else 0))
	var radius := 91+width+(34 if full and level>=3 else 0)
	return Vector2(radius,radius)

func force_at(ratio: float) -> float:
	var multiplier := lerpf(0.78,1.95 if model=="sweep" else 2.85,clampf(ratio,0,1))
	return multiplier*(1+0.15*rank("weight") if ratio>=1.0 else 1.0)
