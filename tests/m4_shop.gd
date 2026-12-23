extends "res://tests/m3_flow.gd"

func offers(label: String) -> bool:
	return room.hud.actions.any(func(b): return label in b.text and not b.disabled)

func enter_shop(scene: String) -> void:
	change_scene_to_file(scene)
	await scene_changed
	room = current_scene
	if pictures:
		root.focus_exited.disconnect(room._lost_focus)
	await ticks(18)

func weapon_button(label: String) -> void:
	await press(label)
	room = current_scene
	if pictures and root.focus_exited.is_connected(room._lost_focus):
		root.focus_exited.disconnect(room._lost_focus)

func open_door() -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		key.keycode = KEY_E
		key.pressed = down
		root.push_input(key,true)
	await ticks(18)

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	pictures = OS.get_cmdline_user_args().has("--pictures")
	root.content_scale_size = Vector2i(1280,720)
	var beads = root.get_node("Counter")
	var bricks = root.get_node("BrickCounter")
	for ledger in [beads,bricks]:
		ledger.root = "res://.godot/start-%s-%d/"%[ledger.name,int(Time.get_unix_time_from_system()*1000000)]
		ledger.disk = true
	beads.profile.tickets = 5
	bricks.profile.tickets = 4
	await enter_shop("res://m3/Run.tscn")
	verify(room.game.plain and not room.game.model_chosen and not room.player.weapon_visible and room.game.build.level==1,"fresh default is white")
	verify(not offers("抽取") and not offers("开门收账"),"choose weapon first")
	await open_door()
	verify(room.game.phase=="home" and beads.saved.is_empty(),"E cannot skip model")
	await capture("shop-initial")
	await weapon_button("双响")
	verify(not offers("借一步") and not room.game.choose_talent("stride"),"no free choice at home")
	verify(offers("抽取武器") and offers("开门收账") and room.game.build.model=="double" and room.player.weapon_visible,"choose then draw or launch")
	await press("普通")
	await weapon_button("断巷")
	verify(room.name=="BrickRun" and room.game.build.model=="sweep" and room.player.brick_equipped and room.game.easy,"switch to brick")
	verify(room.game.tickets==4 and beads.profile.tickets==5 and beads.saved.is_empty() and bricks.saved.is_empty() and room.game.build.talents.is_empty(),"switch keeps setup, not wallet")
	await weapon_button("镇门")
	room.game.seed_id = 423
	verify(room.game.build.talents.is_empty() and room.game.build.walk_speed()==240 and room.game.build.slots.is_empty(),"no starting bonus")
	await capture("shop-white")
	var sample := {"grade":3,"items":["weight","echo","guard"]}
	room.game.opening = sample
	await press("抽取武器")
	verify(paused and room.game.phase=="draw" and room.game.trail.is_empty() and room.game.build.model=="stamp","immediate draw before travel")
	verify(offers("装备这把板砖") and not offers("断巷") and not offers("开门收账"),"draw tied to chosen model")
	await capture("shop-draw")
	bricks.load_saved()
	verify(bricks.open().opening==sample and bricks.open().phase=="draw","restore same draw")
	await press("装备这把板砖")
	verify(room.game.phase=="ready" and not paused and room.game.trail.is_empty() and room.game.build.rank("weight")==1,"confirmed draw returns to shop")
	verify(room.game.build.talents.is_empty() and room.game.build.slots.size()==3,"no talent on weapon draw")
	verify(offers("开门收账") and not offers("抽取武器") and not offers("散花"),"no repeat draw or swap")
	await capture("shop-equipped")
	await press("轻松")
	bricks.load_saved()
	await enter_shop("res://m4/Run.tscn")
	verify(room.game.phase=="ready" and not room.game.easy and room.game.build.level==4 and room.game.build.model=="stamp" and room.game.build.talents.is_empty(),"ready checkpoint")
	await open_door()
	verify(room.game.phase=="doors" and room.game.build.rank("guard")==1 and room.game.tickets==4,"E opens doors without another draw")
	await use_gate("charm")
	room.fight.total = room.fight.spawned
	for enemy in room.fight.foes.get_children():
		enemy.receive_bead(9999,51,Vector2.RIGHT)
	await ticks(20)
	await press("查看竹节珠")
	await press("确认佩戴")
	verify(room.game.build.charms.worn==["E025"] and room.game.graph.values().all(func(n): return n.kind!="forge") and room.game.build.slots.size()==3,"capped route and independent charm")
	await use_gate("talent")
	verify(room.game.build.talents.is_empty() and not room.game.choose_talent("wrist") and room.game.phase=="fight","must clear the advertised room")
	room.reset_room()
	await ticks(3)
	verify(room.game.build.talents.is_empty() and room.game.phase=="fight","retry has no free perks")
	room.fight.total = room.fight.spawned
	for enemy in room.fight.foes.get_children():
		enemy.receive_bead(9999,51,Vector2.RIGHT)
	await ticks(20)
	var at: Vector2 = room.player.position
	bricks.load_saved()
	var pending = bricks.open()
	verify(pending.phase=="talent" and pending.choices==room.game.choices and pending.choices.size()==3 and not bricks.blocked,"pending choices persisted")
	await capture("talents")
	var picked: String = pending.choices[2]
	await press("习得"+pending.build.Traits.NAMES[picked])
	verify(room.game.phase=="doors" and room.game.build.talents==[picked] and not room.game.choose_talent(picked) and room.player.position==at and room.arena.visible,"one permanent pick in the same room")
	var saved: Dictionary = bricks.saved.duplicate(true)
	await enter_shop("res://m3/Run.tscn")
	verify(not offers("镇门") and offers("散花"),"protect other active run")
	await weapon_button("散花")
	room.game.opening = {"grade":2,"items":["haste","pierce"]}
	await press("抽取武器")
	verify(room.game.phase=="draw" and room.game.build.model=="bloom" and room.game.tickets==5,"abacus draw")
	await press("再抽一次")
	verify(room.game.tickets==3 and room.game.paid and not offers("再抽一次"),"single redraw")
	beads.load_saved()
	var next = beads.open()
	verify(next.paid and next.tickets==3 and next.build.model=="bloom" and next.opening==room.game.opening,"redraw persists")
	await press("装备这把算盘")
	await press("开门收账")
	verify(room.game.phase=="doors" and room.game.build.model=="bloom" and bricks.saved==saved,"separate progress")
	profile("shop choices, draw, recovery and doors")
	room.pause_screen.back()
	await scene_changed
	await ticks(16)
