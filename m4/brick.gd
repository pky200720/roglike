extends "res://m2/build.gd"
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
const POWER := [32,35,38,41]
const PERIOD := [0.48,0.40,0.40,0.40]
const CAPTIONS := ["白品  50%   起砖","绿品  30%   快收","蓝品  15%   震地","紫品  5%   绝技"]
const FEATURES := ["蓄力重击","收招加快","满蓄扩大范围","满蓄触发专属效果"]
const ATTACK := ["sharp","haste","echo","blast"]
const SUPPORT := ["guard","siphon","magnet","seek"]
const PRIVATE_TRAITS := ["weight","breadth","mortar"]
const BRICK_TRAITS := {
	"weight":["沉铁",2,"满蓄伤害每级提高 15%"],
	"breadth":["宽面",2,"每级扩大横拍半宽或砸地半径 12 像素"],
	"mortar":["垒墙",2,"满蓄命中时每级得 2 盾，每次只触发一次"]
}
var model := "sweep"
var entries := BRICK_TRAITS.duplicate(true)

func _init() -> void:
	for id in ATTACK+SUPPORT:
		entries[id] = AFFIX[id]

func catalog() -> Dictionary:
	return entries

static func group_name(id: String) -> String:
	if id in PRIVATE_TRAITS:
		return "板砖专属"
	return "攻势" if id in ATTACK else "辅助"

func roll(rng: RandomNumberGenerator) -> Dictionary:
	var r := rng.randi_range(1,100)
	var grade := int(r>50)+int(r>80)+int(r>95)
	var pool := entries.keys()
	var items := []
	if grade==3:
		items.append(PRIVATE_TRAITS[rng.randi_range(0,2)])
		pool.erase(items[0])
	while items.size()<grade:
		items.append(take_random(pool,rng))
	return {"grade":grade,"items":items}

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

func summary(tier: int) -> String:
	return "威力 %d    收招 %.2f 秒    施放距离 360    %s"%[POWER[tier-1],PERIOD[tier-1],FEATURES[tier-1]]

func base() -> float:
	return POWER[level-1]*(1+rank("sharp")*0.15+float(deal=="life"))

func interval() -> float:
	return clampf(PERIOD[level-1]/(1+rank("haste")*0.12),0.15,2.0)

func charge_time() -> float:
	return (0.38 if model=="sweep" else 0.65)/(1.0+rank("haste")*0.12)

func footprint(full: bool) -> Vector2:
	var width := 12*rank("breadth")
	if model=="sweep":
		return Vector2(128+width,52+(44 if full and level>=3 else 0))
	var radius := 91+width+(34 if full and level>=3 else 0)
	return Vector2(radius,radius)

func force_at(ratio: float) -> float:
	var multiplier := lerpf(0.78,1.95 if model=="sweep" else 2.85,clampf(ratio,0,1))
	return multiplier*(1+0.15*rank("weight") if ratio>=1.0 else 1.0)
