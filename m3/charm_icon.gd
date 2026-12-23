extends Control
## White accessories share the night-market sample's atlas and crop rectangles.
const SHEET = preload("res://ui/treasures.png")
const REGIONS := {
	"E025":Rect2(45,80,350,335),"E031":Rect2(430,110,384,250),"E026":Rect2(887,25,314,385),
	"E028":Rect2(40,474,338,332),"E032":Rect2(424,441,394,373),"E033":Rect2(855,456,360,358)
}
var id := ""

static func add(parent: Node, key: String, center: Vector2, side: int):
	var icon = new()
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.id = key
	icon.size = Vector2.ONE*side
	icon.position = center-icon.size/2
	parent.add_child(icon)
	return icon

static func tint(key: String) -> Color:
	if key>="E051":
		return Color("80cdff")
	return Color("80efb6") if key>="E034" else Color("f7e7c9")

func _draw() -> void:
	var gold := Color("eabc6b")
	var pale := tint(id)
	var dark := Color("152528")
	var at := size/2
	if id=="":
		draw_line(at-Vector2(5,0),at+Vector2(5,0),Color("627173"),2)
	elif id in REGIONS:
		var region: Rect2 = REGIONS[id]
		var fit := region.size*size.x/maxf(region.size.x,region.size.y)
		draw_texture_rect_region(SHEET,Rect2(at-fit/2,fit),region)
	else:
		draw_set_transform(at,0,size/48)
		match id:
			"E034":
				for s in [-1,1]:
					draw_polyline(PackedVector2Array([Vector2(9,0),Vector2(-7,s*15),Vector2(-16,s*12)]),gold,2,true)
					draw_line(Vector2(11,-3),Vector2(21,s*9-4),gold,1.5,true)
				draw_colored_polygon(PackedVector2Array([Vector2(-22,9),Vector2(-4,-4),Vector2(14,-4),Vector2(7,6)]),pale)
				draw_circle(Vector2(11,-4),6,pale)
				draw_circle(Vector2(13,-5),2,dark)
			"E039":
				draw_rect(Rect2(-4,-21,8,7),gold)
				draw_circle(Vector2(0,-9),8,pale)
				draw_circle(Vector2(0,8),12,pale)
				draw_line(Vector2(-10,-3),Vector2(10,-4),Color("c04e34"),4)
				draw_line(Vector2(-6,8),Vector2(6,8),dark,3)
				draw_line(Vector2(0,2),Vector2(0,14),dark,3)
			"E041":
				draw_arc(Vector2(-6,-4),12,0,TAU,24,gold,4,true)
				draw_arc(Vector2(6,4),12,0,TAU,24,pale,4,true)
			"E051":
				draw_circle(Vector2.ZERO,18,pale)
				draw_arc(Vector2.ZERO,14,0,TAU,32,dark,2,true)
				for j in 5:
					draw_circle(Vector2.from_angle(j*TAU/5)*7,4,dark)
				draw_circle(Vector2.ZERO,4,gold)
			"E054":
				draw_colored_polygon(PackedVector2Array([Vector2(-12,-12),Vector2(10,-15),Vector2(9,1),Vector2(2,13),Vector2(-14,20),Vector2(-6,6)]),pale)
				draw_line(Vector2(-13,-11),Vector2(10,-15),gold,6)
			"E056":
				draw_colored_polygon(PackedVector2Array([Vector2(-21,-14),Vector2(-3,-7),Vector2(0,-15),Vector2(4,-7),Vector2(22,-14),Vector2(6,3),Vector2(9,19),Vector2(0,11),Vector2(-9,19),Vector2(-6,3)]),pale)
				draw_circle(Vector2.ZERO,4,gold)
