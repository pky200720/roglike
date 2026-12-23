extends Control
## A brief screen-space receipt stays readable when the character is surrounded.
const Paper = preload("res://ui/paper.gd")
var player
var effects
var message := ""
var visible_last_step := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	effects = get_node("/root/Settings")
	player.injured.connect(on_injury)

func on_injury(_amount: int) -> void:
	var parts := PackedStringArray()
	if player.shield_lost>0:
		parts.append(("破盾" if player.shield_cracked else "护盾")+" −%d"%player.shield_lost)
	if player.hp_lost>0:
		parts.append("生命 −%d"%player.hp_lost)
	message = "    ".join(parts)
	queue_redraw()

func _physics_process(_delta: float) -> void:
	if player.hurt_left>0 or visible_last_step:
		queue_redraw()
	visible_last_step = player.hurt_left>0

func _draw() -> void:
	if player.hurt_left<=0 or message.is_empty():
		return
	var hurt: bool = player.hp_lost>0
	var tint := Color("ff5447") if hurt else Color("50daff")
	var remaining: float = player.hurt_left
	if effects.effects and remaining>0.24:
		var strength := (remaining-0.24)/0.26
		for i in 6:
			var edge := Rect2(Vector2.ZERO,size).grow(-i*5.0)
			draw_rect(edge,Color(tint,0.48*strength*(1.0-i/6.0)),false,5)
	var alpha := minf(1.0,remaining*10.0)
	var box := Rect2(24,53,235 if hurt and player.shield_lost else 138,34)
	draw_rect(box,Color("09151c",0.93*alpha))
	draw_rect(box,Color(tint,alpha),false,2)
	draw_string(Paper.font(),box.position+Vector2(0,24),message,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,18,Color(Color.WHITE,alpha))
