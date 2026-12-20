extends "res://m2/waves.gd"

func coin_value(number: int) -> int:
	var n: int = LAYOUTS[wave].size()
	var total: int = game.income()
	return floori(float(total)/n)+int(number<=total%n)

func spawn(at: Vector2, ranged: bool):
	var place: String = game.place()
	if place=="引幡街":
		ranged = spawned>=2
	elif place=="脚夫巷":
		ranged = false
	if game.trail.back().ends_with("2"):
		at.x = 1280-at.x
	var foe = super.spawn(at,ranged)
	if place in game.Route.ELITES or game.trail.size()==7:
		foe.max_hp = roundi(foe.max_hp*(1.5 if game.trail.size()==7 else 1.25))
		foe.hp = foe.max_hp
		foe.modulate = Color("ffc19b")
	return foe
