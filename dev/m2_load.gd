extends "res://dev/stress.gd"
## Use M1's placements, hostile emitters and seed, but run the actual M2 cast engine.
const Session = preload("res://m2/session.gd")
var pair := false
var lights := true

func configure(owner_room, is_extreme: bool) -> void:
	pair = OS.get_cmdline_user_args().has("--paired")
	lights = not pair or is_extreme
	var heavy := is_extreme or pair
	var g := Session.new(418)
	g.take_opening()
	g.wave = 5
	g.build.level = 4
	if heavy:
		g.build.path = "fan"
		for id in ["echo","split","blast"]:
			g.build.equip(id)
		if not lights:
			g.build.combos.erase("万家灯火")
		if pair:
			g.build.deal="legs"
	owner_room.game = g
	owner_room.fight.pressure = true
	owner_room.weapon.reset_metrics()
	owner_room.transition()
	owner_room.fight.clean()
	owner_room.fight.spawned = 0
	super.configure(owner_room,heavy)

func _physics_process(_delta: float) -> void:
	if not room:
		return
	tick += 1
	if not pair:
		room.player.position = Vector2(640+sin(tick*0.022)*134,360+sin(tick*0.039)*97)
	var w = room.weapon
	var interval := 9 if extreme else 30
	if tick%interval==1:
		w.try_fire(room.player,Vector2.from_angle(tick*(0.028 if extreme else 0.018)))
		# Synthetic throughput cap for the manual's worst case. Never used in play.
		if extreme:
			w.cooldown = minf(w.cooldown,0.15)
	for i in maxi(0,goal-count()):
		var origin := Vector2(rng.randf_range(104,1176),rng.randf_range(120,625))
		var heading := origin.direction_to(Vector2(640,360)).rotated(rng.randf_range(-1.2,1.2))
		fight._shoot(origin,heading)
	queries = w.blasts
	echoes = w.echoes
	splits = w.splits
	pending = w.queue
	room.hits = room.game.hits

func count() -> int:
	return room.weapon.balls.size()+fight.bolts.get_child_count()
