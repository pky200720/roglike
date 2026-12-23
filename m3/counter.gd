extends Node
## The last complete pair stays untouched until the other directory has a valid receipt.
const Journey = preload("res://m3/journey.gd")
const VERSION := 1
var root := "user://m3/"
var profile := {"tickets":0,"cabinet":"","active":0,"last":0}
var saved := {}
var generation := 0
var blocked := false
var error := false
var disk := true
# A cross-weapon switch carries only the player's choices, never the wallet.
var pending_home := {}

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	disk = not (args.has("--check") or args.has("--bench"))
	if disk:
		load_saved()

func new_journey(seed_value: int, wallet: int):
	return Journey.new(seed_value,wallet)

func open():
	var g = new_journey(randi(),profile.tickets)
	if saved.is_empty():
		g.phase = "home"
		g.plain = true
		if pending_home:
			g.choose_model(pending_home.model)
			g.easy = pending_home.easy
			pending_home.clear()
	elif not g.restore(saved):
		blocked = true
	return g

func folder(n: int) -> String:
	return root+("a/" if n%2 else "b/")

func read_json(path: String):
	if not FileAccess.file_exists(path):
		return null
	var reader := JSON.new()
	if reader.parse(FileAccess.get_file_as_string(path))!=OK:
		return null
	return reader.data

func write_checked(path: String, value: Dictionary) -> bool:
	var file := FileAccess.open(path+".new",FileAccess.WRITE)
	if not file:
		return false
	var text := JSON.stringify(value,"",false,true)
	file.store_string(text)
	file.close()
	if FileAccess.get_file_as_string(path+".new")!=text:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".new"),ProjectSettings.globalize_path(path))==OK

func commit(next: Dictionary, step: Dictionary) -> bool:
	var n := generation+1
	var dir := folder(n)
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))!=OK:
		return false
	var header := {"version":VERSION,"generation":n,"run_id":next.active}
	var record := header.duplicate()
	record.data = next
	var current := header.duplicate()
	current.data = step
	if not write_checked(dir+"profile.json",record) or not write_checked(dir+"run.json",current):
		return false
	header.profile = FileAccess.get_sha256(dir+"profile.json")
	header.run = FileAccess.get_sha256(dir+"run.json")
	return write_checked(dir+"complete.json",header)

func can_store(id: String) -> bool:
	var stats = new_journey(418,0).build
	return stats.catalog().has(id) and id not in stats.PRIVATE_TRAITS

func load_saved() -> void:
	var complete := false
	var best := 0
	blocked = false
	for i in 2:
		var dir := folder(i)
		if not FileAccess.file_exists(dir+"complete.json"):
			continue
		complete = true
		var stamp = read_json(dir+"complete.json")
		if not stamp is Dictionary or not stamp.has_all(["version","generation","run_id","profile","run"]):
			continue
		if typeof(stamp.version) not in [TYPE_INT,TYPE_FLOAT] or typeof(stamp.generation) not in [TYPE_INT,TYPE_FLOAT]:
			continue
		if stamp.version>VERSION:
			blocked = true
			return
		if stamp.version!=VERSION or stamp.generation<=best or int(stamp.generation)%2!=i:
			continue
		var p = read_json(dir+"profile.json")
		var r = read_json(dir+"run.json")
		if not p is Dictionary or not r is Dictionary or not p.get("data") is Dictionary or not r.get("data") is Dictionary:
			continue
		if stamp.profile!=FileAccess.get_sha256(dir+"profile.json") or stamp.run!=FileAccess.get_sha256(dir+"run.json"):
			continue
		if not ["version","generation","run_id"].all(func(k): return p.get(k)==stamp[k] and r.get(k)==stamp[k]):
			continue
		var account: Dictionary = p.data
		if not account.has_all(["tickets","cabinet","active","last"]) or account.active!=stamp.run_id:
			continue
		if not ["tickets","active","last"].all(func(k): return typeof(account[k]) in [TYPE_INT,TYPE_FLOAT] and account[k]>=0 and int(account[k])==account[k]):
			continue
		if account.cabinet!="" and not can_store(account.cabinet):
			continue
		if account.active==0:
			if not r.data.is_empty():
				continue
		elif typeof(r.data.get("route_version")) in [TYPE_INT,TYPE_FLOAT] and r.data.route_version>Journey.Route.CURRENT:
			blocked = true
			return
		elif account.active<=account.last or r.data.get("number")!=account.active or r.data.get("tickets")!=account.tickets or not new_journey(418,0).restore(r.data):
			continue
		best = int(stamp.generation)
		profile = account
		saved = r.data
	generation = best
	blocked = complete and best==0

func store_step(game) -> bool:
	var starting: bool = game.phase=="draw" or (game.plain and game.trail.is_empty() and game.phase in ["redeem","doors"])
	if blocked or game.number<=profile.last or (profile.active!=game.number and (profile.active!=0 or not starting or game.number!=profile.last+1)):
		return false
	var next := profile.duplicate()
	next.active = game.number
	next.tickets = game.tickets
	if game.redeemed:
		next.cabinet = ""
	var step := {}
	if game.phase=="settled":
		if saved.get("phase") not in Journey.END:
			return false
		if game.storage!="":
			next.cabinet = game.storage
		next.last = next.active
		next.active = 0
	else:
		step = game.snapshot()
	error = disk and not commit(next,step)
	if error:
		return false
	generation += 1
	profile = next
	saved = step
	return true
