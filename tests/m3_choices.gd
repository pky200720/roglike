extends "res://tests/m2_base.gd"
const Journey = preload("res://m3/journey.gd")
const Arena = preload("res://m3/arena.gd")
const Abacus = preload("res://m3/abacus.gd")
const Foe = preload("res://actors/Foe.tscn")
var pictures := false
var room

func gate_positions() -> void:
	var arena := Arena.new()
	root.add_child(arena)
	var cases := 0
	var bad := 0
	var farthest := 0.0
	var elapsed := PackedInt64Array()
	for shape in arena.SIZES:
		arena.configure(shape)
		var end := arena.field.end
		var xs := [12,60,180,350,548,848,1052,1300,1670,1888,2092,2210,end.x/2,end.x-88,end.x-12]
		var ys := [12,74,110,176,247,370,390,419,593,670,end.y/2,end.y-319,end.y-190,end.y-12]
		for x in xs:
			for y in ys:
				var p := Vector2(x,y)
				if not arena.inside(p,11):
					continue
				arena.follow(p)
				for n in [1,2,3]:
					cases += 1
					var t := Time.get_ticks_usec()
					var row := arena.gate_row(p,n)
					elapsed.append(Time.get_ticks_usec()-t)
					var valid: bool = row.size()==n
					var signs: Array[Rect2] = []
					for at in row:
						var sign_box := Rect2(at-Vector2(106,164),arena.GATE_SIZE)
						valid = valid and arena.inside(at,11) and arena.clear_line(p,at,10) and arena.field.encloses(sign_box)
						farthest = maxf(farthest,at.distance_to(p))
						for sign_box_before in signs:
							valid = valid and not sign_box.grow(4).intersects(sign_box_before)
						signs.append(sign_box)
						valid = valid and arena.view().encloses(sign_box) and not sign_box.has_point(p)
						for block in arena.blocks:
							valid = valid and not sign_box.intersects(block)
					if not valid:
						bad += 1
						if bad<3:
							print("BAD GATE ",shape," at=",p," row=",row," n=",n)
	elapsed.sort()
	print("GATES cases=",cases," farthest_px=",farthest," bad=",bad," p95_us=",elapsed[floori(cases*0.95)]," max_us=",elapsed[-1])
	verify(bad==0,"all gates visible, directly reachable and clear of walls")
	verify(farthest<440.0,"doors stay around the player even in corners")
	arena.configure("court")
	for at in [Vector2(380,425),Vector2(490,560),Vector2(1860,960)]:
		for count in [1,2,3]:
			var row := arena.gate_row(at,count)
			verify(row.size()==count and row[0].lerp(row[-1],0.5)==at-Vector2(0,112),"row follows feet, not clamped camera")
	arena.free()

func snapshots() -> void:
	for key in Abacus.MODELS:
		var g := Journey.new(423,4)
		g.route_version = g.Route.LEGACY
		g.prepare(1,true,false)
		verify(g.choose_model(key) and g.redraw() and g.build.model==key,"redraw keeps choice")
		verify(g.take_opening() and not g.choose_model("bloom") and g.depart(false,""),"lock before travel")
		verify(g.enter("11") and g.clear_wave(88,0,false),"clear once")
		g.cleared_at = Vector2(834.25,580.625)
		var saved: Dictionary = JSON.parse_string(JSON.stringify(g.snapshot()))
		var next := Journey.new()
		verify(next.restore(saved) and next.cleared_at==g.cleared_at and next.build.model==key,"resume after clear")
		saved.stats.erase("model")
		saved.erase("cleared_at")
		verify(next.restore(saved) and next.build.model=="plain" and not next.cleared_at.is_finite(),"read original checkpoint")
	var g := Journey.new(423,4)
	g.route_version = g.Route.LEGACY
	g.prepare(1,true,false)
	g.choose_model("double")
	g.opening = {"grade":2,"items":["split","echo"]}
	verify(g.take_opening("split") and g.build.level==1 and g.build.model=="double","dismantle keeps model")
	g.depart(false,"")
	g.enter("11")
	g.clear_wave(80,0,false)
	g.choose(g.choices[0])
	g.enter("23")
	g.clear_wave(80,0,false)
	verify(g.forge() and g.build.model=="double" and g.build.level==2,"promotion keeps model")

