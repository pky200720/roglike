extends SceneTree
## Count hit events separately from timings. The dictionary stays out of release builds.
const PROBE = preload("res://dev/frame_probe.gd")
const TICKS := 4200
var ids := {}
var duplicates := 0
var max_queue := 0
var missed_deadline := false
var driver
var room
var probe

func _initialize() -> void:
	run.call_deferred()

func observe(_foe, _amount: int, id: int, _direction: Vector2) -> void:
	if ids.has(id):
		duplicates += 1
	ids[id] = true
	max_queue = maxi(max_queue,driver.pending.size())

func audit(index: int) -> bool:
	if index > 0:
		probe.cycle = index
		probe._start_round()
	ids.clear()
	duplicates = 0
	max_queue = 0
	missed_deadline = false
	for foe in room.fight.foes.get_children():
		foe.struck.connect(observe)
	while driver.tick < TICKS:
		await physics_frame
		# No event from a completed step should still be due on that step.
		for event in driver.pending:
			if event[0] <= driver.tick:
				missed_deadline = true
	var expected := 24 if index==0 else 60
	var chains_ok: bool = driver.echoes>0 and driver.splits>0 and driver.queries>0 if index==1 else driver.echoes+driver.splits+driver.queries==0
	print("AUDIT enemies=",room.fight.living," ticks=",driver.tick," hits=",room.hits,
		" unique=",ids.size()," duplicates=",duplicates," queue_peak=",max_queue,
		" overdue=",missed_deadline," pending=",driver.pending.size(),
		" echoes=",driver.echoes," splits=",driver.splits," blasts=",driver.queries)
	return (room.fight.living==expected and room.hits>0 and room.hits==ids.size()
		and duplicates==0 and chains_ok and not missed_deadline and max_queue<=6)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for flag in ["--check","--bench","--stress","--quick"]:
		if not args.has(flag):
			quit(2)
			return
	room = load("res://rooms/Battle.tscn").instantiate()
	root.add_child(room)
	for child in room.get_children():
		if child.get_script()==PROBE:
			probe = child
			break
	if not probe:
		quit(3)
		return
	# Disable frame recording and filesystem output. Leave all physics active.
	probe.set_process(false)
	driver = probe.stress
	var combat: bool = await audit(0)
	var extreme: bool = await audit(1)
	room.queue_free()
	await process_frame
	await process_frame
	print("STRESS_AUDIT ",combat and extreme)
	quit(0 if combat and extreme else 1)
