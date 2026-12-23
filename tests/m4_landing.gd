extends "res://tests/m4_brick.gd"
## Place a real walker so the sixth movement step crosses the release marker.
func trial(model: String, edge: float, offset: float, should_hit: bool) -> void:
	var p = room.player
	var w = room.weapon
	var fight = room.fight
	var target = fight.foes.get_child(0)
	var center: Vector2 = p.position+Vector2(170,0)
	w.start(p,fight.foes,room.game.build)
	w.build.model = model
	target.set_physics_process(false)
	target.hp = 5000
	target.max_hp = 5000
	target.position = center+Vector2(edge+offset,0)
	target.timer = 0
	target.push = Vector2.ZERO
	target.flash = 0
	target.stride = 120
	target.state = target.State.APPROACH
	target.ranged = false
	target.role = "porter"
	await ticks(2)
	var cursor: Vector2 = room.get_canvas_transform()*(center+p.HAND)
	swing_button(true,cursor)
	await ticks(44)
	swing_button(false,cursor)
	verify(w.falls.size()==1 and w.falls[0].b.heavy and w.falls[0].at.is_equal_approx(center),"full charge locks center "+model)
	var released: float = target.position.x-center.x
	target.set_physics_process(true)
	await ticks(5)
	var before: float = target.position.x-center.x
	verify(target.hp==5000,"not hit before contact")
	await ticks(1)
	var landed: float = target.position.x-center.x
	var loss: int = 5000-target.hp
	print("CONTACT ",model," release=",released," frame5=",before," frame6=",landed," radius=",edge," loss=",loss)
	verify(loss==((91 if model=="stamp" else 62) if should_hit else 0),"landing "+model+" offset="+str(offset))
	await ticks(16)
	verify(5000-target.hp==loss,"no damage after impact")
	target.set_physics_process(false)

func test_drop() -> void:
	change_scene_to_file("res://m4/Run.tscn")
	await scene_changed
	room = current_scene
	if root.focus_exited.is_connected(room._lost_focus):
		root.focus_exited.disconnect(room._lost_focus)
	room.game.seed_id = 418
	room.choose_weapon("stamp")
	room.launch()
	room.game.graph["11"].layout = "court"
	room.game.enter("11")
	room.transition()
	room.fight.delay = 1000
	for foe in room.fight.foes.get_children():
		foe.set_physics_process(false)
	await ticks(5)
	for model in ["stamp","sweep"]:
		var edge := 91.0 if model=="stamp" else 52.0
		for offset in [8.0,11.0,29.0,31.0]:
			await trial(model,edge,offset,offset<31)
	var w = room.weapon
	var center := Vector2(600,450)
	var d := Vector2(1,1).normalized()
	var rect := {"at":center,"d":d,"row":true,"size":Vector2(128,52)}
	var corner := center+d*52+d.orthogonal()*128
	var outward := (d+d.orthogonal()).normalized()
	verify(w.contains(rect,corner+outward*17),"circle touches rotated corner")
	verify(not w.contains(rect,corner+outward*20),"outside rotated corner")
	verify(not w.contains(rect,center-d*71),"back of sweep is bounded")
	var old_blocks: Array = room.arena.blocks.duplicate()
	room.arena.blocks.append(Rect2(620,390,6,120))
	var stamp := {"at":center,"d":d,"row":false,"size":Vector2(91,91)}
	verify(not w.contains(stamp,center+Vector2(40,0)),"wall blocks despite overlap")
	room.arena.blocks.assign(old_blocks)
	var start := Time.get_ticks_usec()
	var inside := 0
	for i in 20000:
		var at := center+Vector2(i%200-100,i%150-75)
		if w.contains(rect if i%2 else stamp,at):
			inside += 1
	print("FOOTPRINT 20000 checks us=",Time.get_ticks_usec()-start," overlap=",inside)
	room.pause_screen.back()
	await scene_changed
	await ticks(6)

func run() -> void:
	if not OS.get_cmdline_user_args().has("--check"):
		quit(2)
		return
	root.content_scale_size = Vector2i(1280,720)
	await test_drop()
