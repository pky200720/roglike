extends "res://m3/journey.gd"
const Brick = preload("res://m4/brick.gd")

func _init(seed_value: int = 418, wallet: int = 0) -> void:
	super(seed_value,wallet)
	build = Brick.new()
	opening_rng.seed = seed_id
	opening = build.roll(opening_rng)

func restore(source: Dictionary) -> bool:
	if not source.get("stats") is Dictionary or source.stats.get("model") not in Brick.MODELS:
		return false
	if not super.restore(source) or (build.path!="" and build.path not in Brick.STYLES):
		return false
	for id in opening.items+([] if phase in ["talent","charm"] else choices):
		if not build.catalog().has(id):
			return false
	return phase!="replace" or pending in choices
