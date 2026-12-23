extends RefCounted
## 00 is the pawnshop. A doorway and the room it enters share the same node.
const THIRD_PERCENT := 10
const ELITES := ["巡夜队","护院","押运队"]
const LEGACY_STOPS := [
	[["南街","trait"],["钱庄巷","coins"],["武馆","talent"]],
	[["脚夫巷","coins"],["引幡街","forge"],["旧书摊","trait"]],
	[["石桥","style"],["契书堂","pawn"],["巡夜队","coins"]],
	[["铁匠铺","forge"],["茶棚","tea"],["镖局","talent"]],
	[["灯街","trait"],["夜市","market"],["铁匠铺","forge"]],
	[["渡口","trait"],["铁匠铺","forge"],["演武场","talent"]],
	[["闭市守军","guard"]]
]
const LEGACY := 1
const CURRENT := 2
const STOPS := [
	["南街","trait"],["武馆","talent"],["旧书摊","trait"],
	["铁匠铺","forge"],["石桥","style"],["渡口","trait"],
	["演武场","talent"],["铁匠铺","forge"],["灯街","trait"]
]
const CHAPTER_ENEMIES := [8,10,12,15,18,21,24,28,32,36]
const CHAPTER_FIELD := [4,4,5,6,6,7,8,8,9,10]
const TYPES := ["charm","talent","trait","coins","style","forge","tea","market","pawn","guard"]
const Arena = preload("res://m3/arena.gd")

# Counts use the station number, including any skipped fights at rest stops.
const ENEMIES := [8,12,16,20,25,30,36]
const ON_FIELD := [4,5,6,7,8,9,10]

# Only historical maps encode their station in the tens digit.
static func depth(id: String, node: Dictionary) -> int:
	if not node.has("room"):
		return floori(int(id)/10.0)
	return (int(node.chapter)-1)*10+int(node.room)

static func enemy_count(id: String, node: Dictionary) -> int:
	if node.has("room"):
		return CHAPTER_ENEMIES[int(node.room)-1]
	return ENEMIES[depth(id,node)-1]

static func field_limit(id: String, node: Dictionary) -> int:
	if node.has("room"):
		return CHAPTER_FIELD[int(node.room)-1]
	return ON_FIELD[depth(id,node)-1]

static func create(seed_value: int) -> Dictionary:
	for attempt in 8:
		var graph := chapter_map(seed_value+attempt)
		if valid(graph):
			return graph
	push_warning("路线校验失败，改用固定图，种子 %d"%seed_value)
	return chapter_map(418)