func advance(w,n: int) -> void:
	for j in n:
		w._physics_process(1.0/60)

func casts() -> void:
	var w := preload("res://m3/beads.gd").new()
	var player = preload("res://actors/Player.tscn").instantiate()
	var arena := Arena.new()
	var targets := Node2D.new()
	for node in [w,player,targets,arena]:
		root.add_child(node)
		node.set_physics_process(false)
	arena.configure("court")
	w.arena = arena
	player.reset()
	var foe = Foe.instantiate()
	foe.setup(player,false,1,player.position+Vector2(40,0))
	targets.add_child(foe)
	foe.set_physics_process(false)
	var b := Abacus.new()
	player.loadout = b
	var t := Time.get_ticks_usec()
	for key in Abacus.MODELS:
		b.model = key
		for tier in range(1,5):
			b.level = tier
			var loss := 0
			for enabled in [true,false]:
				w.start(player,targets,b)
				w.effects = enabled
				foe.position = player.position+Vector2(40,0)
				foe.hp = 5000
				w.shots = 2
				w.try_fire(player,Vector2.RIGHT)
				var shot = w.balls[0].b
				var n: int = {"plain":1,"double":2,"bloom":3}[key]
				verify(shot.tier==tier and shot.model==key and shot.count==n and shot.heavy==(tier==4),"snapshot and budget")
				advance(w,5)
				if key=="double":
					verify(w.queue.size()==1 and w.valid_casts>0,"delay before second shot")
				advance(w,5)
				var scale: float = {"plain":1.0,"double":0.55,"bloom":0.4}[key]
				var expected := n*roundi(b.base()*scale*(1.8 if tier==4 else 1.0))
				verify(5000-foe.hp==expected and w.shots==3 and w.queue.is_empty(),"damage per pellet and one cooldown")
				verify(w.stamps.size()==int(tier==4 and enabled),"one optional signature")
				if enabled:
					loss = 5000-foe.hp
				else:
					verify(5000-foe.hp==loss,"visual switch preserves damage")
		b.path = "fan"
		b.slots = {"echo":1,"split":1}
		w.start(player,targets,b)
		foe.position = player.position+Vector2(38,0)
		w.try_fire(player,Vector2.RIGHT)
		var batch = w.balls[0].b
		verify(batch.angles.size()==(5 if key=="bloom" else 3),"technique pattern")
		advance(w,50)
		verify(batch.count<=16 and w.queue.is_empty() and batch.used,"shared cap with echo and split")
		w.try_fire(player,Vector2.RIGHT)
		w.clear()
		advance(w,40)
		verify(w.balls.is_empty() and w.queue.is_empty() and w.stamps.is_empty(),"delays and art cleared")
		b.slots = {}
		b.path = ""
	print("CASTS 24 paired shots + 3 fan combinations us=",Time.get_ticks_usec()-t)
	for node in [w,player,targets,arena]:
		node.free()

func picture(label: String) -> void:
	if pictures:
		await RenderingServer.frame_post_draw
		var ok := root.get_texture().get_image().save_png("res://reports/m3-"+label+".png")
		if ok!=OK:
			verify(false,"image "+label)

func scene() -> void:
	change_scene_to_file("res://m3/Run.tscn")
	await scene_changed
	room = current_scene
	await ticks(18)

