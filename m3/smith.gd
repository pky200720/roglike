extends RefCounted
## One tier per smithy. Tokens for later chapters use the v3 catalogue IDs.
const GREEN := "green"
const ELITE := "elite"
const KILN := "kiln"
const GOLD := "gold"
const DEFEND_COUNT := 8
const RED_RECIPES := {
	"珠盘":["B1-23",["S002","S003","S004","S006","S011"],["W002","W004","W035","W013","W008","W028"],["P009","P027","P025","P026"]],
	"重印":["B2-23",["S013","S014","S016","S020","S021"],["W001","W025","W014","W028","W051","W024"],["P017","P028","P029","P030"]]
}

static func offer(tier: int, chapter: int, room: int, materials := 0) -> String:
	match tier:
		1: return GREEN
		2: return ELITE
		3: return KILN if chapter>1 or room>=8 else ""
		4: return GOLD if chapter>=2 and materials>=1 else ""
	return ""

static func cost(trial: String) -> int:
	return 1 if trial==GOLD else 0

static func result(tier: int, trial: String, cleared: bool, intact: bool) -> int:
	if not cleared:
		return tier
	if tier==1 and trial==GREEN or tier==2 and trial==ELITE:
		return tier+1
	if intact and (tier==3 and trial==KILN or tier==4 and trial==GOLD):
		return tier+1
	return tier

static func awakening(family: String, tier: int, equipped: Array, talents: Array) -> String:
	if tier!=5 or not RED_RECIPES.has(family):
		return ""
	var recipe: Array = RED_RECIPES[family]
	# Iterate unique recipe keys so ranks and duplicate inputs cannot fill two slots.
	if recipe[1].filter(func(id): return id in equipped).size()<2:
		return ""
	if recipe[2].filter(func(id): return id in equipped).size()<2:
		return ""
	return recipe[0] if recipe[3].any(func(id): return id in talents) else ""
