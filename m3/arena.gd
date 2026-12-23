extends "res://rooms/night.gd"
## Geometry in foot coordinates. The same rectangles drive movement, shots and maps.
const SIZES := {
	"court": Vector2(2240,1440),
	"street": Vector2(2800,1000),
	"square": Vector2(1680,1680),
	"chain": Vector2(2940,1060)
}
const NAMES := {"court":"大庭院","street":"长街","square":"方阵","chain":"三进院"}
const COLORS := {"court":"315458","street":"514249","square":"32465b","chain":"375048"}
const WALL := 32
var shape := ""
var field := Rect2()
var blocks: Array[Rect2] = []
@onready var boundary := StaticBody2D.new()
@onready var camera := Camera2D.new()
var accent := BRASS

func _ready() -> void:
	boundary.collision_layer = WALL
	boundary.collision_mask = 0
	add_child(boundary)
	camera.position = Vector2(640,360)
	# Pausing a pausable camera can release the viewport transform while
	# the reward overlay is open. Keep the camera current on the frozen room.
	camera.process_mode = Node.PROCESS_MODE_ALWAYS
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	add_child(camera)
	hide()

func configure(layout: String) -> void:
	shape = layout
	field = Rect2(Vector2.ZERO,SIZES[shape])
	blocks.clear()
	if shape=="chain":
		for x in [860,1900]:
			blocks.append(Rect2(x,0,180,378))
			blocks.append(Rect2(x,682,180,378))

func wall(rect: Rect2) -> void:
	var body := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	body.shape = box
	body.position = rect.get_center()
	boundary.add_child(body)

func enter(layout: String, player, elite: bool) -> void:
	configure(layout)
	accent = Color("ef885b") if elite else BRASS
	for part in boundary.get_children():
		boundary.remove_child(part)
		part.queue_free()
	for rect in blocks:
		wall(rect)
	for y in [-64.0,field.end.y]:
		wall(Rect2(-64,y,field.size.x+128,64))
	for x in [-64.0,field.end.x]:
		wall(Rect2(x,0,64,field.size.y))
	player.collision_mask = WALL
	player.position = field.get_center()
	follow(player.position)
	show()
	queue_redraw()

func leave(player) -> void:
	player.collision_mask = 17
	camera.position = Vector2(640,360)
	camera.force_update_scroll()
	hide()

func camera_center(at: Vector2) -> Vector2:
	# Reserve breathing space for the HUD and the player's hat at the north wall.
	return at.clamp(Vector2(562,176),field.end-Vector2(562,269)).round()

func follow(at: Vector2) -> void:
	camera.position = camera_center(at)
	camera.force_update_scroll()

func view() -> Rect2:
	var inverse := get_canvas_transform().affine_inverse()
	return inverse*get_viewport_rect()

# Anchors are the centres of the doorsteps. The sign sits above the doorstep.
const GATE_SIZE := Vector2(212,164)
const GAP := Vector2(224,176)

func gate_fits(at: Vector2, step: Vector2, space: Rect2) -> bool:
	var sign_box := Rect2(step-Vector2(GATE_SIZE.x/2,GATE_SIZE.y),GATE_SIZE)
	if not space.encloses(sign_box) or sign_box.intersects(Rect2(at-Vector2(52,94),Vector2(104,112))):
		return false
	for wall_rect in blocks:
		if wall_rect.intersects(sign_box.grow(4)):
			return false
	return clear_line(at,step,10)

func gate_row(at: Vector2, count: int) -> Array[Vector2]:
	# Room coordinates stay fixed when the camera is clamped against a wall.
	var size := get_viewport_rect().size
	var screen := Rect2(camera_center(at)-size*0.5,size)
	var space := screen.grow_individual(-14,-65,-14,-119).intersection(field.grow(-12))
	var row: Array[Vector2] = []
	for i in count:
		var step := at+Vector2((i-(count-1)*0.5)*GAP.x,-112)
		if not gate_fits(at,step,space):
			return nearby_steps(at,count,space)
		row.append(step)
	return row

