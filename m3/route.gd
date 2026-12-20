extends RefCounted
## 00 is the pawnshop. A doorway and the room it enters share the same node.
const THIRD_PERCENT := 10
const ELITES := ["巡夜队","护院","押运队"]
const STOPS := [
	[["南街","trait"],["钱庄巷","coins"],["铁匠铺","forge"]],
	[["脚夫巷","coins"],["引幡街","forge"],["旧书摊","trait"]],
	[["石桥","style"],["契书堂","pawn"],["巡夜队","coins"]],
	[["铁匠铺","forge"],["茶棚","tea"],["夜市","market"]],
	[["灯街","trait"],["夜市","market"],["铁匠铺","forge"]],
	[["渡口","trait"],["铁匠铺","forge"],["茶棚","tea"]],
	[["闭市守军","guard"]]
]
const TYPES := ["trait","coins","style","forge","tea","market","pawn","guard"]
const Arena = preload("res://m3/arena.gd")

# Counts use the station number, including any skipped fights at rest stops.
const ENEMIES := [6,9,12,15,18,21,24]
const ON_FIELD := [4,5,5,6,6,7,8]

static func add_pawn_to_older_route(graph: Dictionary) -> void:
	# Preserve both existing offers when there is space for an extra door.
	if graph.values().any(func(n): return n.kind=="pawn"):
		return
	var ids: Array = graph["21"].doors
	if ids.size()==2:
		var unused := Arena.SIZES.keys()
		for id in ids:
			unused.erase(graph[id].layout)
		graph["33"] = {"layout":unused[0],"doors":graph["31"].doors.duplicate()}
		for id in graph:
			if id[0]=="2":
				graph[id].doors.append("33")
	graph["33"].kind = "pawn"
	graph["33"].place = "契书堂"

static func safe_for_legs(graph: Dictionary, depth: int) -> bool:
	var sample := Arena.new()
	var safe := true
	for id in graph:
		var node: Dictionary = graph[id]
		var layer := int(id[0])
		if layer<=depth or node.kind in ["tea","market","pawn"]:
			continue
		sample.configure(node.layout)
		var screen := Rect2(sample.field.get_center()-Vector2(640,360),Vector2(1280,720))
		var occupied := []
		for i in ON_FIELD[layer-1]:
			var at := sample.entrance(i,occupied,screen,true)
			if not at.is_finite() or not sample.inside(sample.field.get_center(),20) or occupied.any(func(f): return at.distance_to(f.position)<40):
				safe = false
				break
			occupied.append({"position":at})
	sample.free()
	return safe

static func assign_layouts(graph: Dictionary, seed_value: int) -> void:
	# Rotate two pairs independently of the reward RNG. Adjacent early floors
	# expose all four shapes even when there is no third door.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x58c2
	var pool := Arena.SIZES.keys()
	var order := []
	while pool:
		order.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	for id in graph:
		if not id is String or id.length()!=2 or not graph[id] is Dictionary:
			continue
		if id!="00":
			var layer := int(id[0])-1
			graph[id].layout = order[(2*layer+floori(layer/2.0)+int(id[1])-1)%4]

static func create(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x2d31
	var graph := {"00":{"place":"当铺","kind":"home","doors":[]}}
	var previous := ["00"]
	for i in STOPS.size():
		var pool: Array = STOPS[i].duplicate()
		if pool.size()==3 and rng.randi_range(1,100)>THIRD_PERCENT:
			pool.pop_back()
		var current := []
		while pool:
			var entry: Array = pool.pop_at(rng.randi_range(0,pool.size()-1))
			var id := str(i+1)+str(current.size()+1)
			graph[id] = {"place":entry[0],"kind":entry[1],"doors":[]}
			current.append(id)
		for id in previous:
			graph[id].doors = current.duplicate()
		previous = current
	assign_layouts(graph,seed_value)
	return graph

static func migrate(source: Dictionary) -> Dictionary:
	# Preserve the visited sites and outstanding transactions of the original M3.
	var map := create(int(source.seed_id))
	for id in source.trail:
		if not map.has(id) or not source.graph.has(id):
			return {}
		var name = source.graph[id].get("place","")
		map[id].place = name
		map[id].kind = {"夜市":"market","茶棚":"tea","闭市守军":"guard"}.get(name,"trait")
	return map

static func reachable(graph: Dictionary, start: String) -> int:
	var visited := {}
	var pending := [start]
	while pending:
		var id = pending.pop_front()
		if visited.has(id):
			continue
		visited[id] = true
		pending.append_array(graph[id].doors)
	return visited.size()

static func valid(graph: Dictionary) -> bool:
	if not graph.has_all(["00","71"]) or graph.size()<14 or graph.size()>20:
		return false
	var reverse := {}
	for id in graph:
		var node = graph[id]
		if not id is String or id.length()!=2 or not id.is_valid_int() or not node is Dictionary:
			return false
		if not node.get("doors") is Array or not node.get("place") is String:
			return false
		if id!="00" and (node.get("kind") not in TYPES or node.get("layout") not in Arena.SIZES):
			return false
		if id=="71":
			if node.kind!="guard" or node.doors:
				return false
		elif id[0]=="6":
			if node.doors!=["71"]:
				return false
		elif node.doors.size() not in [2,3]:
			return false
		reverse[id] = {"doors":[]}
	for id in graph:
		for dest in graph[id].doors:
			if not graph.has(dest) or int(dest[0])!=int(id[0])+1 or id in reverse[dest].doors:
				return false
			reverse[dest].doors.append(id)
	return reachable(graph,"00")==graph.size() and reachable(reverse,"71")==graph.size()