static func chapter_map(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x2d31
	var graph := {"00":{"id":"00","chapter":1,"room":0,"place":"当铺","kind":"home","doors":[]}}
	var previous := ["00"]
	for room in range(1,11):
		var pool := [["闭市守军","guard"]]
		if room<=STOPS.size():
			pool = [["百宝摊","charm"],STOPS[room-1]]
			if room==3 and rng.randi_range(1,100)<=THIRD_PERCENT:
				pool.append(["钱庄巷","coins"])
		var current := []
		while pool:
			var entry: Array = pool.pop_at(rng.randi_range(0,pool.size()-1))
			var id := str(room*10+current.size()+1)
			graph[id] = {"id":id,"chapter":1,"room":room,"place":entry[0],"kind":entry[1],"doors":[]}
			current.append(id)
		for id in previous:
			graph[id].doors = current.duplicate()
		previous = current
	assign_layouts(graph,seed_value)
	return graph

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
			if depth(id,graph[id])==2:
				graph[id].doors.append("33")
	graph["33"].kind = "pawn"
	graph["33"].place = "契书堂"

static func safe_for_legs(graph: Dictionary, cleared: int) -> bool:
	var sample := Arena.new()
	var safe := true
	for id in graph:
		var node: Dictionary = graph[id]
		var layer := depth(id,node)
		if layer<=cleared or node.kind in ["tea","market","pawn"]:
			continue
		sample.configure(node.layout)
		var screen := Rect2(sample.field.get_center()-Vector2(640,360),Vector2(1280,720))
		var occupied := []
		for i in field_limit(id,node):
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
		if not id is String or not id.is_valid_int() or not graph[id] is Dictionary:
			continue
		if id!="00":
			var layer := depth(id,graph[id])-1
			graph[id].layout = order[(2*layer+floori(layer/2.0)+int(id)%10-1)%4]

static func create_legacy(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x2d31
	var graph := {"00":{"place":"当铺","kind":"home","doors":[]}}
	var previous := ["00"]
	for i in LEGACY_STOPS.size():
		var pool: Array = LEGACY_STOPS[i].duplicate()
		if pool.size()==3 and rng.randi_range(1,100)>THIRD_PERCENT:
			pool.pop_back()
		var current := []
		while pool:
			var entry: Array = pool.pop_at(rng.randi_range(0,pool.size()-1))
			var id := str(i+1)+str(current.size()+1)
			graph[id] = {"place":entry[0],"kind":entry[1],"doors":[]}
			current.append(id)
		# Add the promised training option without consuming another random
		# number. Other gates and smith rolls keep their original IDs.
		if current.size()==2 and LEGACY_STOPS[i][2][1]=="talent":
			var training := str(i+1)+"3"
			current.append(training)
			graph[training] = {"place":LEGACY_STOPS[i][2][0],"kind":"talent","doors":[]}
		for id in previous:
			graph[id].doors = current.duplicate()
		previous = current
	assign_layouts(graph,seed_value)
	return graph

static func migrate(source: Dictionary) -> Dictionary:
	# Preserve the visited sites and outstanding transactions of the original M3.
	var map := create_legacy(int(source.seed_id))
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
	if not graph.get("00") is Dictionary or graph["00"].get("kind")!="home":
		return false
	var chapter: bool = graph["00"].has("room")
	var last := 10 if chapter else 7
	if graph.size() < (20 if chapter else 14) or graph.size() > (21 if chapter else 20):
		return false
	var reverse := {}
	var boss := ""
	for id in graph:
		var node = graph[id]
		if not id is String or not id.is_valid_int() or not node is Dictionary:
			return false
		if not node.get("doors") is Array or not node.get("place") is String:
			return false
		if chapter:
			if node.get("id")!=id or node.get("chapter")!=1 or typeof(node.get("room")) not in [TYPE_INT,TYPE_FLOAT]:
				return false
			if node.room!=int(node.room) or node.get("kind")=="pawn":
				return false
		elif id.length()!=2 or node.has("room") or node.get("kind")=="charm":
			return false
		var layer := depth(id,node)
		if id!="00" and (node.get("kind") not in TYPES or node.get("layout") not in Arena.SIZES or layer<1):
			return false
		if layer>last or (id=="00" and layer!=0):
			return false
		if layer==last:
			if boss!="" or node.kind!="guard" or node.doors:
				return false
			boss = id
		elif node.kind=="guard" or (node.doors.size()!=1 if layer==last-1 else node.doors.size() not in [2,3]):
			return false
		reverse[id] = {"doors":[]}
	for id in graph:
		var layer := depth(id,graph[id])
		var kinds := []
		for dest in graph[id].doors:
			if not graph.has(dest) or depth(dest,graph[dest])!=layer+1 or id in reverse[dest].doors:
				return false
			reverse[dest].doors.append(id)
			kinds.append(graph[dest].kind)
		if chapter and layer<STOPS.size():
			if not kinds.has("charm"):
				return false
			kinds.erase("charm")
			if layer==2 and kinds.size()==2:
				kinds.erase("coins")
			if kinds!=[STOPS[layer][1]] and not (STOPS[layer][1]=="forge" and kinds==["trait"]):
				return false
	return boss!="" and reachable(graph,"00")==graph.size() and reachable(reverse,boss)==graph.size()
