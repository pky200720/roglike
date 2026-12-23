extends RefCounted
## Character choices never occupy weapon slots or change how attacks are started.
const CORE := ["stride","swift","wrist","coat"]
const MOTION := ["spark","pace","drum"]
const SCHOOL := {"算盘":["count","vault"],"板砖":["quarry","kiln"]}
const NAMES := {
	"stride":"借一步","swift":"脚底生风","wrist":"快腕","coat":"夹袄",
	"spark":"踏火","pace":"走镖","drum":"擂鼓",
	"count":"珠算心法","vault":"钱归库","quarry":"开山劲","kiln":"炉火纯青"
}
const DESCRIPTIONS := {
	"stride":"储存两次闪避，每 0.8 秒补一次",
	"swift":"步行速度 +20%",
	"wrist":"攻速 +20%，蓄力也更快",
	"coat":"每进战斗房 +6 盾，上限 24",
	"spark":"闪避时原地震击，造成 160% 威力\n最多 6 人，冷却 0.5 秒",
	"pace":"走满 180 像素，下次出手 +90%\n最多存一次，闪避不计步",
	"drum":"每第 4 次出手首击引爆\n周围至多 6 人受 150% 威力",
	"count":"每第 3 次出手威力 +80%\n主珠额外贯穿 2 人",
	"vault":"主珠命中后，首枚归珠 +1 盾\n达 8 盾再减 0.12 秒收招",
	"quarry":"中心 55 像素内满蓄伤害 +70%\n瞄准脚下，重创单体",
	"kiln":"满蓄首击 +3 盾\n有盾起手时蓄力加快 25%"
}

static func available(id: String, tool: String) -> bool:
	return id in CORE or id in MOTION or id in SCHOOL[tool]

static func offers(build, rng: RandomNumberGenerator) -> Array:
	var picks := []
	var rest := []
	for group in [CORE,MOTION,SCHOOL[build.TOOL]]:
		var pool: Array = group.filter(func(id):return id not in build.talents and not frozen(id,build.deal))
		if pool:
			picks.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
			rest.append_array(pool)
	while picks.size()<3 and rest:
		picks.append(rest.pop_at(rng.randi_range(0,rest.size()-1)))
	return picks

const MIN_GAP := 0.24
const MAX_SHIELD := 24

static func number(value, fallback: float, low: float, high: float) -> float:
	if typeof(value) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(value):
		return fallback
	return clampf(value,low,high)

static func walk(value) -> float:
	return number(value,240.0,90.0,420.0)

static func capacity(value) -> int:
	return int(number(value,1.0,1.0,2.0))

static func refill(value) -> float:
	return number(value,0.80,0.40,2.0)

static func distance(value) -> float:
	return number(value,96.0,48.0,144.0)

static func protection(value) -> float:
	return number(value,0.12,0,0.14)

static func interval(period, bonus) -> float:
	var speed := number(bonus,0,-0.5,2.0)
	var base := number(period,0.50,0.0,100.0)
	return clampf(base/(1.0+speed),0.15,2.0)

static func factor(value) -> float:
	return number(value,1,0,5)

static func segment(amount: float) -> int:
	if not is_finite(amount) or amount<=0:
		return 0
	return maxi(1,roundi(minf(amount,9999)))

static func frozen(id: String, deal: String) -> bool:
	return deal=="legs" and id in ["swift","stride","spark","pace"]