func nearby_steps(at: Vector2, count: int, space: Rect2) -> Array[Vector2]:
	# At a corner, fold a long row into a compact group on the player's side
	# of the wall. Each lattice has built-in clearance between signs.
	var lo := space.position+Vector2(GATE_SIZE.x/2,GATE_SIZE.y)
	var hi := space.end-Vector2(GATE_SIZE.x/2,0)
	var best: Array[Vector2] = []
	var lowest := INF
	var xs := [at.x,at.x+GAP.x/2,at.x-176,at.x+176,lo.x,hi.x]
	var ys := [at.y-112,at.y+60,at.y+190,lo.y,hi.y]
	for x in xs:
		for y in ys:
			if x<lo.x or x>hi.x or y<lo.y or y>hi.y:
				continue
			var nearest: Array[Vector2] = []
			var costs: Array[float] = []
			for i in range(-2,3):
				for j in range(-2,3):
					var p := Vector2(x,y)+Vector2(i,j)*GAP
					if not gate_fits(at,p,space):
						continue
					var cost := at.distance_to(p)+(35.0 if p.y>=at.y else 0.0)
					var index := costs.bsearch(cost)
					if index<count:
						costs.insert(index,cost)
						nearest.insert(index,p)
			if nearest.size()<count:
				continue
			nearest.resize(count)
			var score := 2.0*costs[count-1]
			var bounds := Rect2(nearest[0],Vector2.ZERO)
			for i in count:
				score += costs[i]
				bounds = bounds.expand(nearest[i])
			score += bounds.size.y*0.3+absf(bounds.get_center().x-at.x)*0.25
			if score<lowest:
				lowest = score
				best = nearest
	best.sort()
	return best

func inside(p: Vector2, margin := 0.0) -> bool:
	if not field.grow(-margin).has_point(p):
		return false
	for rect in blocks:
		if rect.grow(margin).has_point(p):
			return false
	return true

static func entry(rect: Rect2, a: Vector2, b: Vector2) -> float:
	var delta := b-a
	var low := 0.0
	var high := 1.0
	for axis in 2:
		if absf(delta[axis])<0.00001:
			if a[axis]<rect.position[axis] or a[axis]>rect.end[axis]:
				return INF
			continue
		var t1 := (rect.position[axis]-a[axis])/delta[axis]
		var t2 := (rect.end[axis]-a[axis])/delta[axis]
		low = maxf(low,minf(t1,t2))
		high = minf(high,maxf(t1,t2))
		if low>high:
			return INF
	return low

func clear_line(a: Vector2, b: Vector2, margin := 0.0) -> bool:
	for rect in blocks:
		if entry(rect.grow(margin),a,b)!=INF:
			return false
	return true

func stand_off(p: Vector2) -> Vector2:
	# A player can hug a wall more closely than the larger enemy feet allow.
	for rect in blocks:
		if not rect.grow(20).has_point(p):
			continue
		var x := rect.position.x-25 if p.x<rect.get_center().x else rect.end.x+25
		var y := rect.end.y+25 if rect.position.y==0 else rect.position.y-25
		if absf(p.x-x)<absf(p.y-y):
			p.x = x
		else:
			p.y = y
	return p

func chase(a: Vector2, b: Vector2) -> Vector2:
	# All passages share the centre line. Cross the nearest jamb before turning.
	if clear_line(a,b,20):
		return b
	var safe := stand_off(a)
	if safe!=a:
		return safe
	b = stand_off(b)
	if clear_line(a,b,20):
		return b
	var sign_x := signf(b.x-a.x)
	var nearest := INF
	var waypoint := Vector2(a.x,field.get_center().y)
	for rect in blocks:
		if entry(rect.grow(20),a,b)==INF:
			continue
		var far_edge := rect.get_center().x+sign_x*(rect.size.x/2+36)
		if absf(far_edge-a.x)<nearest:
			nearest = absf(far_edge-a.x)
			if absf(a.y-waypoint.y)<98:
				waypoint.x = far_edge
	return waypoint

