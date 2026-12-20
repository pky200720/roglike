extends Node
## Real frame intervals. Call the Windows build with -- --bench, optionally --quick.
const CAP := 1_000_000
const MODES := ["free_idle", "free_fire", "default_idle", "default_fire"]
var intervals := PackedInt32Array()
var begin := 0
var previous := 0
var peak := 0
var frames := 0
var cycle := 0
var warmup := 10_000_000
var duration := 60_000_000
var quick := OS.get_cmdline_user_args().has("--quick")
var folder := "user://bench/"
var default_vsync: int
var first_cast := 0
var stress
var m2 := OS.get_cmdline_user_args().has("--m2")
var paired := OS.get_cmdline_user_args().has("--paired")
var low := CAP
var stress_names := ["free_b","free_c","default_b","default_c"]
@onready var room := get_parent()

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	default_vsync = DisplayServer.window_get_vsync_mode()
	if room.combat_mode:
		stress = preload("res://dev/m2_load.gd").new() if m2 else preload("res://dev/stress.gd").new()
		add_child(stress)
		folder = "user://m1_stress/"
	if quick:
		warmup = 500_000
		duration = 2_000_000
		folder = "user://m1_quick/" if stress else "user://quick/"
	if m2:
		folder = "user://m2_" + ("paired" if paired else "stress") + ("_quick/" if quick else "/")
		if paired:
			stress_names = ["free_off","free_on","default_off","default_on"]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	intervals.resize(CAP)
	print("REPORT ",ProjectSettings.globalize_path(folder))
	_start_round()

func _start_round() -> void:
	seed(418)
	if not m2:
		room.reset_room()
	low = CAP
	if stress:
		stress.configure(room,cycle%2==1)
	else:
		room.automatic_test = cycle%2 == 1
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if cycle%4<2 else default_vsync)
	frames = 0
	peak = 0
	previous = 0
	begin = Time.get_ticks_usec() + warmup

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if now < begin:
		return
	if frames == CAP or get_tree().paused:
		push_error("Invalid performance capture")
		get_tree().quit(2)
		return
	if previous == 0:
		begin = now
		first_cast = room.weapon.shots
	else:
		intervals[frames] = now-previous
		frames += 1
	previous = now
	var count: int = stress.count() if stress else room.weapon.get_child_count()
	peak = maxi(peak,count)
	low = mini(low,count)
	if now-begin >= duration:
		_finish(now-begin)

func _finish(elapsed: int) -> void:
	var samples := intervals.slice(0,frames)
	var key: String = (stress_names if stress else MODES)[cycle%4] + "_" + str(1+floori(cycle/4.0))
	var raw := FileAccess.open(folder+key+".bin",FileAccess.WRITE)
	if not raw:
		get_tree().quit(3)
		return
	raw.store_buffer(samples.to_byte_array())
	raw.close()
	samples.sort()
	var summary := {"name":key,"samples":frames,"elapsed_us":elapsed,
		"fps":snappedf(frames*1000000.0/elapsed,0.01),"p50":samples[ceili(frames*0.5)-1]/1000.0,
		"p95":samples[ceili(frames*0.95)-1]/1000.0,"p99":samples[ceili(frames*0.99)-1]/1000.0,
		"max":samples[-1]/1000.0,"over_33":frames-samples.bsearch(33331),
		"peak_beads":peak,"casts":room.weapon.shots-first_cast,"hits":room.hits,
		"nodes":get_tree().get_node_count(),"vsync":DisplayServer.window_get_vsync_mode(),
		"resolution":str(DisplayServer.window_get_size()),"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)}
	if stress:
		summary.merge({"enemies":room.fight.living,"low":low,"echoes":stress.echoes,
			"splits":stress.splits,"blasts":stress.queries,"pending":stress.pending.size()})
	if m2:
		var w = room.weapon
		summary.merge({"festivals":w.festivals,"queue_peak":w.queue_peak,
			"oldest":w.oldest,"overdue":w.overdue,"denied":w.denied,"spawned":w.emitted})
	var file := FileAccess.open(folder+key+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(summary))
	file.close()
	print("ROUND ", JSON.stringify(summary))
	cycle += 1
	if cycle == (4 if quick else 12):
		set_process(false)
		get_tree().quit()
	else:
		_start_round()
