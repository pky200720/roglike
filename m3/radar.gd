extends Control
## A fixed scale per room shows off-screen threats and connecting passages.
var room

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(1090,66)
	size = Vector2(154,94)

func _process(_delta: float) -> void:
	if is_visible_in_tree() and not get_tree().paused:
		queue_redraw()

func _draw() -> void:
	if not room or not room.arena.visible:
		return
	var arena = room.arena
	var factor := minf((size.x-12)/arena.field.size.x,(size.y-12)/arena.field.size.y)
	var origin: Vector2 = (size-arena.field.size*factor)*0.5
	var ground := Rect2(origin,arena.field.size*factor)
	draw_rect(ground.grow(4),Color("0a181fda"))
	draw_rect(ground,Color("28434b"))
	draw_rect(ground,Color("ae9269"),false,1)
	for rect in arena.blocks:
		draw_rect(Rect2(origin+rect.position*factor,rect.size*factor),Color("0a181f"))
	var frame: Rect2 = arena.view().intersection(arena.field)
	draw_rect(Rect2(origin+frame.position*factor,frame.size*factor),Color("b1dfd560"),false,1)
	for foe in room.fight.foes.get_children():
		if foe.active:
			preload("res://ui/paper.gd").dot(self,origin+foe.position*factor,2.6,Color("eeb4ff") if foe.ranged else Color("ff865e"))
	var furnace = room.fight.furnace
	if furnace:
		draw_rect(Rect2(origin+furnace.position*factor-Vector2(4,4),Vector2(8,8)),Color("ffbc45") if furnace.active else Color("786961"))
	draw_circle(origin+room.player.position*factor,3.1,Color("85ffe2"))
