extends RefCounted
## A node ID is a layer number followed by its door number. Both doors reconverge.
const LAYERS := [["南街"],["脚夫巷","引幡街"],["石桥","巡夜队"],["夜市","茶棚"],["灯街","护院"],["渡口","押运队"],["闭市守军"]]
const ELITES := ["巡夜队","护院","押运队"]

static func create(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x2d31
	var graph := {}
	var previous := []
	for i in LAYERS.size():
		var kinds: Array = LAYERS[i].duplicate()
		if kinds.size()==2 and rng.randi_range(0,1):
			kinds.reverse()
		var current := []
		for j in kinds.size():
			var id := str(i+1)+str(j+1)
			graph[id] = {"place":kinds[j],"doors":[]}
			current.append(id)
		for id in previous:
			graph[id].doors = current.duplicate()
		previous = current
	return graph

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
	if graph.size()!=12:
		return false
	var reverse := {}
	for i in LAYERS.size():
		var kinds: Array = LAYERS[i].duplicate()
		for j in LAYERS[i].size():
			var id := str(i+1)+str(j+1)
			var node = graph.get(id)
			if not node is Dictionary or not node.get("doors") is Array or node.get("place") not in kinds:
				return false
			kinds.erase(node.place)
			reverse[id] = {"doors":[]}
	for id in graph:
		for dest in graph[id].doors:
			if not graph.has(dest) or int(dest[0])!=int(id[0])+1:
				return false
			reverse[dest].doors.append(id)
	return reachable(graph,"11")==graph.size() and reachable(reverse,"71")==graph.size()
