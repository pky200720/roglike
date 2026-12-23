extends "res://tests/m2_base.gd"

func capture(label: String) -> void:
	if OS.get_cmdline_user_args().has("--pictures"):
		await RenderingServer.frame_post_draw
		verify(root.get_texture().get_image().save_png("res://reports/054a-"+label+".png")==OK,"image "+label)

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	root.content_scale_size = Vector2i(1280,720)
	change_scene_to_file("res://m4/Run.tscn")
	await scene_changed
	var room = current_scene
	if root.focus_exited.is_connected(room._lost_focus):
		root.focus_exited.disconnect(room._lost_focus)
	room.prefs.effects = true
	room.game.seed_id = 418
	room.choose_weapon("stamp")
	room.launch()
	room.game.graph["11"].layout = "street"
	room.game.enter("11")
	room.transition()
	var p = room.player
	var fight = room.fight
	var fx = room.fx
	var panel = room.hud.top.get_children().filter(func(n): return n.has_method("on_injury"))[0]
	fight.delay = 100.0
	for enemy in fight.foes.get_children():
		enemy.set_physics_process(false)
	var e = fight.foes.get_child(0)
	var other = fight.foes.get_child(1)
	for x in [310,1490,2250]:
		p.position = Vector2(x,520)
		e.position = p.position+Vector2(156,16)
		other.position = p.position+Vector2(-220,-70)
		await ticks(4)
		var scroll := root.canvas_transform
		fx.clear()
		verify(root.canvas_transform==scroll,"camera held during reset")
		e.hp = 42
		e.receive_bead(19,x,Vector2.RIGHT)
		e.position.x += 12
		await ticks(3)
		var mark = fx.marks[0]
		var on_screen: Vector2 = root.canvas_transform*fx.text_center(mark)
		var foot: Vector2 = root.canvas_transform*e.position
		verify(absf(foot.x-on_screen.x)<3 and foot.y-on_screen.y>80 and foot.y-on_screen.y<118,"damage above head at "+str(x))
		if x==2250:
			p.hurt(13)
			verify(not p.hurt(10) and p.hp==87 and p.hp_lost==13 and p.shield_lost==0 and is_equal_approx(p.protected_time,0.35),"one health loss, invulnerability preserved")
			await ticks(3)
			verify(panel.message=="生命 −13" and p.hurt_left>0.3 and root.canvas_transform==scroll,"health receipt and stable aim")
			await capture("injury")
	await ticks(34)
	verify(fx.marks.is_empty() and p.hurt_left==0,"feedback retires")
	p.loadout.shield = 10
	p.hurt(6)
	await ticks(3)
	verify(p.hp==87 and p.loadout.shield==4 and panel.message=="护盾 −6" and fx.marks[0].blocked==6,"absorbed damage visible")
	await capture("shield")
	await ticks(30)
	p.hurt(12)
	await ticks(3)
	verify(p.hp==79 and not p.loadout.shield and panel.message=="破盾 −4    生命 −8","split shield and hp")
	await capture("break")
	await ticks(31)
	room.prefs.effects = false
	p.hurt(5)
	await ticks(2)
	verify(not fx.marks and panel.message=="生命 −5" and p.hp==74,"reduced effects: text only")
	room.prefs.effects = true
	await ticks(32)
	# Keep an in-flight bead and a floating number while recycling the target.
	e.set_physics_process(true)
	var old: int = e.number
	var origin: Vector2 = e.position+p.HAND
	e.receive_bead(999,8001,Vector2.RIGHT)
	room.weapon.followups.append({"foe":e,"number":old,"at":p.position,"due":room.weapon.tick+6,"cast":1,"amount":12})
	await ticks(2)
	var replacement = fight.spawn(Vector2.ZERO,true)
	var health: int = replacement.hp
	verify(replacement==e and replacement.number!=old and replacement.ranged and replacement.active,"pool changes identity")
	await ticks(8)
	verify(fx.marks[0].p==origin and replacement.hp==health and not room.weapon.followups,"no redirected mark or pursuit")
	room.reset_room()
	await ticks(3)
	verify(not fx.marks and p.hurt_left==0 and p.hp==100 and fight.living==3,"retry clears feedback and restores crowd")
	room.pause_screen.back()
	await scene_changed
	await ticks(6)
	verify(root.canvas_transform==Transform2D.IDENTITY,"title camera restored")
