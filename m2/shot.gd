extends RefCounted
const Attributes = preload("res://actors/attributes.gd")
## Immutable cast stats and one shared derivation budget.
var id: int
var epoch: int
var base: float
var scale: float
var fan: bool
var count := 0
var denied := {"depth":0,"count":0}
var used := false
var echo_hit := false
var returned := false
var ranks: Dictionary
var lights: bool
var ledger: bool
var reach: float
var expiry: float
var tint := Color("ffdc81")
var heavy := false
var drum := false
var vault := false
var quarry := false
var kiln := false
var angles := [0]
var repeat_ticks := 0
var model := ""
var tier := 0

func _init(build, serial: int, wave_epoch: int) -> void:
	id = serial
	epoch = wave_epoch
	base = build.base()
	fan = build.path=="fan"
	if fan:
		angles = [-18,0,18]
	scale = 0.55 if fan else 1.0
	ledger = build.path=="ledger"
	ranks = build.slots.duplicate()
	lights = "万家灯火" in build.combos
	reach = build.reach()
	expiry = 2.2 if build.deal=="legs" else 1.5

# Called only after admission to the attack budget. A blocked click never
# consumes a stored step or advances the fourth-attack counter.
func commit(build, number: int) -> void:
	var factor := 1.0
	if build.shield>0 and ranks.has("ward"):
		factor += 0.45
	if "pace" in build.talents and build.mileage>=180 and build.deal!="legs":
		build.mileage = 0.0
		factor += 0.90
	drum = "drum" in build.talents and number%4==0
	vault = "vault" in build.talents
	quarry = "quarry" in build.talents
	kiln = "kiln" in build.talents
	if drum or factor>1:
		tint = Color("ffaf52")
	base *= Attributes.factor(factor)

func reserve(depth: int) -> bool:
	if depth<0 or depth>2:
		denied.depth += 1
		return false
	if count>=16:
		denied.count += 1
		return false
	count += 1
	return true

func damage(multiplier: float) -> int:
	return Attributes.segment(base*multiplier) if multiplier>0 else 0
