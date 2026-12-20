extends "res://tests/m2_base.gd"
const Session = preload("res://m2/session.gd")
var room
var g
func capture(id: String) -> void:
	if room and g.phase!="fight":
		for i in 18:
			await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	verify(img.save_png("res://reports/m2-"+id+".png")==OK,"png "+id)
	if room and room.hud.panel:
		for child in room.hud.panel.get_children():
			if child is Label or child is Button:
				var edge: Rect2 = child.get_global_rect()
				if edge.end.x>1158 or edge.position.x<120:
					print("FAIL bounds ",id," ",child.text," ",edge)
					verify(false,"horizontal overflow")

func show(id: String) -> void:
	g.phase = id
	room.transition()
	await capture(id)

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://reports"))
	change_scene_to_file("res://app/Main.tscn")
	await scene_changed
	await capture("title")
	current_scene.night()
	await scene_changed
	room = current_scene
	g = room.game
	g.opening = {"grade":0,"items":[]}
	room.transition()
	await capture("white")
	g.opening = {"grade":3,"items":["interest","split","echo"]}
	room.transition()
	await capture("purple")
	g.take_opening()
	g.build.level=4
	g.wave=3
	g.hp=72
	g.tickets=3
	g.earned=3
	g.build.coins=45
	g.build.equip("guard")
	g.build.equip("blast")
	g.contracts=["legs","life"]
	await show("evolve")
	g.evolve("fan")
	g.choices = ["seek","refund","balance"]
	await show("reward")
	g.choose("balance")
	await show("contract")
	g.offer("life")
	await show("sign")
	g.sign(false)
	g.offer("legs")
	g.sign(true)
	g.wave=4
	g.build.level=5
	g.build.coins=60
	g.tickets=4
	g.choices=["seek","sharp","guard"]
	g.phase="reward"
	g.choose("seek")
	await show("replace")
	g.replace("interest")
	g.links_note=""
	room.transition()
	await ticks(86)
	await capture("fight")
	room.player.hurt(999)
	await ticks(5)
	verify(g.phase=="lost","defeat panel")
	await capture("lost")
	# Play a complete white opening through real collisions before capturing victory.
	g = Session.new(418)
	room.game = g
	g.take_opening()
	room.transition()
	for i in 4000:
		if g.phase=="fight":
			if not g.build.automatic():
				var best := 340.0
				for foe in room.fight.foes.get_children():
					var offset: Vector2 = foe.position-room.player.position
					if foe.active and offset.length()<best:
						best = offset.length()
						room.tapped = offset.normalized()
		elif g.phase=="evolve":
			g.evolve("ledger")
			room.transition()
		elif g.phase=="reward":
			var id = g.choices[0]
			for choice in ["guard","siphon","balance","haste","sharp","echo","split"]:
				if choice in g.choices:
					id = choice
					break
			g.choose(id)
			room.transition()
		elif g.phase=="contract":
			g.offer("")
			room.transition()
		else:
			break
		await physics_frame
	verify(g.phase=="won" and g.kills==26,"real victory")
	print("PLAY graphics ",g.phase," hp=",g.hp," shots=",g.shots," hits=",g.hits," time=",g.time)
	await capture("won")
	room.pause_screen.back()
	await scene_changed
	# --fixed-fps advances physics faster than the actual audio device.
	var until := Time.get_ticks_msec()+400
	while Time.get_ticks_msec()<until:
		await process_frame
	await ticks(18)
