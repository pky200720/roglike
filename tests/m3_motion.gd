extends "res://tests/m2_base.gd"
const Gait = preload("res://actors/gait.gd")

func check_step() -> void:
	var gait := Gait.new()
	var step := Vector2(4,0)
	gait.amount = 1
	gait.advance(step,1.0/60,240,76,0.4)
	var planted := gait.foot(1)
	gait.advance(step,1.0/60,240,76,0.4)
	verify((gait.foot(1)+step).is_equal_approx(planted),"support foot holds ground")
	verify(gait.foot(-1).y<planted.y-5,"other foot lifts")
	var phase := gait.phase
	for i in 8:
		gait.advance(Vector2.ZERO,1.0/60,240,76,0.4)
	verify(gait.amount==0 and gait.phase==phase and gait.foot(1).y==gait.foot(-1).y,"settle at rest")
	gait.advance(Vector2(96,0),1.0/60,240,76,0.4)
	verify(gait.phase==phase and gait.amount==0,"no running during dash")
	profile("step anchors and rest")

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	check_step()
	root.content_scale_size = Vector2i(1280,720)
	change_scene_to_file("res://m3/Run.tscn")
	await scene_changed
	var room = current_scene
	var game = room.game
	game.seed_id = 423
	game.opening = {"grade":0,"items":[]}
	room.launch()
	game.take_opening()
	game.depart(false,"")
	game.graph["11"].layout = "court"
	game.enter("11")
	room.transition()
	await ticks(3)
	var player = room.player
	var foes: Array = room.fight.foes.get_children()
	# Simulate replacing one defeated enemy before the next HUD refresh.
	room.fight.spawned += 1
	room.hud.update_battle()
	verify(room.hud.wave.text.contains("敌 5") and room.hud.tip.text.contains("在场 3"),"remaining includes reinforcements")
	room.fight.spawned -= 1
	room.fight.delay = 99
	# Stage three real opponents close enough to see their attacks in the same shot.
	foes[0].position = player.position+Vector2(140,10)
	foes[0].immortal = true
	room.weapon.cooldown = 0.34
	foes[1].position = player.position+Vector2(228,60)
	foes[2].setup(player,true,3,player.position+Vector2(-156,-55))
	var pictures := OS.get_cmdline_user_args().has("--pictures")
	var path := "res://reports/motion/"
	if pictures:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	var ok := true
	var melee := false
	var ranged := false
	var landing := false
	var recoil := false
	var winding := false
	Input.action_press("aim_right")
	Input.action_press("move_right")
	for i in 150:
		match i:
			12:
				verify(player.gait.amount>0.95 and player.gait.heading==Vector2.RIGHT,"player running")
				verify(foes[0].gait.amount>0.95 and foes[0].gait.heading.x<0,"porter stepping")
			22:
				Input.action_release("move_right")
			34:
				verify(player.gait.amount==0 and player.kick==0,"stop and recover")
				Input.action_press("move_down")
				player.dash_requested = true
			45:
				Input.action_release("move_down")
				Input.action_press("move_left")
			67:
				Input.action_release("move_left")
			80: Input.action_press("move_up")
			104: Input.action_release("move_up")
			116: Input.action_press("move_right")
			140: Input.action_release("move_right")
		winding = winding or foes[0].state==foes[0].State.WINDUP
		melee = melee or (winding and foes[0].release>0)
		ranged = ranged or (foes[2].attacks>0 and foes[2].release>0)
		landing = landing or (player.dash_left<=0 and player.landing>0)
		recoil = recoil or (player.kick>0 and room.weapon.shots>0)
		if pictures and i%3==0:
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image().get_region(Rect2i(320,168,640,320))
			ok = ok and frame.save_png(path+"frame-%03d.png"%i)==OK
		await physics_frame
	Input.action_release("aim_right")
	verify(melee and ranged,"melee wind-up and strike, ranged release")
	verify(recoil and landing,"bead kick and dash landing")
	verify(ok and player.gait.amount==0 and player.landing==0,"finished at rest")
	room.pause_screen.back()
	await scene_changed
	await ticks(6)
	profile("motion in combat")
