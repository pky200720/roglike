extends Node2D
## Purely visual transients. No timers or global time scaling in damage code.
const Paper := preload("res://ui/paper.gd")
const LIMIT := 24
var marks: Array[Dictionary] = []
var shake := 0.0
var phase := 0.0
var last_sound := -100
var glyphs_ready := false
@onready var prefs := get_node("/root/Settings")
@onready var sounds := get_node("/root/Sounds")

func _ready() -> void:
	z_index = 20

func add_mark(pos: Vector2, heading: Vector2, amount: int, kind: String, anchor = null, blocked := 0, source := "") -> void:
	var now := Engine.get_physics_frames()
	if kind == "hurt" or now-last_sound>=3:
		sounds.play_tone({"hurt":110,"break":960,"hit":690,"dash":280}[kind])
		last_sound = now
	if not prefs.effects:
		return
	if marks.size()>=LIMIT:
		marks.pop_front()
	var number: int = anchor.number if anchor and kind!="hurt" else -1
	var lane := 0
	if anchor:
		for previous in marks:
			if previous.anchor==anchor and previous.number==number and previous.t<0.23:
				lane += 1
	marks.append({"p":pos,"origin":pos,"v":heading,"n":amount,"kind":kind,"t":0.0,
		"anchor":anchor,"number":number,"lane":lane%3,"blocked":blocked,"source":source})
	# The arena camera owns the viewport. Its scroll also drives aiming and gates.
	if (kind=="hurt" or kind=="break") and not get_viewport().get_camera_2d():
		shake = maxf(shake, 1.0 if kind=="hurt" else 0.52)
	queue_redraw()

func clear() -> void:
	marks.clear()
	shake = 0
	last_sound = -100
	if not get_viewport().get_camera_2d():
		get_viewport().canvas_transform = Transform2D.IDENTITY
	queue_redraw()

func _exit_tree() -> void:
	get_viewport().canvas_transform = Transform2D.IDENTITY

func _physics_process(delta: float) -> void:
	if not prefs.effects and (shake>0 or not marks.is_empty()):
		clear()
	if shake>0:
		phase += 2.35
		shake = maxf(0,shake-delta*6.0)
		var shift := Vector2(cos(phase),sin(phase*1.63))*5*shake*shake
		get_viewport().canvas_transform = Transform2D(0,shift)
	if marks.is_empty():
		return
	for i in range(marks.size()-1,-1,-1):
		var mark := marks[i]
		mark.t += delta
		# Follow the victim, never a later enemy reusing the same node.
		var victim = mark.anchor
		if is_instance_valid(victim) and victim.active and (mark.kind=="hurt" or victim.number==mark.number):
			mark.p = victim.position+Vector2(0,-30)
		if mark.t>0.44:
			marks.remove_at(i)
	queue_redraw()

func text_center(mark: Dictionary) -> Vector2:
	# All marks and this canvas are in world space, even beyond the first screen.
	var t: float = mark.t
	var rise := 56.0+183.0*t-212.0*t*t
	if mark.source!="":
		return mark.p+Vector2(0,-rise-53)
	var side: float = [0,-34,34][mark.lane]
	return mark.p+Vector2(side+mark.v.x*t*18,-rise-absf(side)*0.55)

func draw_amount(center: Vector2, text: String, size: int, color: Color) -> void:
	var at := center-Vector2(70,0)
	draw_string_outline(Paper.font(),at,text,HORIZONTAL_ALIGNMENT_CENTER,140,size,4,Color("0b161d",color.a))
	draw_string(Paper.font(),at,text,HORIZONTAL_ALIGNMENT_CENTER,140,size,color)

func _draw() -> void:
	# First use of a SystemFont size and its outline can synchronously rasterize
	# glyphs. Prepare them offscreen while the shop is open, before the first hit.
	if not glyphs_ready:
		glyphs_ready = true
		for size in [22,26,30]:
			var sample := "−0123456789" if size!=22 else "盾 竹节珠 −0123456789"
			draw_string_outline(Paper.font(),Vector2(-500,-500),sample,HORIZONTAL_ALIGNMENT_LEFT,-1,size,4)
			draw_string(Paper.font(),Vector2(-500,-500),sample,HORIZONTAL_ALIGNMENT_LEFT,-1,size)
		queue_redraw.call_deferred()
	for mark in marks:
		var p: Vector2 = mark.origin
		var t: float = mark.t
		var v: Vector2 = mark.v
		if mark.kind=="dash":
			for i in 3:
				var q := p + v*(i*24+8)
				draw_line(q,q+v*26,Color(0.52,1,0.93,maxf(0,0.7-t*3.6)),10-i*3)
			continue
		var tint := Color("ff7768") if mark.kind=="hurt" else Color("ffdf83")
		if mark.source!="":
			tint = Color("76ff9e")
		if mark.blocked>0 and mark.n==0:
			tint = Color("70ecff")
		if t<0.16:
			var fade := 1.0-t/0.16
			draw_arc(p,6+t*175,0,TAU,20,Color(tint,fade),3)
			for i in 7:
				var ray := v.rotated((i-3)*0.47)
				var start := p + ray*(7+t*(130+i*15))
				draw_line(start,start+ray*13*fade,Color(tint,fade),2.5)
		var center := text_center(mark)
		var alpha := minf(1.0,(0.44-t)*7)
		if mark.n>0:
			var size := 30 if mark.kind=="hurt" else (26 if mark.kind=="break" else 22)
			var prefix: String = mark.source+" " if mark.source!="" else ""
			draw_amount(center,prefix+"−%d"%mark.n,22 if prefix!="" else size,Color(tint,alpha))
		if mark.blocked>0:
			draw_amount(center-Vector2(0,32 if mark.n>0 else 0),"盾 −%d"%mark.blocked,22,Color("70ecff",alpha))
