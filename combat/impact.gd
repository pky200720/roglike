extends Node2D
## Purely visual transients. No timers or global time scaling in damage code.
const Paper := preload("res://ui/paper.gd")
const LIMIT := 24
var marks: Array[Dictionary] = []
var shake := 0.0
var phase := 0.0
var last_sound := -100
@onready var prefs := get_node("/root/Settings")
@onready var sounds := get_node("/root/Sounds")

func _ready() -> void:
	z_index = 20

func add_mark(pos: Vector2, heading: Vector2, amount: int, kind: String) -> void:
	var now := Engine.get_physics_frames()
	if kind == "hurt" or now-last_sound>=3:
		sounds.play_tone({"hurt":110,"break":960,"hit":690,"dash":280}[kind])
		last_sound = now
	if not prefs.effects:
		return
	if marks.size()>=LIMIT:
		marks.pop_front()
	marks.append({"p":pos,"v":heading,"n":amount,"kind":kind,"t":0.0})
	if kind=="hurt" or kind=="break":
		shake = maxf(shake, 1.0 if kind=="hurt" else 0.52)
	queue_redraw()

func clear() -> void:
	marks.clear()
	shake = 0
	last_sound = -100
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
		marks[i].t += delta
		if marks[i].t>0.44:
			marks.remove_at(i)
	queue_redraw()

func _draw() -> void:
	for mark in marks:
		var p: Vector2 = mark.p
		var t: float = mark.t
		var v: Vector2 = mark.v
		if mark.kind=="dash":
			for i in 3:
				var q := p + v*(i*24+8)
				draw_line(q,q+v*26,Color(0.52,1,0.93,maxf(0,0.7-t*3.6)),10-i*3)
			continue
		var tint := Color("ff8a77") if mark.kind=="hurt" else Color("ffdf83")
		if t<0.16:
			var fade := 1.0-t/0.16
			draw_arc(p,6+t*175,0,TAU,20,Color(tint,fade),3)
			for i in 7:
				var ray := v.rotated((i-3)*0.47)
				var start := p + ray*(7+t*(130+i*15))
				draw_line(start,start+ray*13*fade,Color(tint,fade),2.5)
		if mark.n>0:
			var offset := Vector2(clampf(p.x+v.x*t*56-35,76,1130),maxf(92,p.y-50-210*t+310*t*t))
			var text := "−%d" % mark.n
			var size := 26 if mark.kind!="hit" else 22
			var alpha := minf(1.0,(0.44-t)*7)
			draw_string(Paper.font(),offset+Vector2(1,2),text,HORIZONTAL_ALIGNMENT_CENTER,70,size,Color(Color.BLACK,alpha))
			draw_string(Paper.font(),offset,text,HORIZONTAL_ALIGNMENT_CENTER,70,size,Color(tint,alpha))