func warning_length(at: Vector2, dir: Vector2) -> float:
	var end := at+dir*1260
	var t := 1.0-entry(field,end,at)
	for rect in blocks:
		t = minf(t,entry(rect,at,end))
	return 1260.0*t

func entrance(index: int, occupied: Array, screen: Rect2, stationary := false) -> Vector2:
	# Probe the actual viewport on every spawn, including reinforcements after a dash.
	var safe := screen.grow(96)
	var best := Vector2.INF
	var best_score := -INF
	# Candidate scoring should not reread a node property for every pair.
	var positions := PackedVector2Array()
	positions.resize(occupied.size())
	for i in occupied.size():
		positions[i] = occupied[i].position
	for i in 40:
		var slot := (5+index*13+i*17)%40
		var along := (slot%10+0.5)/10.0
		var p := safe.position+safe.size*along
		match floori(slot/10.0):
			0: p.y = safe.position.y-2
			1: p.x = safe.end.x+2
			2: p.y = safe.end.y+2
			3: p.x = safe.position.x-2
		if not inside(p,34):
			continue
		if stationary and (p.distance_to(field.get_center())>710 or not clear_line(p,field.get_center(),20)):
			continue
		var score := 210.0*210.0
		for pos in positions:
			score = minf(score,p.distance_squared_to(pos))
			if score<=best_score:
				break
		if score>best_score:
			best_score = score
			best = p
			if score>=210.0*210.0:
				break
	return best

func _draw() -> void:
	if shape=="":
		return
	draw_rect(field.grow(800),INK)
	var base := Color(COLORS[shape])
	draw_rect(field,base.darkened(0.3))
	var row := 0
	for y in range(0,int(field.end.y),64):
		for x in range(-64*(row%2),int(field.end.x),128):
			var slab := field.intersection(Rect2(x,y,128,64)).grow(-1)
			draw_rect(slab,base.darkened(0.025*((row*7+x/64)%5)))
			draw_rect(Rect2(slab.position+Vector2(4,1),Vector2(slab.size.x-8,2)),Color("cce9d512"))
		row += 1
	for r in [9,16,38]:
		draw_rect(field.grow(-r),Color(accent,0.48 if r!=38 else 0.22),false,2)
	for i in range(120,int(field.size.x),320):
		for y in [-34,field.end.y+34]:
			lantern(Vector2(i,y),0.61)
	for x in [-36,field.end.x+36]:
		for y in range(125,int(field.end.y),300):
			lantern(Vector2(x,y),0.63)
	for rect in blocks:
		draw_rect(rect,INK)
		draw_rect(rect.grow(-5),accent,false,3)
		draw_rect(rect.grow(-12),Color("582f27"))
		for y in range(int(rect.position.y)+18,int(rect.end.y)-15,24):
			draw_line(Vector2(rect.position.x+12,y),Vector2(rect.end.x-12,y),Color("804839"),3)
		lantern(Vector2(rect.get_center().x,rect.end.y-56 if rect.position.y==0 else rect.position.y+56),0.82)
	var centers := [field.get_center()]
	if shape in ["chain","street"]:
		for x in [430,field.end.x-430]:
			centers.append(Vector2(x,field.get_center().y))
	for p in centers:
		for r in [100,107,130]:
			draw_arc(p,r,0,TAU,64,Color(accent,0.34),2,true)
		for i in 12:
			var dir := Vector2.from_angle(TAU*i/12)
			draw_line(p+dir*111,p+dir*125,Color(accent,0.55),4)
		draw_set_transform(p,PI/4)
		draw_rect(Rect2(-34,-34,68,68),Color(accent,0.29),false,4)
		draw_set_transform(Vector2.ZERO)
