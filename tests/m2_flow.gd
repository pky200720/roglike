extends "res://tests/m2_base.gd"
const Session = preload("res://m2/session.gd")
var room
var book

func click(pos: Vector2) -> void:
	for pressed in [true,false]:
		var button := InputEventMouseButton.new()
		button.position = pos
		button.global_position = pos
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = pressed
		root.push_input(button,true)

func key(code: Key) -> void:
	for down in [true,false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = down
		root.push_input(k,true)

func enter() -> void:
	click(Vector2(322,354))
	await scene_changed
	room = current_scene
	await ticks(18)

func press(title: String) -> void:
	for btn in room.hud.actions:
		if title in btn.text:
			click(btn.global_position+btn.size/2)
			await ticks(16)
			return
	verify(false,"missing "+title+" on "+room.game.phase)

func aim() -> void:
	var best := 340.0
	var dir := Vector2.ZERO
	for foe in room.fight.foes.get_children():
		var delta: Vector2 = foe.position-room.player.position
		if foe.active and delta.length()<best:
			best = delta.length()
			dir = delta.normalized()
	room.tapped = dir

func trial(path: String, contract: String, seed_value: int, fx: bool, take_seek := false) -> Array:
	book.store_step(Session.new(seed_value))
	root.get_node("Settings").effects = fx
	await enter()
	var g = room.game
	verify(paused and g.phase=="draw" and g.opening.items.is_empty(),"white opening")
	await press("带上")
	verify(not paused and g.phase=="fight" and room.weapon.shots==0,"begin no click leak")
	var old: float = g.time
	key(KEY_ESCAPE)
	await ticks(20)
	verify(paused and g.time==old,"pause freezes")
	key(KEY_ESCAPE)
	await ticks(3)
	var run_at := Time.get_ticks_usec()
	var manual_time := 0
	var auto_time := 0
	for wave in range(1,6):
		verify(g.phase=="fight" and g.wave==wave,"correct wave "+str(wave))
		var expect_auto := take_seek and wave>3
		verify(g.build.automatic()==expect_auto and room.hud.gear.text.begins_with("自动攻击" if expect_auto else "手动"),"attack mode "+str(wave))
		var started := Time.get_ticks_usec()
		for i in 4000:
			if g.phase!="fight":
				break
			if not expect_auto:
				aim()
			await physics_frame
		if not expect_auto:
			manual_time += Time.get_ticks_usec()-started
		else:
			auto_time += Time.get_ticks_usec()-started
		if g.phase in ["lost","fight"]:
			print("FAIL stuck at ",wave," hp=",g.hp," phase=",g.phase," elapsed=",g.time," living=",room.fight.living)
			verify(false,"did not clear")
			room.pause_screen.back()
			await scene_changed
			return []
		verify(paused and room.fight.living==0 and room.weapon.balls.is_empty() and room.weapon.queue.is_empty(),"clear "+str(wave))
		await ticks(18)
		if wave==3:
			verify(g.phase=="evolve" and not g.build.automatic(),"level four still manual")
			await press("清群" if path=="fan" else "追单")
			verify(g.build.path==path,"evolved")
		verify(g.phase=="reward" and paused,"pick reward")
		var snapshot = g.snapshot()
		var old_time: float = g.time
		key(KEY_SPACE)
		await ticks(3)
		verify(g.time==old_time and g.snapshot()==snapshot,"no dodge leaks into reward")
		if wave==1:
			await press("重掷")
			verify(g.build.rerolls==0 and g.phase=="reward","reroll")
		var idx := 0
		for choice in ["guard","siphon","balance","haste","sharp","echo","split"]:
			if choice in g.choices:
				idx = g.choices.find(choice)
				break
		if take_seek and wave==3:
			verify("seek" in g.choices,"seed offers seek")
			idx = g.choices.find("seek")
		click(room.hud.actions[idx].global_position+Vector2(40,20))
		click(Vector2(62,56))
		await ticks(18)
		if wave==3:
			verify(g.phase=="contract","post reward contract")
			if contract=="":
				await press("不签")
			else:
				await press("双腿" if contract=="legs" else "阳寿")
				verify(g.phase=="sign" and g.build.deal=="","contract preview")
				await press("确认落印")
				verify(g.build.deal==contract,"confirmed")
		if wave<5:
			verify(g.phase=="fight" and not paused,"continue")
		if wave==4 and contract=="legs":
			verify(room.player.position==Vector2(640,360) and g.build.reach()==720,"legs rooted")
	verify(g.phase=="won" and g.kills==26 and g.earned==7 and g.build.level==6,"victory")
	verify(g.build.coins==75 and g.tickets==7 and book.saved.is_empty(),"economy")
	verify(room.weapon.manual>0 and (room.weapon.auto_count>0)==take_seek and room.weapon.manual+room.weapon.auto_count==g.shots,"only equipped seek auto-fires")
	var metrics = [g.time,g.hp,g.kills,g.shots,g.hits,g.peak,g.damage,g.tallies]
	print("PLAY ",path," ",contract," fx=",fx," stats=",metrics," manual=",room.weapon.manual," auto=",room.weapon.auto_count," items=",g.build.slots)
	print("PROFILE manual_us=",manual_time," auto_us=",auto_time," total_us=",Time.get_ticks_usec()-run_at)
	await press("返回标题")
	verify(current_scene.name=="Main" and not paused,"results to menu")
	return metrics

func run() -> void:
	book = root.get_node("NightBook")
	change_scene_to_file("res://app/Main.tscn")
	await scene_changed
	await ticks(4)
	var seed_value := 418
	while not Session.new(seed_value).opening.items.is_empty():
		seed_value += 1
	print("PLAY seed=",seed_value)
	var first := await trial("fan","legs",seed_value,true)
	var second := await trial("fan","legs",seed_value,false)
	verify(first==second and not first.is_empty(),"same run both FX")
	# White opening, third reward offers seek after the first reroll.
	await trial("ledger","life",442,true,true)
	await trial("ledger","",seed_value,true)
	await ticks(12)