func live() -> void:
	await scene()
	var g = room.game
	g.route_version = g.Route.LEGACY
	g.seed_id = 423
	g.opening = {"grade":3,"items":["sharp","pierce","guard"]}
	await ticks(17)
	for button in room.hud.actions:
		if "散花" in button.text:
			button.pressed.emit()
			break
	await ticks(17)
	verify(g.build.model=="bloom" and g.phase=="home" and room.book.saved.is_empty(),"pick model before draw")
	await picture("models")
	room.draw_weapon()
	g.take_opening()
	g.depart(false,"")
	g.enter("11")
	room.transition()
	await ticks(3)
	var w = room.weapon
	var p = room.player
	var foe = room.fight.foes.get_child(0)
	foe.set_physics_process(false)
	for key in Abacus.MODELS:
		g.build.model = key
		w.start(p,room.fight.foes,g.build)
		w.shots = 2
		foe.hp = 5000
		foe.position = p.position+Vector2(210,0)
		w.try_fire(p,Vector2.RIGHT)
		await ticks(12)
		await picture(key+"-trail")
		await ticks(10)
		verify(w.stamps.size()==1 and w.stamps[0].model==key,"visible third-cast seal")
		await picture(key+"-seal")
	p.position = Vector2(52,74)
	await ticks(3)
	var at: Vector2 = p.position
	var camera: Vector2 = room.arena.camera.position
	var battlefield = room.arena
	var screen_floor := root.canvas_transform
	await picture("corner-before")
	Input.action_press("move_right")
	p.dash_left = 0.1
	# This fixture jumps to a cleared checkpoint. No reinforcements remain.
	room.fight.total = room.fight.spawned
	room.fight.living = 0
	room.fight.clear_encounter()
	room.transition()
	await ticks(18)
	verify(g.phase=="reward" and room.arena==battlefield and p.position==at and room.arena.camera.position==camera and paused,"same room behind reward")
	var checkpoint: Dictionary = room.book.saved.duplicate(true)
	var wall = battlefield.boundary.get_child(0)
	var epoch: int = room.weapon.epoch
	verify(root.canvas_transform==screen_floor and not screen_floor.origin.is_zero_approx(),"paused menu keeps viewport transform %s vs %s"%[root.canvas_transform,screen_floor])
	await picture("corner-reward")
	g.choose(g.choices[0])
	room.transition()
	await ticks(20)
	verify(g.phase=="doors" and room.player.position==at and not p.active and p.dash_left==0 and not paused,"held key and unfinished dash do not carry through")
	verify(room.arena==battlefield and battlefield.boundary.get_child(0)==wall and battlefield.camera.position==camera and room.weapon.epoch==epoch,"same collision and camera, no second teardown")
	var anchored: Array = room.decor.steps.duplicate()
	verify(root.canvas_transform==screen_floor,"opening doors keeps screen pixels")
	await picture("corner-doors")
	Input.action_release("move_right")
	await ticks(3)
	Input.action_press("move_right")
	await ticks(5)
	Input.action_release("move_right")
	verify(p.position.x>at.x and room.decor.steps==anchored,"fresh key moves player without dragging gates")
	room.book.saved = checkpoint
	await scene()
	g = room.game
	verify(g.phase=="reward" and room.player.position==at and g.build.model=="bloom" and not room.weapon.live,"resume pending reward on same tile")
	g.choose(g.choices[0])
	room.transition()
	await ticks(18)
	verify(root.canvas_transform==screen_floor,"resumed reward and door view")
	var doors: Array = room.decor.steps.duplicate()
	verify(room.player.position==at and room.arena.camera.position==camera and doors.size()==3 and doors==anchored,"no jump on selection")
	await scene()
	verify(room.game.phase=="doors" and room.player.position==at and room.decor.steps==doors and room.fight.living==0,"resume doors with no extra fight")
	room.player.position = Vector2(1730,500)
	await ticks(3)
	verify("房门方向" in room.hud.direction_hint.text,"show direction when portals leave the view")
	room.player.position = doors[1]
	await ticks(3)
	verify(room.hud.nearest==1,"world door proximity")
	room.hud.enter_nearby()
	await ticks(5)
	verify(room.game.trail.size()==2 and not room.game.cleared_at.is_finite() and room.weapon.live,"E enters next combat")
	room.pause_screen.back()
	await scene_changed
	await ticks(12)

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	pictures = OS.get_cmdline_user_args().has("--pictures")
	root.content_scale_size = Vector2i(1280,720)
	gate_positions()
	snapshots()
	casts()
	await live()
