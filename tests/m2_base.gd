extends SceneTree
var total := 0
var failures := 0
var since := 0
func _initialize() -> void:
	begin.call_deferred()

func begin() -> void:
	since = Time.get_ticks_usec()
	await run()
	print("RESULT ",total-failures,"/",total)
	quit(1 if failures else 0)

func run() -> void:
	pass

func verify(ok: bool, label: String) -> void:
	total += 1
	if not ok:
		failures += 1
		print("FAIL ",label)

func profile(label: String) -> void:
	print("PROFILE ",label," us=",Time.get_ticks_usec()-since)
	since = Time.get_ticks_usec()

func ticks(n: int) -> void:
	for i in n:
		await physics_frame
